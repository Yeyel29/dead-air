--!strict
-- Server-authoritative Diegetic Panic Task Engine (M1.2):
-- - Family A: Horizontal Heavy-Tilt Hydro-Turbine Balance Beam (movement locked, angular inertia, gravity roll, 25% checkpoints)
-- - Lineman Authority: 2.0s Surge Relay Clamping
-- - Family B: 2.5s Cross-Room Breaker Handshake (Co-op) / 3.8s Spring-Loaded Capacitor (Solo) + Grid Arc fail
-- - Optional Collectibles: Black-Box Telemetry Reel #1 (+250 pts) & Cassette Log #1 playback

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CassetteLogs = require(Shared.Config.CassetteLogs)
local Remotes = require(Shared.Net.Remotes)

local RigService = require(script.Parent.RigService)

export type TurbineState = {
	Model: Model,
	Prompt: ProximityPrompt,
	Sector: number, -- 1 = Sector 1 HydroTurbine, 2 = Sector 2 RelayDish
	Progress: number, -- 0..100
	Checkpoint: number, -- 0, 25, 50, 75, 100
	Completed: boolean,
	OccupiedBy: Player?,
	-- Horizontal heavy-tilt physics state
	TiltAngle: number, -- -1..+1 (maps to -26..+26 deg)
	TiltVel: number, -- angular velocity (heavy inertia when holding one side)
	BallPos: number, -- -1..+1 along horizontal beam (0 = center)
	BallVel: number,
	TargetCenter: number, -- -0.45..+0.45 drifting safe-zone along beam
	TargetHalfWidth: number, -- tighter safe zone for real challenge
	InputDir: number, -- -1 (tilt left), 0, +1 (tilt right)
	PhaseClock: number,
	LastNoiseAt: number,
}

local TaskEngineService = {}

local started = false
local turbines: { [string]: TurbineState } = {}
local relaysClamped: { [string]: boolean } = {}
local totalRelays = 0
local totalTurbines = 0
local totalDishes = 0
local airlock23Opened = false

-- Family B: Breaker Handshake state
local breakerModels: { [string]: Model } = {}
local breakerPrimedBy: Player? = nil
local breakerPrimeEndsAt = 0
local breakerIsSoloWindow = false
local breakerCompleted = false

-- Collectibles & telemetry
local reelsCollected = 0
local totalReels = 0
local telemetryBonusPoints = 0
local airlockOpened = false
local cassettePlaying = false

local onGridFaultCallback: ((position: Vector3, offender: Player?, reason: string) -> ())? = nil
local onReelCollectedCallback: (() -> ())? = nil

local TURBINE_GAIN_PER_SEC = 100 / 8.5 -- ~8.5s total safe-band time
local TURBINE_DECAY_PER_SEC = 6.5
local COOP_HANDSHAKE_WINDOW = 2.5
local SOLO_CAPACITOR_WINDOW = 3.8 -- Tuned for 44-stud wall-to-wall sprint across Turbine Hall

local function isPlayerAlive(player: Player): boolean
	local status = player:GetAttribute("PlayerStatus")
	return status == nil or status == "Alive"
end

local function setPlayerMovementLocked(player: Player, locked: boolean)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	if locked then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
	else
		hum.JumpPower = 50
		hum.JumpHeight = 7.2
		RigService.RefreshCharacterMovement(player)
	end
end

local function setModelStripColor(model: Model, color: Color3)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "AccentStrip" or d.Name == "Relay_BeaconLens") then
			d.Color = color
			local pl = d:FindFirstChildOfClass("PointLight")
			if pl then
				pl.Color = color
			end
		end
	end
end

local function getTurbinesCompleted(): number
	local done = 0
	for _, t in pairs(turbines) do
		if t.Sector == 1 and t.Completed then
			done += 1
		end
	end
	return done
end

local function getDishesCompleted(): number
	local done = 0
	for _, t in pairs(turbines) do
		if t.Sector == 2 and t.Completed then
			done += 1
		end
	end
	return done
end

local function getRelaysClampedCount(): number
	local done = 0
	for _, clamped in pairs(relaysClamped) do
		if clamped then
			done += 1
		end
	end
	return done
end

local function broadcastObjectiveSync(targetPlayer: Player?)
	local remote = Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated)
	local payload = {
		Type = "ObjectiveSync",
		TurbinesDone = getTurbinesCompleted(),
		TurbinesTotal = totalTurbines,
		DishesDone = getDishesCompleted(),
		DishesTotal = totalDishes,
		Airlock23Open = airlock23Opened,
		RelaysClamped = getRelaysClampedCount(),
		RelaysTotal = totalRelays,
		BreakerComplete = breakerCompleted,
		AirlockOpen = airlockOpened,
		ReelsCollected = reelsCollected,
		ReelsTotal = totalReels,
		TelemetryPoints = telemetryBonusPoints,
	}
	if targetPlayer then
		remote:FireClient(targetPlayer, payload)
	else
		remote:FireAllClients(payload)
	end
end

local function sendToast(player: Player?, message: string, color: Color3?)
	local remote = Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated)
	local payload = {
		Type = "Toast",
		Message = message,
		Color = color or Color3.fromRGB(245, 175, 65),
	}
	if player then
		remote:FireClient(player, payload)
	else
		remote:FireAllClients(payload)
	end
end

local function emitThreatNoise(position: Vector3, label: string)
	local sonarRemote = Remotes.GetEvent(Remotes.EventNames.SonarPulseEmitted)
	for _, p in ipairs(Players:GetPlayers()) do
		if RigService.GetEffectiveModule(p) == "Acoustic" then
			sonarRemote:FireClient(p, {
				Position = position,
				Label = label,
				Kind = "Threat",
			})
		end
	end
end

local function unsealAirlock12()
	if airlockOpened then
		return
	end
	airlockOpened = true

	for _, doorModel in ipairs(CollectionService:GetTagged("AirlockDoor_1_2")) do
		if doorModel:IsA("Model") then
			setModelStripColor(doorModel, Color3.fromRGB(80, 235, 165))
			for _, part in ipairs(doorModel:GetDescendants()) do
				if part:IsA("BasePart") and part.Name == "BlastDoorLeaf" then
					part.CanCollide = false
					TweenService:Create(part, TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Position = part.Position + Vector3.new(0, 9.5, 0),
					}):Play()
				end
			end
		end
	end

	sendToast(nil, "BREAKER HANDSHAKE COMPLETE — AIRLOCK 1-2 UNSEALED!", Color3.fromRGB(95, 240, 175))
	broadcastObjectiveSync(nil)
end

local function unsealAirlock23()
	if airlock23Opened then
		return
	end
	airlock23Opened = true

	for _, doorModel in ipairs(CollectionService:GetTagged("AirlockDoor_2_3")) do
		if doorModel:IsA("Model") then
			setModelStripColor(doorModel, Color3.fromRGB(80, 235, 165))
			for _, part in ipairs(doorModel:GetDescendants()) do
				if part:IsA("BasePart") and part.Name == "BlastDoorLeaf" then
					part.CanCollide = false
					TweenService:Create(part, TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Position = part.Position + Vector3.new(0, 9.5, 0),
					}):Play()
				end
			end
		end
	end

	sendToast(nil, "RELAY DISHES ALIGNED — AIRLOCK 2-3 UNSEALED!", Color3.fromRGB(95, 240, 175))
	broadcastObjectiveSync(nil)
end

local function applyGridArcFault(offender: Player?, originPos: Vector3, reason: string)
	local remote = Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated)
	remote:FireAllClients({
		Type = "HandshakeResult",
		Success = false,
		Reason = reason,
	})
	emitThreatNoise(originPos, "GRID ARC SURGE!")

	if offender and offender.Character then
		local root = offender.Character:FindFirstChild("HumanoidRootPart")
		local hum = offender.Character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") then
			local away = (root.Position - originPos)
			local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, -1)
			root.AssemblyLinearVelocity = dir * 26 + Vector3.new(0, 10, 0)
		end
		if hum then
			hum.WalkSpeed = 3
			task.delay(1.2, function()
				if hum.Parent then
					RigService.RefreshCharacterMovement(offender)
				end
			end)
		end
	end

	if onGridFaultCallback then
		onGridFaultCallback(originPos, offender, reason)
	end
end

local function resetBreakerVisuals()
	for _, model in pairs(breakerModels) do
		if not breakerCompleted then
			setModelStripColor(model, Color3.fromRGB(245, 165, 45))
			local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
			if prompt and model.Name == "BreakerSwitch_B" then
				prompt.HoldDuration = 0.5
			end
		end
	end
end

local function endTurbineSession(turbine: TurbineState)
	local player = turbine.OccupiedBy
	turbine.OccupiedBy = nil
	turbine.InputDir = 0
	if not turbine.Completed then
		turbine.Prompt.Enabled = true
	end
	if player then
		setPlayerMovementLocked(player, false)
		Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireClient(player, {
			Type = "TurbineClosed",
			TurbineId = turbine.Model.Name,
			Completed = turbine.Completed,
		})
	end
end

local function bindHydroTurbines()
	local function setup(inst: Instance, sectorNum: number)
		if not inst:IsA("Model") or turbines[inst.Name] then
			return
		end
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			return
		end

		if sectorNum == 1 then
			totalTurbines += 1
		else
			totalDishes += 1
		end
		local state: TurbineState = {
			Model = inst,
			Prompt = prompt,
			Sector = sectorNum,
			Progress = 0,
			Checkpoint = 0,
			Completed = false,
			OccupiedBy = nil,
			TiltAngle = 0,
			TiltVel = 0,
			BallPos = 0,
			BallVel = 0,
			TargetCenter = 0,
			TargetHalfWidth = 0.25,
			InputDir = 0,
			PhaseClock = math.random() * 10,
			LastNoiseAt = 0,
		}
		turbines[inst.Name] = state

		prompt.HoldDuration = 0.25
		prompt.Triggered:Connect(function(player: Player)
			if state.Completed or state.OccupiedBy ~= nil or not isPlayerAlive(player) then
				return
			end
			if player:GetAttribute("IsSwitching") == true then
				sendToast(player, "RIG SWITCHING — WAIT FOR RELAY LOCKOUT")
				return
			end
			for _, other in pairs(turbines) do
				if other.OccupiedBy == player then
					return
				end
			end

			state.OccupiedBy = player
			state.InputDir = 0
			state.TiltAngle = 0
			state.TiltVel = 0
			state.BallPos = state.TargetCenter
			state.BallVel = 0
			state.Prompt.Enabled = false
			setPlayerMovementLocked(player, true)

			Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireClient(player, {
				Type = "TurbineOpened",
				TurbineId = inst.Name,
				Progress = state.Progress,
				Checkpoint = state.Checkpoint,
				TiltAngle = state.TiltAngle,
				BallPos = state.BallPos,
				TargetCenter = state.TargetCenter,
				TargetHalfWidth = state.TargetHalfWidth,
			})
		end)
	end

	for _, inst in ipairs(CollectionService:GetTagged("HydroTurbine")) do
		setup(inst, 1)
	end
	CollectionService:GetInstanceAddedSignal("HydroTurbine"):Connect(function(inst)
		setup(inst, 1)
	end)
	for _, inst in ipairs(CollectionService:GetTagged("RelayDish")) do
		setup(inst, 2)
	end
	CollectionService:GetInstanceAddedSignal("RelayDish"):Connect(function(inst)
		setup(inst, 2)
	end)
end

local function bindSurgeRelays()
	local function setup(inst: Instance)
		if not inst:IsA("Model") or relaysClamped[inst.Name] ~= nil then
			return
		end
		if not inst:IsDescendantOf(workspace:FindFirstChild("Sector1_HydroIntake") or workspace) then
			return
		end
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			return
		end

		relaysClamped[inst.Name] = false
		totalRelays += 1
		inst:SetAttribute("Clamped", false)
		prompt.HoldDuration = 2.0
		prompt.ActionText = "Clamp Surge Relay (2.0s)"

		prompt.Triggered:Connect(function(player: Player)
			if relaysClamped[inst.Name] or not isPlayerAlive(player) then
				return
			end
			if player:GetAttribute("IsSwitching") == true then
				sendToast(player, "RIG SWITCHING — WAIT FOR RELAY LOCKOUT")
				return
			end
			if RigService.GetEffectiveModule(player) ~= "Lineman" then
				sendToast(player, "LINEMAN GROUNDING TOOL REQUIRED — Switch to [3] LINEMAN", Color3.fromRGB(255, 130, 65))
				return
			end

			relaysClamped[inst.Name] = true
			inst:SetAttribute("Clamped", true)
			prompt.Enabled = false
			setModelStripColor(inst, Color3.fromRGB(85, 235, 165))
			sendToast(nil, inst.Name .. " GROUNDED SAFELY BY " .. player.Name, Color3.fromRGB(95, 240, 175))
			broadcastObjectiveSync(nil)
		end)
	end

	for _, inst in ipairs(CollectionService:GetTagged("SurgeRelay")) do
		setup(inst)
	end
	CollectionService:GetInstanceAddedSignal("SurgeRelay"):Connect(setup)
end

local function bindBreakers()
	local function setup(inst: Instance)
		if not inst:IsA("Model") or breakerModels[inst.Name] then
			return
		end
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			return
		end
		breakerModels[inst.Name] = inst

		prompt.Triggered:Connect(function(player: Player)
			if breakerCompleted or not isPlayerAlive(player) then
				return
			end
			if getTurbinesCompleted() < totalTurbines then
				sendToast(player, string.format("STABILIZE BOTH HYDRO-TURBINES FIRST (%d/%d)", getTurbinesCompleted(), totalTurbines))
				return
			end

			local isSolo = #Players:GetPlayers() <= 1
			local now = os.clock()

			if inst.Name == "BreakerSwitch_A" then
				if breakerPrimedBy ~= nil and now < breakerPrimeEndsAt then
					return
				end
				breakerPrimedBy = player
				breakerIsSoloWindow = isSolo
				local window = if isSolo then SOLO_CAPACITOR_WINDOW else COOP_HANDSHAKE_WINDOW
				breakerPrimeEndsAt = now + window

				local switchB = breakerModels["BreakerSwitch_B"]
				if switchB then
					local promptB = switchB:FindFirstChildWhichIsA("ProximityPrompt", true)
					if promptB then
						promptB.HoldDuration = 0
					end
					setModelStripColor(switchB, Color3.fromRGB(255, 195, 40))
				end
				setModelStripColor(inst, Color3.fromRGB(255, 195, 40))

				Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireAllClients({
					Type = "HandshakePrimed",
					Duration = window,
					IsSolo = isSolo,
					PrimedBy = player.Name,
				})
			elseif inst.Name == "BreakerSwitch_B" then
				if breakerPrimedBy == nil or now > breakerPrimeEndsAt then
					sendToast(player, "PRIME BREAKER A FIRST BEFORE THROWING BREAKER B!")
					return
				end
				if not breakerIsSoloWindow and breakerPrimedBy == player then
					sendToast(player, "CO-OP HANDSHAKE: A TEAMMATE MUST THROW BREAKER B!")
					return
				end

				local origin = if inst.PrimaryPart then inst.PrimaryPart.Position else Vector3.zero
				if getRelaysClampedCount() < totalRelays then
					breakerPrimedBy = nil
					breakerPrimeEndsAt = 0
					resetBreakerVisuals()
					applyGridArcFault(player, origin, "UNGROUNDED SURGE RELAY! CLAMP RELAYS BEFORE ROUTING POWER!")
					return
				end

				breakerCompleted = true
				breakerPrimedBy = nil
				breakerPrimeEndsAt = 0
				for _, bModel in pairs(breakerModels) do
					setModelStripColor(bModel, Color3.fromRGB(85, 235, 165))
					local bp = bModel:FindFirstChildWhichIsA("ProximityPrompt", true)
					if bp then
						bp.Enabled = false
					end
				end
				Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireAllClients({
					Type = "HandshakeResult",
					Success = true,
					Reason = "GRID SYNCHRONIZED — AIRLOCK 1-2 UNSEALED",
				})
				unsealAirlock12()
			end
		end)
	end

	for _, inst in ipairs(CollectionService:GetTagged("BreakerHandshake")) do
		setup(inst)
	end
	CollectionService:GetInstanceAddedSignal("BreakerHandshake"):Connect(setup)
end

local function bindCollectibles()
	local function setupReel(inst: Instance)
		if not inst:IsA("Model") then
			return
		end
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			return
		end
		totalReels += 1
		prompt.HoldDuration = 0.4
		prompt.Triggered:Connect(function(player: Player)
			if inst:GetAttribute("Collected") then
				return
			end
			inst:SetAttribute("Collected", true)
			reelsCollected += 1
			telemetryBonusPoints += 250
			if onReelCollectedCallback then
				onReelCollectedCallback()
			end
			prompt.Enabled = false
			for _, d in ipairs(inst:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Transparency = 1
					d.CanCollide = false
				end
			end
			sendToast(nil, "BLACK-BOX TELEMETRY REEL RECOVERED (+250 PTS) — " .. player.Name, Color3.fromRGB(95, 240, 200))
			broadcastObjectiveSync(nil)
		end)
	end

	local function setupCassette(inst: Instance)
		if not inst:IsA("Model") then
			return
		end
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			return
		end
		prompt.HoldDuration = 0.25
		prompt.Triggered:Connect(function()
			if cassettePlaying then
				return
			end
			local logId = tostring(inst:GetAttribute("CassetteId") or "Cassette_1")
			local log = CassetteLogs.Get(logId)
			if not log then
				return
			end
			cassettePlaying = true
			Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireAllClients({
				Type = "CassettePlay",
				Title = log.Title,
				Speaker = log.Speaker,
				Lines = log.Lines,
			})
			local totalDur = 0
			for _, line in ipairs(log.Lines) do
				totalDur += line.Duration
			end
			task.delay(totalDur + 0.5, function()
				cassettePlaying = false
			end)
		end)
	end

	for _, inst in ipairs(CollectionService:GetTagged("TelemetryReel")) do
		setupReel(inst)
	end
	for _, inst in ipairs(CollectionService:GetTagged("CassetteDeck")) do
		setupCassette(inst)
	end
end

function TaskEngineService.SetOnGridFaultCallback(cb: (position: Vector3, offender: Player?, reason: string) -> ())
	onGridFaultCallback = cb
end

function TaskEngineService.SetOnReelCollectedCallback(cb: () -> ())
	onReelCollectedCallback = cb
end

function TaskEngineService.AreAllRelaysClamped(): boolean
	return getRelaysClampedCount() >= totalRelays
end

function TaskEngineService.Start()
	if started then
		return
	end
	started = true

	bindHydroTurbines()
	bindSurgeRelays()
	bindBreakers()
	bindCollectibles()

	local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)
	actionRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local action = payload.Action
		if action == "TurbineInput" then
			local turbine = turbines[tostring(payload.TurbineId or "")]
			if turbine and turbine.OccupiedBy == player and not turbine.Completed then
				if typeof(payload.Dir) == "number" then
					turbine.InputDir = math.clamp(payload.Dir, -1, 1)
				end
			end
		elseif action == "TurbineAbort" then
			for _, turbine in pairs(turbines) do
				if turbine.OccupiedBy == player then
					endTurbineSession(turbine)
				end
			end
		end
	end)

	Players.PlayerAdded:Connect(function(player: Player)
		task.delay(0.5, function()
			broadcastObjectiveSync(player)
		end)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		for _, turbine in pairs(turbines) do
			if turbine.OccupiedBy == player then
				endTurbineSession(turbine)
			end
		end
	end)

	local tickAccum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()

		if breakerPrimedBy ~= nil and not breakerCompleted and now >= breakerPrimeEndsAt then
			local offender = breakerPrimedBy
			breakerPrimedBy = nil
			breakerPrimeEndsAt = 0
			resetBreakerVisuals()
			local switchA = breakerModels["BreakerSwitch_A"]
			local origin = if switchA and switchA.PrimaryPart then switchA.PrimaryPart.Position else Vector3.zero
			applyGridArcFault(offender, origin, "GRID ARC FAULT — MISSED BREAKER HANDSHAKE WINDOW!")
		end

		tickAccum += dt
		local shouldSyncClients = tickAccum >= 0.04
		if shouldSyncClients then
			tickAccum = 0
		end

		for _, t in pairs(turbines) do
			local player = t.OccupiedBy
			if not player or t.Completed then
				continue
			end

			local char = player.Character
			if not char or not isPlayerAlive(player) then
				endTurbineSession(t)
				continue
			end

			t.PhaseClock += dt
			local wobbleMult = if t.Progress >= 60 then 1.35 else 1.0

			-- Drifting safe-zone along horizontal beam (-0.42 .. +0.42)
			t.TargetCenter = math.sin(t.PhaseClock * 0.72 * wobbleMult) * 0.36 + math.cos(t.PhaseClock * 1.45 * wobbleMult) * 0.08
			t.TargetCenter = math.clamp(t.TargetCenter, -0.45, 0.45)

			-- Heavy-Tilt Seesaw Physics:
			-- Holding left/right builds strong angular torque + counterweight leverage from BallPos!
			local hydroTurbulence = math.sin(t.PhaseClock * 2.1 * wobbleMult) * (0.45 * wobbleMult)
			local counterweightTorque = t.BallPos * 1.35 -- Heavy ball pulls the beam down on whichever side it rolls!
			local springReturn = -t.TiltAngle * 1.6
			local playerTorque = t.InputDir * 3.1

			local angularAccel = playerTorque + counterweightTorque + hydroTurbulence + springReturn
			t.TiltVel = (t.TiltVel + angularAccel * dt) * math.max(0, 1 - dt * 2.15)
			t.TiltAngle = math.clamp(t.TiltAngle + t.TiltVel * dt, -1, 1)
			if math.abs(t.TiltAngle) >= 1 then
				t.TiltVel *= 0.25
			end

			-- Rolling heavy mercury weight accelerates down the tilted beam
			local rollAccel = (t.TiltAngle * 3.6) + (math.cos(t.PhaseClock * 3.1 * wobbleMult) * 0.25 * wobbleMult)
			t.BallVel = (t.BallVel + rollAccel * dt) * math.max(0, 1 - dt * 1.45)
			t.BallPos = math.clamp(t.BallPos + t.BallVel * dt, -0.94, 0.94)
			if math.abs(t.BallPos) >= 0.94 then
				t.BallVel *= -0.35 -- Metallic bounce off end-stops
			end

			local inSafeBand = math.abs(t.BallPos - t.TargetCenter) <= t.TargetHalfWidth
			local noiseSpike = false
			if inSafeBand then
				t.Progress = math.min(100, t.Progress + TURBINE_GAIN_PER_SEC * dt)
				local newCp = math.floor(t.Progress / 25) * 25
				if newCp > t.Checkpoint then
					t.Checkpoint = newCp
				end
			else
				noiseSpike = true
				t.Progress = math.max(t.Checkpoint, t.Progress - TURBINE_DECAY_PER_SEC * dt)
				if now - t.LastNoiseAt >= 1.5 and t.Model.PrimaryPart then
					t.LastNoiseAt = now
					emitThreatNoise(t.Model.PrimaryPart.Position, "TURBINE NOISE SPIKE!")
				end
			end

			if t.Progress >= 100 then
				t.Completed = true
				t.Checkpoint = 100
				t.Model:SetAttribute("Completed", true)
				t.Prompt.Enabled = false
				setModelStripColor(t.Model, Color3.fromRGB(85, 235, 165))
				endTurbineSession(t)
				sendToast(nil, t.Model.Name .. " STABILIZED!", Color3.fromRGB(95, 240, 175))
				if t.Sector == 2 and totalDishes > 0 and getDishesCompleted() >= totalDishes then
					unsealAirlock23()
				end
				broadcastObjectiveSync(nil)
			elseif shouldSyncClients then
				Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireClient(player, {
					Type = "TurbineTick",
					TurbineId = t.Model.Name,
					Progress = t.Progress,
					Checkpoint = t.Checkpoint,
					TiltAngle = t.TiltAngle,
					BallPos = t.BallPos,
					TargetCenter = t.TargetCenter,
					TargetHalfWidth = t.TargetHalfWidth,
					NoiseSpike = noiseSpike,
				})
			end
		end
	end)
end

return TaskEngineService

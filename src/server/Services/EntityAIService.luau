--!strict
-- Server-authoritative Entity AI Service (M3A — All 3 Entities):
-- 1. The Line-Eater: Erupts on unclamped grid faults (procedural Beam arcs, 15s blackout, 12-stud hit)
-- 2. The Pale Static: Light-locked stalker in Sector 2; freezes immediately under Optic UV beam until UV overheats
-- 3. The Cantor: Avatar & vocal mimic in Sector 2; emits distorted chat bubbles & flat-top waveform spike on CCTV/Pager

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EntityTuning = require(Shared.Config.EntityTuning)
local Remotes = require(Shared.Net.Remotes)

local HealthAndGhostService = require(script.Parent.HealthAndGhostService)
local RigService = require(script.Parent.RigService)
local TaskEngineService = require(script.Parent.TaskEngineService)

local EntityAIService = {}

local started = false
local blackoutActive = false

-- Sector 2 live entity instances & state
local paleStaticModel: Model? = nil
local paleStaticState = "Patrol" -- Patrol | Stalk | Frozen | Cooldown
local paleStaticCooldownEndsAt = 0
local paleStaticWpIdx = 1

local cantorModel: Model? = nil
local cantorCooldownEndsAt = 0
local cantorWpIdx = 1
local cantorLastSpeechAt = 0

local sonarTick = 0
local waveformTick = 0

local SECTOR2_WAYPOINTS = {
	Vector3.new(80 - 12, 3.8, 128),
	Vector3.new(80 + 12, 3.8, 128),
	Vector3.new(80 + 12, 3.8, 152),
	Vector3.new(80 - 12, 3.8, 152),
}

local function spawnLineEaterArcVFX(originPos: Vector3)
	local folder = Instance.new("Folder")
	folder.Name = "LineEater_EruptionVFX"
	folder.Parent = workspace

	local core = Instance.new("Part")
	core.Name = "ArcCore"
	core.Anchored = true
	core.CanCollide = false
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(2.4, 2.4, 2.4)
	core.Position = originPos
	core.Material = Enum.Material.Neon
	core.Color = Color3.fromRGB(115, 225, 255)
	core.Parent = folder

	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(125, 225, 255)
	flash.Brightness = 8
	flash.Range = 36
	flash.Shadows = true
	flash.Parent = core

	local centerAtt = Instance.new("Attachment")
	centerAtt.Parent = core

	local offsets = {
		Vector3.new(8, 3, -4),
		Vector3.new(-8, 2, -5),
		Vector3.new(0, 5, -9),
		Vector3.new(5, -3, -7),
		Vector3.new(-5, -3, -7),
	}
	for i, off in ipairs(offsets) do
		local tip = Instance.new("Part")
		tip.Name = "ArcTip_" .. tostring(i)
		tip.Anchored = true
		tip.CanCollide = false
		tip.Transparency = 1
		tip.Size = Vector3.new(0.4, 0.4, 0.4)
		tip.Position = originPos + off
		tip.Parent = folder

		local tipAtt = Instance.new("Attachment")
		tipAtt.Parent = tip

		local beam = Instance.new("Beam")
		beam.Attachment0 = centerAtt
		beam.Attachment1 = tipAtt
		beam.Color = ColorSequence.new(Color3.fromRGB(140, 235, 255), Color3.fromRGB(255, 195, 70))
		beam.Width0 = 0.65
		beam.Width1 = 0.12
		beam.LightEmission = 1
		beam.CurveSize0 = math.random(-4, 4)
		beam.CurveSize1 = math.random(-4, 4)
		beam.Parent = core
	end

	task.delay(EntityTuning.LineEater.ArcDurationSeconds, function()
		folder:Destroy()
	end)
end

local function triggerSectorBlackout(sectorName: string)
	if blackoutActive then
		return
	end
	blackoutActive = true

	local sector = workspace:FindFirstChild(sectorName)
	local savedLights: { { Light: SpotLight, PrevEnabled: boolean } } = {}
	if sector then
		for _, d in ipairs(sector:GetDescendants()) do
			if d:IsA("SpotLight") then
				table.insert(savedLights, { Light = d, PrevEnabled = d.Enabled })
				d.Enabled = false
			end
		end
	end

	Remotes.GetEvent(Remotes.EventNames.EntityAlert):FireAllClients({
		Type = "LineEaterBlackout",
		Duration = EntityTuning.LineEater.BlackoutSeconds,
		Message = "THE LINE-EATER ERUPTED! 15s SECTOR BLACKOUT!",
	})

	task.delay(EntityTuning.LineEater.BlackoutSeconds, function()
		for _, item in ipairs(savedLights) do
			if item.Light.Parent then
				item.Light.Enabled = item.PrevEnabled
			end
		end
		blackoutActive = false
		Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireAllClients({
			Type = "Toast",
			Message = "EMERGENCY GRID POWER RESTORED.",
			Color = Color3.fromRGB(130, 225, 200),
		})
	end)
end

function EntityAIService.TriggerLineEaterEruption(originPos: Vector3)
	spawnLineEaterArcVFX(originPos)
	local sectorName = if originPos.Z > 94 then "Sector2_RelayArray" else "Sector1_HydroIntake"
	triggerSectorBlackout(sectorName)

	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			if (root.Position - originPos).Magnitude <= EntityTuning.LineEater.LethalRadiusStuds then
				HealthAndGhostService.InflictLethalHit(player, "THE LINE-EATER")
			end
		end
	end
end

local function hasLineOfSight(fromPos: Vector3, toPos: Vector3, ignoreInstances: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignoreInstances
	local diff = toPos - fromPos
	local res = workspace:Raycast(fromPos, diff, params)
	return res == nil
end

local function isEntityFrozenByOpticUV(entityModel: Model, entityPos: Vector3): boolean
	local cosThreshold = math.cos(math.rad(EntityTuning.PaleStatic.UVFreezeAngleDeg))
	for _, player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute("PlayerStatus") ~= "Alive" then
			continue
		end
		if RigService.GetEffectiveModule(player) ~= "Optic" or player:GetAttribute("IsOpticBeamActive") ~= true then
			continue
		end
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		if not head or not head:IsA("BasePart") then
			continue
		end
		local toEntity = entityPos - head.Position
		local dist = toEntity.Magnitude
		if dist <= EntityTuning.PaleStatic.UVFreezeRange and dist > 0.1 then
			local dot = head.CFrame.LookVector:Dot(toEntity.Unit)
			if dot >= cosThreshold and hasLineOfSight(head.Position, entityPos, { char, entityModel }) then
				return true
			end
		end
	end
	return false
end

local function findNearestAlivePlayerInSector2(pos: Vector3, maxDist: number): (Player?, Vector3?)
	local bestPlayer: Player? = nil
	local bestPos: Vector3? = nil
	local bestDist = maxDist
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("PlayerStatus") ~= "Alive" then
			continue
		end
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and root.Position.X >= 60 and root.Position.X <= 100 and root.Position.Z >= 118 and root.Position.Z <= 162 then
			local d = (root.Position - pos).Magnitude
			if d < bestDist then
				bestDist = d
				bestPlayer = p
				bestPos = root.Position
			end
		end
	end
	return bestPlayer, bestPos
end

local function moveEntityToward(model: Model, targetPos: Vector3, speed: number, dt: number)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local cur = root.Position
	local flatTarget = Vector3.new(targetPos.X, cur.Y, targetPos.Z)
	local diff = flatTarget - cur
	local dist = diff.Magnitude
	if dist < 0.25 then
		return
	end
	local dir = diff.Unit
	local step = math.min(dist, speed * dt)
	local rawNext = cur + dir * step
	-- Strictly clamp Sector 2 entities inside interior hall bounds; look ahead along dir so lookAt never gets NaN!
	local nextPos = Vector3.new(
		math.clamp(rawNext.X, 62, 98),
		cur.Y,
		math.clamp(rawNext.Z, 120, 160)
	)
	model:PivotTo(CFrame.lookAt(nextPos, nextPos + dir * 2))
end

local function refreshSector2Entities()
	if not paleStaticModel or not paleStaticModel.Parent then
		for _, inst in ipairs(CollectionService:GetTagged("PaleStaticEntity")) do
			if inst:IsA("Model") and inst.PrimaryPart then
				paleStaticModel = inst
				break
			end
		end
	end
	if not cantorModel or not cantorModel.Parent then
		for _, inst in ipairs(CollectionService:GetTagged("CantorEntity")) do
			if inst:IsA("Model") and inst.PrimaryPart then
				cantorModel = inst
				break
			end
		end
	end
end

function EntityAIService.Start()
	if started then
		return
	end
	started = true

	TaskEngineService.SetOnGridFaultCallback(function(originPos: Vector3, _offender: Player?, _reason: string)
		EntityAIService.TriggerLineEaterEruption(originPos)
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		refreshSector2Entities()
		local now = os.clock()
		local soloMult = if #Players:GetPlayers() <= 1 then EntityTuning.LineEater.SoloAggressionMultiplier else 1.0

		-- 1. The Pale Static (Light-Locked Stalker)
		if paleStaticModel and paleStaticModel.PrimaryPart then
			local pos = paleStaticModel.PrimaryPart.Position
			local frozen = isEntityFrozenByOpticUV(paleStaticModel, pos)

			if frozen then
				if paleStaticState ~= "Frozen" then
					paleStaticState = "Frozen"
					paleStaticModel:SetAttribute("AIState", "Frozen")
					for _, d in ipairs(paleStaticModel:GetDescendants()) do
						if d:IsA("BasePart") then
							d.Color = Color3.fromRGB(165, 115, 255)
						end
					end
				end
			else
				if paleStaticState == "Frozen" then
					for _, d in ipairs(paleStaticModel:GetDescendants()) do
						if d:IsA("BasePart") then
							d.Color = Color3.fromRGB(220, 232, 238)
						end
					end
				end
				if now < paleStaticCooldownEndsAt then
					paleStaticState = "Cooldown"
				else
					local targetPlayer, targetPos = findNearestAlivePlayerInSector2(pos, EntityTuning.PaleStatic.DetectionRadius)
					if targetPlayer and targetPos and targetPlayer.Character then
						paleStaticState = "Hunt"
						moveEntityToward(paleStaticModel, targetPos, EntityTuning.PaleStatic.HuntSpeed * soloMult, dt)
						local flatDist = (Vector3.new(targetPos.X, pos.Y, targetPos.Z) - pos).Magnitude
						if flatDist <= EntityTuning.PaleStatic.AttackRadius and hasLineOfSight(pos, targetPos, { paleStaticModel, targetPlayer.Character }) then
							HealthAndGhostService.InflictLethalHit(targetPlayer, "THE PALE STATIC")
							paleStaticCooldownEndsAt = now + EntityTuning.PaleStatic.AttackCooldown
						end
					else
						paleStaticState = "Patrol"
						local wp = SECTOR2_WAYPOINTS[paleStaticWpIdx]
						moveEntityToward(paleStaticModel, wp, EntityTuning.PaleStatic.PatrolSpeed * soloMult, dt)
						if (Vector3.new(wp.X, pos.Y, wp.Z) - pos).Magnitude < 1.5 then
							paleStaticWpIdx = (paleStaticWpIdx % #SECTOR2_WAYPOINTS) + 1
						end
					end
				end
				paleStaticModel:SetAttribute("AIState", paleStaticState)
			end
		end

		-- 2. The Cantor (Vocal & Avatar Mimic)
		if cantorModel and cantorModel.PrimaryPart then
			local pos = cantorModel.PrimaryPart.Position
			-- Periodically emit distorted mimic speech bubble
			if now - cantorLastSpeechAt >= 5.5 then
				cantorLastSpeechAt = now
				local lbl = cantorModel:FindFirstChild("MimicSpeechLabel", true)
				if lbl and lbl:IsA("TextLabel") then
					local lines = EntityTuning.Cantor.MimicLines
					lbl.Text = lines[math.random(1, #lines)]
				end
			end

			if now >= cantorCooldownEndsAt then
				local targetPlayer, targetPos = findNearestAlivePlayerInSector2(pos, 32)
				if targetPlayer and targetPos and targetPlayer.Character then
					moveEntityToward(cantorModel, targetPos, EntityTuning.Cantor.StalkSpeed * soloMult, dt)
					local flatDist = (Vector3.new(targetPos.X, pos.Y, targetPos.Z) - pos).Magnitude
					if flatDist <= EntityTuning.Cantor.LungeRadius and hasLineOfSight(pos, targetPos, { cantorModel, targetPlayer.Character }) then
						HealthAndGhostService.InflictLethalHit(targetPlayer, "THE CANTOR")
						cantorCooldownEndsAt = now + EntityTuning.Cantor.AttackCooldown
					end
				else
					local wp = SECTOR2_WAYPOINTS[((cantorWpIdx + 1) % #SECTOR2_WAYPOINTS) + 1]
					moveEntityToward(cantorModel, wp, EntityTuning.Cantor.PatrolSpeed * soloMult, dt)
					if (Vector3.new(wp.X, pos.Y, wp.Z) - pos).Magnitude < 1.5 then
						cantorWpIdx = (cantorWpIdx % #SECTOR2_WAYPOINTS) + 1
					end
				end
			end
		end

		-- 3. Periodic Acoustic Sonar Pings + Switchboard/Pager Waveform Sync
		sonarTick += dt
		if sonarTick >= 2.0 then
			sonarTick = 0
			local sonarRemote = Remotes.GetEvent(Remotes.EventNames.SonarPulseEmitted)
			for _, p in ipairs(Players:GetPlayers()) do
				if RigService.GetEffectiveModule(p) ~= "Acoustic" then
					continue
				end
				local char = p.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if not root or not root:IsA("BasePart") then
					continue
				end
				if paleStaticModel and paleStaticModel.PrimaryPart and (paleStaticModel.PrimaryPart.Position - root.Position).Magnitude <= 60 then
					sonarRemote:FireClient(p, {
						Position = paleStaticModel.PrimaryPart.Position,
						Label = if paleStaticState == "Frozen" then "PALE STATIC (UV LOCKED)" else "PALE STATIC STALKING!",
						Kind = "Threat",
					})
				end
				if cantorModel and cantorModel.PrimaryPart and (cantorModel.PrimaryPart.Position - root.Position).Magnitude <= 60 then
					sonarRemote:FireClient(p, {
						Position = cantorModel.PrimaryPart.Position,
						Label = "4.7 Hz DOUBLE-ECHO (MIMIC!)",
						Kind = "Threat",
					})
				end
			end
		end

		waveformTick += dt
		if waveformTick >= 0.6 then
			waveformTick = 0
			local cantorPos = if cantorModel and cantorModel.PrimaryPart then cantorModel.PrimaryPart.Position else nil
			for _, p in ipairs(Players:GetPlayers()) do
				local char = p.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				local mimicDetected = false
				if cantorPos and root and root:IsA("BasePart") then
					mimicDetected = (cantorPos - root.Position).Magnitude <= EntityTuning.Cantor.WaveformDetectRange
				end
				p:SetAttribute("CantorWaveformSpike", mimicDetected)
			end
		end
	end)
end

return EntityAIService

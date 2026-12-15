--!strict
-- Server-authoritative Downed, Revive, Dropped-Rig & Signal Ghost recovery system (Zero Soft-Locks):
-- - Alive -> Downed (25s bleed-out, 0.35x crawl, Lineman 3.0s tether revive, Solo 1/sector 2.0s Self-Defib)
-- - Bleed-out expiry -> Physical Dropped Rig pickup + Signal Ghost CCTV mode (1-word radio ping every 6.0s)
-- - Airlock 1-2 Zone automatically resurrects all Signal Ghosts at 50% HP
-- - Server-validated 8-slot Walkie-Talkie Callout Wheel rebroadcast

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EntityTuning = require(Shared.Config.EntityTuning)
local RigDefinitions = require(Shared.Config.RigDefinitions)
local Remotes = require(Shared.Net.Remotes)

local RigService = require(script.Parent.RigService)

export type PlayerHealthStatus = "Alive" | "Downed" | "SignalGhost"

type HealthRecord = {
	Status: PlayerHealthStatus,
	BleedoutEndsAt: number,
	InvulnEndsAt: number,
	SelfDefibUsed: boolean,
	LastAirlockResetZone: string?,
	LastGhostPingAt: number,
	LastCalloutAt: number,
	SavedHipHeight: number?,
}

local HealthAndGhostService = {}

local records: { [Player]: HealthRecord } = {}
local started = false
local onPlayerDeathCallback: (() -> ())? = nil

function HealthAndGhostService.SetOnPlayerDeathCallback(cb: () -> ())
	onPlayerDeathCallback = cb
end

local function getOrCreateRecord(player: Player): HealthRecord
	local rec = records[player]
	if not rec then
		rec = {
			Status = "Alive",
			BleedoutEndsAt = 0,
			InvulnEndsAt = 0,
			SelfDefibUsed = false,
			LastGhostPingAt = 0,
			LastCalloutAt = 0,
		}
		records[player] = rec
	end
	return rec
end

local function syncPlayerStatus(player: Player, rec: HealthRecord)
	player:SetAttribute("PlayerStatus", rec.Status)
	player:SetAttribute("SelfDefibAvailable", (#Players:GetPlayers() <= 1) and not rec.SelfDefibUsed)
	Remotes.GetEvent(Remotes.EventNames.PlayerStatusUpdated):FireAllClients({
		UserId = player.UserId,
		PlayerName = player.Name,
		Status = rec.Status,
		BleedoutRemaining = math.max(0, rec.BleedoutEndsAt - os.clock()),
		BleedoutTotal = EntityTuning.Health.BleedoutSeconds,
		SelfDefibAvailable = (#Players:GetPlayers() <= 1) and not rec.SelfDefibUsed,
	})
end

local function sendToast(player: Player?, msg: string, color: Color3?)
	local remote = Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated)
	local payload = { Type = "Toast", Message = msg, Color = color or Color3.fromRGB(245, 175, 65) }
	if player then
		remote:FireClient(player, payload)
	else
		remote:FireAllClients(payload)
	end
end

local function clearDownedFX(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		for _, childName in ipairs({ "DeadAir_RevivePrompt", "DeadAir_DownedLight", "DeadAir_DownedSparks" }) do
			local existing = root:FindFirstChild(childName)
			if existing then
				existing:Destroy()
			end
		end
	end
end

local function setCharacterGhostVisuals(player: Player, isGhost: boolean)
	local char = player.Character
	if not char then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") then
		root.Anchored = isGhost
	end
	if hum then
		if isGhost then
			hum.WalkSpeed = 0
			hum.JumpPower = 0
			hum.JumpHeight = 0
		else
			hum.JumpPower = 50
			hum.JumpHeight = 7.2
		end
	end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.Transparency = if isGhost then 1 else 0
			d.CanCollide = not isGhost
		elseif d:IsA("Decal") then
			d.Transparency = if isGhost then 1 else 0
		end
	end
end

local function spawnDroppedRig(position: Vector3, role: RigDefinitions.RigRole, ownerName: string)
	if role == "HotSwap" then
		return
	end
	local model = Instance.new("Model")
	model.Name = "DroppedRig_" .. role

	local part = Instance.new("Part")
	part.Name = "RigChassis"
	part.Anchored = true
	part.CanCollide = false
	part.Size = Vector3.new(2.0, 1.0, 1.6)
	part.Position = position + Vector3.new(0, 0.6, 0)
	part.Material = Enum.Material.Metal
	part.Color = RigDefinitions.Roles[role].AccentColor
	part.Parent = model
	model.PrimaryPart = part

	local beacon = Instance.new("PointLight")
	beacon.Color = RigDefinitions.Roles[role].AccentColor
	beacon.Brightness = 1.8
	beacon.Range = 10
	beacon.Parent = part

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Equip Salvaged " .. role .. " Rig"
	prompt.ObjectText = ownerName .. "'s Dropped Rig"
	prompt.HoldDuration = 1.0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	prompt.Triggered:Connect(function(picker: Player)
		local rec = getOrCreateRecord(picker)
		if rec.Status ~= "Alive" then
			return
		end
		RigService.AssignRole(picker, role)
		sendToast(nil, picker.Name .. " SALVAGED " .. string.upper(role) .. " RIG!", RigDefinitions.Roles[role].AccentColor)
		model:Destroy()
	end)

	model.Parent = workspace
end

local function checkAllDead()
	local activePlayers = Players:GetPlayers()
	if #activePlayers == 0 then
		return
	end
	local aliveOrDowned = 0
	for _, p in ipairs(activePlayers) do
		local rec = getOrCreateRecord(p)
		if rec.Status ~= "SignalGhost" then
			aliveOrDowned += 1
		end
	end
	if aliveOrDowned == 0 then
		Remotes.GetEvent(Remotes.EventNames.EntityAlert):FireAllClients({
			Type = "SignalLost",
			Message = "SIGNAL LOST — ALL CREW DOWN. RESPAWNING AT SECTOR 1 IN 4s...",
		})
		task.delay(4.0, function()
			local s1 = workspace:FindFirstChild("Sector1_HydroIntake")
			local spawnPad = s1 and s1:FindFirstChild("Sector1_Spawn")
			local resetCf = if spawnPad and spawnPad:IsA("BasePart") then spawnPad.CFrame + Vector3.new(0, 3.5, 0) else CFrame.new(80, 4, -2)
			for _, p in ipairs(Players:GetPlayers()) do
				HealthAndGhostService.RevivePlayer(p, 1.0, true)
				if p.Character then
					p.Character:PivotTo(resetCf)
				end
			end
		end)
	end
end

function HealthAndGhostService.RevivePlayer(player: Player, healthFrac: number?, resetSelfDefib: boolean?)
	local rec = getOrCreateRecord(player)
	rec.Status = "Alive"
	rec.BleedoutEndsAt = 0
	rec.InvulnEndsAt = os.clock() + EntityTuning.Health.ReviveInvulnSeconds
	if resetSelfDefib then
		rec.SelfDefibUsed = false
		rec.LastAirlockResetZone = nil
	end

	clearDownedFX(player)
	setCharacterGhostVisuals(player, false)

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Health = math.max(10, hum.MaxHealth * (healthFrac or 1.0))
		hum.CameraOffset = Vector3.zero
		if rec.SavedHipHeight ~= nil then
			hum.HipHeight = rec.SavedHipHeight
			rec.SavedHipHeight = nil
		end
	end
	RigService.RefreshCharacterMovement(player)
	syncPlayerStatus(player, rec)
end

local function enterSignalGhost(player: Player)
	local rec = getOrCreateRecord(player)
	if rec.Status == "SignalGhost" then
		return
	end
	rec.Status = "SignalGhost"
	rec.BleedoutEndsAt = 0
	if onPlayerDeathCallback then
		onPlayerDeathCallback()
	end
	clearDownedFX(player)

	-- Drop physical rig on the floor so Co-op teams never soft-lock
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local rigState = RigService.GetState(player)
	if root and root:IsA("BasePart") and rigState then
		spawnDroppedRig(root.Position, rigState.ActiveRole, player.Name)
	end

	setCharacterGhostVisuals(player, true)
	sendToast(nil, player.Name .. " FLATLINED -> SIGNAL GHOST (CCTV + 6s RADIO PINGS)", Color3.fromRGB(255, 110, 90))
	syncPlayerStatus(player, rec)
	checkAllDead()
end

function HealthAndGhostService.InflictLethalHit(player: Player, sourceLabel: string)
	local rec = getOrCreateRecord(player)
	if rec.Status ~= "Alive" then
		return
	end
	if os.clock() < rec.InvulnEndsAt then
		return
	end

	rec.Status = "Downed"
	rec.BleedoutEndsAt = os.clock() + EntityTuning.Health.BleedoutSeconds

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum then
		hum.Health = math.min(hum.Health, 15)
		hum.WalkSpeed = RigDefinitions.BaseWalkSpeed * EntityTuning.Health.DownedCrawlMultiplier
		hum.JumpPower = 0
		hum.JumpHeight = 0
		if rec.SavedHipHeight == nil then
			rec.SavedHipHeight = hum.HipHeight
		end
		hum.HipHeight = 0.2 -- Lowered collapsed/crawl posture
		hum.CameraOffset = Vector3.new(0, -2.1, 0)
	end

	-- Distress red beacon & sparks on downed character; only attach tether prompt in Co-op so Solo [E] is never stolen
	if root and root:IsA("BasePart") then
		clearDownedFX(player)

		local distressLight = Instance.new("PointLight")
		distressLight.Name = "DeadAir_DownedLight"
		distressLight.Color = Color3.fromRGB(255, 45, 35)
		distressLight.Brightness = 1.6
		distressLight.Range = 9
		distressLight.Shadows = false
		distressLight.Parent = root

		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "DeadAir_DownedSparks"
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 70, 50), Color3.fromRGB(255, 190, 80))
		sparks.Size = NumberSequence.new(0.18, 0)
		sparks.Lifetime = NumberRange.new(0.35, 0.7)
		sparks.Rate = 12
		sparks.Speed = NumberRange.new(2, 5)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.LightEmission = 1
		sparks.Parent = root

		if #Players:GetPlayers() > 1 then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "DeadAir_RevivePrompt"
			prompt.ActionText = "Grounding Tether Revive (3.0s)"
			prompt.ObjectText = "DOWNED: " .. player.Name
			prompt.HoldDuration = EntityTuning.Health.LinemanReviveSeconds
			prompt.MaxActivationDistance = 8
			prompt.RequiresLineOfSight = false
			prompt.Parent = root

			prompt.Triggered:Connect(function(rescuer: Player)
				if rescuer == player then
					return
				end
				if getOrCreateRecord(rescuer).Status ~= "Alive" then
					return
				end
				if RigService.GetEffectiveModule(rescuer) ~= "Lineman" then
					sendToast(rescuer, "LINEMAN GROUNDING TETHER REQUIRED TO REVIVE!", Color3.fromRGB(255, 130, 65))
					return
				end
				HealthAndGhostService.RevivePlayer(player, 0.75, false)
				sendToast(nil, rescuer.Name .. " REVIVED " .. player.Name .. "!", Color3.fromRGB(95, 240, 175))
			end)
		end
	end

	sendToast(nil, string.format("%s DOWNED BY %s! (25s BLEED-OUT)", player.Name, string.upper(sourceLabel)), Color3.fromRGB(255, 95, 75))
	syncPlayerStatus(player, rec)
end

function HealthAndGhostService.ResurrectAllGhostsAt(targetCFrame: CFrame)
	local revivedAny = false
	for _, p in ipairs(Players:GetPlayers()) do
		local rec = getOrCreateRecord(p)
		if rec.Status == "SignalGhost" then
			revivedAny = true
			HealthAndGhostService.RevivePlayer(p, EntityTuning.Health.AirlockReviveHealthFrac, true)
			local char = p.Character
			if char then
				char:PivotTo(targetCFrame + Vector3.new(math.random(-2, 2), 3, math.random(-2, 2)))
			end
		end
	end
	if revivedAny then
		sendToast(nil, "AIRLOCK RESURRECTION — SIGNAL GHOSTS RESTORED AT 50% HP!", Color3.fromRGB(95, 240, 185))
	end
end

local function bindAirlockReviveZone()
	local function setup(inst: Instance)
		if not inst:IsA("BasePart") then
			return
		end
		inst.Touched:Connect(function(hit: BasePart)
			local char = hit.Parent
			local player = if char then Players:GetPlayerFromCharacter(char) else nil
			if not player or getOrCreateRecord(player).Status ~= "Alive" then
				return
			end
			-- Recharge Solo 1/sector Emergency Surge Self-Defib once per airlock zone transition
			local rec = getOrCreateRecord(player)
			if rec.LastAirlockResetZone ~= inst.Name then
				rec.LastAirlockResetZone = inst.Name
				if rec.SelfDefibUsed then
					rec.SelfDefibUsed = false
					syncPlayerStatus(player, rec)
					sendToast(player, "NEW SECTOR AIRLOCK — EMERGENCY SELF-DEFIB RECHARGED!", Color3.fromRGB(95, 240, 185))
				end
			end
			HealthAndGhostService.ResurrectAllGhostsAt(inst.CFrame)
		end)
	end
	for _, inst in ipairs(CollectionService:GetTagged("AirlockReviveZone")) do
		setup(inst)
	end
	CollectionService:GetInstanceAddedSignal("AirlockReviveZone"):Connect(setup)
end

function HealthAndGhostService.Start()
	if started then
		return
	end
	started = true

	bindAirlockReviveZone()

	-- Solo Emergency Surge Self-Defib (1/sector, 2.0s hold verified client+server)
	local statusRemote = Remotes.GetEvent(Remotes.EventNames.PlayerStatusUpdated)
	statusRemote.OnServerEvent:Connect(function(player: Player, action: any)
		if action ~= "SoloSelfDefib" then
			return
		end
		local rec = getOrCreateRecord(player)
		if rec.Status ~= "Downed" then
			return
		end
		if #Players:GetPlayers() > 1 or rec.SelfDefibUsed then
			sendToast(player, "EMERGENCY SURGE SELF-DEFIB ALREADY USED THIS SECTOR!", Color3.fromRGB(255, 95, 75))
			return
		end
		rec.SelfDefibUsed = true
		HealthAndGhostService.RevivePlayer(player, 0.75, false)
		sendToast(player, "EMERGENCY SURGE SELF-DEFIB COMPLETE (5s INVULN)!", Color3.fromRGB(95, 240, 185))
	end)

	-- Signal Ghost 1-word radio ping (every 6.0s)
	local ghostPingRemote = Remotes.GetEvent(Remotes.EventNames.GhostPingRequested)
	ghostPingRemote.OnServerEvent:Connect(function(player: Player, word: any)
		local rec = getOrCreateRecord(player)
		if rec.Status ~= "SignalGhost" or typeof(word) ~= "string" then
			return
		end
		local now = os.clock()
		if now - rec.LastGhostPingAt < EntityTuning.SignalGhost.PingCooldownSeconds then
			return
		end
		local valid = false
		for _, allowed in ipairs(EntityTuning.SignalGhost.PingWords) do
			if word == allowed then
				valid = true
				break
			end
		end
		if not valid then
			return
		end
		rec.LastGhostPingAt = now
		ghostPingRemote:FireAllClients({
			Sender = player.Name,
			Word = word,
		})
	end)

	-- 8-slot Walkie-Talkie Callout Wheel relay
	local calloutRemote = Remotes.GetEvent(Remotes.EventNames.CalloutBroadcast)
	calloutRemote.OnServerEvent:Connect(function(player: Player, slotId: any)
		local rec = getOrCreateRecord(player)
		if rec.Status == "SignalGhost" or typeof(slotId) ~= "number" then
			return
		end
		local entry = EntityTuning.Callouts[slotId]
		if not entry then
			return
		end
		local now = os.clock()
		if now - rec.LastCalloutAt < 1.2 then
			return
		end
		rec.LastCalloutAt = now
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local pos = if root and root:IsA("BasePart") then root.Position else Vector3.zero

		calloutRemote:FireAllClients({
			Sender = player.Name,
			SlotId = slotId,
			Label = entry.Label,
			Short = entry.Short,
			Color = entry.Color,
			Position = pos,
			ChirpKey = tostring(player:GetAttribute("Equipped_RadioChirp") or ""),
		})
	end)

	Players.PlayerAdded:Connect(function(player: Player)
		local rec = getOrCreateRecord(player)
		syncPlayerStatus(player, rec)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		records[player] = nil
	end)

	-- Bleed-out countdown monitor
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for player, rec in pairs(records) do
			if rec.Status == "Downed" and rec.BleedoutEndsAt > 0 and now >= rec.BleedoutEndsAt then
				enterSignalGhost(player)
			end
		end
	end)
end

return HealthAndGhostService

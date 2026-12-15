--!strict
-- Surface Lobby Place Server Bootstrap (lobby.project.json — M6.4):
-- - Boots SharedServices.MonetizationService (shared DataStore wallet + Buy/Equip/Reset cosmetics)
-- - Ensures the 20+ player 1974 Aegis Surface Staging Hall map (LobbyMapBuilder)
-- - Runs 3 Staging Elevator Bays (1x Solo 5s + 2x 1-4P 15s, 3s rush at 4/4, Deploy Now, ReserveServer + Studio dry-run)
-- - Handles Interactive 3D UGC Try-On Rack avatar previews and overhead Lobby Callsign badges

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SharedServices = ServerScriptService:WaitForChild("SharedServices")
local CatalogDefinitions = require(Shared.Config.CatalogDefinitions)
local Remotes = require(Shared.Net.Remotes)
local MonetizationService = require(SharedServices.MonetizationService)
local LobbyMapBuilder = require(script.LobbyMapBuilder)

Remotes.EnsureAll()
MonetizationService.Start()
LobbyMapBuilder.EnsureMap()

local function sendLobbyToast(target: Player?, msg: string, col: Color3?)
	local remote = Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated)
	local payload = { Type = "Toast", Message = msg, Color = col or Color3.fromRGB(242, 176, 62) }
	if target then
		remote:FireClient(target, payload)
	else
		remote:FireAllClients(payload)
	end
end

-- 1. Teleport handoff with Studio-safe dry-run fallback
local function launchPartyToRunPlace(party: { Player }, bayLabel: string, modifiers: { [string]: boolean }?)
	if #party == 0 then
		return
	end
	local runPlaceId = CatalogDefinitions.Universe.RunPlaceId
	if RunService:IsStudio() or runPlaceId <= 0 then
		local names: { string } = {}
		for _, p in ipairs(party) do
			table.insert(names, p.Name)
		end
		sendLobbyToast(
			nil,
			string.format("STUDIO DRY-RUN [%s]: DEPLOYING %dP (%s) -> RUN PLACE %d", bayLabel, #party, table.concat(names, ", "), runPlaceId),
			Color3.fromRGB(88, 236, 168)
		)
		return
	end

	local ok, err = pcall(function()
		local accessCode = TeleportService:ReserveServer(runPlaceId)
		local opts = Instance.new("TeleportOptions")
		opts.ReservedServerAccessCode = accessCode
		opts:SetTeleportData({
			PartySize = #party,
			Modifiers = modifiers or {},
		})
		TeleportService:TeleportAsync(runPlaceId, party, opts)
	end)
	if not ok then
		warn("[Dead Air][Lobby] TeleportAsync failed: " .. tostring(err))
		for _, p in ipairs(party) do
			sendLobbyToast(p, "DEPLOY FAILED — RETRYING ELEVATOR BAY...", Color3.fromRGB(242, 86, 72))
		end
	end
end

-- 2. 3-Bay Staging Elevator Queue State Machine (0.25s GetPartsInPart poll)
type ElevatorBayState = {
	Model: Model,
	PadZone: BasePart,
	DoorLeaf: BasePart?,
	StatusLabel: TextLabel?,
	BayLabel: string,
	MaxPlayers: number,
	CountdownSeconds: number,
	Party: { Player },
	CountdownEndsAt: number,
	Launching: boolean,
}

local bays: { ElevatorBayState } = {}

local function setDoorClosed(doorLeaf: BasePart?, closed: boolean)
	if not doorLeaf then
		return
	end
	local targetY = tonumber(doorLeaf:GetAttribute(if closed then "ClosedY" else "OpenY")) or (if closed then 6.2 else 16.5)
	doorLeaf.CanCollide = closed
	TweenService:Create(doorLeaf, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = Vector3.new(doorLeaf.Position.X, targetY, doorLeaf.Position.Z),
	}):Play()
end

local function triggerBayLaunch(bay: ElevatorBayState)
	if bay.Launching or #bay.Party == 0 then
		return
	end
	bay.Launching = true
	if bay.StatusLabel then
		bay.StatusLabel.Text = string.format("DESCENDING // %dP DEPLOYED!", #bay.Party)
		bay.StatusLabel.TextColor3 = Color3.fromRGB(88, 236, 168)
	end
	setDoorClosed(bay.DoorLeaf, true)

	local snapshot = table.clone(bay.Party)
	task.delay(0.9, function()
		launchPartyToRunPlace(snapshot, bay.BayLabel, {})
	end)

	-- Re-open elevator bay cleanly after launch (for next squad or Studio dry-run replay)
	task.delay(3.5, function()
		bay.Party = {}
		bay.CountdownEndsAt = 0
		bay.Launching = false
		setDoorClosed(bay.DoorLeaf, false)
		if bay.StatusLabel then
			bay.StatusLabel.Text = string.format("CREW: 0/%d  |  STEP IN TO DEPLOY", bay.MaxPlayers)
			bay.StatusLabel.TextColor3 = Color3.fromRGB(224, 244, 236)
		end
	end)
end

local function bindStagingElevators()
	local function setup(inst: Instance)
		if not inst:IsA("Model") then
			return
		end
		local padZone = inst:FindFirstChild("PadZone")
		if not padZone or not padZone:IsA("BasePart") then
			return
		end
		local bay: ElevatorBayState = {
			Model = inst,
			PadZone = padZone,
			DoorLeaf = inst:FindFirstChild("ElevatorDoorLeaf") :: BasePart?,
			StatusLabel = inst:FindFirstChild("QueueStatusLabel", true) :: TextLabel?,
			BayLabel = tostring(inst:GetAttribute("BayLabel") or inst.Name),
			MaxPlayers = tonumber(inst:GetAttribute("MaxPlayers")) or 4,
			CountdownSeconds = tonumber(inst:GetAttribute("CountdownSeconds")) or 15,
			Party = {},
			CountdownEndsAt = 0,
			Launching = false,
		}
		table.insert(bays, bay)

		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function(player: Player)
				if bay.Launching then
					return
				end
				-- Ensure player is counted in party when hitting Deploy Now
				local found = false
				for _, p in ipairs(bay.Party) do
					if p == player then
						found = true
						break
					end
				end
				if not found and #bay.Party < bay.MaxPlayers then
					table.insert(bay.Party, player)
				end
				if #bay.Party > 0 then
					triggerBayLaunch(bay)
				end
			end)
		end
	end

	for _, inst in ipairs(CollectionService:GetTagged("LobbyStagingElevator")) do
		setup(inst)
	end
	CollectionService:GetInstanceAddedSignal("LobbyStagingElevator"):Connect(setup)

	-- Poll PadZones cleanly every 0.25s (zero TouchEnded jitter!)
	local pollAccum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		pollAccum += dt
		if pollAccum < 0.25 then
			return
		end
		pollAccum = 0
		local now = os.clock()

		for _, bay in ipairs(bays) do
			if bay.Launching then
				continue
			end
			local overlap = OverlapParams.new()
			overlap.FilterType = Enum.RaycastFilterType.Exclude
			overlap.FilterDescendantsInstances = { bay.Model }
			local parts = Workspace:GetPartsInPart(bay.PadZone, overlap)

			local seen: { [Player]: boolean } = {}
			local inside: { Player } = {}
			for _, part in ipairs(parts) do
				local char = part.Parent
				local p = if char then Players:GetPlayerFromCharacter(char) else nil
				if p and not seen[p] then
					seen[p] = true
					if #inside < bay.MaxPlayers then
						table.insert(inside, p)
					end
				end
			end

			bay.Party = inside
			if #inside == 0 then
				bay.CountdownEndsAt = 0
				if bay.StatusLabel then
					bay.StatusLabel.Text = string.format("CREW: 0/%d  |  STEP IN TO DEPLOY", bay.MaxPlayers)
					bay.StatusLabel.TextColor3 = Color3.fromRGB(224, 244, 236)
				end
			else
				if bay.CountdownEndsAt == 0 then
					bay.CountdownEndsAt = now + bay.CountdownSeconds
				end
				-- Fast-track to 3s when a 4P Crew Bay reaches 4/4 full!
				if bay.MaxPlayers >= 4 and #inside >= bay.MaxPlayers and (bay.CountdownEndsAt - now) > 3.0 then
					bay.CountdownEndsAt = now + 3.0
				end
				local rem = math.max(0, bay.CountdownEndsAt - now)
				if bay.StatusLabel then
					bay.StatusLabel.Text = string.format("CREW: %d/%d  |  DEPLOY IN %ds", #inside, bay.MaxPlayers, math.ceil(rem))
					bay.StatusLabel.TextColor3 = if rem <= 3 then Color3.fromRGB(88, 236, 168) else Color3.fromRGB(242, 176, 62)
				end
				if rem <= 0 then
					triggerBayLaunch(bay)
				end
			end
		end
	end)
end

-- 3. Interactive 3D UGC Try-On Preview Welding
local RIG_MOUNTS: { [string]: { Part: string, Offset: CFrame } } = {
	Rig_AcousticHeadset = { Part = "Head", Offset = CFrame.new(0, 0.15, 0) },
	Rig_OpticVisor = { Part = "Head", Offset = CFrame.new(0, 0.08, -0.15) },
	Rig_AegisHardhat = { Part = "Head", Offset = CFrame.new(0, 0.45, -0.08) },
	Rig_LinemanBackpack = { Part = "UpperTorso", Offset = CFrame.new(0, 0.05, 0.85) },
	Rig_SwitchboardPager = { Part = "LowerTorso", Offset = CFrame.new(0.85, 0.05, 0.15) * CFrame.Angles(0, math.rad(90), 0) },
}

local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)
actionRemote.OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" or payload.Action ~= "LobbyTryOnUGC" then
		return
	end
	local rigName = tostring(payload.RigTemplate or "")
	local mount = RIG_MOUNTS[rigName]
	local char = player.Character
	if not mount or not char then
		return
	end

	local existing = char:FindFirstChild("Lobby_TryOnPreview")
	if existing then
		local wasSame = existing:GetAttribute("RigName") == rigName
		existing:Destroy()
		if wasSame then
			sendLobbyToast(player, "REMOVED TRY-ON PREVIEW", Color3.fromRGB(242, 176, 62))
			return
		end
	end

	local bodyPart = char:FindFirstChild(mount.Part)
	local templates = ServerStorage:FindFirstChild("LobbyRigTemplates")
	local tmpl = templates and templates:FindFirstChild(rigName)
	if not bodyPart or not bodyPart:IsA("BasePart") or not tmpl or not tmpl:IsA("Model") then
		sendLobbyToast(player, "TRY-ON PREVIEW: " .. rigName .. " (TEMPLATE LOADING)", Color3.fromRGB(108, 224, 196))
		return
	end

	local clone = tmpl:Clone()
	clone.Name = "Lobby_TryOnPreview"
	clone:SetAttribute("RigName", rigName)
	local targetCf = bodyPart.CFrame * mount.Offset
	local curCf, _ = clone:GetBoundingBox()
	clone:PivotTo(targetCf * curCf:Inverse() * clone:GetPivot())
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = bodyPart
			w.Part1 = d
			w.Parent = d
		end
	end
	clone.Parent = char
	sendLobbyToast(player, "TRYING ON: " .. rigName .. " (PRESS AGAIN TO REMOVE)", Color3.fromRGB(88, 236, 168))
end)

-- 4. Overhead Lobby Callsign Badge (e.g. CHIEF ENGINEER)
local function updateCallsignBadge(player: Player)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not head then
		return
	end
	local existing = head:FindFirstChild("DeadAir_CallsignBadge")
	if existing then
		existing:Destroy()
	end
	local key = tostring(player:GetAttribute("Equipped_Callsign") or "")
	local title = CatalogDefinitions.CallsignTitles[key]
	if not title then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "DeadAir_CallsignBadge"
	bb.Size = UDim2.fromOffset(180, 28)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 60
	bb.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(16, 22, 20)
	lbl.BackgroundTransparency = 0.15
	lbl.Font = Enum.Font.Code
	lbl.TextSize = 13
	lbl.TextColor3 = Color3.fromRGB(242, 176, 62)
	lbl.Text = "[ " .. title .. " ]"
	lbl.Parent = bb
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 4); c.Parent = lbl
	local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(242, 176, 62); s.Thickness = 1.4; s.Parent = lbl
end

local function bindPlayerCallsign(player: Player)
	player:GetAttributeChangedSignal("Equipped_Callsign"):Connect(function()
		updateCallsignBadge(player)
	end)
	player.CharacterAdded:Connect(function()
		task.defer(function()
			updateCallsignBadge(player)
		end)
	end)
	task.defer(function()
		updateCallsignBadge(player)
	end)
end

Players.PlayerAdded:Connect(bindPlayerCallsign)
for _, p in ipairs(Players:GetPlayers()) do
	bindPlayerCallsign(p)
end

bindStagingElevators()
print("[Dead Air][LobbyServer] Bootstrapped | 3 Staging Bays + UGC Try-On + Shared Monetization Active (M6.4)")

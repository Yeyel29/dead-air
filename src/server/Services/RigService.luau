--!strict
-- Server-authoritative Split-Sense Rig state machine:
-- Owns role assignment, Solo 1.5s Analog Hot-Swap lockout, Optic UV heat/overheat,
-- Lineman 0.88x carry speed, character lights, and through-wall Acoustic sonar pings.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetManifest = require(Shared.Config.AssetManifest)
local CatalogDefinitions = require(Shared.Config.CatalogDefinitions)
local RigDefinitions = require(Shared.Config.RigDefinitions)
local Remotes = require(Shared.Net.Remotes)

export type PlayerRigState = {
	ActiveRole: RigDefinitions.RigRole,
	HotSwapActiveModule: RigDefinitions.FieldModule,
	IsSwitching: boolean,
	SwitchEndsAt: number,
	HeatLevel: number,
	IsOverheated: boolean,
	OverheatEndsAt: number,
	IsOpticBeamActive: boolean,
}

local RigService = {}

local states: { [Player]: PlayerRigState } = {}
local started = false
local sonarAccumulator = 0

local function getEffectiveModule(state: PlayerRigState): string
	if state.ActiveRole == "HotSwap" then
		return state.HotSwapActiveModule
	end
	return state.ActiveRole
end

local function syncAttributes(player: Player, state: PlayerRigState)
	player:SetAttribute("ActiveRole", state.ActiveRole)
	player:SetAttribute("HotSwapActiveModule", state.HotSwapActiveModule)
	player:SetAttribute("EffectiveModule", getEffectiveModule(state))
	player:SetAttribute("IsSwitching", state.IsSwitching)
	player:SetAttribute("HeatLevel", math.floor(state.HeatLevel + 0.5))
	player:SetAttribute("IsOverheated", state.IsOverheated)
	player:SetAttribute("IsOpticBeamActive", state.IsOpticBeamActive)
end

local function broadcastState(player: Player, state: PlayerRigState)
	syncAttributes(player, state)
	local remote = Remotes.GetEvent(Remotes.EventNames.RigStateUpdated)
	remote:FireClient(player, {
		ActiveRole = state.ActiveRole,
		HotSwapActiveModule = state.HotSwapActiveModule,
		EffectiveModule = getEffectiveModule(state),
		IsSwitching = state.IsSwitching,
		SwitchDuration = RigDefinitions.HotSwapSwitchDelay,
		HeatLevel = state.HeatLevel,
		IsOverheated = state.IsOverheated,
		IsOpticBeamActive = state.IsOpticBeamActive,
	})
end

local function resolveRigTemplate(templates: Instance, baseTemplateName: string, skinKey: string): Model?
	local suffix = CatalogDefinitions.RigSkinSuffixes[skinKey]
	if suffix then
		local skinnedName = AssetManifest.GetRigTemplateName(baseTemplateName, suffix)
		local skinned = templates:FindFirstChild(skinnedName)
		if skinned and skinned:IsA("Model") then
			return skinned
		end
	end
	local base = templates:FindFirstChild(baseTemplateName)
	if base and base:IsA("Model") then
		return base
	end
	return nil
end

local function weldRigTemplateToBodyPart(character: Model, rigFolder: Folder, templateName: string, bodyPartName: string, offset: CFrame, skinKey: string)
	local templates = ServerStorage:FindFirstChild("DeadAirRigTemplates")
	if not templates then
		return
	end
	local tmpl = resolveRigTemplate(templates, templateName, skinKey)
	local bodyPart = character:FindFirstChild(bodyPartName)
	if not tmpl or not bodyPart or not bodyPart:IsA("BasePart") then
		return
	end

	local clone = tmpl:Clone()
	clone.Name = templateName
	local targetCf = bodyPart.CFrame * offset
	local curCf, _ = clone:GetBoundingBox()
	local delta = targetCf * curCf:Inverse()
	clone:PivotTo(delta * clone:GetPivot())

	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = bodyPart
			weld.Part1 = d
			weld.Parent = d
		end
	end
	clone.Parent = rigFolder
end

local function updateEquippedRigModels(player: Player, character: Model, state: PlayerRigState)
	local effective = getEffectiveModule(state)
	local skinKey = tostring(player:GetAttribute("Equipped_RigSkin") or "")
	local existing = character:FindFirstChild("DeadAir_EquippedRigs")
	if existing then
		existing:Destroy()
	end

	local rigFolder = Instance.new("Folder")
	rigFolder.Name = "DeadAir_EquippedRigs"
	rigFolder.Parent = character

	-- Mount role-specific UGC-safe Blender models cleanly onto R15 body parts (applying equipped PBR RigSkin)
	if effective == "Acoustic" then
		weldRigTemplateToBodyPart(character, rigFolder, "Rig_AcousticHeadset", "Head", CFrame.new(0, 0.15, 0), skinKey)
	elseif effective == "Optic" then
		weldRigTemplateToBodyPart(character, rigFolder, "Rig_OpticVisor", "Head", CFrame.new(0, 0.08, -0.15), skinKey)
	elseif effective == "Lineman" then
		weldRigTemplateToBodyPart(character, rigFolder, "Rig_AegisHardhat", "Head", CFrame.new(0, 0.45, -0.08), skinKey)
		weldRigTemplateToBodyPart(character, rigFolder, "Rig_LinemanBackpack", "UpperTorso", CFrame.new(0, 0.05, 0.85), skinKey)
	elseif effective == "Switchboard" then
		weldRigTemplateToBodyPart(character, rigFolder, "Rig_AcousticHeadset", "Head", CFrame.new(0, 0.15, 0), skinKey)
	end

	-- Solo Hot-Swap & Switchboard players carry the Handheld Switchboard Pager on their waist
	if state.ActiveRole == "HotSwap" or state.ActiveRole == "Switchboard" then
		weldRigTemplateToBodyPart(character, rigFolder, "Rig_SwitchboardPager", "LowerTorso", CFrame.new(0.85, 0.05, 0.15) * CFrame.Angles(0, math.rad(90), 0), skinKey)
	end
end

local activeBobbleHead: BasePart? = nil
local activeBobbleBaseCf: CFrame? = nil

local function refreshRailCarDashboardDecor()
	local anyEquipped = false
	for _, p in ipairs(Players:GetPlayers()) do
		if tostring(p:GetAttribute("Equipped_RailCarDecor") or "") == "Decor_TurbineBobble" then
			anyEquipped = true
			break
		end
	end

	local railConsole = CollectionService:GetTagged("RailCarConsole")[1]
	if not railConsole then
		return
	end
	local existing = railConsole:FindFirstChild("DeadAir_RailCarDecor")
	if not anyEquipped then
		if existing then
			existing:Destroy()
		end
		activeBobbleHead = nil
		activeBobbleBaseCf = nil
		return
	end
	if existing then
		return
	end

	local decorFolder = ServerStorage:FindFirstChild("DeadAirDecorTemplates")
	local tmpl = decorFolder and decorFolder:FindFirstChild("Prop_Decor_TurbineBobble")
	if not tmpl or not tmpl:IsA("Model") then
		return
	end

	local anchorPart: BasePart? = if railConsole:IsA("Model") then railConsole.PrimaryPart else (if railConsole:IsA("BasePart") then railConsole else nil)
	if not anchorPart then
		return
	end

	local clone = tmpl:Clone()
	clone.Name = "DeadAir_RailCarDecor"
	local bboxCf, bboxSize = clone:GetBoundingBox()
	-- Place neatly on top-right corner of the Rail-Car dashboard console
	local dashCf = anchorPart.CFrame * CFrame.new(1.35, anchorPart.Size.Y * 0.5 + bboxSize.Y * 0.5 - 0.05, -0.35)
	clone:PivotTo(dashCf * bboxCf:Inverse() * clone:GetPivot())

	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			if d.Name == "Bobble_Head" or string.find(d.Name, "Head") then
				activeBobbleHead = d
				activeBobbleBaseCf = d.CFrame
			end
		end
	end
	clone.Parent = railConsole
end

local function applyCharacterRigVisuals(player: Player, state: PlayerRigState)
	local character = player.Character
	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local effective = getEffectiveModule(state)

	if humanoid then
		local mult = if effective == "Lineman" then RigDefinitions.Roles.Lineman.WalkSpeedMultiplier else 1.0
		humanoid.WalkSpeed = RigDefinitions.BaseWalkSpeed * mult
	end

	-- Equip visible 3D Split-Sense Rig models when role/module or PBR RigSkin changes
	local skinKey = tostring(player:GetAttribute("Equipped_RigSkin") or "")
	local desiredRigKey = state.ActiveRole .. ":" .. effective .. ":" .. skinKey
	if character:GetAttribute("EquippedRigKey") ~= desiredRigKey then
		character:SetAttribute("EquippedRigKey", desiredRigKey)
		updateEquippedRigModels(player, character, state)
	end

	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end

	-- Manage physical UV SpotLight (Optic) and dim Helmet Lamp (Lineman)
	local uvLight = head:FindFirstChild("DeadAir_UVBeam") :: SpotLight?
	if not uvLight then
		local light = Instance.new("SpotLight")
		light.Name = "DeadAir_UVBeam"
		light.Face = Enum.NormalId.Front
		light.Color = RigDefinitions.Optic.UVColor
		light.Brightness = 3.6
		light.Range = RigDefinitions.Optic.BeamRange
		light.Angle = RigDefinitions.Optic.BeamAngle
		light.Shadows = true
		light.Enabled = false
		light.Parent = head
		uvLight = light
	end

	local helmetLamp = head:FindFirstChild("DeadAir_HelmetLamp") :: SpotLight?
	if not helmetLamp then
		local light = Instance.new("SpotLight")
		light.Name = "DeadAir_HelmetLamp"
		light.Face = Enum.NormalId.Front
		light.Color = Color3.fromRGB(235, 215, 175)
		light.Brightness = 1.35
		light.Range = RigDefinitions.Lineman.HelmetLampRange
		light.Angle = RigDefinitions.Lineman.HelmetLampAngle
		light.Shadows = false
		light.Enabled = false
		light.Parent = head
		helmetLamp = light
	end

	if uvLight then
		uvLight.Enabled = (effective == "Optic") and state.IsOpticBeamActive and not state.IsSwitching and not state.IsOverheated
	end
	if helmetLamp then
		helmetLamp.Enabled = (effective == "Lineman") and not state.IsSwitching
	end
end

function RigService.GetState(player: Player): PlayerRigState?
	return states[player]
end

function RigService.GetEffectiveModule(player: Player): string?
	local state = states[player]
	if not state then
		return nil
	end
	return getEffectiveModule(state)
end

function RigService.RefreshCharacterMovement(player: Player)
	local state = states[player]
	if state then
		applyCharacterRigVisuals(player, state)
	end
end

function RigService.AssignRole(player: Player, role: RigDefinitions.RigRole)
	local existing = states[player]
	local state: PlayerRigState = existing or {
		ActiveRole = role,
		HotSwapActiveModule = "Acoustic",
		IsSwitching = false,
		SwitchEndsAt = 0,
		HeatLevel = 0,
		IsOverheated = false,
		OverheatEndsAt = 0,
		IsOpticBeamActive = false,
	}

	state.ActiveRole = role
	state.IsSwitching = false
	state.SwitchEndsAt = 0
	state.IsOpticBeamActive = false
	if role == "Acoustic" or role == "Optic" or role == "Lineman" then
		state.HotSwapActiveModule = role
	elseif role == "HotSwap" then
		state.HotSwapActiveModule = "Acoustic"
	end

	states[player] = state
	applyCharacterRigVisuals(player, state)
	broadcastState(player, state)
end

function RigService.RequestHotSwap(player: Player, targetModule: RigDefinitions.FieldModule)
	local state = states[player]
	if not state or state.ActiveRole ~= "HotSwap" then
		return
	end
	if not RigDefinitions.IsValidHotSwapModule(targetModule) then
		return
	end
	if state.IsSwitching or state.HotSwapActiveModule == targetModule then
		return
	end

	state.IsSwitching = true
	state.IsOpticBeamActive = false
	state.SwitchEndsAt = os.clock() + RigDefinitions.HotSwapSwitchDelay
	applyCharacterRigVisuals(player, state)
	broadcastState(player, state)

	local expectedEnd = state.SwitchEndsAt
	task.delay(RigDefinitions.HotSwapSwitchDelay, function()
		local current = states[player]
		if not current or current.SwitchEndsAt ~= expectedEnd then
			return
		end
		current.HotSwapActiveModule = targetModule
		current.IsSwitching = false
		applyCharacterRigVisuals(player, current)
		broadcastState(player, current)
	end)
end

function RigService.SetOpticBeam(player: Player, enabled: boolean)
	local state = states[player]
	if not state then
		return
	end
	if getEffectiveModule(state) ~= "Optic" or state.IsSwitching then
		if state.IsOpticBeamActive then
			state.IsOpticBeamActive = false
			applyCharacterRigVisuals(player, state)
			broadcastState(player, state)
		end
		return
	end
	if enabled and state.IsOverheated then
		return
	end

	if state.IsOpticBeamActive ~= enabled then
		state.IsOpticBeamActive = enabled
		applyCharacterRigVisuals(player, state)
		broadcastState(player, state)
	end
end

local function emitSectorSonarPulses()
	local sonarRemote = Remotes.GetEvent(Remotes.EventNames.SonarPulseEmitted)
	local emitters = CollectionService:GetTagged("SonarEmitter")
	if #emitters == 0 then
		return
	end

	for player, state in pairs(states) do
		if getEffectiveModule(state) ~= "Acoustic" or state.IsSwitching then
			continue
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			continue
		end

		for _, inst in ipairs(emitters) do
			local pos: Vector3? = nil
			local label = inst:GetAttribute("SonarLabel") or inst.Name
			if inst:IsA("Model") and inst.PrimaryPart then
				pos = inst.PrimaryPart.Position
			elseif inst:IsA("BasePart") then
				pos = inst.Position
			end
			if pos and (pos - root.Position).Magnitude <= RigDefinitions.Acoustic.SonarRangeStuds then
				sonarRemote:FireClient(player, {
					Position = pos,
					Label = tostring(label),
					Kind = tostring(inst:GetAttribute("SonarKind") or "Machinery"),
				})
			end
		end
	end
end

function RigService.Start()
	if started then
		return
	end
	started = true

	local switchRemote = Remotes.GetEvent(Remotes.EventNames.RigSwitchRequested)
	switchRemote.OnServerEvent:Connect(function(player: Player, targetModule: any)
		if typeof(targetModule) == "string" and RigDefinitions.IsValidHotSwapModule(targetModule) then
			RigService.RequestHotSwap(player, targetModule :: RigDefinitions.FieldModule)
		end
	end)

	local opticRemote = Remotes.GetEvent(Remotes.EventNames.OpticBeamToggled)
	opticRemote.OnServerEvent:Connect(function(player: Player, enabled: any, aimDir: any)
		if typeof(aimDir) == "Vector3" and aimDir.Magnitude > 0.05 then
			player:SetAttribute("OpticAimDir", aimDir.Unit)
		end
		if typeof(enabled) == "boolean" then
			RigService.SetOpticBeam(player, enabled)
		end
	end)

	local function bindPlayerCosmeticSignals(player: Player)
		player:GetAttributeChangedSignal("Equipped_RigSkin"):Connect(function()
			local state = states[player]
			if state then
				applyCharacterRigVisuals(player, state)
			end
		end)
		player:GetAttributeChangedSignal("Equipped_RailCarDecor"):Connect(refreshRailCarDashboardDecor)
	end

	Players.PlayerAdded:Connect(function(player: Player)
		bindPlayerCosmeticSignals(player)
		player.CharacterAdded:Connect(function()
			task.defer(function()
				local state = states[player]
				if state then
					applyCharacterRigVisuals(player, state)
					broadcastState(player, state)
				end
			end)
		end)
		task.defer(refreshRailCarDashboardDecor)
	end)

	for _, existingPlayer in ipairs(Players:GetPlayers()) do
		bindPlayerCosmeticSignals(existingPlayer)
	end
	CollectionService:GetInstanceAddedSignal("RailCarConsole"):Connect(refreshRailCarDashboardDecor)
	task.defer(refreshRailCarDashboardDecor)

	Players.PlayerRemoving:Connect(function(player: Player)
		states[player] = nil
		task.defer(refreshRailCarDashboardDecor)
	end)

	-- Server-authoritative Optic heat/cooldown loop + periodic Acoustic sonar pings
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		for player, state in pairs(states) do
			local changed = false
			if state.IsOverheated then
				if now >= state.OverheatEndsAt then
					state.IsOverheated = false
					state.HeatLevel = 0
					changed = true
				else
					local remaining = state.OverheatEndsAt - now
					state.HeatLevel = math.clamp((remaining / RigDefinitions.Optic.OverheatLockoutSeconds) * 100, 0, 100)
					player:SetAttribute("HeatLevel", math.floor(state.HeatLevel + 0.5))
				end
			elseif state.IsOpticBeamActive and getEffectiveModule(state) == "Optic" and not state.IsSwitching then
				state.HeatLevel = math.min(RigDefinitions.Optic.MaxHeat, state.HeatLevel + RigDefinitions.Optic.HeatPerSecond * dt)
				player:SetAttribute("HeatLevel", math.floor(state.HeatLevel + 0.5))
				if state.HeatLevel >= RigDefinitions.Optic.MaxHeat then
					state.IsOverheated = true
					state.IsOpticBeamActive = false
					state.OverheatEndsAt = now + RigDefinitions.Optic.OverheatLockoutSeconds
					changed = true
				end
			elseif state.HeatLevel > 0 then
				state.HeatLevel = math.max(0, state.HeatLevel - RigDefinitions.Optic.CoolPerSecond * dt)
				player:SetAttribute("HeatLevel", math.floor(state.HeatLevel + 0.5))
			end

			if changed then
				applyCharacterRigVisuals(player, state)
				broadcastState(player, state)
			end
		end

		sonarAccumulator += dt
		if sonarAccumulator >= RigDefinitions.Acoustic.SonarPulseInterval then
			sonarAccumulator = 0
			emitSectorSonarPulses()
		end

		-- Gentle mechanical bobble on equipped Mini Copper Turbine Bobblehead
		if activeBobbleHead and activeBobbleHead.Parent and activeBobbleBaseCf then
			local pitch = math.sin(now * 3.8) * math.rad(5.5)
			local roll = math.cos(now * 2.7) * math.rad(4.2)
			activeBobbleHead.CFrame = activeBobbleBaseCf * CFrame.Angles(pitch, 0, roll)
		end
	end)
end

return RigService

--!strict
-- Client-side Split-Sense Sensory Filter Controller & Diegetic Rig HUD (M5 Polished):
-- - Acoustic: 18-stud monochrome static DepthOfField + through-wall 3D sonar pulse rings + 3D SonarPing audio
-- - Optic: UV beam toggle (F / button), reveals UVRevealable glyphs, 4.0s heat bar + OpticFanHum & OpticOverheatHiss
-- - Lineman: Dim helmet lamp indicator + 0.88x carry speed badge
-- - Solo Hot-Swap: Keys 1 / 2 / 3 (or touch buttons) with 1.5s analog relay lockout bar + RigHotSwapClick audio

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RigDefinitions = require(Shared.Config.RigDefinitions)
local Remotes = require(Shared.Net.Remotes)

local SoundServiceController = require(script.Parent.SoundServiceController)
local RetroTheme = require(script.Parent.Parent.UI.RetroTheme)

local SensoryFilterController = {}

local localPlayer = Players.LocalPlayer
local started = false
local wasOverheated = false

local acousticCC: ColorCorrectionEffect
local acousticDOF: DepthOfFieldEffect
local opticCC: ColorCorrectionEffect

local hudGui: ScreenGui
local rigPanel: Frame
local roleTitleLabel: TextLabel
local roleRightReadout: TextLabel?
local statusLed: Frame
local statusLabel: TextLabel
local heatBarFill: Frame
local heatBarFrame: Frame
local switchBarFill: Frame
local switchBarFrame: Frame
local hotSwapRow: Frame
local uvToggleBtn: TextButton
local muteDockBtn: TextButton
local isCompactLayout = false
local hotSwapButtons: { [string]: TextButton } = {}

local function ensureLightingEffects()
	local existingCC = Lighting:FindFirstChild("DeadAir_AcousticCC")
	if existingCC and existingCC:IsA("ColorCorrectionEffect") then
		acousticCC = existingCC
	else
		acousticCC = Instance.new("ColorCorrectionEffect")
		acousticCC.Name = "DeadAir_AcousticCC"
		acousticCC.Saturation = -0.92
		acousticCC.Contrast = 0.22
		acousticCC.Brightness = -0.06
		acousticCC.TintColor = Color3.fromRGB(185, 212, 200)
		acousticCC.Enabled = false
		acousticCC.Parent = Lighting
	end

	local existingDOF = Lighting:FindFirstChild("DeadAir_AcousticDOF")
	if existingDOF and existingDOF:IsA("DepthOfFieldEffect") then
		acousticDOF = existingDOF
	else
		acousticDOF = Instance.new("DepthOfFieldEffect")
		acousticDOF.Name = "DeadAir_AcousticDOF"
		acousticDOF.FocusDistance = 10
		acousticDOF.InFocusRadius = 14
		acousticDOF.FarIntensity = 0.88
		acousticDOF.NearIntensity = 0
		acousticDOF.Enabled = false
		acousticDOF.Parent = Lighting
	end

	local existingOpticCC = Lighting:FindFirstChild("DeadAir_OpticCC")
	if existingOpticCC and existingOpticCC:IsA("ColorCorrectionEffect") then
		opticCC = existingOpticCC
	else
		opticCC = Instance.new("ColorCorrectionEffect")
		opticCC.Name = "DeadAir_OpticCC"
		opticCC.Saturation = -0.15
		opticCC.Contrast = 0.12
		opticCC.TintColor = Color3.fromRGB(220, 205, 255)
		opticCC.Enabled = false
		opticCC.Parent = Lighting
	end
end

local function updateUVRevealables(reveal: boolean)
	for _, inst in ipairs(CollectionService:GetTagged("UVRevealable")) do
		if inst:IsA("SurfaceGui") then
			inst.Enabled = reveal
		elseif inst:IsA("BasePart") then
			inst.LocalTransparencyModifier = if reveal then 0 else 1
		end
	end
end

local function spawnSonarRing(position: Vector3, label: string, kind: string)
	SoundServiceController.Play3D("SonarPing", position, if kind == "Threat" then 1.0 else 0.72)

	local anchor = Instance.new("Part")
	anchor.Name = "SonarPulseAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = position
	anchor.Parent = workspace

	local bb = Instance.new("BillboardGui")
	bb.Name = "SonarRingGui"
	bb.AlwaysOnTop = true
	bb.Size = UDim2.fromOffset(26, 26)
	bb.MaxDistance = RigDefinitions.Acoustic.SonarRangeStuds + 10
	bb.Parent = anchor

	local ring = Instance.new("Frame")
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.Parent = bb

	RetroTheme.MakeCorner(ring, 99)

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = if kind == "Threat" then RetroTheme.Colors.Amber else RigDefinitions.Acoustic.SonarRingColor
	stroke.Transparency = 0.1
	stroke.Parent = ring

	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.fromOffset(150, 18)
	tag.Position = UDim2.new(0.5, -75, 1, 4)
	tag.BackgroundTransparency = 1
	tag.Font = RetroTheme.Font
	tag.TextSize = 11
	tag.TextColor3 = stroke.Color
	tag.Text = string.upper(label)
	tag.Parent = ring

	local tween = TweenService:Create(bb, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(112, 112),
	})
	local fade = TweenService:Create(stroke, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
	})
	local tagFade = TweenService:Create(tag, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
	})
	tween:Play()
	fade:Play()
	tagFade:Play()

	task.delay(1.25, function()
		anchor:Destroy()
	end)
end

local function buildDiegeticHUD()
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	hudGui = Instance.new("ScreenGui")
	hudGui.Name = "DeadAir_RigHUD"
	hudGui.ResetOnSpawn = false
	hudGui.IgnoreGuiInset = false
	hudGui.Parent = playerGui

	rigPanel = Instance.new("Frame")
	rigPanel.Name = "RigPanel"
	rigPanel.AnchorPoint = Vector2.new(0, 1)
	rigPanel.Position = UDim2.new(0, 18, 1, -18)
	rigPanel.Size = UDim2.fromOffset(332, 182)
	rigPanel.Parent = hudGui
	RetroTheme.StylePanel(rigPanel, RetroTheme.Colors.SlotBorder, 6)

	roleTitleLabel, roleRightReadout, statusLed = RetroTheme.MakeHeaderBar(
		rigPanel,
		"RIG // INITIALIZING",
		RetroTheme.Colors.Teal,
		"CH-9B"
	)

	statusLabel = Instance.new("TextLabel")
	statusLabel.Position = UDim2.fromOffset(12, 38)
	statusLabel.Size = UDim2.new(1, -24, 0, 18)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = RetroTheme.Font
	statusLabel.TextSize = 12
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.TextColor3 = RetroTheme.Colors.TextMuted
	statusLabel.Text = "STANDBY"
	statusLabel.Parent = rigPanel

	-- Optic UV Heat Gauge
	heatBarFrame = Instance.new("Frame")
	heatBarFrame.Position = UDim2.fromOffset(12, 60)
	heatBarFrame.Size = UDim2.new(1, -24, 0, 10)
	heatBarFrame.BackgroundColor3 = RetroTheme.Colors.CRTScreenBg
	heatBarFrame.BorderSizePixel = 0
	heatBarFrame.Visible = false
	heatBarFrame.Parent = rigPanel
	RetroTheme.MakeCorner(heatBarFrame, 3)
	RetroTheme.MakeStroke(heatBarFrame, RetroTheme.Colors.SlotBorder, 1, 0.35)

	heatBarFill = Instance.new("Frame")
	heatBarFill.Size = UDim2.fromScale(0, 1)
	heatBarFill.BackgroundColor3 = RetroTheme.Colors.Violet
	heatBarFill.BorderSizePixel = 0
	heatBarFill.Parent = heatBarFrame
	RetroTheme.MakeCorner(heatBarFill, 3)

	-- Analog Hot-Swap 1.5s Relay Lockout Bar
	switchBarFrame = Instance.new("Frame")
	switchBarFrame.Position = UDim2.fromOffset(12, 62)
	switchBarFrame.Size = UDim2.new(1, -24, 0, 8)
	switchBarFrame.BackgroundColor3 = RetroTheme.Colors.CRTScreenBg
	switchBarFrame.BorderSizePixel = 0
	switchBarFrame.Visible = false
	switchBarFrame.Parent = rigPanel
	RetroTheme.MakeCorner(switchBarFrame, 3)

	switchBarFill = Instance.new("Frame")
	switchBarFill.Size = UDim2.fromScale(0, 1)
	switchBarFill.BackgroundColor3 = RetroTheme.Colors.Amber
	switchBarFill.BorderSizePixel = 0
	switchBarFill.Parent = switchBarFrame
	RetroTheme.MakeCorner(switchBarFill, 3)

	-- Solo Hot-Swap Module Buttons (1 / 2 / 3) — 44px mobile touch height
	hotSwapRow = Instance.new("Frame")
	hotSwapRow.Position = UDim2.fromOffset(12, 78)
	hotSwapRow.Size = UDim2.new(1, -24, 0, 44)
	hotSwapRow.BackgroundTransparency = 1
	hotSwapRow.Visible = false
	hotSwapRow.Parent = rigPanel

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = hotSwapRow

	local switchRemote = Remotes.GetEvent(Remotes.EventNames.RigSwitchRequested)
	for i, modName in ipairs(RigDefinitions.HotSwapModules) do
		local btn = Instance.new("TextButton")
		btn.Name = "Btn_" .. modName
		btn.LayoutOrder = i
		btn.Size = UDim2.new(0.333, -4, 1, 0)
		btn.TextSize = 11
		btn.Text = string.format("[%d] %s", i, string.upper(modName))
		btn.Parent = hotSwapRow
		RetroTheme.StyleButton(btn, "default", true)

		btn.MouseButton1Click:Connect(function()
			switchRemote:FireServer(modName)
		end)
		hotSwapButtons[modName] = btn
	end

	-- Optic UV Toggle Button (PC: F key, Mobile: Tap, 44px touch height)
	uvToggleBtn = Instance.new("TextButton")
	uvToggleBtn.Position = UDim2.fromOffset(12, 128)
	uvToggleBtn.Size = UDim2.new(1, -24, 0, 44)
	uvToggleBtn.TextSize = 12
	uvToggleBtn.Text = "[F] ACTIVATE UV BEAM"
	uvToggleBtn.Visible = false
	uvToggleBtn.Parent = rigPanel
	RetroTheme.StyleButton(uvToggleBtn, "violet", false)

	uvToggleBtn.MouseButton1Click:Connect(function()
		local active = localPlayer:GetAttribute("IsOpticBeamActive") == true
		Remotes.GetEvent(Remotes.EventNames.OpticBeamToggled):FireServer(not active)
	end)

	-- Bottom-right unified dock slot 4: [M] Ambient Mute toggle (44px height, stacks vertically on compact phones)
	muteDockBtn = Instance.new("TextButton")
	muteDockBtn.Name = "AudioMuteDockBtn"
	muteDockBtn.AnchorPoint = Vector2.new(1, 1)
	muteDockBtn.Position = UDim2.new(1, -412, 1, -18)
	muteDockBtn.Size = UDim2.fromOffset(102, 44)
	muteDockBtn.TextSize = 11
	muteDockBtn.Text = "[M] AMB: ON"
	muteDockBtn.Parent = hudGui
	RetroTheme.StyleButton(muteDockBtn, "default", false)

	muteDockBtn.MouseButton1Click:Connect(function()
		local muted = SoundServiceController.ToggleAmbientMute()
		muteDockBtn.Text = if muted then "[M] AMB: OFF" else "[M] AMB: ON"
		muteDockBtn.TextColor3 = if muted then RetroTheme.Colors.Amber else RetroTheme.Colors.TextPrimary
	end)

	RetroTheme.AttachResponsiveScale(hudGui, function(compact: boolean)
		isCompactLayout = compact
		if compact then
			rigPanel.Position = UDim2.new(0, 12, 1, -14)
			muteDockBtn.Position = UDim2.new(1, -14, 1, -170)
			muteDockBtn.Size = UDim2.fromOffset(104, 44)
		else
			rigPanel.Position = UDim2.new(0, 18, 1, -18)
			muteDockBtn.Position = UDim2.new(1, -412, 1, -18)
			muteDockBtn.Size = UDim2.fromOffset(102, 44)
		end
	end)
end

local function refreshFromAttributes()
	local activeRole = tostring(localPlayer:GetAttribute("ActiveRole") or "HotSwap")
	local effective = tostring(localPlayer:GetAttribute("EffectiveModule") or "Acoustic")
	local isSwitching = localPlayer:GetAttribute("IsSwitching") == true
	local isOverheated = localPlayer:GetAttribute("IsOverheated") == true
	local isBeamOn = localPlayer:GetAttribute("IsOpticBeamActive") == true
	local heat = tonumber(localPlayer:GetAttribute("HeatLevel")) or 0

	-- Apply client sensory filters & Optic audio loops
	local acousticActive = (effective == "Acoustic") and not isSwitching
	acousticCC.Enabled = acousticActive
	acousticDOF.Enabled = acousticActive

	local opticActive = (effective == "Optic") and isBeamOn and not isSwitching and not isOverheated
	opticCC.Enabled = opticActive
	updateUVRevealables(opticActive)
	SoundServiceController.SetLoopActive("OpticFanHum", opticActive)

	if isOverheated and not wasOverheated then
		SoundServiceController.Play2D("OpticOverheatHiss")
	end
	wasOverheated = isOverheated

	-- Update HUD header & LED
	local meta = RigDefinitions.Roles[effective :: RigDefinitions.RigRole] or RigDefinitions.Roles.HotSwap
	if activeRole == "HotSwap" then
		roleTitleLabel.Text = "HOT-SWAP // " .. string.upper(meta.DisplayName)
	else
		roleTitleLabel.Text = string.upper(meta.DisplayName) .. " (" .. string.upper(meta.Title) .. ")"
	end
	roleTitleLabel.TextColor3 = meta.AccentColor
	statusLed.BackgroundColor3 = if isOverheated
		then RetroTheme.Colors.Danger
		elseif isSwitching then RetroTheme.Colors.Amber
		else meta.AccentColor

	if roleRightReadout then
		if effective == "Optic" then
			roleRightReadout.Text = string.format("HEAT %d%%", math.floor(heat + 0.5))
			roleRightReadout.TextColor3 = if isOverheated or heat >= 80
				then RetroTheme.Colors.Danger
				else RetroTheme.Colors.Violet
		elseif effective == "Acoustic" then
			roleRightReadout.Text = "60s SONAR"
			roleRightReadout.TextColor3 = RetroTheme.Colors.Teal
		elseif effective == "Lineman" then
			roleRightReadout.Text = "0.88x PACE"
			roleRightReadout.TextColor3 = RetroTheme.Colors.Amber
		else
			roleRightReadout.Text = "ONLINE"
			roleRightReadout.TextColor3 = RetroTheme.Colors.Teal
		end
	end

	if isSwitching then
		statusLabel.Text = "RELAY SWITCHING... (1.5s LOCKOUT)"
		statusLabel.TextColor3 = RetroTheme.Colors.Amber
	elseif effective == "Optic" then
		if isOverheated then
			statusLabel.Text = "UV OVERHEATED: COOLING (5.0s LOCK)"
			statusLabel.TextColor3 = RetroTheme.Colors.Danger
		elseif isBeamOn then
			statusLabel.Text = "UV BEAM ACTIVE (55 dB FAN NOISE)"
			statusLabel.TextColor3 = RetroTheme.Colors.Violet
		else
			statusLabel.Text = "UV STANDBY | PRESS [F] TO SCAN"
			statusLabel.TextColor3 = RetroTheme.Colors.TextMuted
		end
	elseif effective == "Acoustic" then
		statusLabel.Text = "SONAR ECHO ACTIVE | VISION STATIC"
		statusLabel.TextColor3 = RetroTheme.Colors.Teal
	elseif effective == "Lineman" then
		statusLabel.Text = "GROUNDING CLAMPS & TOOLS READY"
		statusLabel.TextColor3 = RetroTheme.Colors.Amber
	else
		statusLabel.Text = "SWITCHBOARD TERMINAL READY"
		statusLabel.TextColor3 = RetroTheme.Colors.Teal
	end

	heatBarFrame.Visible = (effective == "Optic") and not isSwitching
	heatBarFill.Size = UDim2.fromScale(math.clamp(heat / 100, 0, 1), 1)
	heatBarFill.BackgroundColor3 = if isOverheated or heat >= 85
		then RetroTheme.Colors.Danger
		else RetroTheme.Colors.Violet

	local showHotSwap = (activeRole == "HotSwap")
	local showUVBtn = (effective == "Optic") and not isSwitching
	hotSwapRow.Visible = showHotSwap
	uvToggleBtn.Visible = showUVBtn
	uvToggleBtn.Text = if isBeamOn then "[F] DEACTIVATE UV BEAM" else "[F] ACTIVATE UV BEAM"

	-- Compact height & width cleanly across desktop and narrow phone screens
	local targetWidth = if isCompactLayout then 284 else 332
	local targetHeight = if showUVBtn then 182 elseif showHotSwap then 132 else 84
	rigPanel.Size = UDim2.fromOffset(targetWidth, targetHeight)

	for modName, btn in pairs(hotSwapButtons) do
		local isCurrent = (effective == modName)
		btn.BackgroundColor3 = if isCurrent then RetroTheme.Colors.SlotActive else RetroTheme.Colors.SlotBg
		btn.TextColor3 = if isCurrent then Color3.fromRGB(245, 255, 250) else RetroTheme.Colors.TextMuted
	end
end

function SensoryFilterController.Start()
	if started then
		return
	end
	started = true

	ensureLightingEffects()
	buildDiegeticHUD()

	local stateRemote = Remotes.GetEvent(Remotes.EventNames.RigStateUpdated)
	stateRemote.OnClientEvent:Connect(function(payload: any)
		refreshFromAttributes()
		if typeof(payload) == "table" and payload.IsSwitching then
			SoundServiceController.Play2D("RigHotSwapClick")
			switchBarFrame.Visible = true
			switchBarFill.Size = UDim2.fromScale(0, 1)
			local duration = tonumber(payload.SwitchDuration) or RigDefinitions.HotSwapSwitchDelay
			TweenService:Create(switchBarFill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
				Size = UDim2.fromScale(1, 1),
			}):Play()
		else
			switchBarFrame.Visible = false
		end
	end)

	local sonarRemote = Remotes.GetEvent(Remotes.EventNames.SonarPulseEmitted)
	sonarRemote.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" or typeof(payload.Position) ~= "Vector3" then
			return
		end
		spawnSonarRing(payload.Position, tostring(payload.Label or "SIGNAL"), tostring(payload.Kind or "Machinery"))
	end)

	local switchRemote = Remotes.GetEvent(Remotes.EventNames.RigSwitchRequested)
	local opticRemote = Remotes.GetEvent(Remotes.EventNames.OpticBeamToggled)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.One then
			switchRemote:FireServer("Acoustic")
		elseif input.KeyCode == Enum.KeyCode.Two then
			switchRemote:FireServer("Optic")
		elseif input.KeyCode == Enum.KeyCode.Three then
			switchRemote:FireServer("Lineman")
		elseif input.KeyCode == Enum.KeyCode.F then
			local active = localPlayer:GetAttribute("IsOpticBeamActive") == true
			SoundServiceController.Play2D("UIButtonClick", 0.8)
			opticRemote:FireServer(not active)
		elseif input.KeyCode == Enum.KeyCode.M then
			local muted = SoundServiceController.ToggleAmbientMute()
			SoundServiceController.Play2D("UIButtonClick", 0.7)
			if muteDockBtn then
				muteDockBtn.Text = if muted then "[M] AMB: OFF" else "[M] AMB: ON"
				muteDockBtn.TextColor3 = if muted then RetroTheme.Colors.Amber else RetroTheme.Colors.TextPrimary
			end
		end
	end)

	RunService.RenderStepped:Connect(refreshFromAttributes)
	refreshFromAttributes()

	-- 60 FPS Client-Side Articulated Motor6D Entity Animator (Pale Static + Entity-074 Disjointed/Cantor)
	local function animateArticulatedModel(entity: Instance, prefix: string, now: number)
		if not entity:IsA("Model") or not entity.PrimaryPart then
			return
		end
		local root = entity.PrimaryPart
		local aiState = tostring(entity:GetAttribute("AIState") or "Patrol")

		local jTorso = root:FindFirstChild("Joint_" .. prefix .. "_Torso_Mesh") :: Motor6D?
		local jHead = root:FindFirstChild("Joint_" .. prefix .. "_Head_Mesh") :: Motor6D?
		local jEyes = root:FindFirstChild("Joint_" .. prefix .. "_Eyes_Mesh") :: Motor6D?
		local jArmL = root:FindFirstChild("Joint_" .. prefix .. "_ArmL_Mesh") :: Motor6D?
		local jArmR = root:FindFirstChild("Joint_" .. prefix .. "_ArmR_Mesh") :: Motor6D?
		local jLegL = root:FindFirstChild("Joint_" .. prefix .. "_LegL_Mesh") :: Motor6D?
		local jLegR = root:FindFirstChild("Joint_" .. prefix .. "_LegR_Mesh") :: Motor6D?

		local tTorso = CFrame.identity
		local tHead = CFrame.identity
		local tArmL = CFrame.identity
		local tArmR = CFrame.identity
		local tLegL = CFrame.identity
		local tLegR = CFrame.identity

		if aiState == "Frozen" then
			-- UVFreezeSnap: violent statue recoil shielding eyes from UV beam!
			tTorso = CFrame.new(0, -0.22, 0.14) * CFrame.Angles(math.rad(-14), math.rad(12), math.rad(8))
			tHead = CFrame.new(0, -0.14, 0.18) * CFrame.Angles(math.rad(-20), math.rad(-18), math.rad(34))
			tArmL = CFrame.new(0.25, 0.75, -0.35) * CFrame.Angles(math.rad(-92), 0, math.rad(-22))
			tArmR = CFrame.new(-0.20, 0.52, -0.22) * CFrame.Angles(math.rad(-68), 0, math.rad(32))
			tLegL = CFrame.Angles(math.rad(-14), 0, 0)
			tLegR = CFrame.Angles(math.rad(16), 0, 0)
		elseif aiState == "DarkPhase" then
			-- DarkPhase: crouched shadow-blink + rapid static head jitter
			local jit = math.sin(now * 38) * math.rad(22)
			local s = math.sin(now * 14)
			tTorso = CFrame.new(0, -0.62, -0.18) * CFrame.Angles(math.rad(24), 0, jit * 0.25)
			tHead = CFrame.new(0, -0.52, -0.32) * CFrame.Angles(math.rad(-14), jit * 0.6, jit)
			tArmL = CFrame.new(0, -0.45, -0.35) * CFrame.Angles(math.rad(-42 + s * 16), 0, math.rad(18))
			tArmR = CFrame.new(0, -0.45, -0.35) * CFrame.Angles(math.rad(-42 - s * 16), 0, math.rad(-18))
			tLegL = CFrame.Angles(math.rad(s * 28), 0, 0)
			tLegR = CFrame.Angles(math.rad(-s * 28), 0, 0)
		elseif aiState == "Lunge" then
			-- Lunge: explosive forward double-claw swipe
			local w = math.sin(now * 16)
			tTorso = CFrame.new(0, -0.15, -0.42) * CFrame.Angles(math.rad(22), math.rad(w * 12), 0)
			tHead = CFrame.new(0, -0.10, -0.54) * CFrame.Angles(math.rad(-12), 0, math.rad(-16))
			tArmL = CFrame.new(0, 0.35, -0.75) * CFrame.Angles(math.rad(-96 + w * 22), 0, math.rad(-14))
			tArmR = CFrame.new(0, 0.35, -0.75) * CFrame.Angles(math.rad(-96 - w * 22), 0, math.rad(14))
			tLegL = CFrame.Angles(math.rad(-26), 0, 0)
			tLegR = CFrame.Angles(math.rad(28), 0, 0)
		else
			-- IdleStalk / Hunt / Patrol: eerie asymmetric gaunt stalk stride
			local freq = if aiState == "Hunt" then 6.8 elseif aiState == "Cooldown" then 2.5 else 4.2
			local amp = if aiState == "Hunt" then 1.25 else 0.85
			local phase = now * freq
			local s = math.sin(phase)
			local c = math.cos(phase)
			local bob = math.abs(c) * 0.14
			tTorso = CFrame.new(0, bob - 0.06, 0) * CFrame.Angles(math.rad(8 + s * 3), math.rad(s * 6 * amp), math.rad(c * 3))
			tHead = CFrame.new(0, bob - 0.04, 0) * CFrame.Angles(math.rad(-6 + c * 4), math.rad(-s * 8), math.rad(-20 + math.sin(now * 2.1) * 10))
			tArmL = CFrame.new(0, bob * 0.6, 0) * CFrame.Angles(math.rad(-18 + s * 22 * amp), 0, math.rad(8))
			tArmR = CFrame.new(0, bob * 0.6, 0) * CFrame.Angles(math.rad(-18 - s * 22 * amp), 0, math.rad(-8))
			tLegL = CFrame.Angles(math.rad(-s * 24 * amp), 0, 0)
			tLegR = CFrame.Angles(math.rad(s * 24 * amp), 0, 0)
		end

		if jTorso then jTorso.Transform = tTorso end
		if jHead then jHead.Transform = tHead end
		if jEyes then jEyes.Transform = tHead end
		if jArmL then jArmL.Transform = tArmL end
		if jArmR then jArmR.Transform = tArmR end
		if jLegL then jLegL.Transform = tLegL end
		if jLegR then jLegR.Transform = tLegR end
	end

	local lastAimSentAt = 0
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		-- Keep server Optic UV aim cone synced to camera look direction while beam is active
		if localPlayer:GetAttribute("IsOpticBeamActive") == true and localPlayer:GetAttribute("EffectiveModule") == "Optic" and (now - lastAimSentAt) >= 0.12 then
			lastAimSentAt = now
			local cam = workspace.CurrentCamera
			if cam then
				opticRemote:FireServer(true, cam.CFrame.LookVector)
			end
		end
		local ps = CollectionService:GetTagged("PaleStaticEntity")[1]
		if ps then
			animateArticulatedModel(ps, "PS", now)
		end
		local cantor = CollectionService:GetTagged("CantorEntity")[1]
		if cantor then
			animateArticulatedModel(cantor, "DJ", now)
		end
	end)
end

return SensoryFilterController

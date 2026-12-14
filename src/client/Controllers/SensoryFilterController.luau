--!strict
-- Client-side Split-Sense Sensory Filter Controller & Diegetic Rig HUD:
-- - Acoustic: 18-stud monochrome static DepthOfField + through-wall 3D sonar pulse rings
-- - Optic: UV beam toggle (F / button), reveals UVRevealable glyphs, displays 4.0s heat bar
-- - Lineman: Dim helmet lamp indicator + 0.88x carry speed badge
-- - Solo Hot-Swap: Keys 1 / 2 / 3 (or touch buttons) with 1.5s analog relay lockout bar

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

local SensoryFilterController = {}

local localPlayer = Players.LocalPlayer
local started = false

local acousticCC: ColorCorrectionEffect
local acousticDOF: DepthOfFieldEffect
local opticCC: ColorCorrectionEffect

local hudGui: ScreenGui
local roleTitleLabel: TextLabel
local statusLabel: TextLabel
local heatBarFill: Frame
local heatBarFrame: Frame
local switchBarFill: Frame
local switchBarFrame: Frame
local hotSwapRow: Frame
local uvToggleBtn: TextButton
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
		acousticDOF.InFocusRadius = 14 -- ~18 stud sharp radius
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

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ring

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = if kind == "Threat" then Color3.fromRGB(255, 130, 50) else RigDefinitions.Acoustic.SonarRingColor
	stroke.Transparency = 0.1
	stroke.Parent = ring

	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.fromOffset(140, 18)
	tag.Position = UDim2.new(0.5, -70, 1, 4)
	tag.BackgroundTransparency = 1
	tag.Font = Enum.Font.Code
	tag.TextSize = 11
	tag.TextColor3 = stroke.Color
	tag.Text = string.upper(label)
	tag.Parent = ring

	local tween = TweenService:Create(bb, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(110, 110),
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

	local panel = Instance.new("Frame")
	panel.Name = "RigPanel"
	panel.AnchorPoint = Vector2.new(0, 1)
	panel.Position = UDim2.new(0, 18, 1, -18)
	panel.Size = UDim2.fromOffset(310, 134)
	panel.BackgroundColor3 = Color3.fromRGB(12, 18, 17)
	panel.BackgroundTransparency = 0.18
	panel.Parent = hudGui

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(68, 112, 102)
	stroke.Thickness = 1.5
	stroke.Parent = panel

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = panel

	roleTitleLabel = Instance.new("TextLabel")
	roleTitleLabel.Position = UDim2.fromOffset(12, 8)
	roleTitleLabel.Size = UDim2.new(1, -24, 0, 22)
	roleTitleLabel.BackgroundTransparency = 1
	roleTitleLabel.Font = Enum.Font.Code
	roleTitleLabel.TextSize = 15
	roleTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	roleTitleLabel.TextColor3 = Color3.fromRGB(140, 235, 200)
	roleTitleLabel.Text = "RIG: INITIALIZING..."
	roleTitleLabel.Parent = panel

	statusLabel = Instance.new("TextLabel")
	statusLabel.Position = UDim2.fromOffset(12, 30)
	statusLabel.Size = UDim2.new(1, -24, 0, 20)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.Code
	statusLabel.TextSize = 12
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.TextColor3 = Color3.fromRGB(185, 205, 198)
	statusLabel.Text = "STANDBY"
	statusLabel.Parent = panel

	-- Optic UV Heat Gauge
	heatBarFrame = Instance.new("Frame")
	heatBarFrame.Position = UDim2.fromOffset(12, 54)
	heatBarFrame.Size = UDim2.new(1, -24, 0, 10)
	heatBarFrame.BackgroundColor3 = Color3.fromRGB(26, 32, 32)
	heatBarFrame.Visible = false
	heatBarFrame.Parent = panel

	heatBarFill = Instance.new("Frame")
	heatBarFill.Size = UDim2.fromScale(0, 1)
	heatBarFill.BackgroundColor3 = Color3.fromRGB(165, 110, 255)
	heatBarFill.BorderSizePixel = 0
	heatBarFill.Parent = heatBarFrame

	-- Analog Hot-Swap 1.5s Relay Lockout Bar
	switchBarFrame = Instance.new("Frame")
	switchBarFrame.Position = UDim2.fromOffset(12, 68)
	switchBarFrame.Size = UDim2.new(1, -24, 0, 8)
	switchBarFrame.BackgroundColor3 = Color3.fromRGB(26, 32, 32)
	switchBarFrame.Visible = false
	switchBarFrame.Parent = panel

	switchBarFill = Instance.new("Frame")
	switchBarFill.Size = UDim2.fromScale(0, 1)
	switchBarFill.BackgroundColor3 = Color3.fromRGB(245, 175, 55)
	switchBarFill.BorderSizePixel = 0
	switchBarFill.Parent = switchBarFrame

	-- Solo Hot-Swap Module Buttons (1 / 2 / 3)
	hotSwapRow = Instance.new("Frame")
	hotSwapRow.Position = UDim2.fromOffset(12, 82)
	hotSwapRow.Size = UDim2.new(1, -24, 0, 22)
	hotSwapRow.BackgroundTransparency = 1
	hotSwapRow.Visible = false
	hotSwapRow.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.Parent = hotSwapRow

	local switchRemote = Remotes.GetEvent(Remotes.EventNames.RigSwitchRequested)
	for i, modName in ipairs(RigDefinitions.HotSwapModules) do
		local btn = Instance.new("TextButton")
		btn.Name = "Btn_" .. modName
		btn.Size = UDim2.new(0.32, 0, 1, 0)
		btn.BackgroundColor3 = Color3.fromRGB(24, 34, 32)
		btn.Font = Enum.Font.Code
		btn.TextSize = 11
		btn.TextColor3 = Color3.fromRGB(210, 225, 220)
		btn.Text = string.format("[%d] %s", i, string.upper(modName))
		btn.Parent = hotSwapRow

		btn.MouseButton1Click:Connect(function()
			switchRemote:FireServer(modName)
		end)
		hotSwapButtons[modName] = btn
	end

	-- Optic UV Toggle Button (PC: F key, Mobile: Tap)
	uvToggleBtn = Instance.new("TextButton")
	uvToggleBtn.Position = UDim2.fromOffset(12, 108)
	uvToggleBtn.Size = UDim2.new(1, -24, 0, 20)
	uvToggleBtn.BackgroundColor3 = Color3.fromRGB(48, 32, 74)
	uvToggleBtn.Font = Enum.Font.Code
	uvToggleBtn.TextSize = 11
	uvToggleBtn.TextColor3 = Color3.fromRGB(230, 215, 255)
	uvToggleBtn.Text = "[F] TOGGLE UV SPECTROMETER"
	uvToggleBtn.Visible = false
	uvToggleBtn.Parent = panel

	uvToggleBtn.MouseButton1Click:Connect(function()
		local active = localPlayer:GetAttribute("IsOpticBeamActive") == true
		Remotes.GetEvent(Remotes.EventNames.OpticBeamToggled):FireServer(not active)
	end)
end

local function refreshFromAttributes()
	local activeRole = tostring(localPlayer:GetAttribute("ActiveRole") or "HotSwap")
	local effective = tostring(localPlayer:GetAttribute("EffectiveModule") or "Acoustic")
	local isSwitching = localPlayer:GetAttribute("IsSwitching") == true
	local isOverheated = localPlayer:GetAttribute("IsOverheated") == true
	local isBeamOn = localPlayer:GetAttribute("IsOpticBeamActive") == true
	local heat = tonumber(localPlayer:GetAttribute("HeatLevel")) or 0

	-- Apply client sensory filters
	local acousticActive = (effective == "Acoustic") and not isSwitching
	acousticCC.Enabled = acousticActive
	acousticDOF.Enabled = acousticActive

	local opticActive = (effective == "Optic") and isBeamOn and not isSwitching and not isOverheated
	opticCC.Enabled = opticActive
	updateUVRevealables(opticActive)

	-- Update HUD
	local meta = RigDefinitions.Roles[effective :: RigDefinitions.RigRole] or RigDefinitions.Roles.HotSwap
	if activeRole == "HotSwap" then
		roleTitleLabel.Text = "HOT-SWAP // " .. meta.DisplayName
	else
		roleTitleLabel.Text = meta.DisplayName .. " (" .. meta.Title .. ")"
	end
	roleTitleLabel.TextColor3 = meta.AccentColor

	if isSwitching then
		statusLabel.Text = "RELAY SWITCHING... (1.5s LOCKOUT)"
		statusLabel.TextColor3 = Color3.fromRGB(245, 175, 55)
	elseif effective == "Optic" then
		if isOverheated then
			statusLabel.Text = "UV OVERHEATED! COOLING (5.0s LOCK)"
			statusLabel.TextColor3 = Color3.fromRGB(255, 100, 80)
		elseif isBeamOn then
			statusLabel.Text = string.format("UV BEAM ACTIVE (55 dB FAN) | HEAT %d%%", heat)
			statusLabel.TextColor3 = Color3.fromRGB(190, 145, 255)
		else
			statusLabel.Text = "UV STANDBY | PRESS [F] TO SCAN"
			statusLabel.TextColor3 = Color3.fromRGB(185, 205, 198)
		end
	elseif effective == "Acoustic" then
		statusLabel.Text = "SONAR ACTIVE (60s RANGE) | VISION STATIC"
		statusLabel.TextColor3 = Color3.fromRGB(95, 235, 195)
	elseif effective == "Lineman" then
		statusLabel.Text = "GROUNDING TOOLS READY | 0.88x SPEED"
		statusLabel.TextColor3 = Color3.fromRGB(245, 168, 52)
	else
		statusLabel.Text = "SWITCHBOARD TERMINAL READY"
		statusLabel.TextColor3 = Color3.fromRGB(115, 210, 195)
	end

	heatBarFrame.Visible = (effective == "Optic")
	heatBarFill.Size = UDim2.fromScale(math.clamp(heat / 100, 0, 1), 1)
	heatBarFill.BackgroundColor3 = if isOverheated then Color3.fromRGB(255, 90, 70) else Color3.fromRGB(165, 110, 255)

	hotSwapRow.Visible = (activeRole == "HotSwap")
	for modName, btn in pairs(hotSwapButtons) do
		local isCurrent = (effective == modName)
		btn.BackgroundColor3 = if isCurrent then Color3.fromRGB(48, 84, 74) else Color3.fromRGB(22, 30, 28)
		btn.TextColor3 = if isCurrent then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(165, 185, 178)
	end

	uvToggleBtn.Visible = (effective == "Optic") and not isSwitching
	uvToggleBtn.Text = if isBeamOn then "[F] DEACTIVATE UV BEAM" else "[F] ACTIVATE UV BEAM"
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

	-- Keyboard bindings: 1/2/3 for Solo Hot-Swap, F for Optic UV Beam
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
			opticRemote:FireServer(not active)
		end
	end)

	-- Refresh smoothly on attribute changes (heat ticks, overheat recovery)
	RunService.RenderStepped:Connect(refreshFromAttributes)
	refreshFromAttributes()
end

return SensoryFilterController

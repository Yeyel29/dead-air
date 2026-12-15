--!strict
-- Client-side Diegetic Panic Task UI (M5 Polished):
-- - Top-Left Dynamic Sector 1/2/3 Objective Checklist (updates live by player sector)
-- - Family A: 1970s Horizontal Heavy-Tilt Balance Beam CRT Oscilloscope (PC A/D + Mobile 44px tilt pedals)
-- - Family B: 2.5s Cross-Room Breaker Handshake / 3.8s Solo Capacitor countdown banner + BreakerPrimeWhine audio
-- - Cassette Log subtitle strip & status toasts with audio cues

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local SoundServiceController = require(script.Parent.SoundServiceController)
local RetroTheme = require(script.Parent.Parent.UI.RetroTheme)

local DiegeticTaskUI = {}

local localPlayer = Players.LocalPlayer
local started = false

local screenGui: ScreenGui
local objHeaderLbl: TextLabel
local objSectorBadge: TextLabel?
local objRows: { TextLabel } = {}

-- Cached Sector 1 progress from server ObjectiveSync
local s1TurbinesDone, s1TurbinesTotal = 0, 2
local s1RelaysDone, s1RelaysTotal = 0, 2
local s1BreakerDone = false
local reelsDone, reelsTotal = 0, 1
local lastSectorCheck = 0

-- Horizontal Heavy-Tilt Balance Beam CRT UI
local oscPanel: Frame
local oscTitle: TextLabel
local oscTelemetryLbl: TextLabel?
local beamPivot: Frame
local beamSafeZone: Frame
local beamBall: Frame
local oscProgFill: Frame
local oscProgText: TextLabel
local oscWarnLbl: TextLabel
local checkpointLeds: { Frame } = {}
local btnTiltLeft: TextButton
local btnTiltRight: TextButton

local activeTurbineId: string? = nil
local heldLeft = false
local heldRight = false
local touchLeft = false
local touchRight = false
local lastSentDir = 0
local lastCheckpoint = 0

-- Handshake Banner UI
local handshakeFrame: Frame
local handshakeTitle: TextLabel
local handshakeFill: Frame
local handshakeEndsAt = 0
local handshakeDuration = 2.5

-- Toast & Cassette Subtitle UI
local toastFrame: Frame
local toastLabel: TextLabel
local cassetteFrame: Frame
local cassetteHeader: TextLabel
local cassetteBody: TextLabel

local function countTaggedCompleted(tag: string): (number, number)
	local done, total = 0, 0
	for _, inst in ipairs(CollectionService:GetTagged(tag)) do
		total += 1
		if inst:GetAttribute("Completed") == true then
			done += 1
		end
	end
	return done, total
end

local function getPlayerSector(): number
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local z = root.Position.Z
		if z > 168 then
			return 3
		elseif z > 88 then
			return 2
		end
	end
	return 1
end

local function refreshObjectiveChecklist()
	local sector = getPlayerSector()
	if sector == 1 then
		objHeaderLbl.Text = "SECTOR 1 // HYDRO-INTAKE"
		if objSectorBadge then
			objSectorBadge.Text = "S-01"
		end
		objRows[1].Text = string.format("[%s] Stabilize Turbines (%d/%d)", if s1TurbinesDone >= s1TurbinesTotal then "X" else " ", s1TurbinesDone, s1TurbinesTotal)
		objRows[1].TextColor3 = if s1TurbinesDone >= s1TurbinesTotal then RetroTheme.Colors.Success else RetroTheme.Colors.TextPrimary

		objRows[2].Text = string.format("[%s] Clamp Surge Relays (%d/%d)", if s1RelaysDone >= s1RelaysTotal then "X" else " ", s1RelaysDone, s1RelaysTotal)
		objRows[2].TextColor3 = if s1RelaysDone >= s1RelaysTotal then RetroTheme.Colors.Success else RetroTheme.Colors.TextPrimary

		objRows[3].Text = string.format("[%s] Breaker Handshake -> Airlock", if s1BreakerDone then "X" else " ")
		objRows[3].TextColor3 = if s1BreakerDone then RetroTheme.Colors.Success else RetroTheme.Colors.TextPrimary

		objRows[4].Text = string.format("[%s] Optional: Telemetry Reel (%d/%d)", if reelsDone >= reelsTotal then "X" else " ", reelsDone, reelsTotal)
		objRows[4].TextColor3 = if reelsDone >= reelsTotal then RetroTheme.Colors.Success else RetroTheme.Colors.TextMuted
	elseif sector == 2 then
		local dishDone, dishTotal = countTaggedCompleted("RelayDish")
		if dishTotal == 0 then
			dishTotal = 2
		end
		objHeaderLbl.Text = "SECTOR 2 // RELAY ARRAY"
		if objSectorBadge then
			objSectorBadge.Text = "S-02"
		end
		objRows[1].Text = string.format("[%s] Align Relay Dishes (%d/%d)", if dishDone >= dishTotal then "X" else " ", dishDone, dishTotal)
		objRows[1].TextColor3 = if dishDone >= dishTotal then RetroTheme.Colors.Success else RetroTheme.Colors.TextPrimary

		objRows[2].Text = "[ ] Freeze Pale Static w/ UV [F]"
		objRows[2].TextColor3 = RetroTheme.Colors.Violet

		objRows[3].Text = "[ ] Scan Cantor Waveform [G]"
		objRows[3].TextColor3 = RetroTheme.Colors.Teal

		objRows[4].Text = string.format("[%s] Proceed to Airlock 2-3", if dishDone >= dishTotal then ">" else " ")
		objRows[4].TextColor3 = if dishDone >= dishTotal then RetroTheme.Colors.Amber else RetroTheme.Colors.TextMuted
	else
		local bankDone, bankTotal = countTaggedCompleted("CorruptedServerBank")
		if bankTotal == 0 then
			bankTotal = 3
		end
		objHeaderLbl.Text = "SECTOR 3 // SERVER CORE"
		if objSectorBadge then
			objSectorBadge.Text = "S-03"
		end
		local isEscape = workspace:GetAttribute("RunPhase") == "Escape"
		objRows[1].Text = string.format("[%s] Override Server Banks (%d/%d)", if bankDone >= bankTotal then "X" else " ", bankDone, bankTotal)
		objRows[1].TextColor3 = if bankDone >= bankTotal then RetroTheme.Colors.Success else RetroTheme.Colors.TextPrimary

		objRows[2].Text = string.format("[%s] Sever Main Trunk Breaker", if isEscape then "X" elseif bankDone >= bankTotal then ">" else " ")
		objRows[2].TextColor3 = if isEscape then RetroTheme.Colors.Success elseif bankDone >= bankTotal then RetroTheme.Colors.Amber else RetroTheme.Colors.TextMuted

		objRows[3].Text = string.format("[%s] Pull Freight Ascent Lever", if isEscape then ">" else " ")
		objRows[3].TextColor3 = if isEscape then RetroTheme.Colors.Danger else RetroTheme.Colors.TextMuted

		objRows[4].Text = string.format("[%s] Telemetry Reels Logged (%d)", if reelsDone > 0 then "X" else " ", reelsDone)
		objRows[4].TextColor3 = RetroTheme.Colors.TextMuted
	end
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DeadAir_TaskUI"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui
	RetroTheme.AttachResponsiveScale(screenGui)

	-- 1. Top-Left Dynamic Sector Objective Checklist
	local objPanel = Instance.new("Frame")
	objPanel.Name = "ObjectivePanel"
	objPanel.AnchorPoint = Vector2.new(0, 0)
	objPanel.Position = UDim2.new(0, 18, 0, 62)
	objPanel.Size = UDim2.fromOffset(296, 126)
	objPanel.Parent = screenGui
	RetroTheme.StylePanel(objPanel, RetroTheme.Colors.SlotBorder, 6)

	objHeaderLbl, objSectorBadge = RetroTheme.MakeHeaderBar(
		objPanel,
		"SECTOR 1 // HYDRO-INTAKE",
		RetroTheme.Colors.Amber,
		"S-01"
	)

	objRows = {}
	for i = 1, 4 do
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(12, 38 + (i - 1) * 20)
		lbl.Size = UDim2.new(1, -24, 0, 18)
		lbl.BackgroundTransparency = 1
		lbl.Font = RetroTheme.Font
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = RetroTheme.Colors.TextPrimary
		lbl.Text = ""
		lbl.Parent = objPanel
		objRows[i] = lbl
	end
	refreshObjectiveChecklist()

	-- 2. Family A: 1970s Horizontal Heavy-Tilt Balance Beam CRT Console
	oscPanel = Instance.new("Frame")
	oscPanel.Name = "BalanceBeamCRT"
	oscPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	oscPanel.Position = UDim2.fromScale(0.5, 0.5)
	oscPanel.Size = UDim2.fromOffset(484, 348)
	oscPanel.Visible = false
	oscPanel.Parent = screenGui
	RetroTheme.StylePanel(oscPanel, RetroTheme.Colors.Teal, 7)

	oscTitle, oscTelemetryLbl = RetroTheme.MakeHeaderBar(
		oscPanel,
		"HYDRO-TURBINE // BALANCE BEAM",
		RetroTheme.Colors.Teal,
		"TILT: 0.0 deg | 4.7 Hz"
	)

	-- Recessed CRT Viewport Screen with scanlines
	local crtScreen = Instance.new("Frame")
	crtScreen.Position = UDim2.fromOffset(16, 42)
	crtScreen.Size = UDim2.new(1, -32, 0, 138)
	crtScreen.Parent = oscPanel
	RetroTheme.StyleCRTScreen(crtScreen, RetroTheme.Colors.SlotBorder)

	-- Subtle phosphor CRT gridlines
	for i = 1, 5 do
		local vLine = Instance.new("Frame")
		vLine.Position = UDim2.fromScale(i / 6, 0)
		vLine.Size = UDim2.new(0, 1, 1, 0)
		vLine.BackgroundColor3 = Color3.fromRGB(48, 108, 90)
		vLine.BackgroundTransparency = 0.78
		vLine.BorderSizePixel = 0
		vLine.Parent = crtScreen
	end
	for i = 1, 3 do
		local hLine = Instance.new("Frame")
		hLine.Position = UDim2.fromScale(0, i / 4)
		hLine.Size = UDim2.new(1, 0, 0, 1)
		hLine.BackgroundColor3 = Color3.fromRGB(48, 108, 90)
		hLine.BackgroundTransparency = 0.78
		hLine.BorderSizePixel = 0
		hLine.Parent = crtScreen
	end

	-- Center fulcrum support & pivot pin
	local fulcrum = Instance.new("Frame")
	fulcrum.AnchorPoint = Vector2.new(0.5, 0)
	fulcrum.Position = UDim2.new(0.5, 0, 0.56, 4)
	fulcrum.Size = UDim2.fromOffset(14, 48)
	fulcrum.BackgroundColor3 = Color3.fromRGB(44, 68, 62)
	fulcrum.BorderSizePixel = 0
	fulcrum.Parent = crtScreen
	RetroTheme.MakeCorner(fulcrum, 2)

	local fulcrumPin = Instance.new("Frame")
	fulcrumPin.AnchorPoint = Vector2.new(0.5, 0.5)
	fulcrumPin.Position = UDim2.fromScale(0.5, 0.56)
	fulcrumPin.Size = UDim2.fromOffset(14, 14)
	fulcrumPin.BackgroundColor3 = RetroTheme.Colors.Amber
	fulcrumPin.ZIndex = 5
	fulcrumPin.Parent = crtScreen
	RetroTheme.MakeCorner(fulcrumPin, 7)

	-- Rotating Horizontal Balance Beam
	beamPivot = Instance.new("Frame")
	beamPivot.AnchorPoint = Vector2.new(0.5, 0.5)
	beamPivot.Position = UDim2.fromScale(0.5, 0.56)
	beamPivot.Size = UDim2.fromOffset(372, 14)
	beamPivot.BackgroundColor3 = Color3.fromRGB(56, 84, 76)
	beamPivot.ZIndex = 2
	beamPivot.Parent = crtScreen
	RetroTheme.MakeCorner(beamPivot, 4)
	RetroTheme.MakeStroke(beamPivot, RetroTheme.Colors.Teal, 1.2, 0.25)

	-- Drifting Phosphor Green Safe-Zone Bracket
	beamSafeZone = Instance.new("Frame")
	beamSafeZone.AnchorPoint = Vector2.new(0.5, 0.5)
	beamSafeZone.Position = UDim2.fromScale(0.5, 0.5)
	beamSafeZone.Size = UDim2.fromScale(0.22, 1.8)
	beamSafeZone.BackgroundColor3 = RetroTheme.Colors.Success
	beamSafeZone.BackgroundTransparency = 0.55
	beamSafeZone.ZIndex = 3
	beamSafeZone.Parent = beamPivot
	RetroTheme.MakeCorner(beamSafeZone, 3)
	RetroTheme.MakeStroke(beamSafeZone, Color3.fromRGB(130, 255, 200), 1.5)

	-- Heavy Rolling Amber Counterweight Ball
	beamBall = Instance.new("Frame")
	beamBall.AnchorPoint = Vector2.new(0.5, 1)
	beamBall.Position = UDim2.new(0.5, 0, 0, 2)
	beamBall.Size = UDim2.fromOffset(22, 22)
	beamBall.BackgroundColor3 = RetroTheme.Colors.Amber
	beamBall.ZIndex = 4
	beamBall.Parent = beamPivot
	RetroTheme.MakeCorner(beamBall, 11)
	RetroTheme.MakeStroke(beamBall, Color3.fromRGB(255, 240, 185), 2)

	-- Noise Spike Warning inside CRT top
	oscWarnLbl = Instance.new("TextLabel")
	oscWarnLbl.Position = UDim2.fromOffset(8, 6)
	oscWarnLbl.Size = UDim2.new(1, -16, 0, 18)
	oscWarnLbl.BackgroundTransparency = 1
	oscWarnLbl.Font = RetroTheme.Font
	oscWarnLbl.TextSize = 12
	oscWarnLbl.TextColor3 = RetroTheme.Colors.Danger
	oscWarnLbl.Text = "!! HARMONIC DRIFT: NOISE SPIKE (+50 STUDS) !!"
	oscWarnLbl.Visible = false
	oscWarnLbl.ZIndex = 6
	oscWarnLbl.Parent = crtScreen

	-- Stability Progress Bar + 25% / 50% / 75% Checkpoint LEDs
	local progBg = Instance.new("Frame")
	progBg.Position = UDim2.fromOffset(16, 190)
	progBg.Size = UDim2.new(1, -32, 0, 16)
	progBg.BackgroundColor3 = RetroTheme.Colors.CRTScreenBg
	progBg.BorderSizePixel = 0
	progBg.Parent = oscPanel
	RetroTheme.MakeCorner(progBg, 3)
	RetroTheme.MakeStroke(progBg, RetroTheme.Colors.SlotBorder, 1, 0.35)

	oscProgFill = Instance.new("Frame")
	oscProgFill.Size = UDim2.fromScale(0, 1)
	oscProgFill.BackgroundColor3 = RetroTheme.Colors.Success
	oscProgFill.BorderSizePixel = 0
	oscProgFill.Parent = progBg
	RetroTheme.MakeCorner(oscProgFill, 3)

	checkpointLeds = {}
	for i, frac in ipairs({ 0.25, 0.5, 0.75 }) do
		local tick = Instance.new("Frame")
		tick.Position = UDim2.fromScale(frac, 0)
		tick.Size = UDim2.new(0, 2, 1, 0)
		tick.BackgroundColor3 = RetroTheme.Colors.TextPrimary
		tick.BackgroundTransparency = 0.45
		tick.BorderSizePixel = 0
		tick.ZIndex = 3
		tick.Parent = progBg

		local led = Instance.new("Frame")
		led.AnchorPoint = Vector2.new(0.5, 0)
		led.Position = UDim2.new(frac, 0, 1, 4)
		led.Size = UDim2.fromOffset(8, 8)
		led.BackgroundColor3 = Color3.fromRGB(42, 56, 52)
		led.Parent = progBg
		RetroTheme.MakeCorner(led, 4)
		checkpointLeds[i] = led
	end

	oscProgText = Instance.new("TextLabel")
	oscProgText.Position = UDim2.fromOffset(16, 218)
	oscProgText.Size = UDim2.new(1, -32, 0, 16)
	oscProgText.BackgroundTransparency = 1
	oscProgText.Font = RetroTheme.Font
	oscProgText.TextSize = 11
	oscProgText.TextColor3 = RetroTheme.Colors.TextMuted
	oscProgText.Text = "STABILITY: 0% | CHECKPOINT: 0% | HOLD [A]/[D] OR PEDALS"
	oscProgText.Parent = oscPanel

	-- Tactile Industrial Tilt Rocker Pedals (44px mobile-safe height)
	btnTiltLeft = Instance.new("TextButton")
	btnTiltLeft.Position = UDim2.fromOffset(16, 240)
	btnTiltLeft.Size = UDim2.new(0.48, -16, 0, 44)
	btnTiltLeft.TextSize = 13
	btnTiltLeft.Text = "<< TILT LEFT [A]"
	btnTiltLeft.Parent = oscPanel
	RetroTheme.StyleButton(btnTiltLeft, "default", true)

	btnTiltRight = Instance.new("TextButton")
	btnTiltRight.Position = UDim2.new(0.52, 0, 0, 240)
	btnTiltRight.Size = UDim2.new(0.48, -16, 0, 44)
	btnTiltRight.TextSize = 13
	btnTiltRight.Text = "[D] TILT RIGHT >>"
	btnTiltRight.Parent = oscPanel
	RetroTheme.StyleButton(btnTiltRight, "default", true)

	local function bindHoldButton(btn: TextButton, isLeft: boolean)
		btn.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				if isLeft then
					touchLeft = true
				else
					touchRight = true
				end
			end
		end)
		btn.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				if isLeft then
					touchLeft = false
				else
					touchRight = false
				end
			end
		end)
	end
	bindHoldButton(btnTiltLeft, true)
	bindHoldButton(btnTiltRight, false)

	local abortBtn = Instance.new("TextButton")
	abortBtn.Position = UDim2.fromOffset(16, 292)
	abortBtn.Size = UDim2.new(1, -32, 0, 44)
	abortBtn.TextSize = 11
	abortBtn.Text = "[ESC] ABORT & FLEE (SAVES 25% CHECKPOINTS)"
	abortBtn.Parent = oscPanel
	RetroTheme.StyleButton(abortBtn, "danger", false)

	abortBtn.MouseButton1Click:Connect(function()
		if activeTurbineId then
			Remotes.GetEvent(Remotes.EventNames.TaskActionRequested):FireServer({ Action = "TurbineAbort" })
		end
	end)

	-- 3. Top-Center Breaker Handshake Countdown Banner
	handshakeFrame = Instance.new("Frame")
	handshakeFrame.AnchorPoint = Vector2.new(0.5, 0)
	handshakeFrame.Position = UDim2.new(0.5, 0, 0, 18)
	handshakeFrame.Size = UDim2.fromOffset(430, 58)
	handshakeFrame.Visible = false
	handshakeFrame.Parent = screenGui
	RetroTheme.StylePanel(handshakeFrame, RetroTheme.Colors.Amber, 6)

	handshakeTitle = Instance.new("TextLabel")
	handshakeTitle.Position = UDim2.fromOffset(12, 8)
	handshakeTitle.Size = UDim2.new(1, -24, 0, 20)
	handshakeTitle.BackgroundTransparency = 1
	handshakeTitle.Font = RetroTheme.Font
	handshakeTitle.TextSize = 13
	handshakeTitle.TextColor3 = RetroTheme.Colors.Amber
	handshakeTitle.Text = "BREAKER A PRIMED: THROW BREAKER B!"
	handshakeTitle.Parent = handshakeFrame

	local hsBg = Instance.new("Frame")
	hsBg.Position = UDim2.fromOffset(12, 34)
	hsBg.Size = UDim2.new(1, -24, 0, 12)
	hsBg.BackgroundColor3 = RetroTheme.Colors.CRTScreenBg
	hsBg.BorderSizePixel = 0
	hsBg.Parent = handshakeFrame
	RetroTheme.MakeCorner(hsBg, 3)

	handshakeFill = Instance.new("Frame")
	handshakeFill.Size = UDim2.fromScale(1, 1)
	handshakeFill.BackgroundColor3 = RetroTheme.Colors.Amber
	handshakeFill.BorderSizePixel = 0
	handshakeFill.Parent = hsBg
	RetroTheme.MakeCorner(handshakeFill, 3)

	-- 4. Toast Banner (Top-Center below Handshake)
	toastFrame = Instance.new("Frame")
	toastFrame.AnchorPoint = Vector2.new(0.5, 0)
	toastFrame.Position = UDim2.new(0.5, 0, 0, 84)
	toastFrame.Size = UDim2.fromOffset(520, 34)
	toastFrame.Visible = false
	toastFrame.Parent = screenGui
	RetroTheme.StylePanel(toastFrame, RetroTheme.Colors.Amber, 5)

	toastLabel = Instance.new("TextLabel")
	toastLabel.Size = UDim2.fromScale(1, 1)
	toastLabel.BackgroundTransparency = 1
	toastLabel.Font = RetroTheme.Font
	toastLabel.TextSize = 13
	toastLabel.TextColor3 = RetroTheme.Colors.Amber
	toastLabel.Text = ""
	toastLabel.Parent = toastFrame

	-- 5. Cassette Log Subtitle Strip (Bottom-Center)
	cassetteFrame = Instance.new("Frame")
	cassetteFrame.AnchorPoint = Vector2.new(0.5, 1)
	cassetteFrame.Position = UDim2.new(0.5, 0, 1, -74)
	cassetteFrame.Size = UDim2.fromOffset(540, 82)
	cassetteFrame.Visible = false
	cassetteFrame.Parent = screenGui
	RetroTheme.StylePanel(cassetteFrame, RetroTheme.Colors.Amber, 6)

	cassetteHeader = RetroTheme.MakeHeaderBar(cassetteFrame, "CASSETTE LOG", RetroTheme.Colors.Amber)

	cassetteBody = Instance.new("TextLabel")
	cassetteBody.Position = UDim2.fromOffset(14, 38)
	cassetteBody.Size = UDim2.new(1, -28, 0, 38)
	cassetteBody.BackgroundTransparency = 1
	cassetteBody.Font = RetroTheme.Font
	cassetteBody.TextSize = 13
	cassetteBody.TextWrapped = true
	cassetteBody.TextXAlignment = Enum.TextXAlignment.Left
	cassetteBody.TextColor3 = RetroTheme.Colors.TextPrimary
	cassetteBody.Text = ""
	cassetteBody.Parent = cassetteFrame
end

local toastToken = 0
local function showToast(msg: string, color: Color3?)
	toastToken += 1
	local myToken = toastToken
	toastLabel.Text = msg
	toastLabel.TextColor3 = color or RetroTheme.Colors.Amber
	toastFrame.Visible = true

	local lower = string.lower(msg)
	if string.find(lower, "clamped") then
		SoundServiceController.Play2D("RelayClamp")
	elseif string.find(lower, "stabilized") or string.find(lower, "unlocked") or string.find(lower, "complete") then
		SoundServiceController.Play2D("UIConfirmBeep")
	end

	task.delay(3.5, function()
		if toastToken == myToken then
			toastFrame.Visible = false
		end
	end)
end

local function updateBalanceBeamVisuals(data: any)
	local tilt = tonumber(data.TiltAngle) or 0
	local ball = tonumber(data.BallPos) or 0
	local target = tonumber(data.TargetCenter) or 0
	local halfW = tonumber(data.TargetHalfWidth) or 0.22
	local progress = tonumber(data.Progress) or 0
	local cp = tonumber(data.Checkpoint) or 0
	local noiseSpike = data.NoiseSpike == true

	if cp > lastCheckpoint then
		SoundServiceController.Play2D("UIConfirmBeep", 0.85)
		lastCheckpoint = cp
	end

	local deg = tilt * 24
	beamPivot.Rotation = deg
	beamSafeZone.Position = UDim2.fromScale((target + 1) * 0.5, 0.5)
	beamSafeZone.Size = UDim2.fromScale(halfW, 1.8)
	beamBall.Position = UDim2.new((ball + 1) * 0.5, 0, 0, 2)
	beamBall.BackgroundColor3 = if noiseSpike then RetroTheme.Colors.Danger else RetroTheme.Colors.Amber

	if oscTelemetryLbl then
		oscTelemetryLbl.Text = string.format("TILT %+.1f deg | %s", deg, if progress >= 60 then "SURGE!" else "4.7 Hz")
		oscTelemetryLbl.TextColor3 = if progress >= 60 then RetroTheme.Colors.Danger else RetroTheme.Colors.Amber
	end

	oscProgFill.Size = UDim2.fromScale(math.clamp(progress / 100, 0, 1), 1)
	oscProgText.Text = string.format("STABILITY: %d%% | CHECKPOINT: %d%% | HOLD [A]/[D] OR PEDALS", math.floor(progress + 0.5), cp)
	oscWarnLbl.Visible = noiseSpike

	for i, led in ipairs(checkpointLeds) do
		local threshold = i * 25
		led.BackgroundColor3 = if cp >= threshold then RetroTheme.Colors.Success else Color3.fromRGB(42, 56, 52)
	end
end

function DiegeticTaskUI.Start()
	if started then
		return
	end
	started = true

	buildUI()

	local taskRemote = Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated)
	local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)

	taskRemote.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		local kind = data.Type

		if kind == "ObjectiveSync" then
			s1TurbinesDone = data.TurbinesDone or s1TurbinesDone
			s1TurbinesTotal = data.TurbinesTotal or s1TurbinesTotal
			s1RelaysDone = data.RelaysClamped or s1RelaysDone
			s1RelaysTotal = data.RelaysTotal or s1RelaysTotal
			s1BreakerDone = data.BreakerComplete == true
			reelsDone = data.ReelsCollected or reelsDone
			reelsTotal = data.ReelsTotal or reelsTotal
			refreshObjectiveChecklist()
		elseif kind == "Toast" then
			showToast(tostring(data.Message or ""), data.Color)
		elseif kind == "TurbineOpened" then
			activeTurbineId = tostring(data.TurbineId)
			lastCheckpoint = tonumber(data.Checkpoint) or 0
			oscTitle.Text = string.upper(activeTurbineId) .. " // BALANCE BEAM"
			RetroTheme.SetModalVisible(oscPanel, true)
			SoundServiceController.Play2D("UIButtonClick")
			updateBalanceBeamVisuals(data)
		elseif kind == "TurbineTick" then
			if activeTurbineId == tostring(data.TurbineId) then
				updateBalanceBeamVisuals(data)
			end
		elseif kind == "TurbineClosed" then
			activeTurbineId = nil
			heldLeft = false
			heldRight = false
			touchLeft = false
			touchRight = false
			lastSentDir = 0
			RetroTheme.SetModalVisible(oscPanel, false)
		elseif kind == "HandshakePrimed" then
			handshakeDuration = tonumber(data.Duration) or 2.5
			handshakeEndsAt = os.clock() + handshakeDuration
			local modeLabel = if data.IsSolo
				then string.format("SOLO CAPACITOR (%.1fs): SPRINT TO BREAKER B!", handshakeDuration)
				else string.format("BREAKER A PRIMED (%.1fs): THROW BREAKER B!", handshakeDuration)
			handshakeTitle.Text = modeLabel
			handshakeFrame.Visible = true
			SoundServiceController.SetLoopActive("BreakerPrimeWhine", true)
		elseif kind == "HandshakeResult" then
			handshakeEndsAt = 0
			handshakeFrame.Visible = false
			SoundServiceController.SetLoopActive("BreakerPrimeWhine", false)
			local col = if data.Success then RetroTheme.Colors.Success else RetroTheme.Colors.Danger
			showToast(tostring(data.Reason or ""), col)
		elseif kind == "CassettePlay" then
			SoundServiceController.Play2D("RadioChirp", 0.9)
			task.spawn(function()
				cassetteHeader.Text = string.format("%s // %s", string.upper(tostring(data.Title or "CASSETTE")), string.upper(tostring(data.Speaker or "LOG")))
				cassetteFrame.Visible = true
				for _, line in ipairs(data.Lines or {}) do
					cassetteBody.Text = `"{line.Text}"`
					task.wait(tonumber(line.Duration) or 3.0)
				end
				cassetteFrame.Visible = false
			end)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not activeTurbineId then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			actionRemote:FireServer({ Action = "TurbineAbort" })
			return
		end
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
			heldLeft = true
		elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
			heldRight = true
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
			heldLeft = false
		elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
			heldRight = false
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if now - lastSectorCheck >= 0.45 then
			lastSectorCheck = now
			refreshObjectiveChecklist()
		end

		if activeTurbineId then
			local leftOn = heldLeft or touchLeft
			local rightOn = heldRight or touchRight
			local dir = (if rightOn then 1 else 0) - (if leftOn then 1 else 0)

			btnTiltLeft.BackgroundColor3 = if leftOn then RetroTheme.Colors.SlotActive else RetroTheme.Colors.SlotBg
			btnTiltRight.BackgroundColor3 = if rightOn then RetroTheme.Colors.SlotActive else RetroTheme.Colors.SlotBg

			if dir ~= lastSentDir then
				lastSentDir = dir
				actionRemote:FireServer({
					Action = "TurbineInput",
					TurbineId = activeTurbineId,
					Dir = dir,
				})
			end
		end

		if handshakeEndsAt > 0 then
			local rem = handshakeEndsAt - now
			if rem <= 0 then
				handshakeEndsAt = 0
				handshakeFrame.Visible = false
				SoundServiceController.SetLoopActive("BreakerPrimeWhine", false)
			else
				handshakeFill.Size = UDim2.fromScale(math.clamp(rem / handshakeDuration, 0, 1), 1)
			end
		end
	end)
end

return DiegeticTaskUI

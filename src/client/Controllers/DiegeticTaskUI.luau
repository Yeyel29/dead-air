--!strict
-- Client-side Diegetic Panic Task UI (M1.2):
-- - Top-Left Sector 1 Objective Checklist (clear of Roblox topbar & PlayerList)
-- - Family A: 1970s Horizontal Heavy-Tilt Balance Beam CRT Oscilloscope (PC A/D or Left/Right + Mobile Left/Right tilt pedals)
-- - Family B: 2.5s Cross-Room Breaker Handshake / 3.8s Solo Capacitor countdown banner
-- - Cassette Log #1 subtitle strip & status toasts

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local DiegeticTaskUI = {}

local localPlayer = Players.LocalPlayer
local started = false

local screenGui: ScreenGui
local objTurbinesLbl: TextLabel
local objRelaysLbl: TextLabel
local objBreakerLbl: TextLabel
local objReelLbl: TextLabel

-- Horizontal Heavy-Tilt Balance Beam CRT UI
local oscPanel: Frame
local oscTitle: TextLabel
local oscTelemetryLbl: TextLabel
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

-- Handshake Banner UI
local handshakeFrame: Frame
local handshakeTitle: TextLabel
local handshakeFill: Frame
local handshakeEndsAt = 0
local handshakeDuration = 2.5

-- Toast & Cassette Subtitle UI
local toastLabel: TextLabel
local cassetteFrame: Frame
local cassetteHeader: TextLabel
local cassetteBody: TextLabel

local function makeCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Parent = parent
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DeadAir_TaskUI"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	-- 1. Top-Left Sector 1 Objective Checklist (positioned cleanly below Roblox topbar, zero PlayerList overlap!)
	local objPanel = Instance.new("Frame")
	objPanel.AnchorPoint = Vector2.new(0, 0)
	objPanel.Position = UDim2.new(0, 18, 0, 62)
	objPanel.Size = UDim2.fromOffset(275, 118)
	objPanel.BackgroundColor3 = Color3.fromRGB(11, 17, 16)
	objPanel.BackgroundTransparency = 0.18
	objPanel.Parent = screenGui
	makeCorner(objPanel, 4)
	makeStroke(objPanel, Color3.fromRGB(64, 108, 98), 1.5)

	local header = Instance.new("TextLabel")
	header.Position = UDim2.fromOffset(10, 6)
	header.Size = UDim2.new(1, -20, 0, 18)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.Code
	header.TextSize = 12
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextColor3 = Color3.fromRGB(245, 175, 65)
	header.Text = "SECTOR 1 // HYDRO-ELECTRIC INTAKE"
	header.Parent = objPanel

	local function makeObjRow(y: number, text: string): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(10, y)
		lbl.Size = UDim2.new(1, -20, 0, 18)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.Code
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = Color3.fromRGB(190, 212, 205)
		lbl.Text = text
		lbl.Parent = objPanel
		return lbl
	end

	objTurbinesLbl = makeObjRow(28, "[ ] Stabilize Hydro-Turbines (0/2)")
	objRelaysLbl = makeObjRow(48, "[ ] Clamp Surge Relays (0/2)")
	objBreakerLbl = makeObjRow(68, "[ ] Breaker Handshake -> Airlock 1-2")
	objReelLbl = makeObjRow(90, "[ ] Optional: Telemetry Reel (0/1)")
	objReelLbl.TextColor3 = Color3.fromRGB(130, 170, 162)

	-- 2. Family A: 1970s Horizontal Heavy-Tilt Balance Beam CRT Console
	oscPanel = Instance.new("Frame")
	oscPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	oscPanel.Position = UDim2.fromScale(0.5, 0.52)
	oscPanel.Size = UDim2.fromOffset(470, 306)
	oscPanel.BackgroundColor3 = Color3.fromRGB(14, 19, 18)
	oscPanel.BackgroundTransparency = 0.04
	oscPanel.Visible = false
	oscPanel.Parent = screenGui
	makeCorner(oscPanel, 8)
	makeStroke(oscPanel, Color3.fromRGB(78, 132, 118), 2)

	-- Header bar
	oscTitle = Instance.new("TextLabel")
	oscTitle.Position = UDim2.fromOffset(16, 10)
	oscTitle.Size = UDim2.new(0.62, 0, 0, 22)
	oscTitle.BackgroundTransparency = 1
	oscTitle.Font = Enum.Font.Code
	oscTitle.TextSize = 15
	oscTitle.TextXAlignment = Enum.TextXAlignment.Left
	oscTitle.TextColor3 = Color3.fromRGB(125, 240, 195)
	oscTitle.Text = "HYDRO-TURBINE // PRESSURE BALANCE"
	oscTitle.Parent = oscPanel

	oscTelemetryLbl = Instance.new("TextLabel")
	oscTelemetryLbl.Position = UDim2.new(0.62, 0, 0, 10)
	oscTelemetryLbl.Size = UDim2.new(0.38, -16, 0, 22)
	oscTelemetryLbl.BackgroundTransparency = 1
	oscTelemetryLbl.Font = Enum.Font.Code
	oscTelemetryLbl.TextSize = 12
	oscTelemetryLbl.TextXAlignment = Enum.TextXAlignment.Right
	oscTelemetryLbl.TextColor3 = Color3.fromRGB(245, 185, 70)
	oscTelemetryLbl.Text = "TILT: 0.0° | 4.7 Hz"
	oscTelemetryLbl.Parent = oscPanel

	-- Recessed CRT Viewport Screen
	local crtScreen = Instance.new("Frame")
	crtScreen.Position = UDim2.fromOffset(16, 38)
	crtScreen.Size = UDim2.new(1, -32, 0, 134)
	crtScreen.BackgroundColor3 = Color3.fromRGB(7, 15, 13)
	crtScreen.ClipsDescendants = true
	crtScreen.Parent = oscPanel
	makeCorner(crtScreen, 5)
	makeStroke(crtScreen, Color3.fromRGB(48, 92, 80), 1.5)

	-- Subtle phosphor CRT gridlines
	for i = 1, 5 do
		local vLine = Instance.new("Frame")
		vLine.Position = UDim2.fromScale(i / 6, 0)
		vLine.Size = UDim2.new(0, 1, 1, 0)
		vLine.BackgroundColor3 = Color3.fromRGB(42, 95, 78)
		vLine.BackgroundTransparency = 0.78
		vLine.BorderSizePixel = 0
		vLine.Parent = crtScreen
	end
	for i = 1, 3 do
		local hLine = Instance.new("Frame")
		hLine.Position = UDim2.fromScale(0, i / 4)
		hLine.Size = UDim2.new(1, 0, 0, 1)
		hLine.BackgroundColor3 = Color3.fromRGB(42, 95, 78)
		hLine.BackgroundTransparency = 0.78
		hLine.BorderSizePixel = 0
		hLine.Parent = crtScreen
	end

	-- Center fulcrum triangle/post under the beam
	local fulcrum = Instance.new("Frame")
	fulcrum.AnchorPoint = Vector2.new(0.5, 0)
	fulcrum.Position = UDim2.new(0.5, 0, 0.56, 4)
	fulcrum.Size = UDim2.fromOffset(14, 48)
	fulcrum.BackgroundColor3 = Color3.fromRGB(46, 68, 62)
	fulcrum.BorderSizePixel = 0
	fulcrum.Parent = crtScreen
	makeCorner(fulcrum, 2)

	local fulcrumPin = Instance.new("Frame")
	fulcrumPin.AnchorPoint = Vector2.new(0.5, 0.5)
	fulcrumPin.Position = UDim2.fromScale(0.5, 0.56)
	fulcrumPin.Size = UDim2.fromOffset(14, 14)
	fulcrumPin.BackgroundColor3 = Color3.fromRGB(235, 175, 65)
	fulcrumPin.ZIndex = 5
	fulcrumPin.Parent = crtScreen
	makeCorner(fulcrumPin, 7)

	-- Rotating Horizontal Balance Beam
	beamPivot = Instance.new("Frame")
	beamPivot.AnchorPoint = Vector2.new(0.5, 0.5)
	beamPivot.Position = UDim2.fromScale(0.5, 0.56)
	beamPivot.Size = UDim2.fromOffset(360, 14)
	beamPivot.BackgroundColor3 = Color3.fromRGB(58, 82, 76)
	beamPivot.ZIndex = 2
	beamPivot.Parent = crtScreen
	makeCorner(beamPivot, 4)
	makeStroke(beamPivot, Color3.fromRGB(110, 170, 152), 1.2)

	-- Drifting Phosphor Green Safe-Zone Bracket mounted on the beam
	beamSafeZone = Instance.new("Frame")
	beamSafeZone.AnchorPoint = Vector2.new(0.5, 0.5)
	beamSafeZone.Position = UDim2.fromScale(0.5, 0.5)
	beamSafeZone.Size = UDim2.fromScale(0.22, 1.8)
	beamSafeZone.BackgroundColor3 = Color3.fromRGB(55, 225, 155)
	beamSafeZone.BackgroundTransparency = 0.55
	beamSafeZone.ZIndex = 3
	beamSafeZone.Parent = beamPivot
	makeCorner(beamSafeZone, 3)
	makeStroke(beamSafeZone, Color3.fromRGB(115, 255, 195), 1.5)

	-- Heavy Rolling Amber Counterweight Ball riding atop the beam
	beamBall = Instance.new("Frame")
	beamBall.AnchorPoint = Vector2.new(0.5, 1)
	beamBall.Position = UDim2.new(0.5, 0, 0, 2)
	beamBall.Size = UDim2.fromOffset(22, 22)
	beamBall.BackgroundColor3 = Color3.fromRGB(255, 195, 55)
	beamBall.ZIndex = 4
	beamBall.Parent = beamPivot
	makeCorner(beamBall, 11)
	makeStroke(beamBall, Color3.fromRGB(255, 240, 180), 2)

	-- Noise Spike Warning inside CRT top
	oscWarnLbl = Instance.new("TextLabel")
	oscWarnLbl.Position = UDim2.fromOffset(8, 6)
	oscWarnLbl.Size = UDim2.new(1, -16, 0, 18)
	oscWarnLbl.BackgroundTransparency = 1
	oscWarnLbl.Font = Enum.Font.Code
	oscWarnLbl.TextSize = 12
	oscWarnLbl.TextColor3 = Color3.fromRGB(255, 90, 68)
	oscWarnLbl.Text = "!! HARMONIC DRIFT — NOISE SPIKE (+50 STUDS) !!"
	oscWarnLbl.Visible = false
	oscWarnLbl.ZIndex = 6
	oscWarnLbl.Parent = crtScreen

	-- Stability Progress Bar + 25% / 50% / 75% Checkpoint LEDs
	local progBg = Instance.new("Frame")
	progBg.Position = UDim2.fromOffset(16, 182)
	progBg.Size = UDim2.new(1, -32, 0, 16)
	progBg.BackgroundColor3 = Color3.fromRGB(20, 28, 26)
	progBg.Parent = oscPanel
	makeCorner(progBg, 3)

	oscProgFill = Instance.new("Frame")
	oscProgFill.Size = UDim2.fromScale(0, 1)
	oscProgFill.BackgroundColor3 = Color3.fromRGB(85, 235, 165)
	oscProgFill.BorderSizePixel = 0
	oscProgFill.Parent = progBg

	checkpointLeds = {}
	for i, frac in ipairs({ 0.25, 0.5, 0.75 }) do
		local tick = Instance.new("Frame")
		tick.Position = UDim2.fromScale(frac, 0)
		tick.Size = UDim2.new(0, 2, 1, 0)
		tick.BackgroundColor3 = Color3.fromRGB(230, 245, 238)
		tick.BackgroundTransparency = 0.4
		tick.BorderSizePixel = 0
		tick.ZIndex = 3
		tick.Parent = progBg

		local led = Instance.new("Frame")
		led.AnchorPoint = Vector2.new(0.5, 0)
		led.Position = UDim2.new(frac, 0, 1, 3)
		led.Size = UDim2.fromOffset(8, 8)
		led.BackgroundColor3 = Color3.fromRGB(45, 58, 54)
		led.Parent = progBg
		makeCorner(led, 4)
		checkpointLeds[i] = led
	end

	oscProgText = Instance.new("TextLabel")
	oscProgText.Position = UDim2.fromOffset(16, 209)
	oscProgText.Size = UDim2.new(1, -32, 0, 16)
	oscProgText.BackgroundTransparency = 1
	oscProgText.Font = Enum.Font.Code
	oscProgText.TextSize = 11
	oscProgText.TextColor3 = Color3.fromRGB(185, 212, 204)
	oscProgText.Text = "STABILITY: 0% | CHECKPOINT: 0% | HOLD [A]/[D] OR PEDALS"
	oscProgText.Parent = oscPanel

	-- Tactile Industrial Tilt Rocker Pedals (Works on BOTH Mobile Touch & PC Click, lights up with A/D!)
	btnTiltLeft = Instance.new("TextButton")
	btnTiltLeft.Position = UDim2.fromOffset(16, 230)
	btnTiltLeft.Size = UDim2.new(0.48, -16, 0, 38)
	btnTiltLeft.BackgroundColor3 = Color3.fromRGB(24, 38, 35)
	btnTiltLeft.Font = Enum.Font.Code
	btnTiltLeft.TextSize = 13
	btnTiltLeft.TextColor3 = Color3.fromRGB(215, 240, 232)
	btnTiltLeft.Text = "<< TILT LEFT [A]"
	btnTiltLeft.AutoButtonColor = false
	btnTiltLeft.Parent = oscPanel
	makeCorner(btnTiltLeft, 4)
	makeStroke(btnTiltLeft, Color3.fromRGB(85, 145, 130), 1.5)

	btnTiltRight = Instance.new("TextButton")
	btnTiltRight.Position = UDim2.new(0.52, 0, 0, 230)
	btnTiltRight.Size = UDim2.new(0.48, -16, 0, 38)
	btnTiltRight.BackgroundColor3 = Color3.fromRGB(24, 38, 35)
	btnTiltRight.Font = Enum.Font.Code
	btnTiltRight.TextSize = 13
	btnTiltRight.TextColor3 = Color3.fromRGB(215, 240, 232)
	btnTiltRight.Text = "[D] TILT RIGHT >>"
	btnTiltRight.AutoButtonColor = false
	btnTiltRight.Parent = oscPanel
	makeCorner(btnTiltRight, 4)
	makeStroke(btnTiltRight, Color3.fromRGB(85, 145, 130), 1.5)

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
	abortBtn.Position = UDim2.fromOffset(16, 274)
	abortBtn.Size = UDim2.new(1, -32, 0, 24)
	abortBtn.BackgroundColor3 = Color3.fromRGB(64, 24, 22)
	abortBtn.Font = Enum.Font.Code
	abortBtn.TextSize = 11
	abortBtn.TextColor3 = Color3.fromRGB(255, 215, 210)
	abortBtn.Text = "[ESC] ABORT & FLEE (SAVES 25% CHECKPOINTS)"
	abortBtn.Parent = oscPanel
	makeCorner(abortBtn, 3)

	abortBtn.MouseButton1Click:Connect(function()
		if activeTurbineId then
			Remotes.GetEvent(Remotes.EventNames.TaskActionRequested):FireServer({ Action = "TurbineAbort" })
		end
	end)

	-- 3. Top-Center Breaker Handshake Countdown Banner
	handshakeFrame = Instance.new("Frame")
	handshakeFrame.AnchorPoint = Vector2.new(0.5, 0)
	handshakeFrame.Position = UDim2.new(0.5, 0, 0, 18)
	handshakeFrame.Size = UDim2.fromOffset(410, 52)
	handshakeFrame.BackgroundColor3 = Color3.fromRGB(28, 20, 10)
	handshakeFrame.BackgroundTransparency = 0.12
	handshakeFrame.Visible = false
	handshakeFrame.Parent = screenGui
	makeCorner(handshakeFrame, 5)
	makeStroke(handshakeFrame, Color3.fromRGB(255, 175, 45), 2)

	handshakeTitle = Instance.new("TextLabel")
	handshakeTitle.Position = UDim2.fromOffset(10, 6)
	handshakeTitle.Size = UDim2.new(1, -20, 0, 20)
	handshakeTitle.BackgroundTransparency = 1
	handshakeTitle.Font = Enum.Font.Code
	handshakeTitle.TextSize = 13
	handshakeTitle.TextColor3 = Color3.fromRGB(255, 205, 95)
	handshakeTitle.Text = "BREAKER A PRIMED — THROW BREAKER B!"
	handshakeTitle.Parent = handshakeFrame

	local hsBg = Instance.new("Frame")
	hsBg.Position = UDim2.fromOffset(10, 30)
	hsBg.Size = UDim2.new(1, -20, 0, 12)
	hsBg.BackgroundColor3 = Color3.fromRGB(45, 32, 16)
	hsBg.Parent = handshakeFrame

	handshakeFill = Instance.new("Frame")
	handshakeFill.Size = UDim2.fromScale(1, 1)
	handshakeFill.BackgroundColor3 = Color3.fromRGB(255, 175, 45)
	handshakeFill.BorderSizePixel = 0
	handshakeFill.Parent = hsBg

	-- 4. Toast Banner (Top-Center below Handshake)
	toastLabel = Instance.new("TextLabel")
	toastLabel.AnchorPoint = Vector2.new(0.5, 0)
	toastLabel.Position = UDim2.new(0.5, 0, 0, 80)
	toastLabel.Size = UDim2.fromOffset(500, 30)
	toastLabel.BackgroundColor3 = Color3.fromRGB(12, 16, 16)
	toastLabel.BackgroundTransparency = 0.22
	toastLabel.Font = Enum.Font.Code
	toastLabel.TextSize = 13
	toastLabel.TextColor3 = Color3.fromRGB(245, 185, 65)
	toastLabel.Text = ""
	toastLabel.Visible = false
	toastLabel.Parent = screenGui
	makeCorner(toastLabel, 4)

	-- 5. Cassette Log Subtitle Strip (Bottom-Center)
	cassetteFrame = Instance.new("Frame")
	cassetteFrame.AnchorPoint = Vector2.new(0.5, 1)
	cassetteFrame.Position = UDim2.new(0.5, 0, 1, -24)
	cassetteFrame.Size = UDim2.fromOffset(520, 68)
	cassetteFrame.BackgroundColor3 = Color3.fromRGB(10, 14, 14)
	cassetteFrame.BackgroundTransparency = 0.15
	cassetteFrame.Visible = false
	cassetteFrame.Parent = screenGui
	makeCorner(cassetteFrame, 5)
	makeStroke(cassetteFrame, Color3.fromRGB(215, 160, 75), 1.5)

	cassetteHeader = Instance.new("TextLabel")
	cassetteHeader.Position = UDim2.fromOffset(12, 6)
	cassetteHeader.Size = UDim2.new(1, -24, 0, 16)
	cassetteHeader.BackgroundTransparency = 1
	cassetteHeader.Font = Enum.Font.Code
	cassetteHeader.TextSize = 11
	cassetteHeader.TextXAlignment = Enum.TextXAlignment.Left
	cassetteHeader.TextColor3 = Color3.fromRGB(245, 180, 75)
	cassetteHeader.Text = ""
	cassetteHeader.Parent = cassetteFrame

	cassetteBody = Instance.new("TextLabel")
	cassetteBody.Position = UDim2.fromOffset(12, 24)
	cassetteBody.Size = UDim2.new(1, -24, 0, 38)
	cassetteBody.BackgroundTransparency = 1
	cassetteBody.Font = Enum.Font.Code
	cassetteBody.TextSize = 14
	cassetteBody.TextWrapped = true
	cassetteBody.TextXAlignment = Enum.TextXAlignment.Left
	cassetteBody.TextColor3 = Color3.fromRGB(230, 240, 232)
	cassetteBody.Text = ""
	cassetteBody.Parent = cassetteFrame
end

local toastToken = 0
local function showToast(msg: string, color: Color3?)
	toastToken += 1
	local myToken = toastToken
	toastLabel.Text = "  " .. msg .. "  "
	toastLabel.TextColor3 = color or Color3.fromRGB(245, 185, 65)
	toastLabel.Visible = true
	task.delay(3.5, function()
		if toastToken == myToken then
			toastLabel.Visible = false
		end
	end)
end

local function updateBalanceBeamVisuals(data: any)
	local tilt = tonumber(data.TiltAngle) or 0 -- -1..+1
	local ball = tonumber(data.BallPos) or 0 -- -1..+1
	local target = tonumber(data.TargetCenter) or 0 -- -1..+1
	local halfW = tonumber(data.TargetHalfWidth) or 0.22
	local progress = tonumber(data.Progress) or 0
	local cp = tonumber(data.Checkpoint) or 0
	local noiseSpike = data.NoiseSpike == true

	local deg = tilt * 24
	beamPivot.Rotation = deg
	beamSafeZone.Position = UDim2.fromScale((target + 1) * 0.5, 0.5)
	beamSafeZone.Size = UDim2.fromScale(halfW, 1.8)
	beamBall.Position = UDim2.new((ball + 1) * 0.5, 0, 0, 2)
	beamBall.BackgroundColor3 = if noiseSpike then Color3.fromRGB(255, 82, 62) else Color3.fromRGB(255, 198, 58)

	oscTelemetryLbl.Text = string.format("TILT: %+.1f° | %s", deg, if progress >= 60 then "SURGE!" else "4.7 Hz")
	oscTelemetryLbl.TextColor3 = if progress >= 60 then Color3.fromRGB(255, 120, 75) else Color3.fromRGB(245, 185, 70)

	oscProgFill.Size = UDim2.fromScale(math.clamp(progress / 100, 0, 1), 1)
	oscProgText.Text = string.format("STABILITY: %d%% | CHECKPOINT: %d%% | HOLD [A]/[D] OR PEDALS", math.floor(progress + 0.5), cp)
	oscWarnLbl.Visible = noiseSpike

	for i, led in ipairs(checkpointLeds) do
		local threshold = i * 25
		led.BackgroundColor3 = if cp >= threshold then Color3.fromRGB(85, 240, 165) else Color3.fromRGB(45, 58, 54)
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
			local tDone, tTot = data.TurbinesDone or 0, data.TurbinesTotal or 2
			local rDone, rTot = data.RelaysClamped or 0, data.RelaysTotal or 2
			local bDone = data.BreakerComplete == true
			local reelDone, reelTot = data.ReelsCollected or 0, data.ReelsTotal or 1

			objTurbinesLbl.Text = string.format("[%s] Stabilize Hydro-Turbines (%d/%d)", if tDone >= tTot then "X" else " ", tDone, tTot)
			objTurbinesLbl.TextColor3 = if tDone >= tTot then Color3.fromRGB(95, 240, 175) else Color3.fromRGB(190, 212, 205)

			objRelaysLbl.Text = string.format("[%s] Clamp Surge Relays (%d/%d)", if rDone >= rTot then "X" else " ", rDone, rTot)
			objRelaysLbl.TextColor3 = if rDone >= rTot then Color3.fromRGB(95, 240, 175) else Color3.fromRGB(190, 212, 205)

			objBreakerLbl.Text = string.format("[%s] Breaker Handshake -> Airlock 1-2", if bDone then "X" else " ")
			objBreakerLbl.TextColor3 = if bDone then Color3.fromRGB(95, 240, 175) else Color3.fromRGB(190, 212, 205)

			objReelLbl.Text = string.format("[%s] Optional: Telemetry Reel (%d/%d)", if reelDone >= reelTot then "X" else " ", reelDone, reelTot)
		elseif kind == "Toast" then
			showToast(tostring(data.Message or ""), data.Color)
		elseif kind == "TurbineOpened" then
			activeTurbineId = tostring(data.TurbineId)
			oscTitle.Text = string.upper(activeTurbineId) .. " // BALANCE BEAM"
			oscPanel.Visible = true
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
			oscPanel.Visible = false
		elseif kind == "HandshakePrimed" then
			handshakeDuration = tonumber(data.Duration) or 2.5
			handshakeEndsAt = os.clock() + handshakeDuration
			local modeLabel = if data.IsSolo
				then string.format("SOLO CAPACITOR (%.1fs) — SPRINT TO BREAKER B!", handshakeDuration)
				else string.format("BREAKER A PRIMED (%.1fs) — THROW BREAKER B!", handshakeDuration)
			handshakeTitle.Text = modeLabel
			handshakeFrame.Visible = true
		elseif kind == "HandshakeResult" then
			handshakeEndsAt = 0
			handshakeFrame.Visible = false
			local col = if data.Success then Color3.fromRGB(95, 240, 175) else Color3.fromRGB(255, 85, 65)
			showToast(tostring(data.Reason or ""), col)
		elseif kind == "CassettePlay" then
			task.spawn(function()
				cassetteHeader.Text = string.format("%s  //  %s", tostring(data.Title or ""), tostring(data.Speaker or ""))
				cassetteFrame.Visible = true
				for _, line in ipairs(data.Lines or {}) do
					cassetteBody.Text = `"{line.Text}"`
					task.wait(tonumber(line.Duration) or 3.0)
				end
				cassetteFrame.Visible = false
			end)
		end
	end)

	-- PC/Console horizontal controls (A/D or Left/Right; Esc/B to abort)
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
		if activeTurbineId then
			local leftOn = heldLeft or touchLeft
			local rightOn = heldRight or touchRight
			local dir = (if rightOn then 1 else 0) - (if leftOn then 1 else 0)

			-- Live tactile pedal highlight
			btnTiltLeft.BackgroundColor3 = if leftOn then Color3.fromRGB(58, 128, 108) else Color3.fromRGB(24, 38, 35)
			btnTiltRight.BackgroundColor3 = if rightOn then Color3.fromRGB(58, 128, 108) else Color3.fromRGB(24, 38, 35)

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
			local rem = handshakeEndsAt - os.clock()
			if rem <= 0 then
				handshakeEndsAt = 0
				handshakeFrame.Visible = false
			else
				handshakeFill.Size = UDim2.fromScale(math.clamp(rem / handshakeDuration, 0, 1), 1)
			end
		end
	end)
end

return DiegeticTaskUI

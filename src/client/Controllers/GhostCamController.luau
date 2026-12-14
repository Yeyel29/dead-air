--!strict
-- Client-side Downed Bleed-Out, Solo Self-Defib, Entity Alert & Signal Ghost CCTV Controller (M1.3):
-- - Downed: 25s bleed-out bar + Solo [HOLD E / BUTTON] 2.0s Emergency Surge Self-Defib
-- - Signal Ghost: Cycles static Sector 1 CCTV cameras ([A]/[D] or buttons) + 1-word radio pings every 6.0s
-- - EntityAlert: Displays Line-Eater 15s Blackout & Signal Lost banners

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EntityTuning = require(Shared.Config.EntityTuning)
local Remotes = require(Shared.Net.Remotes)

local GhostCamController = {}

local localPlayer = Players.LocalPlayer
local started = false

local myStatus = "Alive"
local bleedoutEndsAt = 0
local bleedoutTotal = EntityTuning.Health.BleedoutSeconds
local selfDefibAvailable = false
local holdingDefib = false
local defibProgress = 0

local ghostCameras: { BasePart } = {}
local currentCamIndex = 1
local ghostPingCooldownEndsAt = 0

-- UI refs
local downedVignette: Frame
local surgeFlash: Frame
local downedCC: ColorCorrectionEffect
local downedFrame: Frame
local bleedFill: Frame
local bleedText: TextLabel
local defibBtn: TextButton
local defibFill: Frame

local ghostFrame: Frame
local ghostCamLabel: TextLabel
local ghostPingStatus: TextLabel
local pingBanner: TextLabel
local alertBanner: TextLabel

local function collectCameras()
	ghostCameras = {}
	for _, inst in ipairs(CollectionService:GetTagged("SectorCCTV")) do
		if inst:IsA("BasePart") then
			table.insert(ghostCameras, inst)
		end
	end
	table.sort(ghostCameras, function(a, b)
		return a.Name < b.Name
	end)
end

local function applyGhostCamera()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if myStatus ~= "SignalGhost" then
		cam.CameraType = Enum.CameraType.Custom
		return
	end
	if #ghostCameras == 0 then
		collectCameras()
	end
	if #ghostCameras == 0 then
		return
	end
	currentCamIndex = ((currentCamIndex - 1) % #ghostCameras) + 1
	local target = ghostCameras[currentCamIndex]
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = target.CFrame
	ghostCamLabel.Text = string.format("SIGNAL GHOST CCTV // %s (%d/%d)", tostring(target:GetAttribute("CamLabel") or target.Name), currentCamIndex, #ghostCameras)
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeadAir_StatusAndGhostUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = playerGui

	-- Bleed-out crimson ColorCorrection + pulsing border vignette
	local existingCC = Lighting:FindFirstChild("DeadAir_DownedCC")
	if existingCC and existingCC:IsA("ColorCorrectionEffect") then
		downedCC = existingCC
	else
		downedCC = Instance.new("ColorCorrectionEffect")
		downedCC.Name = "DeadAir_DownedCC"
		downedCC.Saturation = -0.65
		downedCC.Contrast = 0.25
		downedCC.Brightness = -0.12
		downedCC.TintColor = Color3.fromRGB(255, 130, 120)
		downedCC.Enabled = false
		downedCC.Parent = Lighting
	end

	downedVignette = Instance.new("Frame")
	downedVignette.Name = "DownedVignette"
	downedVignette.Size = UDim2.fromScale(1, 1)
	downedVignette.BackgroundColor3 = Color3.fromRGB(145, 10, 10)
	downedVignette.BackgroundTransparency = 1
	downedVignette.ZIndex = 1
	downedVignette.Visible = false
	downedVignette.Parent = gui

	local vigStroke = Instance.new("UIStroke")
	vigStroke.Color = Color3.fromRGB(190, 12, 12)
	vigStroke.Thickness = 26
	vigStroke.Transparency = 0.25
	vigStroke.Parent = downedVignette

	surgeFlash = Instance.new("Frame")
	surgeFlash.Name = "SurgeFlash"
	surgeFlash.Size = UDim2.fromScale(1, 1)
	surgeFlash.BackgroundColor3 = Color3.fromRGB(120, 245, 225)
	surgeFlash.BackgroundTransparency = 1
	surgeFlash.ZIndex = 10
	surgeFlash.Parent = gui

	-- 1. Downed Overlay (Bottom-Center)
	downedFrame = Instance.new("Frame")
	downedFrame.AnchorPoint = Vector2.new(0.5, 1)
	downedFrame.Position = UDim2.new(0.5, 0, 1, -110)
	downedFrame.Size = UDim2.fromOffset(390, 108)
	downedFrame.BackgroundColor3 = Color3.fromRGB(28, 10, 10)
	downedFrame.BackgroundTransparency = 0.1
	downedFrame.Visible = false
	downedFrame.Parent = gui

	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(0, 6)
	dc.Parent = downedFrame
	local ds = Instance.new("UIStroke")
	ds.Color = Color3.fromRGB(255, 85, 65)
	ds.Thickness = 2
	ds.Parent = downedFrame

	bleedText = Instance.new("TextLabel")
	bleedText.Position = UDim2.fromOffset(12, 8)
	bleedText.Size = UDim2.new(1, -24, 0, 20)
	bleedText.BackgroundTransparency = 1
	bleedText.Font = Enum.Font.Code
	bleedText.TextSize = 14
	bleedText.TextColor3 = Color3.fromRGB(255, 120, 100)
	bleedText.Text = "DOWNED — BLEEDING OUT (25.0s)"
	bleedText.Parent = downedFrame

	local bleedBg = Instance.new("Frame")
	bleedBg.Position = UDim2.fromOffset(12, 32)
	bleedBg.Size = UDim2.new(1, -24, 0, 12)
	bleedBg.BackgroundColor3 = Color3.fromRGB(48, 18, 18)
	bleedBg.Parent = downedFrame

	bleedFill = Instance.new("Frame")
	bleedFill.Size = UDim2.fromScale(1, 1)
	bleedFill.BackgroundColor3 = Color3.fromRGB(255, 80, 60)
	bleedFill.BorderSizePixel = 0
	bleedFill.Parent = bleedBg

	defibBtn = Instance.new("TextButton")
	defibBtn.Position = UDim2.fromOffset(12, 54)
	defibBtn.Size = UDim2.new(1, -24, 0, 42)
	defibBtn.BackgroundColor3 = Color3.fromRGB(46, 36, 16)
	defibBtn.Font = Enum.Font.Code
	defibBtn.TextSize = 13
	defibBtn.TextColor3 = Color3.fromRGB(255, 215, 105)
	defibBtn.Text = "HOLD [E] OR PRESS HERE: EMERGENCY SURGE SELF-DEFIB (2.0s)"
	defibBtn.AutoButtonColor = false
	defibBtn.Parent = downedFrame

	defibFill = Instance.new("Frame")
	defibFill.Size = UDim2.fromScale(0, 1)
	defibFill.BackgroundColor3 = Color3.fromRGB(95, 235, 175)
	defibFill.BackgroundTransparency = 0.55
	defibFill.BorderSizePixel = 0
	defibFill.Parent = defibBtn

	defibBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			holdingDefib = true
		end
	end)
	defibBtn.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			holdingDefib = false
		end
	end)

	-- 2. Signal Ghost CCTV Overlay (Bottom-Center)
	ghostFrame = Instance.new("Frame")
	ghostFrame.AnchorPoint = Vector2.new(0.5, 1)
	ghostFrame.Position = UDim2.new(0.5, 0, 1, -24)
	ghostFrame.Size = UDim2.fromOffset(470, 114)
	ghostFrame.BackgroundColor3 = Color3.fromRGB(10, 16, 18)
	ghostFrame.BackgroundTransparency = 0.1
	ghostFrame.Visible = false
	ghostFrame.Parent = gui

	local gc = Instance.new("UICorner")
	gc.CornerRadius = UDim.new(0, 6)
	gc.Parent = ghostFrame
	local gs = Instance.new("UIStroke")
	gs.Color = Color3.fromRGB(120, 215, 225)
	gs.Thickness = 1.8
	gs.Parent = ghostFrame

	ghostCamLabel = Instance.new("TextLabel")
	ghostCamLabel.Position = UDim2.fromOffset(12, 8)
	ghostCamLabel.Size = UDim2.new(1, -24, 0, 20)
	ghostCamLabel.BackgroundTransparency = 1
	ghostCamLabel.Font = Enum.Font.Code
	ghostCamLabel.TextSize = 13
	ghostCamLabel.TextColor3 = Color3.fromRGB(130, 230, 240)
	ghostCamLabel.Text = "SIGNAL GHOST CCTV // CAM 1"
	ghostCamLabel.Parent = ghostFrame

	local prevBtn = Instance.new("TextButton")
	prevBtn.Position = UDim2.fromOffset(12, 34)
	prevBtn.Size = UDim2.fromOffset(105, 28)
	prevBtn.BackgroundColor3 = Color3.fromRGB(22, 34, 38)
	prevBtn.Font = Enum.Font.Code
	prevBtn.TextSize = 12
	prevBtn.TextColor3 = Color3.fromRGB(215, 235, 240)
	prevBtn.Text = "< [A] PREV"
	prevBtn.Parent = ghostFrame
	prevBtn.MouseButton1Click:Connect(function()
		currentCamIndex -= 1
		applyGhostCamera()
	end)

	local nextBtn = Instance.new("TextButton")
	nextBtn.Position = UDim2.new(1, -117, 0, 34)
	nextBtn.Size = UDim2.fromOffset(105, 28)
	nextBtn.BackgroundColor3 = Color3.fromRGB(22, 34, 38)
	nextBtn.Font = Enum.Font.Code
	nextBtn.TextSize = 12
	nextBtn.TextColor3 = Color3.fromRGB(215, 235, 240)
	nextBtn.Text = "NEXT [D] >"
	nextBtn.Parent = ghostFrame
	nextBtn.MouseButton1Click:Connect(function()
		currentCamIndex += 1
		applyGhostCamera()
	end)

	ghostPingStatus = Instance.new("TextLabel")
	ghostPingStatus.Position = UDim2.fromOffset(122, 34)
	ghostPingStatus.Size = UDim2.new(1, -244, 0, 28)
	ghostPingStatus.BackgroundTransparency = 1
	ghostPingStatus.Font = Enum.Font.Code
	ghostPingStatus.TextSize = 11
	ghostPingStatus.TextColor3 = Color3.fromRGB(245, 190, 75)
	ghostPingStatus.Text = "1-WORD RADIO PING READY"
	ghostPingStatus.Parent = ghostFrame

	-- 4 one-word radio ping buttons ("LEFT", "FAKE", "POWER", "RUN")
	local ghostPingRemote = Remotes.GetEvent(Remotes.EventNames.GhostPingRequested)
	for i, word in ipairs(EntityTuning.SignalGhost.PingWords) do
		local wBtn = Instance.new("TextButton")
		wBtn.Position = UDim2.new((i - 1) * 0.25, 10, 0, 72)
		wBtn.Size = UDim2.new(0.25, -16, 0, 32)
		wBtn.BackgroundColor3 = Color3.fromRGB(30, 44, 48)
		wBtn.Font = Enum.Font.Code
		wBtn.TextSize = 13
		wBtn.TextColor3 = Color3.fromRGB(255, 215, 110)
		wBtn.Text = word
		wBtn.Parent = ghostFrame
		wBtn.MouseButton1Click:Connect(function()
			if os.clock() >= ghostPingCooldownEndsAt then
				ghostPingCooldownEndsAt = os.clock() + EntityTuning.SignalGhost.PingCooldownSeconds
				ghostPingRemote:FireServer(word)
			end
		end)
	end

	-- 3. Incoming Signal Ghost 1-Word Ping Banner (Center-Top)
	pingBanner = Instance.new("TextLabel")
	pingBanner.AnchorPoint = Vector2.new(0.5, 0)
	pingBanner.Position = UDim2.new(0.5, 0, 0, 120)
	pingBanner.Size = UDim2.fromOffset(360, 40)
	pingBanner.BackgroundColor3 = Color3.fromRGB(16, 28, 34)
	pingBanner.BackgroundTransparency = 0.15
	pingBanner.Font = Enum.Font.Code
	pingBanner.TextSize = 18
	pingBanner.TextColor3 = Color3.fromRGB(130, 235, 255)
	pingBanner.Visible = false
	pingBanner.Parent = gui

	-- 4. Entity Alert Banner (Line-Eater Blackout / Signal Lost)
	alertBanner = Instance.new("TextLabel")
	alertBanner.AnchorPoint = Vector2.new(0.5, 0)
	alertBanner.Position = UDim2.new(0.5, 0, 0, 168)
	alertBanner.Size = UDim2.fromOffset(500, 38)
	alertBanner.BackgroundColor3 = Color3.fromRGB(36, 10, 10)
	alertBanner.BackgroundTransparency = 0.12
	alertBanner.Font = Enum.Font.Code
	alertBanner.TextSize = 15
	alertBanner.TextColor3 = Color3.fromRGB(255, 110, 80)
	alertBanner.Visible = false
	alertBanner.Parent = gui
end

local pingToken = 0
local alertToken = 0

function GhostCamController.Start()
	if started then
		return
	end
	started = true

	buildUI()
	collectCameras()

	local statusRemote = Remotes.GetEvent(Remotes.EventNames.PlayerStatusUpdated)
	statusRemote.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" or data.UserId ~= localPlayer.UserId then
			return
		end
		local prevStatus = myStatus
		myStatus = tostring(data.Status or "Alive")
		selfDefibAvailable = data.SelfDefibAvailable == true
		bleedoutTotal = tonumber(data.BleedoutTotal) or EntityTuning.Health.BleedoutSeconds
		bleedoutEndsAt = os.clock() + (tonumber(data.BleedoutRemaining) or 0)
		defibProgress = 0
		holdingDefib = false

		downedFrame.Visible = (myStatus == "Downed")
		downedVignette.Visible = (myStatus == "Downed")
		downedCC.Enabled = (myStatus == "Downed")
		defibBtn.Visible = (myStatus == "Downed") and selfDefibAvailable
		ghostFrame.Visible = (myStatus == "SignalGhost")

		-- Electric surge flash when reviving from Downed
		if prevStatus == "Downed" and myStatus == "Alive" then
			surgeFlash.BackgroundTransparency = 0.25
			TweenService:Create(surgeFlash, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
			}):Play()
		end
		applyGhostCamera()
	end)

	local ghostPingRemote = Remotes.GetEvent(Remotes.EventNames.GhostPingRequested)
	ghostPingRemote.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		pingToken += 1
		local myToken = pingToken
		pingBanner.Text = string.format(" [GHOST STATIC // %s]: \"%s\" ", string.upper(tostring(data.Sender or "GHOST")), tostring(data.Word or ""))
		pingBanner.Visible = true
		task.delay(3.0, function()
			if pingToken == myToken then
				pingBanner.Visible = false
			end
		end)
	end)

	local entityAlertRemote = Remotes.GetEvent(Remotes.EventNames.EntityAlert)
	entityAlertRemote.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		alertToken += 1
		local myToken = alertToken
		alertBanner.Text = "  " .. tostring(data.Message or "SIGNAL ALERT") .. "  "
		alertBanner.Visible = true
		task.delay(4.5, function()
			if alertToken == myToken then
				alertBanner.Visible = false
			end
		end)
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		-- Never let ProximityPrompt or HUD swallow [E] during Solo Self-Defib
		if myStatus == "Downed" and selfDefibAvailable and input.KeyCode == Enum.KeyCode.E then
			holdingDefib = true
			return
		end
		if gameProcessed then
			return
		end
		if myStatus == "SignalGhost" then
			if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
				currentCamIndex -= 1
				applyGhostCamera()
			elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
				currentCamIndex += 1
				applyGhostCamera()
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.E then
			holdingDefib = false
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		if myStatus == "Downed" then
			local rem = math.max(0, bleedoutEndsAt - now)
			local urgency = 1 - math.clamp(rem / bleedoutTotal, 0, 1)
			bleedText.Text = string.format("DOWNED — BLEEDING OUT (%.1fs)", rem)
			bleedFill.Size = UDim2.fromScale(math.clamp(rem / bleedoutTotal, 0, 1), 1)

			-- Heartbeat crimson vignette & camera FOV throb that accelerates as bleed-out nears 0s
			local beatSpeed = 3.2 + urgency * 5.0
			local pulse = (math.sin(now * beatSpeed) * 0.5 + 0.5)
			downedVignette.BackgroundTransparency = 0.88 - (urgency * 0.22) - (pulse * 0.14)
			downedCC.Brightness = -0.08 - (urgency * 0.14) - (pulse * 0.06)

			if selfDefibAvailable and holdingDefib then
				defibProgress = math.min(1, defibProgress + dt / EntityTuning.Health.SoloSelfDefibSeconds)
				if defibProgress >= 1 then
					holdingDefib = false
					defibProgress = 0
					statusRemote:FireServer("SoloSelfDefib")
				end
			else
				defibProgress = math.max(0, defibProgress - dt * 1.5)
			end
			defibFill.Size = UDim2.fromScale(defibProgress, 1)
		elseif myStatus == "SignalGhost" then
			local cd = ghostPingCooldownEndsAt - now
			if cd > 0 then
				ghostPingStatus.Text = string.format("RADIO PING COOLDOWN: %.1fs", cd)
			else
				ghostPingStatus.Text = "1-WORD RADIO PING READY"
			end
		end
	end)
end

return GhostCamController

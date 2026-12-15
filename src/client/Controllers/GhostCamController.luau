--!strict
-- Client-side Downed Bleed-Out, Solo Self-Defib, Entity Alert & Signal Ghost CCTV Controller (M5 Polished):
-- - Downed: bleed-out bar + crimson heartbeat vignette + Solo [HOLD E / BUTTON] 2.0s Self-Defib + SelfDefibSurge audio
-- - Signal Ghost: Cycles Sector CCTV cameras ([A]/[D] or 44px buttons) + 1-word radio pings every 6.0s + RadioChirp audio
-- - EntityAlert: Displays Line-Eater Blackout (LineEaterArc audio) & Lockdown Escape (LockdownAlarm loop) banners

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CatalogDefinitions = require(Shared.Config.CatalogDefinitions)
local EntityTuning = require(Shared.Config.EntityTuning)
local Remotes = require(Shared.Net.Remotes)

local SoundServiceController = require(script.Parent.SoundServiceController)
local RetroTheme = require(script.Parent.Parent.UI.RetroTheme)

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
local ghostCamCountLbl: TextLabel?
local ghostPingStatus: TextLabel
local pingFrame: Frame
local pingBanner: TextLabel
local alertFrame: Frame
local alertBanner: TextLabel

-- 2P-4P Crew Status Strip (hidden in Solo so zero clutter)
local crewPanel: Frame
local crewListHolder: Frame
type CrewStateInfo = {
	UserId: number,
	PlayerName: string,
	Status: string,
	BleedoutEndsAt: number,
}
local crewStates: { [number]: CrewStateInfo } = {}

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
		local char = localPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
		return
	end
	if #ghostCameras == 0 then
		collectCameras()
	end
	if #ghostCameras == 0 then
		ghostCamLabel.Text = "SIGNAL GHOST CCTV // NO FEED"
		if ghostCamCountLbl then
			ghostCamCountLbl.Text = "0/0"
		end
		return
	end
	currentCamIndex = ((currentCamIndex - 1) % #ghostCameras) + 1
	local target = ghostCameras[currentCamIndex]
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = target.CFrame
	ghostCamLabel.Text = "SIGNAL GHOST // " .. string.upper(tostring(target:GetAttribute("CamLabel") or target.Name))
	if ghostCamCountLbl then
		ghostCamCountLbl.Text = string.format("REC %d/%d", currentCamIndex, #ghostCameras)
	end
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeadAir_StatusAndGhostUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = playerGui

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
	surgeFlash.BackgroundColor3 = RetroTheme.Colors.Teal
	surgeFlash.BackgroundTransparency = 1
	surgeFlash.ZIndex = 10
	surgeFlash.Parent = gui

	-- 1. Downed Overlay (Bottom-Center)
	downedFrame = Instance.new("Frame")
	downedFrame.Name = "DownedPanel"
	downedFrame.AnchorPoint = Vector2.new(0.5, 1)
	downedFrame.Position = UDim2.new(0.5, 0, 1, -110)
	downedFrame.Size = UDim2.fromOffset(424, 126)
	downedFrame.ZIndex = 4
	downedFrame.Visible = false
	downedFrame.Parent = gui
	RetroTheme.StylePanel(downedFrame, RetroTheme.Colors.Danger, 7)

	bleedText = RetroTheme.MakeHeaderBar(downedFrame, "DOWNED // BLEEDING OUT", RetroTheme.Colors.Danger, "CRITICAL")

	local bleedBg = Instance.new("Frame")
	bleedBg.Position = UDim2.fromOffset(14, 42)
	bleedBg.Size = UDim2.new(1, -28, 0, 14)
	bleedBg.BackgroundColor3 = RetroTheme.Colors.CRTScreenBg
	bleedBg.BorderSizePixel = 0
	bleedBg.Parent = downedFrame
	RetroTheme.MakeCorner(bleedBg, 3)

	bleedFill = Instance.new("Frame")
	bleedFill.Size = UDim2.fromScale(1, 1)
	bleedFill.BackgroundColor3 = RetroTheme.Colors.Danger
	bleedFill.BorderSizePixel = 0
	bleedFill.Parent = bleedBg
	RetroTheme.MakeCorner(bleedFill, 3)

	defibBtn = Instance.new("TextButton")
	defibBtn.Position = UDim2.fromOffset(14, 66)
	defibBtn.Size = UDim2.new(1, -28, 0, 46)
	defibBtn.TextSize = 12
	defibBtn.Text = "HOLD [E] OR PRESS: EMERGENCY SURGE SELF-DEFIB (2.0s)"
	defibBtn.Parent = downedFrame
	RetroTheme.StyleButton(defibBtn, "accent", true)

	defibFill = Instance.new("Frame")
	defibFill.Size = UDim2.fromScale(0, 1)
	defibFill.BackgroundColor3 = RetroTheme.Colors.Success
	defibFill.BackgroundTransparency = 0.55
	defibFill.BorderSizePixel = 0
	defibFill.Parent = defibBtn
	RetroTheme.MakeCorner(defibFill, 4)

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
	ghostFrame.Name = "SignalGhostPanel"
	ghostFrame.AnchorPoint = Vector2.new(0.5, 1)
	ghostFrame.Position = UDim2.new(0.5, 0, 1, -24)
	ghostFrame.Size = UDim2.fromOffset(496, 152)
	ghostFrame.ZIndex = 4
	ghostFrame.Visible = false
	ghostFrame.Parent = gui
	RetroTheme.StylePanel(ghostFrame, RetroTheme.Colors.Teal, 7)

	ghostCamLabel, ghostCamCountLbl = RetroTheme.MakeHeaderBar(
		ghostFrame,
		"SIGNAL GHOST // CAM 1",
		RetroTheme.Colors.Teal,
		"REC 1/1"
	)

	local prevBtn = Instance.new("TextButton")
	prevBtn.Position = UDim2.fromOffset(12, 42)
	prevBtn.Size = UDim2.fromOffset(118, 44)
	prevBtn.TextSize = 12
	prevBtn.Text = "< [A] PREV"
	prevBtn.Parent = ghostFrame
	RetroTheme.StyleButton(prevBtn, "default", false)
	prevBtn.MouseButton1Click:Connect(function()
		currentCamIndex -= 1
		applyGhostCamera()
	end)

	local nextBtn = Instance.new("TextButton")
	nextBtn.Position = UDim2.new(1, -130, 0, 42)
	nextBtn.Size = UDim2.fromOffset(118, 44)
	nextBtn.TextSize = 12
	nextBtn.Text = "NEXT [D] >"
	nextBtn.Parent = ghostFrame
	RetroTheme.StyleButton(nextBtn, "default", false)
	nextBtn.MouseButton1Click:Connect(function()
		currentCamIndex += 1
		applyGhostCamera()
	end)

	ghostPingStatus = Instance.new("TextLabel")
	ghostPingStatus.Position = UDim2.fromOffset(136, 42)
	ghostPingStatus.Size = UDim2.new(1, -272, 0, 44)
	ghostPingStatus.BackgroundTransparency = 1
	ghostPingStatus.Font = RetroTheme.Font
	ghostPingStatus.TextSize = 11
	ghostPingStatus.TextColor3 = RetroTheme.Colors.Amber
	ghostPingStatus.Text = "1-WORD RADIO PING READY"
	ghostPingStatus.Parent = ghostFrame

	local ghostPingRemote = Remotes.GetEvent(Remotes.EventNames.GhostPingRequested)
	for i, word in ipairs(EntityTuning.SignalGhost.PingWords) do
		local wBtn = Instance.new("TextButton")
		wBtn.Position = UDim2.new((i - 1) * 0.25, 12, 0, 96)
		wBtn.Size = UDim2.new(0.25, -18, 0, 44)
		wBtn.TextSize = 13
		wBtn.Text = word
		wBtn.Parent = ghostFrame
		RetroTheme.StyleButton(wBtn, "accent", true)
		wBtn.MouseButton1Click:Connect(function()
			if os.clock() >= ghostPingCooldownEndsAt then
				ghostPingCooldownEndsAt = os.clock() + EntityTuning.SignalGhost.PingCooldownSeconds
				SoundServiceController.Play2D("RadioChirp")
				ghostPingRemote:FireServer(word)
			end
		end)
	end

	-- 3. Incoming Signal Ghost 1-Word Ping Banner (Center-Top)
	pingFrame = Instance.new("Frame")
	pingFrame.AnchorPoint = Vector2.new(0.5, 0)
	pingFrame.Position = UDim2.new(0.5, 0, 0, 126)
	pingFrame.Size = UDim2.fromOffset(400, 42)
	pingFrame.Visible = false
	pingFrame.Parent = gui
	RetroTheme.StylePanel(pingFrame, RetroTheme.Colors.Teal, 5)

	pingBanner = Instance.new("TextLabel")
	pingBanner.Size = UDim2.fromScale(1, 1)
	pingBanner.BackgroundTransparency = 1
	pingBanner.Font = RetroTheme.Font
	pingBanner.TextSize = 16
	pingBanner.TextColor3 = RetroTheme.Colors.Teal
	pingBanner.Text = ""
	pingBanner.Parent = pingFrame

	-- 4. Entity Alert Banner (Line-Eater Blackout / Signal Lost / Lockdown)
	alertFrame = Instance.new("Frame")
	alertFrame.AnchorPoint = Vector2.new(0.5, 0)
	alertFrame.Position = UDim2.new(0.5, 0, 0, 174)
	alertFrame.Size = UDim2.fromOffset(540, 42)
	alertFrame.Visible = false
	alertFrame.Parent = gui
	RetroTheme.StylePanel(alertFrame, RetroTheme.Colors.Danger, 5)

	alertBanner = Instance.new("TextLabel")
	alertBanner.Size = UDim2.fromScale(1, 1)
	alertBanner.BackgroundTransparency = 1
	alertBanner.Font = RetroTheme.Font
	alertBanner.TextSize = 14
	alertBanner.TextColor3 = RetroTheme.Colors.Danger
	alertBanner.Text = ""
	alertBanner.Parent = alertFrame

	-- 5. Top-Right 2P-4P Crew Status Strip (Role, Alive/Downed/Ghost, Gift Surge Revive 35 R$)
	crewPanel = Instance.new("Frame")
	crewPanel.Name = "CrewStatusStrip"
	crewPanel.AnchorPoint = Vector2.new(1, 0)
	crewPanel.Position = UDim2.new(1, -18, 0, 62)
	crewPanel.Size = UDim2.fromOffset(252, 168)
	crewPanel.Visible = false
	crewPanel.Parent = gui
	RetroTheme.StylePanel(crewPanel, RetroTheme.Colors.SlotBorder, 6)

	RetroTheme.MakeHeaderBar(crewPanel, "CREW TELEMETRY", RetroTheme.Colors.Teal, "CO-OP")

	crewListHolder = Instance.new("Frame")
	crewListHolder.Position = UDim2.fromOffset(8, 38)
	crewListHolder.Size = UDim2.new(1, -16, 1, -44)
	crewListHolder.BackgroundTransparency = 1
	crewListHolder.Parent = crewPanel

	local crewLayout = Instance.new("UIListLayout")
	crewLayout.SortOrder = Enum.SortOrder.LayoutOrder
	crewLayout.Padding = UDim.new(0, 6)
	crewLayout.Parent = crewListHolder

	RetroTheme.AttachResponsiveScale(gui, function(compact: boolean)
		if compact then
			crewPanel.Position = UDim2.new(1, -12, 0, 58)
			crewPanel.Size = UDim2.fromOffset(212, crewPanel.Size.Y.Offset)
		else
			crewPanel.Position = UDim2.new(1, -18, 0, 62)
			crewPanel.Size = UDim2.fromOffset(252, crewPanel.Size.Y.Offset)
		end
	end)
end

local function refreshCrewStatusStrip()
	local players = Players:GetPlayers()
	if #players <= 1 then
		crewPanel.Visible = false
		return
	end
	crewPanel.Visible = true
	for _, child in ipairs(crewListHolder:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local isEscape = workspace:GetAttribute("RunPhase") == "Escape"
	local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)
	local totalH = 44

	for idx, p in ipairs(players) do
		local info = crewStates[p.UserId]
		local status = tostring(p:GetAttribute("PlayerStatus") or (if info then info.Status else "Alive"))
		local role = string.upper(tostring(p:GetAttribute("ActiveRole") or "CREW"))
		local revivesUsed = tonumber(p:GetAttribute("RevivesUsedThisRun")) or 0
		local canGift = (p ~= localPlayer) and (status == "Downed" or status == "SignalGhost") and (not isEscape) and (revivesUsed < 1)

		local cardH = if canGift then 78 else 30
		totalH += cardH + 6

		local card = Instance.new("Frame")
		card.LayoutOrder = idx
		card.Size = UDim2.new(1, 0, 0, cardH)
		card.BackgroundColor3 = RetroTheme.Colors.SlotBg
		card.BorderSizePixel = 0
		card.Parent = crewListHolder
		RetroTheme.MakeCorner(card, 4)
		RetroTheme.MakeStroke(card, if status == "Alive" then RetroTheme.Colors.SlotBorder else RetroTheme.Colors.Danger, 1.2)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(8, 5)
		nameLbl.Size = UDim2.new(0.62, -8, 0, 20)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = RetroTheme.Font
		nameLbl.TextSize = 11
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextColor3 = RetroTheme.Colors.TextPrimary
		nameLbl.Text = string.format("%s [%s]", string.sub(p.Name, 1, 10), string.sub(role, 1, 5))
		nameLbl.Parent = card

		local pill = Instance.new("TextLabel")
		pill.Position = UDim2.new(0.62, 0, 0, 5)
		pill.Size = UDim2.new(0.38, -8, 0, 20)
		pill.BackgroundTransparency = 1
		pill.Font = RetroTheme.Font
		pill.TextSize = 11
		pill.TextXAlignment = Enum.TextXAlignment.Right
		pill.TextColor3 = if status == "Alive" then RetroTheme.Colors.Success elseif status == "Downed" then RetroTheme.Colors.Amber else RetroTheme.Colors.Danger
		pill.Text = if status == "SignalGhost" then "GHOST" else string.upper(status)
		pill.Parent = card

		if canGift then
			local giftBtn = Instance.new("TextButton")
			giftBtn.Position = UDim2.fromOffset(6, 28)
			giftBtn.Size = UDim2.new(1, -12, 0, 44)
			giftBtn.TextSize = 11
			giftBtn.Text = "GIFT REVIVE (35 R$)"
			giftBtn.Parent = card
			RetroTheme.StyleButton(giftBtn, "accent", false)
			giftBtn.MouseButton1Click:Connect(function()
				actionRemote:FireServer({ Action = "SetGiftTarget", TargetUserId = p.UserId })
				local prod = CatalogDefinitions.DevProducts.GiftSurgeRevive
				if prod and prod.Id > 0 then
					MarketplaceService:PromptProductPurchase(localPlayer, prod.Id)
				else
					alertBanner.Text = "STUDIO TEST MODE: GIFT REVIVE TARGET SET FOR " .. string.upper(p.Name)
					alertFrame.Visible = true
				end
			end)
		end
	end

	crewPanel.Size = UDim2.fromOffset(crewPanel.Size.X.Offset, totalH)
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
	Players.PlayerAdded:Connect(function() task.delay(0.3, refreshCrewStatusStrip) end)
	Players.PlayerRemoving:Connect(function(p) crewStates[p.UserId] = nil; refreshCrewStatusStrip() end)
	refreshCrewStatusStrip()

	local statusRemote = Remotes.GetEvent(Remotes.EventNames.PlayerStatusUpdated)
	statusRemote.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		if typeof(data.UserId) == "number" then
			crewStates[data.UserId] = {
				UserId = data.UserId,
				PlayerName = tostring(data.PlayerName or "CREW"),
				Status = tostring(data.Status or "Alive"),
				BleedoutEndsAt = os.clock() + (tonumber(data.BleedoutRemaining) or 0),
			}
			refreshCrewStatusStrip()
		end
		if data.UserId ~= localPlayer.UserId then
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
		downedFrame.Size = UDim2.fromOffset(424, if defibBtn.Visible then 126 else 72)
		ghostFrame.Visible = (myStatus == "SignalGhost")

		if prevStatus == "Downed" and myStatus == "Alive" then
			SoundServiceController.Play2D("SelfDefibSurge")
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
		SoundServiceController.Play2D("RadioChirp")
		pingToken += 1
		local myToken = pingToken
		pingBanner.Text = string.format("[GHOST STATIC // %s]: \"%s\"", string.upper(tostring(data.Sender or "GHOST")), tostring(data.Word or ""))
		pingFrame.Visible = true
		task.delay(3.0, function()
			if pingToken == myToken then
				pingFrame.Visible = false
			end
		end)
	end)

	local entityAlertRemote = Remotes.GetEvent(Remotes.EventNames.EntityAlert)
	entityAlertRemote.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		local msg = tostring(data.Message or "SIGNAL ALERT")
		local upper = string.upper(msg)

		if string.find(upper, "LINE-EATER") or string.find(upper, "BLACKOUT") or string.find(upper, "ARC") then
			SoundServiceController.Play2D("LineEaterArc")
		elseif string.find(upper, "LOCKDOWN") or string.find(upper, "PURGE COMPLETE") then
			SoundServiceController.SetLoopActive("LockdownAlarm", true)
			task.delay(22, function()
				SoundServiceController.SetLoopActive("LockdownAlarm", false)
			end)
		end

		alertToken += 1
		local myToken = alertToken
		alertBanner.Text = msg
		alertFrame.Visible = true
		task.delay(4.5, function()
			if alertToken == myToken then
				alertFrame.Visible = false
			end
		end)
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if myStatus == "Downed" and selfDefibAvailable and input.KeyCode == Enum.KeyCode.E then
			holdingDefib = true
			return
		end
		if gameProcessed then
			return
		end
		if myStatus == "SignalGhost" then
			if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
				SoundServiceController.Play2D("UIButtonClick", 0.7)
				currentCamIndex -= 1
				applyGhostCamera()
			elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
				SoundServiceController.Play2D("UIButtonClick", 0.7)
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
			bleedText.Text = string.format("DOWNED // BLEEDING OUT (%.1fs)", rem)
			bleedFill.Size = UDim2.fromScale(math.clamp(rem / bleedoutTotal, 0, 1), 1)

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
				ghostPingStatus.Text = string.format("PING COOLDOWN: %.1fs", cd)
				ghostPingStatus.TextColor3 = RetroTheme.Colors.TextMuted
			else
				ghostPingStatus.Text = "1-WORD RADIO PING READY"
				ghostPingStatus.TextColor3 = RetroTheme.Colors.Amber
			end
		end
	end)
end

return GhostCamController

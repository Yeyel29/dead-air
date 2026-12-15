--!strict
-- Surface Lobby Place Client Bootstrap (lobby.project.json):
-- Self-contained 1974 Aegis Surface Staging HUD, Requisition CRT Shop ([B]), UGC Try-On Rack
-- prompt binding, and ambient carrier audio with [M] mute toggle.

local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CatalogDefinitions = require(Shared.Config.CatalogDefinitions)
local SoundManifest = require(Shared.Config.SoundManifest)
local Remotes = require(Shared.Net.Remotes)

local localPlayer = Players.LocalPlayer
local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)

-- 1. Minimal Lobby Ambient Audio + Mute Toggle
local ambientGroup = Instance.new("SoundGroup")
ambientGroup.Name = "LobbyAmbient"
ambientGroup.Volume = 0.6
ambientGroup.Parent = SoundService

local uiGroup = Instance.new("SoundGroup")
uiGroup.Name = "LobbyUI"
uiGroup.Volume = 0.85
uiGroup.Parent = SoundService

local ambientMuted = false

local function startLobbyLoop(key: string)
	local entry = SoundManifest.Get(key)
	if not entry or entry.SoundId <= 0 then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "LobbyLoop_" .. key
	s.SoundId = "rbxassetid://" .. tostring(entry.SoundId)
	s.Volume = entry.Volume
	s.Looped = true
	s.PlaybackSpeed = entry.PlaybackSpeed or 1
	s.SoundGroup = ambientGroup
	s.Parent = SoundService
	s:Play()
end

local function playClick()
	local entry = SoundManifest.Get("UIButtonClick")
	if not entry or entry.SoundId <= 0 then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. tostring(entry.SoundId)
	s.Volume = entry.Volume
	s.SoundGroup = uiGroup
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
end

startLobbyLoop("CarrierHum_4_7Hz")

-- 2. Surface Lobby CRT HUD & Requisition Terminal
local playerGui = localPlayer:WaitForChild("PlayerGui")
local gui = Instance.new("ScreenGui")
gui.Name = "DeadAir_SurfaceLobbyUI"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local uiScale = Instance.new("UIScale")
uiScale.Name = "ResponsiveScale"
uiScale.Parent = gui

local function updateScale()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	uiScale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.72, 1.04)
end
updateScale()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end

local CHASSIS_BG = Color3.fromRGB(11, 17, 16)
local HEADER_BG = Color3.fromRGB(16, 26, 24)
local SCREEN_BG = Color3.fromRGB(6, 13, 11)
local SLOT_BG = Color3.fromRGB(19, 30, 28)
local BORDER = Color3.fromRGB(58, 102, 92)
local TEXT_MAIN = Color3.fromRGB(224, 242, 235)
local TEXT_MUTED = Color3.fromRGB(148, 182, 172)
local TEAL = Color3.fromRGB(108, 224, 196)
local AMBER = Color3.fromRGB(242, 176, 62)
local DANGER = Color3.fromRGB(242, 86, 72)
local SUCCESS = Color3.fromRGB(88, 236, 168)

local function addChrome(inst: GuiObject, borderColor: Color3, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
	local s = Instance.new("UIStroke")
	s.Color = borderColor
	s.Thickness = 1.6
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
end

-- Top-Left Surface Staging Status Card
local statusPanel = Instance.new("Frame")
statusPanel.Position = UDim2.new(0, 18, 0, 62)
statusPanel.Size = UDim2.fromOffset(312, 112)
statusPanel.BackgroundColor3 = CHASSIS_BG
statusPanel.BackgroundTransparency = 0.06
statusPanel.Parent = gui
addChrome(statusPanel, BORDER, 6)

local headerBar = Instance.new("Frame")
headerBar.Size = UDim2.new(1, 0, 0, 30)
headerBar.BackgroundColor3 = HEADER_BG
headerBar.BorderSizePixel = 0
headerBar.Parent = statusPanel
local hc = Instance.new("UICorner")
hc.CornerRadius = UDim.new(0, 5)
hc.Parent = headerBar

local headerTitle = Instance.new("TextLabel")
headerTitle.Position = UDim2.fromOffset(12, 0)
headerTitle.Size = UDim2.new(1, -24, 1, 0)
headerTitle.BackgroundTransparency = 1
headerTitle.Font = Enum.Font.Code
headerTitle.TextSize = 13
headerTitle.TextXAlignment = Enum.TextXAlignment.Left
headerTitle.TextColor3 = AMBER
headerTitle.Text = "RELAY 9-B // SURFACE STAGING"
headerTitle.Parent = headerBar

local walletHudLbl = Instance.new("TextLabel")
walletHudLbl.Position = UDim2.fromOffset(12, 38)
walletHudLbl.Size = UDim2.new(1, -24, 0, 18)
walletHudLbl.BackgroundTransparency = 1
walletHudLbl.Font = Enum.Font.Code
walletHudLbl.TextSize = 12
walletHudLbl.TextXAlignment = Enum.TextXAlignment.Left
walletHudLbl.TextColor3 = SUCCESS
walletHudLbl.Text = "BLACK-BOX TELEMETRY: 0"
walletHudLbl.Parent = statusPanel

local tipLbl = Instance.new("TextLabel")
tipLbl.Position = UDim2.fromOffset(12, 60)
tipLbl.Size = UDim2.new(1, -24, 0, 42)
tipLbl.BackgroundTransparency = 1
tipLbl.Font = Enum.Font.Code
tipLbl.TextSize = 11
tipLbl.TextWrapped = true
tipLbl.TextXAlignment = Enum.TextXAlignment.Left
tipLbl.TextYAlignment = Enum.TextYAlignment.Top
tipLbl.TextColor3 = TEXT_MUTED
tipLbl.Text = "STEP INTO STAGING ELEVATOR TO DEPLOY (1-4P).\nPRESS [B] FOR REQUISITION CATALOG."
tipLbl.Parent = statusPanel

-- Bottom-Right 44px Dock ([B] SHOP & [M] AMB)
local shopBtn = Instance.new("TextButton")
shopBtn.AnchorPoint = Vector2.new(1, 1)
shopBtn.Position = UDim2.new(1, -18, 1, -18)
shopBtn.Size = UDim2.fromOffset(128, 44)
shopBtn.BackgroundColor3 = Color3.fromRGB(44, 32, 14)
shopBtn.Font = Enum.Font.Code
shopBtn.TextSize = 12
shopBtn.TextColor3 = Color3.fromRGB(255, 224, 150)
shopBtn.Text = "[B] SHOP"
shopBtn.Parent = gui
addChrome(shopBtn, AMBER, 4)

local muteBtn = Instance.new("TextButton")
muteBtn.AnchorPoint = Vector2.new(1, 1)
muteBtn.Position = UDim2.new(1, -156, 1, -18)
muteBtn.Size = UDim2.fromOffset(112, 44)
muteBtn.BackgroundColor3 = SLOT_BG
muteBtn.Font = Enum.Font.Code
muteBtn.TextSize = 11
muteBtn.TextColor3 = TEXT_MAIN
muteBtn.Text = "[M] AMB: ON"
muteBtn.Parent = gui
addChrome(muteBtn, BORDER, 4)

-- Requisition CRT Modal
local shopFrame = Instance.new("Frame")
shopFrame.AnchorPoint = Vector2.new(0.5, 0.5)
shopFrame.Position = UDim2.fromScale(0.5, 0.5)
shopFrame.Size = UDim2.fromOffset(540, 412)
shopFrame.BackgroundColor3 = CHASSIS_BG
shopFrame.BackgroundTransparency = 0.05
shopFrame.Visible = false
shopFrame.Parent = gui
addChrome(shopFrame, AMBER, 7)

local shopHeader = Instance.new("TextLabel")
shopHeader.Position = UDim2.fromOffset(14, 10)
shopHeader.Size = UDim2.new(1, -28, 0, 22)
shopHeader.BackgroundTransparency = 1
shopHeader.Font = Enum.Font.Code
shopHeader.TextSize = 14
shopHeader.TextXAlignment = Enum.TextXAlignment.Left
shopHeader.TextColor3 = AMBER
shopHeader.Text = "AEGIS REQUISITION CRT // 48h ROTATION"
shopHeader.Parent = shopFrame

local listHolder = Instance.new("ScrollingFrame")
listHolder.Position = UDim2.fromOffset(14, 40)
listHolder.Size = UDim2.new(1, -28, 1, -126)
listHolder.BackgroundColor3 = SCREEN_BG
listHolder.BorderSizePixel = 0
listHolder.ScrollBarThickness = 6
listHolder.AutomaticCanvasSize = Enum.AutomaticSize.Y
listHolder.CanvasSize = UDim2.new(0, 0, 0, 0)
listHolder.Parent = shopFrame
addChrome(listHolder, BORDER, 4)

local listLayout = Instance.new("UIListLayout")
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, 8)
listLayout.Parent = listHolder

local shopStatus = Instance.new("TextLabel")
shopStatus.Position = UDim2.new(0, 14, 1, -78)
shopStatus.Size = UDim2.new(1, -28, 0, 20)
shopStatus.BackgroundTransparency = 1
shopStatus.Font = Enum.Font.Code
shopStatus.TextSize = 11
shopStatus.TextXAlignment = Enum.TextXAlignment.Left
shopStatus.TextColor3 = TEXT_MUTED
shopStatus.Text = "SELECT AN ITEM TO REQUISITION (COSMETIC ONLY, ZERO P2W)"
shopStatus.Parent = shopFrame

local order = 0
for _, item in ipairs(CatalogDefinitions.GetActiveRotation()) do
	order += 1
	local row = Instance.new("TextButton")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -10, 0, 48)
	row.BackgroundColor3 = SLOT_BG
	row.Font = Enum.Font.Code
	row.TextSize = 13
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextColor3 = TEXT_MAIN
	row.Text = string.format("  [%d TELEMETRY]  %s (%s)", item.TelemetryPrice or 0, item.DisplayName, string.upper(item.Category))
	row.Parent = listHolder
	addChrome(row, BORDER, 4)
	row.MouseButton1Click:Connect(function()
		playClick()
		shopStatus.Text = "DISPATCHING REQUISITION ORDER..."
		shopStatus.TextColor3 = TEAL
		actionRemote:FireServer({ Action = "BuyTelemetryCosmetic", Key = item.Key })
	end)
end

for _, pass in pairs(CatalogDefinitions.Gamepasses) do
	order += 1
	local row = Instance.new("TextButton")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -10, 0, 48)
	row.BackgroundColor3 = Color3.fromRGB(44, 32, 14)
	row.Font = Enum.Font.Code
	row.TextSize = 13
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextColor3 = Color3.fromRGB(255, 224, 150)
	row.Text = string.format("  [%d R$ PASS]  %s", pass.RobuxPrice or 0, pass.DisplayName)
	row.Parent = listHolder
	addChrome(row, AMBER, 4)
	row.MouseButton1Click:Connect(function()
		playClick()
		if pass.Id > 0 then
			MarketplaceService:PromptGamePassPurchase(localPlayer, pass.Id)
		else
			shopStatus.Text = "STUDIO TEST MODE: GAMEPASS ID PENDING ROBLOX PUBLISH"
			shopStatus.TextColor3 = AMBER
		end
	end)
end

local closeBtn = Instance.new("TextButton")
closeBtn.Position = UDim2.new(0, 14, 1, -54)
closeBtn.Size = UDim2.new(1, -28, 0, 44)
closeBtn.BackgroundColor3 = Color3.fromRGB(58, 20, 18)
closeBtn.Font = Enum.Font.Code
closeBtn.TextSize = 12
closeBtn.TextColor3 = Color3.fromRGB(255, 214, 208)
closeBtn.Text = "[B] / [ESC] CLOSE REQUISITION TERMINAL"
closeBtn.Parent = shopFrame
addChrome(closeBtn, DANGER, 4)

local function refreshWallet()
	local bal = tonumber(localPlayer:GetAttribute("BlackBoxTelemetry")) or 0
	walletHudLbl.Text = string.format("BLACK-BOX TELEMETRY: %d", bal)
end
refreshWallet()
localPlayer:GetAttributeChangedSignal("BlackBoxTelemetry"):Connect(refreshWallet)

local function toggleShop()
	playClick()
	shopFrame.Visible = not shopFrame.Visible
	refreshWallet()
end

local function toggleMute()
	playClick()
	ambientMuted = not ambientMuted
	ambientGroup.Volume = if ambientMuted then 0 else 0.6
	muteBtn.Text = if ambientMuted then "[M] AMB: OFF" else "[M] AMB: ON"
	muteBtn.TextColor3 = if ambientMuted then AMBER else TEXT_MAIN
end

shopBtn.MouseButton1Click:Connect(toggleShop)
closeBtn.MouseButton1Click:Connect(function()
	playClick()
	shopFrame.Visible = false
end)
muteBtn.MouseButton1Click:Connect(toggleMute)

-- Bind Lobby UGC Try-On Rack prompts
local function bindUGC(inst: Instance)
	local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		prompt.Triggered:Connect(function()
			playClick()
			local key = tostring(inst:GetAttribute("UGCKey") or "")
			local entry = CatalogDefinitions.UGCAccessories[key]
			if entry and entry.Id > 0 then
				MarketplaceService:PromptPurchase(localPlayer, entry.Id)
			end
		end)
	end
end
for _, inst in ipairs(CollectionService:GetTagged("UGCTryOnProp")) do
	bindUGC(inst)
end
CollectionService:GetInstanceAddedSignal("UGCTryOnProp"):Connect(bindUGC)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.B then
		toggleShop()
	elseif input.KeyCode == Enum.KeyCode.M then
		toggleMute()
	elseif input.KeyCode == Enum.KeyCode.Escape and shopFrame.Visible then
		shopFrame.Visible = false
	end
end)

print("[Dead Air][LobbyClient] Bootstrapped | Surface Lobby CRT HUD + Shop + Audio Ready (M5)")

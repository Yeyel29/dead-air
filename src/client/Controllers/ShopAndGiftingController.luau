--!strict
-- Client-side 1970s CRT Aegis Requisition Terminal & Lobby UGC Try-On Rack Controller (M4):
-- Press [B] (or interact with Lobby CRT Terminal) to browse the 48h rotating Black-Box Telemetry
-- cosmetic catalog, Gamepasses, and UGC accessories.

local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CatalogDefinitions = require(Shared.Config.CatalogDefinitions)
local Remotes = require(Shared.Net.Remotes)

local ShopAndGiftingController = {}

local localPlayer = Players.LocalPlayer
local started = false
local shopVisible = false

local shopFrame: Frame
local walletLabel: TextLabel

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeadAir_RequisitionCRT"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	shopFrame = Instance.new("Frame")
	shopFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	shopFrame.Position = UDim2.fromScale(0.5, 0.5)
	shopFrame.Size = UDim2.fromOffset(540, 360)
	shopFrame.BackgroundColor3 = Color3.fromRGB(10, 16, 15)
	shopFrame.BackgroundTransparency = 0.04
	shopFrame.Visible = false
	shopFrame.Parent = gui

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = shopFrame
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(235, 175, 65)
	s.Thickness = 2
	s.Parent = shopFrame

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(14, 10)
	title.Size = UDim2.new(0.65, 0, 0, 22)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.Code
	title.TextSize = 15
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(245, 185, 70)
	title.Text = "AEGIS REQUISITION CRT // 48h ROTATING CATALOG"
	title.Parent = shopFrame

	walletLabel = Instance.new("TextLabel")
	walletLabel.Position = UDim2.new(0.65, 0, 0, 10)
	walletLabel.Size = UDim2.new(0.35, -14, 0, 22)
	walletLabel.BackgroundTransparency = 1
	walletLabel.Font = Enum.Font.Code
	walletLabel.TextSize = 13
	walletLabel.TextXAlignment = Enum.TextXAlignment.Right
	walletLabel.TextColor3 = Color3.fromRGB(95, 240, 185)
	walletLabel.Text = "TELEMETRY: 0"
	walletLabel.Parent = shopFrame

	local listHolder = Instance.new("ScrollingFrame")
	listHolder.Position = UDim2.fromOffset(14, 42)
	listHolder.Size = UDim2.new(1, -28, 1, -86)
	listHolder.BackgroundColor3 = Color3.fromRGB(7, 12, 11)
	listHolder.ScrollBarThickness = 6
	listHolder.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listHolder.CanvasSize = UDim2.new(0, 0, 0, 0)
	listHolder.Parent = shopFrame

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = listHolder

	local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)

	-- 1. 48h Rotating Telemetry Cosmetics
	for _, item in ipairs(CatalogDefinitions.GetActiveRotation()) do
		local row = Instance.new("TextButton")
		row.Size = UDim2.new(1, -10, 0, 38)
		row.BackgroundColor3 = Color3.fromRGB(18, 28, 26)
		row.Font = Enum.Font.Code
		row.TextSize = 13
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = Color3.fromRGB(215, 238, 228)
		row.Text = string.format("  [TELEMETRY: %d]  %s — %s", item.TelemetryPrice or 0, item.DisplayName, item.Category)
		row.Parent = listHolder
		row.MouseButton1Click:Connect(function()
			actionRemote:FireServer({ Action = "BuyTelemetryCosmetic", Key = item.Key })
		end)
	end

	-- 2. Robux Gamepasses (Non-P2W)
	for _, pass in pairs(CatalogDefinitions.Gamepasses) do
		local row = Instance.new("TextButton")
		row.Size = UDim2.new(1, -10, 0, 38)
		row.BackgroundColor3 = Color3.fromRGB(28, 24, 16)
		row.Font = Enum.Font.Code
		row.TextSize = 13
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = Color3.fromRGB(255, 205, 95)
		row.Text = string.format("  [%d R$ PASS]  %s", pass.RobuxPrice or 0, pass.DisplayName)
		row.Parent = listHolder
		row.MouseButton1Click:Connect(function()
			if pass.Id > 0 then
				MarketplaceService:PromptGamePassPurchase(localPlayer, pass.Id)
			end
		end)
	end

	local closeBtn = Instance.new("TextButton")
	closeBtn.Position = UDim2.new(0, 14, 1, -36)
	closeBtn.Size = UDim2.new(1, -28, 0, 26)
	closeBtn.BackgroundColor3 = Color3.fromRGB(64, 24, 22)
	closeBtn.Font = Enum.Font.Code
	closeBtn.TextSize = 12
	closeBtn.TextColor3 = Color3.fromRGB(255, 215, 210)
	closeBtn.Text = "[B] / [ESC] CLOSE REQUISITION TERMINAL"
	closeBtn.Parent = shopFrame
	closeBtn.MouseButton1Click:Connect(function()
		shopVisible = false
		shopFrame.Visible = false
	end)
end

local function refreshWallet()
	local bal = tonumber(localPlayer:GetAttribute("BlackBoxTelemetry")) or 0
	walletLabel.Text = string.format("TELEMETRY: %d", bal)
end

function ShopAndGiftingController.Start()
	if started then
		return
	end
	started = true

	buildUI()
	refreshWallet()
	localPlayer:GetAttributeChangedSignal("BlackBoxTelemetry"):Connect(refreshWallet)

	-- Bind Lobby UGC Try-On Rack & CRT Terminal prompts
	local function bindUGC(inst: Instance)
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function()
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
			shopVisible = not shopVisible
			shopFrame.Visible = shopVisible
			refreshWallet()
		elseif input.KeyCode == Enum.KeyCode.Escape and shopVisible then
			shopVisible = false
			shopFrame.Visible = false
		end
	end)
end

return ShopAndGiftingController

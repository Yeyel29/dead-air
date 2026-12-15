--!strict
-- Client-side 1970s CRT Aegis Requisition Terminal & Lobby UGC Try-On Rack Controller (M6.1):
-- Press [B] or tap the bottom-right [B] SHOP dock button to buy, equip, or reset rotating
-- Black-Box Telemetry cosmetics (RigSkin, CRTPalette, RadioChirp, RailCarDecor, Callsign) & Gamepasses.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CatalogDefinitions = require(Shared.Config.CatalogDefinitions)
local Remotes = require(Shared.Net.Remotes)

local SoundServiceController = require(script.Parent.SoundServiceController)
local RetroTheme = require(script.Parent.Parent.UI.RetroTheme)

local ShopAndGiftingController = {}

local localPlayer = Players.LocalPlayer
local started = false
local shopVisible = false

local shopFrame: Frame
local walletLabel: TextLabel?
local statusBarLabel: TextLabel

type CosmeticRowRef = {
	Item: CatalogDefinitions.CatalogEntry,
	Row: TextButton,
	PriceLbl: TextLabel,
	SubLbl: TextLabel,
	Stroke: UIStroke?,
}
local cosmeticRows: { CosmeticRowRef } = {}

local function getOwnedSet(): { [string]: boolean }
	local set: { [string]: boolean } = {}
	local raw = localPlayer:GetAttribute("OwnedCosmeticsJson")
	if typeof(raw) == "string" and raw ~= "" then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and typeof(decoded) == "table" then
			for _, k in ipairs(decoded) do
				set[tostring(k)] = true
			end
		end
	end
	return set
end

local function setStatus(msg: string, color: Color3?)
	statusBarLabel.Text = msg
	statusBarLabel.TextColor3 = color or RetroTheme.Colors.TextMuted
end

local function refreshCosmeticStates()
	local owned = getOwnedSet()
	for _, ref in ipairs(cosmeticRows) do
		local item = ref.Item
		local isOwned = owned[item.Key] == true
		local equippedKey = tostring(localPlayer:GetAttribute("Equipped_" .. item.Category) or "")
		local isEquipped = isOwned and equippedKey == item.Key

		if isEquipped then
			ref.PriceLbl.Text = "[EQUIPPED]"
			ref.PriceLbl.TextColor3 = RetroTheme.Colors.Success
			ref.SubLbl.Text = string.upper(item.Category) .. " // ACTIVE (CLICK TO RESET DEFAULT)"
			ref.Row.BackgroundColor3 = RetroTheme.Colors.SlotActive
			if ref.Stroke then
				ref.Stroke.Color = RetroTheme.Colors.Success
			end
		elseif isOwned then
			ref.PriceLbl.Text = "[EQUIP]"
			ref.PriceLbl.TextColor3 = RetroTheme.Colors.Teal
			ref.SubLbl.Text = string.upper(item.Category) .. " // OWNED (CLICK TO EQUIP)"
			ref.Row.BackgroundColor3 = RetroTheme.Colors.SlotBg
			if ref.Stroke then
				ref.Stroke.Color = RetroTheme.Colors.Teal
			end
		else
			ref.PriceLbl.Text = string.format("%d TELEMETRY", item.TelemetryPrice or 0)
			ref.PriceLbl.TextColor3 = RetroTheme.Colors.Amber
			ref.SubLbl.Text = "CATEGORY: " .. string.upper(item.Category)
			ref.Row.BackgroundColor3 = RetroTheme.Colors.SlotBg
			if ref.Stroke then
				ref.Stroke.Color = RetroTheme.Colors.SlotBorder
			end
		end
	end
end

local function refreshWallet()
	local bal = tonumber(localPlayer:GetAttribute("BlackBoxTelemetry")) or 0
	if walletLabel then
		walletLabel.Text = string.format("TELEMETRY: %d", bal)
		walletLabel.TextColor3 = RetroTheme.Colors.Success
	end
	refreshCosmeticStates()
end

local function setShopVisible(visible: boolean)
	if visible then
		RetroTheme.CloseOtherModals("Shop")
		refreshWallet()
		setStatus("CLICK TO BUY, EQUIP, OR RESET COSMETICS (ZERO P2W)", RetroTheme.Colors.TextMuted)
	end
	shopVisible = visible
	RetroTheme.SetModalVisible(shopFrame, visible)
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeadAir_RequisitionCRT"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	-- Bottom-right unified dock slot 3: [B] SHOP
	local shopBtn = Instance.new("TextButton")
	shopBtn.Name = "ShopDockBtn"
	shopBtn.AnchorPoint = Vector2.new(1, 1)
	shopBtn.Position = UDim2.new(1, -290, 1, -18)
	shopBtn.Size = UDim2.fromOffset(112, 44)
	shopBtn.TextSize = 12
	shopBtn.Text = "[B] SHOP"
	shopBtn.Parent = gui
	RetroTheme.StyleButton(shopBtn, "accent", false)

	shopBtn.MouseButton1Click:Connect(function()
		setShopVisible(not shopVisible)
	end)

	-- Requisition CRT Terminal Modal
	shopFrame = Instance.new("Frame")
	shopFrame.Name = "RequisitionTerminal"
	shopFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	shopFrame.Position = UDim2.fromScale(0.5, 0.5)
	shopFrame.Size = UDim2.fromOffset(576, 434)
	shopFrame.Visible = false
	shopFrame.Parent = gui
	RetroTheme.StylePanel(shopFrame, RetroTheme.Colors.Amber, 7)

	_, walletLabel = RetroTheme.MakeHeaderBar(
		shopFrame,
		"AEGIS REQUISITION CRT // 48h ROTATION & LOADOUT",
		RetroTheme.Colors.Amber,
		"TELEMETRY: 0"
	)

	local listHolder = Instance.new("ScrollingFrame")
	listHolder.Position = UDim2.fromOffset(14, 42)
	listHolder.Size = UDim2.new(1, -28, 1, -132)
	listHolder.BackgroundColor3 = RetroTheme.Colors.CRTScreenBg
	listHolder.BorderSizePixel = 0
	listHolder.ScrollBarThickness = 6
	listHolder.ScrollBarImageColor3 = RetroTheme.Colors.Amber
	listHolder.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listHolder.CanvasSize = UDim2.new(0, 0, 0, 0)
	listHolder.Parent = shopFrame
	RetroTheme.MakeCorner(listHolder, 4)
	RetroTheme.MakeStroke(listHolder, RetroTheme.Colors.SlotBorder, 1.2, 0.25)

	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 8)
	listPad.PaddingBottom = UDim.new(0, 8)
	listPad.PaddingLeft = UDim.new(0, 8)
	listPad.PaddingRight = UDim.new(0, 8)
	listPad.Parent = listHolder

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = listHolder

	local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)
	local nextRowOrder = 0

	local function makeCatalogRow(
		nameText: string,
		subtitleText: string,
		priceText: string,
		variant: RetroTheme.ButtonVariant,
		onClick: () -> ()
	): (TextButton, TextLabel, TextLabel)
		nextRowOrder += 1
		local row = Instance.new("TextButton")
		row.LayoutOrder = nextRowOrder
		row.Size = UDim2.new(1, -6, 0, 48)
		row.Text = ""
		row.Parent = listHolder
		RetroTheme.StyleButton(row, variant, false)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(12, 6)
		nameLbl.Size = UDim2.new(0.66, -12, 0, 18)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = RetroTheme.Font
		nameLbl.TextSize = 13
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextColor3 = if variant == "accent" then Color3.fromRGB(255, 224, 150) else RetroTheme.Colors.TextPrimary
		nameLbl.Text = nameText
		nameLbl.Parent = row

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.fromOffset(12, 25)
		subLbl.Size = UDim2.new(0.66, -12, 0, 16)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = RetroTheme.Font
		subLbl.TextSize = 11
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.TextColor3 = RetroTheme.Colors.TextMuted
		subLbl.Text = subtitleText
		subLbl.Parent = row

		local priceLbl = Instance.new("TextLabel")
		priceLbl.Position = UDim2.new(0.66, 0, 0, 0)
		priceLbl.Size = UDim2.new(0.34, -12, 1, 0)
		priceLbl.BackgroundTransparency = 1
		priceLbl.Font = RetroTheme.Font
		priceLbl.TextSize = 13
		priceLbl.TextXAlignment = Enum.TextXAlignment.Right
		priceLbl.TextColor3 = if variant == "accent" then RetroTheme.Colors.Amber else RetroTheme.Colors.Success
		priceLbl.Text = priceText
		priceLbl.Parent = row

		row.MouseButton1Click:Connect(onClick)
		return row, priceLbl, subLbl
	end

	-- 1. 48h Rotating Telemetry Cosmetics (Buy / Equip / Reset Default)
	cosmeticRows = {}
	for _, item in ipairs(CatalogDefinitions.GetActiveRotation()) do
		local price = item.TelemetryPrice or 0
		local row, priceLbl, subLbl = makeCatalogRow(
			item.DisplayName,
			"CATEGORY: " .. string.upper(item.Category),
			string.format("%d TELEMETRY", price),
			"default",
			function()
				local owned = getOwnedSet()
				if owned[item.Key] then
					SoundServiceController.Play2D("UIConfirmBeep", 0.75)
					local curEq = tostring(localPlayer:GetAttribute("Equipped_" .. item.Category) or "")
					if curEq == item.Key then
						setStatus("RESETTING " .. string.upper(item.Category) .. " TO DEFAULT...", RetroTheme.Colors.Amber)
					else
						setStatus("EQUIPPING " .. string.upper(item.DisplayName) .. "...", RetroTheme.Colors.Success)
					end
					actionRemote:FireServer({ Action = "BuyTelemetryCosmetic", Key = item.Key })
					return
				end

				local bal = tonumber(localPlayer:GetAttribute("BlackBoxTelemetry")) or 0
				if bal < price then
					setStatus(string.format("INSUFFICIENT TELEMETRY (NEED %d, HAVE %d)", price, bal), RetroTheme.Colors.Danger)
				else
					setStatus("DISPATCHING REQUISITION ORDER...", RetroTheme.Colors.Teal)
					SoundServiceController.Play2D("UIConfirmBeep", 0.85)
				end
				actionRemote:FireServer({ Action = "BuyTelemetryCosmetic", Key = item.Key })
			end
		)
		table.insert(cosmeticRows, {
			Item = item,
			Row = row,
			PriceLbl = priceLbl,
			SubLbl = subLbl,
			Stroke = row:FindFirstChildOfClass("UIStroke"),
		})
	end

	-- 2. Robux Gamepasses (Non-P2W)
	for _, pass in pairs(CatalogDefinitions.Gamepasses) do
		makeCatalogRow(
			pass.DisplayName,
			"AEGIS CLEARANCE PASS (NON-P2W)",
			string.format("%d R$", pass.RobuxPrice or 0),
			"accent",
			function()
				if pass.Id > 0 then
					MarketplaceService:PromptGamePassPurchase(localPlayer, pass.Id)
				else
					setStatus("STUDIO TEST MODE: GAMEPASS ID PENDING ROBLOX PUBLISH", RetroTheme.Colors.Amber)
				end
			end
		)
	end

	statusBarLabel = Instance.new("TextLabel")
	statusBarLabel.Position = UDim2.new(0, 14, 1, -82)
	statusBarLabel.Size = UDim2.new(1, -28, 0, 20)
	statusBarLabel.BackgroundTransparency = 1
	statusBarLabel.Font = RetroTheme.Font
	statusBarLabel.TextSize = 11
	statusBarLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusBarLabel.TextColor3 = RetroTheme.Colors.TextMuted
	statusBarLabel.Text = "CLICK TO BUY, EQUIP, OR RESET COSMETICS (ZERO P2W)"
	statusBarLabel.Parent = shopFrame

	local closeBtn = Instance.new("TextButton")
	closeBtn.Position = UDim2.new(0, 14, 1, -56)
	closeBtn.Size = UDim2.new(1, -28, 0, 44)
	closeBtn.TextSize = 12
	closeBtn.Text = "[B] / [ESC] CLOSE REQUISITION TERMINAL"
	closeBtn.Parent = shopFrame
	RetroTheme.StyleButton(closeBtn, "danger", false)
	closeBtn.MouseButton1Click:Connect(function()
		setShopVisible(false)
	end)

	RetroTheme.RegisterModal("Shop", function()
		if shopVisible then
			setShopVisible(false)
		end
	end)

	RetroTheme.AttachResponsiveScale(gui, function(compact: boolean)
		if compact then
			shopBtn.Position = UDim2.new(1, -14, 1, -118)
			shopBtn.Size = UDim2.fromOffset(104, 44)
		else
			shopBtn.Position = UDim2.new(1, -290, 1, -18)
			shopBtn.Size = UDim2.fromOffset(112, 44)
		end
	end)
end

function ShopAndGiftingController.Start()
	if started then
		return
	end
	started = true

	buildUI()
	refreshWallet()
	localPlayer:GetAttributeChangedSignal("BlackBoxTelemetry"):Connect(refreshWallet)
	localPlayer:GetAttributeChangedSignal("OwnedCosmeticsJson"):Connect(refreshCosmeticStates)
	for _, cat in ipairs(CatalogDefinitions.CosmeticCategories) do
		localPlayer:GetAttributeChangedSignal("Equipped_" .. cat):Connect(refreshCosmeticStates)
	end

	local function bindUGC(inst: Instance)
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function()
				SoundServiceController.Play2D("UIButtonClick")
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
			SoundServiceController.Play2D("UIButtonClick", 0.7)
			setShopVisible(not shopVisible)
		elseif input.KeyCode == Enum.KeyCode.Escape and shopVisible then
			setShopVisible(false)
		end
	end)
end

return ShopAndGiftingController

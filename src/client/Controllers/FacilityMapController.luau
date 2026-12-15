--!strict
-- Toggleable Photo-8-Style Tactical Facility Blueprint Map ([Tab] / HUD Dock Button).
-- Renders live 1:1 room schematics from FacilityLayout, player directional marker,
-- Co-op teammate dots, and color-coded real-time objective / pickup status pins.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FacilityLayout = require(Shared.Config.FacilityLayout)

local SoundServiceController = require(script.Parent.SoundServiceController)
local RetroTheme = require(script.Parent.Parent.UI.RetroTheme)

local FacilityMapController = {}

local localPlayer = Players.LocalPlayer
local started = false
local mapOpen = false
local renderedSector = 0
local lastPinRefresh = 0

local mapPanel: Frame
local mapTitleLbl: TextLabel
local mapCodeLbl: TextLabel?
local mapCanvas: Frame
local roomLayer: Folder
local pinLayer: Folder
local playerArrow: TextLabel
local teammateDots: { [number]: Frame } = {}

type PinSpec = {
	Tag: string,
	Sector: number,
	Code: string,
	Color: Color3,
	DoneAttr: string,
}

local PIN_SPECS: { PinSpec } = {
	{ Tag = "Sector1FusePickup", Sector = 1, Code = "FUSE", Color = Color3.fromRGB(246, 178, 46), DoneAttr = "Collected" },
	{ Tag = "HydroTurbine", Sector = 1, Code = "TURB", Color = Color3.fromRGB(84, 210, 236), DoneAttr = "Completed" },
	{ Tag = "SurgeRelay", Sector = 1, Code = "RLY", Color = Color3.fromRGB(246, 178, 46), DoneAttr = "Clamped" },
	{ Tag = "BreakerHandshake", Sector = 1, Code = "BRK", Color = Color3.fromRGB(255, 130, 65), DoneAttr = "Completed" },
	{ Tag = "TelemetryReel", Sector = 1, Code = "REEL", Color = Color3.fromRGB(186, 136, 255), DoneAttr = "Collected" },
	{ Tag = "Sector2KeycardPickup", Sector = 2, Code = "KEY", Color = Color3.fromRGB(246, 178, 46), DoneAttr = "Collected" },
	{ Tag = "RelayDish", Sector = 2, Code = "DISH", Color = Color3.fromRGB(186, 136, 255), DoneAttr = "Completed" },
	{ Tag = "TelemetryReel", Sector = 2, Code = "REEL", Color = Color3.fromRGB(186, 136, 255), DoneAttr = "Collected" },
	{ Tag = "CorruptedServerBank", Sector = 3, Code = "SRV", Color = Color3.fromRGB(84, 210, 236), DoneAttr = "Completed" },
	{ Tag = "MainTrunkBreaker", Sector = 3, Code = "TRNK", Color = Color3.fromRGB(244, 84, 74), DoneAttr = "Completed" },
	{ Tag = "AscentLever", Sector = 3, Code = "EXIT", Color = Color3.fromRGB(84, 236, 168), DoneAttr = "Completed" },
}

local function worldToMapUV(bp: FacilityLayout.SectorBlueprint, x: number, z: number): (number, number)
	local u = math.clamp((x - bp.MinX) / math.max(1, bp.MaxX - bp.MinX), 0.02, 0.98)
	-- North (+Z) is UP on the tactical blueprint (v=0 at MaxZ, v=1 at MinZ)
	local v = math.clamp(1 - (z - bp.MinZ) / math.max(1, bp.MaxZ - bp.MinZ), 0.02, 0.98)
	return u, v
end

local function rebuildSectorRooms(sectorNum: number)
	renderedSector = sectorNum
	roomLayer:ClearAllChildren()
	local bp = FacilityLayout.GetBlueprint(sectorNum)
	mapTitleLbl.Text = bp.Title
	if mapCodeLbl then
		mapCodeLbl.Text = bp.Code .. " // LIVE"
	end

	for _, r in ipairs(bp.Rooms) do
		local u1, vBot = worldToMapUV(bp, r.X1, r.Z1)
		local u2, vTop = worldToMapUV(bp, r.X2, r.Z2)
		local accent = r.Accent or RetroTheme.Colors.SlotBorder

		local box = Instance.new("Frame")
		box.Name = "Room_" .. r.Id
		box.Position = UDim2.fromScale(u1, vTop)
		box.Size = UDim2.fromScale(math.max(0.02, u2 - u1), math.max(0.02, vBot - vTop))
		box.BackgroundColor3 = Color3.fromRGB(18, 42, 62)
		box.BackgroundTransparency = 0.25
		box.BorderSizePixel = 0
		box.ZIndex = 2
		box.Parent = roomLayer
		RetroTheme.MakeCorner(box, 2)
		RetroTheme.MakeStroke(box, accent, 1.4, 0.2)

		if r.Label ~= "" then
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = RetroTheme.Font
			lbl.TextSize = 10
			lbl.TextWrapped = true
			lbl.TextColor3 = Color3.fromRGB(190, 226, 242)
			lbl.Text = r.Label
			lbl.ZIndex = 3
			lbl.Parent = box
		end
	end
end

local function refreshObjectivePins(sectorNum: number)
	pinLayer:ClearAllChildren()
	local bp = FacilityLayout.GetBlueprint(sectorNum)

	for _, spec in ipairs(PIN_SPECS) do
		if spec.Sector ~= sectorNum then
			continue
		end
		for _, inst in ipairs(CollectionService:GetTagged(spec.Tag)) do
			local pos: Vector3? = nil
			if inst:IsA("Model") then
				pos = inst:GetPivot().Position
			elseif inst:IsA("BasePart") then
				pos = inst.Position
			end
			if not pos then
				continue
			end
			-- Filter out objects outside this sector's Z window (e.g., Sector 1 vs 2 TelemetryReels or M0 SurgeRelayBox)
			if pos.Z < bp.MinZ or pos.Z > bp.MaxZ or pos.X < bp.MinX or pos.X > bp.MaxX then
				continue
			end

			local isDone = inst:GetAttribute(spec.DoneAttr) == true
			local u, v = worldToMapUV(bp, pos.X, pos.Z)
			local pinCol = if isDone then RetroTheme.Colors.Success else spec.Color

			local pin = Instance.new("Frame")
			pin.Name = "Pin_" .. inst.Name
			pin.AnchorPoint = Vector2.new(0.5, 0.5)
			pin.Position = UDim2.fromScale(u, v)
			pin.Size = UDim2.fromOffset(38, 16)
			pin.BackgroundColor3 = Color3.fromRGB(10, 22, 32)
			pin.BackgroundTransparency = 0.08
			pin.BorderSizePixel = 0
			pin.ZIndex = 6
			pin.Parent = pinLayer
			RetroTheme.MakeCorner(pin, 3)
			RetroTheme.MakeStroke(pin, pinCol, 1.3)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = RetroTheme.Font
			lbl.TextSize = 9
			lbl.TextColor3 = pinCol
			lbl.Text = if isDone then "OK" else spec.Code
			lbl.ZIndex = 7
			lbl.Parent = pin
		end
	end
end

local function setMapOpen(open: boolean)
	if open then
		RetroTheme.CloseOtherModals("FacilityMap")
	end
	mapOpen = open
	RetroTheme.SetModalVisible(mapPanel, open)
	SoundServiceController.Play2D("UIButtonClick")
	if open then
		local char = localPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local sec = if root and root:IsA("BasePart") then FacilityLayout.GetSectorForZ(root.Position.Z) else 1
		if renderedSector ~= sec then
			rebuildSectorRooms(sec)
		end
		refreshObjectivePins(sec)
	end
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeadAir_FacilityMapUI"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	-- Bottom-Right Dock Button ([TAB] MAP — sits left of [M] AMB on desktop, stacks on compact mobile)
	local mapBtn = Instance.new("TextButton")
	mapBtn.Name = "MapDockBtn"
	mapBtn.AnchorPoint = Vector2.new(1, 1)
	mapBtn.Position = UDim2.new(1, -534, 1, -18)
	mapBtn.Size = UDim2.fromOffset(112, 44)
	mapBtn.TextSize = 12
	mapBtn.Text = "[TAB] MAP"
	mapBtn.Parent = gui
	RetroTheme.StyleButton(mapBtn, "info", true)
	mapBtn.MouseButton1Click:Connect(function()
		setMapOpen(not mapOpen)
	end)

	-- Center Tactical Facility Blueprint Modal (Photo-8 Top-Left Map Silhouette)
	mapPanel = Instance.new("Frame")
	mapPanel.Name = "FacilityMapModal"
	mapPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	mapPanel.Position = UDim2.fromScale(0.5, 0.5)
	mapPanel.Size = UDim2.fromOffset(540, 444)
	mapPanel.Visible = false
	mapPanel.Parent = gui
	RetroTheme.StylePanel(mapPanel, RetroTheme.Colors.Teal, 7)

	mapTitleLbl, mapCodeLbl = RetroTheme.MakeHeaderBar(
		mapPanel,
		"SECTOR 1 // HYDRO-ELECTRIC INTAKE",
		RetroTheme.Colors.Teal,
		"S-01 // LIVE"
	)

	mapCanvas = Instance.new("Frame")
	mapCanvas.Name = "BlueprintScreen"
	mapCanvas.Position = UDim2.fromOffset(16, 42)
	mapCanvas.Size = UDim2.new(1, -32, 0, 314)
	mapCanvas.Parent = mapPanel
	RetroTheme.StyleCRTScreen(mapCanvas, RetroTheme.Colors.Teal)

	-- Subtle tactical blueprint coordinate grid
	for i = 1, 7 do
		local vl = Instance.new("Frame")
		vl.Position = UDim2.fromScale(i / 8, 0)
		vl.Size = UDim2.new(0, 1, 1, 0)
		vl.BackgroundColor3 = Color3.fromRGB(58, 136, 174)
		vl.BackgroundTransparency = 0.82
		vl.BorderSizePixel = 0
		vl.Parent = mapCanvas
	end
	for i = 1, 5 do
		local hl = Instance.new("Frame")
		hl.Position = UDim2.fromScale(0, i / 6)
		hl.Size = UDim2.new(1, 0, 0, 1)
		hl.BackgroundColor3 = Color3.fromRGB(58, 136, 174)
		hl.BackgroundTransparency = 0.82
		hl.BorderSizePixel = 0
		hl.Parent = mapCanvas
	end

	roomLayer = Instance.new("Folder")
	roomLayer.Name = "RoomLayer"
	roomLayer.Parent = mapCanvas

	pinLayer = Instance.new("Folder")
	pinLayer.Name = "PinLayer"
	pinLayer.Parent = mapCanvas

	-- Live Player Directional Marker
	playerArrow = Instance.new("TextLabel")
	playerArrow.Name = "PlayerMarker"
	playerArrow.AnchorPoint = Vector2.new(0.5, 0.5)
	playerArrow.Size = UDim2.fromOffset(22, 22)
	playerArrow.BackgroundColor3 = RetroTheme.Colors.Amber
	playerArrow.BackgroundTransparency = 0.1
	playerArrow.Font = RetroTheme.Font
	playerArrow.TextSize = 14
	playerArrow.TextColor3 = Color3.fromRGB(10, 16, 22)
	playerArrow.Text = "^"
	playerArrow.ZIndex = 10
	playerArrow.Parent = mapCanvas
	RetroTheme.MakeCorner(playerArrow, 11)
	RetroTheme.MakeStroke(playerArrow, Color3.fromRGB(255, 250, 220), 1.6)

	-- Legend Bar
	local legend = Instance.new("TextLabel")
	legend.Position = UDim2.fromOffset(16, 362)
	legend.Size = UDim2.new(1, -32, 0, 22)
	legend.BackgroundTransparency = 1
	legend.Font = RetroTheme.Font
	legend.TextSize = 11
	legend.TextColor3 = RetroTheme.Colors.TextMuted
	legend.Text = "[AMBER] FUSE/KEY/RLY  |  [CYAN] TASK  |  [GREEN] DONE  |  NORTH = AIRLOCK"
	legend.Parent = mapPanel

	local closeBtn = Instance.new("TextButton")
	closeBtn.Position = UDim2.fromOffset(16, 388)
	closeBtn.Size = UDim2.new(1, -32, 0, 44)
	closeBtn.TextSize = 12
	closeBtn.Text = "[TAB / ESC] CLOSE FACILITY BLUEPRINT"
	closeBtn.Parent = mapPanel
	RetroTheme.StyleButton(closeBtn, "default", true)
	closeBtn.MouseButton1Click:Connect(function()
		setMapOpen(false)
	end)

	RetroTheme.RegisterModal("FacilityMap", function()
		if mapOpen then
			setMapOpen(false)
		end
	end)

	RetroTheme.AttachResponsiveScale(gui, function(compact: boolean)
		if compact then
			mapBtn.Position = UDim2.new(1, -14, 1, -222)
			mapBtn.Size = UDim2.fromOffset(104, 44)
			mapPanel.Size = UDim2.fromOffset(476, 424)
			mapCanvas.Size = UDim2.new(1, -32, 0, 294)
			legend.Position = UDim2.fromOffset(16, 342)
			closeBtn.Position = UDim2.fromOffset(16, 368)
		else
			mapBtn.Position = UDim2.new(1, -534, 1, -18)
			mapBtn.Size = UDim2.fromOffset(112, 44)
			mapPanel.Size = UDim2.fromOffset(540, 444)
			mapCanvas.Size = UDim2.new(1, -32, 0, 314)
			legend.Position = UDim2.fromOffset(16, 362)
			closeBtn.Position = UDim2.fromOffset(16, 388)
		end
	end)
end

function FacilityMapController.Start()
	if started then
		return
	end
	started = true

	buildUI()

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape and mapOpen then
			setMapOpen(false)
			return
		end
		if input.KeyCode == Enum.KeyCode.Tab then
			setMapOpen(not mapOpen)
			return
		end
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.N then
			setMapOpen(not mapOpen)
		end
	end)

	RunService.RenderStepped:Connect(function()
		if not mapOpen then
			return
		end
		local char = localPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local sec = FacilityLayout.GetSectorForZ(root.Position.Z)
		if sec ~= renderedSector then
			rebuildSectorRooms(sec)
			refreshObjectivePins(sec)
		end

		local now = os.clock()
		if now - lastPinRefresh >= 0.75 then
			lastPinRefresh = now
			refreshObjectivePins(sec)
		end

		local bp = FacilityLayout.GetBlueprint(sec)
		local u, v = worldToMapUV(bp, root.Position.X, root.Position.Z)
		playerArrow.Position = UDim2.fromScale(u, v)
		local look = root.CFrame.LookVector
		-- +Z is North (0 deg up), +X is East (+90 deg right)
		playerArrow.Rotation = math.deg(math.atan2(look.X, look.Z))

		-- Co-op teammate dots
		local seen: { [number]: boolean } = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= localPlayer and p.Character then
				local pRoot = p.Character:FindFirstChild("HumanoidRootPart")
				if pRoot and pRoot:IsA("BasePart") and FacilityLayout.GetSectorForZ(pRoot.Position.Z) == sec then
					seen[p.UserId] = true
					local dot = teammateDots[p.UserId]
					if not dot or not dot.Parent then
						dot = Instance.new("Frame")
						dot.Name = "CrewDot_" .. p.Name
						dot.AnchorPoint = Vector2.new(0.5, 0.5)
						dot.Size = UDim2.fromOffset(10, 10)
						dot.BackgroundColor3 = RetroTheme.Colors.Success
						dot.BorderSizePixel = 0
						dot.ZIndex = 9
						dot.Parent = mapCanvas
						RetroTheme.MakeCorner(dot, 5)
						teammateDots[p.UserId] = dot
					end
					local tu, tv = worldToMapUV(bp, pRoot.Position.X, pRoot.Position.Z)
					dot.Position = UDim2.fromScale(tu, tv)
					dot.Visible = true
				end
			end
		end
		for uid, dot in pairs(teammateDots) do
			if not seen[uid] and dot.Parent then
				dot.Visible = false
			end
		end
	end)
end

return FacilityMapController

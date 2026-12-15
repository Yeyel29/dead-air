--!strict
-- Procedural 1974 Aegis Surface Staging Hall Builder (M6.4 — 20+ Player Surface Lobby Place):
-- Builds the airtight industrial lobby architecture, 3 Staging Elevator Bays (1x Solo Express + 2x 1-4P Crew),
-- West Requisition CRT Station, East Interactive 5-Rig UGC Try-On Locker Rack, and South Dispatch Briefing Board.

local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetManifest = require(Shared.Config.AssetManifest)

local LobbyMapBuilder = {}

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, canCollide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = if canCollide == nil then true else canCollide
	p.Size = size
	p.CFrame = cf
	p.Color = col
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function tryLoadUploadedModel(assetKey: string, fallbackName: string): Model?
	local entry = AssetManifest.Get(assetKey)
	if not entry or entry.AssetId <= 0 then
		return nil
	end
	local ok, container = pcall(function()
		return InsertService:LoadAsset(entry.AssetId)
	end)
	if not ok or not container then
		return nil
	end
	local first = container:GetChildren()[1]
	if first and first:IsA("Model") then
		first.Name = fallbackName
		for _, d in ipairs(first:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
			end
		end
		first.Parent = nil
		container:Destroy()
		return first
	end
	container:Destroy()
	return nil
end

local function addSignBoard(parent: Instance, name: string, cf: CFrame, size: Vector3, title: string, body: string, accent: Color3)
	local board = makePart(parent, name, size, cf, Color3.fromRGB(16, 22, 22), Enum.Material.CorrodedMetal, false)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.PixelsPerStud = 40
	sg.Parent = board

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(10, 16, 15)
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Thickness = 4
	stroke.Parent = bg

	local tLbl = Instance.new("TextLabel")
	tLbl.Position = UDim2.fromScale(0.04, 0.06)
	tLbl.Size = UDim2.fromScale(0.92, 0.24)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.Code
	tLbl.TextScaled = true
	tLbl.TextColor3 = accent
	tLbl.Text = title
	tLbl.Parent = bg

	local bLbl = Instance.new("TextLabel")
	bLbl.Position = UDim2.fromScale(0.04, 0.34)
	bLbl.Size = UDim2.fromScale(0.92, 0.60)
	bLbl.BackgroundTransparency = 1
	bLbl.Font = Enum.Font.Code
	bLbl.TextScaled = true
	bLbl.TextWrapped = true
	bLbl.TextColor3 = Color3.fromRGB(220, 238, 230)
	bLbl.Text = body
	bLbl.Parent = bg
end

local function buildElevatorBay(parent: Instance, name: string, xPos: number, labelText: string, maxPlayers: number, countdownSec: number, accent: Color3)
	local bay = Instance.new("Model")
	bay.Name = name
	bay:SetAttribute("BayLabel", labelText)
	bay:SetAttribute("MaxPlayers", maxPlayers)
	bay:SetAttribute("CountdownSeconds", countdownSec)
	bay.Parent = parent

	-- Recessed freight elevator shaft at North wall (Z = -44..-56)
	makePart(bay, "ShaftFloor", Vector3.new(14, 1, 14), CFrame.new(xPos, 0, -49), Color3.fromRGB(40, 46, 46), Enum.Material.DiamondPlate)
	makePart(bay, "ShaftCeil", Vector3.new(14, 1, 14), CFrame.new(xPos, 13, -49), Color3.fromRGB(28, 32, 34), Enum.Material.CorrodedMetal)
	makePart(bay, "ShaftBack", Vector3.new(14, 13, 1), CFrame.new(xPos, 6.5, -56), Color3.fromRGB(48, 54, 54), Enum.Material.CorrodedMetal)
	makePart(bay, "ShaftWallL", Vector3.new(1, 13, 14), CFrame.new(xPos - 7, 6.5, -49), Color3.fromRGB(48, 54, 54), Enum.Material.CorrodedMetal)
	makePart(bay, "ShaftWallR", Vector3.new(1, 13, 14), CFrame.new(xPos + 7, 6.5, -49), Color3.fromRGB(48, 54, 54), Enum.Material.CorrodedMetal)

	-- Glowing floor pad zone (used by GetPartsInPart queue detection!)
	local padZone = makePart(bay, "PadZone", Vector3.new(11.5, 9, 11.5), CFrame.new(xPos, 5.0, -49), accent, Enum.Material.SmoothPlastic, false)
	padZone.Transparency = 1
	bay.PrimaryPart = padZone

	-- Diegetic floor perimeter strip
	local floorStrip = makePart(bay, "FloorPadGlow", Vector3.new(11.6, 0.12, 11.6), CFrame.new(xPos, 0.56, -49), accent, Enum.Material.Neon, false)
	floorStrip.Transparency = 0.65

	-- Sliding blast door leaf (starts open raised at Y=15, slides down to Y=6.2 when launching)
	local doorLeaf = makePart(bay, "ElevatorDoorLeaf", Vector3.new(12.6, 11.5, 0.7), CFrame.new(xPos, 16.5, -42.4), Color3.fromRGB(58, 66, 64), Enum.Material.CorrodedMetal, false)
	doorLeaf:SetAttribute("OpenY", 16.5)
	doorLeaf:SetAttribute("ClosedY", 6.2)

	-- Overhead Bay Status SurfaceGui Board
	local header = makePart(bay, "StatusBoard", Vector3.new(12.2, 3.0, 0.4), CFrame.new(xPos, 13.8, -42.0), Color3.fromRGB(12, 18, 17), Enum.Material.Metal, false)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "BayStatusGui"
	sg.Face = Enum.NormalId.Back
	sg.PixelsPerStud = 42
	sg.Parent = header

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(8, 14, 13)
	frame.BorderSizePixel = 0
	frame.Parent = sg
	local st = Instance.new("UIStroke"); st.Color = accent; st.Thickness = 4; st.Parent = frame

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Position = UDim2.fromScale(0.03, 0.08)
	titleLbl.Size = UDim2.fromScale(0.94, 0.36)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.Code
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = accent
	titleLbl.Text = labelText
	titleLbl.Parent = frame

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "QueueStatusLabel"
	statusLbl.Position = UDim2.fromScale(0.03, 0.48)
	statusLbl.Size = UDim2.fromScale(0.94, 0.44)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.Code
	statusLbl.TextScaled = true
	statusLbl.TextColor3 = Color3.fromRGB(224, 244, 236)
	statusLbl.Text = string.format("CREW: 0/%d  |  STEP IN TO DEPLOY", maxPlayers)
	statusLbl.Parent = frame

	-- Interior "DEPLOY NOW" early launch switch
	local console = makePart(bay, "DeployConsole", Vector3.new(1.4, 3.6, 1.0), CFrame.new(xPos + 5.6, 2.3, -44.2), Color3.fromRGB(48, 56, 54), Enum.Material.Metal)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DeployNowPrompt"
	prompt.ActionText = "Deploy Now (Skip Timer)"
	prompt.ObjectText = labelText
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = console

	local lamp = makePart(bay, "BayLamp", Vector3.new(3.2, 0.35, 1.0), CFrame.new(xPos, 12.2, -49), accent, Enum.Material.Neon, false)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Color = accent
	spot.Brightness = 2.6
	spot.Range = 30
	spot.Angle = 110
	spot.Shadows = true
	spot.Parent = lamp

	CollectionService:AddTag(bay, "LobbyStagingElevator")
end

function LobbyMapBuilder.EnsureMap(): Model
	local existing = Workspace:FindFirstChild("SurfaceLobby_Relay9B")
	if existing and existing:IsA("Model") then
		return existing
	end

	-- Remove default Baseplate if present so the lobby sits cleanly on bedrock
	local bp = Workspace:FindFirstChild("Baseplate")
	if bp then
		bp:Destroy()
	end

	-- Calibrate 1974 overcast industrial Surface Staging Lighting
	Lighting.ClockTime = 20.5
	Lighting.GlobalShadows = true
	Lighting.Ambient = Color3.fromRGB(36, 44, 44)
	Lighting.OutdoorAmbient = Color3.fromRGB(44, 52, 54)
	Lighting.EnvironmentDiffuseScale = 0.32
	Lighting.EnvironmentSpecularScale = 0.45

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.32; atmo.Offset = 0.2; atmo.Color = Color3.fromRGB(28, 38, 40); atmo.Haze = 1.6; atmo.Parent = Lighting
	local bloom = Lighting:FindFirstChild("DeadAir_LobbyBloom") or Instance.new("BloomEffect")
	bloom.Name = "DeadAir_LobbyBloom"; bloom.Intensity = 0.32; bloom.Size = 16; bloom.Threshold = 1.15; bloom.Parent = Lighting

	local root = Instance.new("Model")
	root.Name = "SurfaceLobby_Relay9B"
	root.Parent = Workspace

	-- 1. Main 112 x 20 x 88 Surface Staging Hall Shell (20-30 Players)
	local arch = Instance.new("Folder"); arch.Name = "Architecture"; arch.Parent = root
	makePart(arch, "Floor", Vector3.new(112, 1, 88), CFrame.new(0, 0, 0), Color3.fromRGB(46, 52, 52), Enum.Material.Slate)
	makePart(arch, "Ceiling", Vector3.new(112, 1, 88), CFrame.new(0, 20, 0), Color3.fromRGB(30, 35, 36), Enum.Material.CorrodedMetal)
	makePart(arch, "Wall_South", Vector3.new(112, 20, 1.5), CFrame.new(0, 10, 44), Color3.fromRGB(58, 64, 62), Enum.Material.Concrete)
	makePart(arch, "Wall_West", Vector3.new(1.5, 20, 88), CFrame.new(-56, 10, 0), Color3.fromRGB(58, 64, 62), Enum.Material.Concrete)
	makePart(arch, "Wall_East", Vector3.new(1.5, 20, 88), CFrame.new(56, 10, 0), Color3.fromRGB(58, 64, 62), Enum.Material.Concrete)
	-- North Wall segments framing the 3 Elevator Bays (at X = -28, 0, +28)
	makePart(arch, "Wall_North_1", Vector3.new(21, 20, 1.5), CFrame.new(-45.5, 10, -43), Color3.fromRGB(58, 64, 62), Enum.Material.Concrete)
	makePart(arch, "Wall_North_2", Vector3.new(14, 20, 1.5), CFrame.new(-14, 10, -43), Color3.fromRGB(58, 64, 62), Enum.Material.Concrete)
	makePart(arch, "Wall_North_3", Vector3.new(14, 20, 1.5), CFrame.new(14, 10, -43), Color3.fromRGB(58, 64, 62), Enum.Material.Concrete)
	makePart(arch, "Wall_North_4", Vector3.new(21, 20, 1.5), CFrame.new(45.5, 10, -43), Color3.fromRGB(58, 64, 62), Enum.Material.Concrete)
	makePart(arch, "Wall_North_Header", Vector3.new(112, 7.5, 1.5), CFrame.new(0, 16.25, -43), Color3.fromRGB(48, 54, 52), Enum.Material.CorrodedMetal)

	-- Center Staging Runway & Overhead Industrial Lighting
	makePart(arch, "CenterRunway", Vector3.new(16, 0.1, 68), CFrame.new(0, 0.54, -4), Color3.fromRGB(36, 44, 44), Enum.Material.DiamondPlate, false)
	for _, z in ipairs({ -22, 2, 24 }) do
		local lamp = makePart(arch, "HallLamp_" .. z, Vector3.new(6, 0.4, 1.4), CFrame.new(0, 19.2, z), Color3.fromRGB(165, 220, 212), Enum.Material.Neon, false)
		local sp = Instance.new("SpotLight")
		sp.Face = Enum.NormalId.Bottom; sp.Color = Color3.fromRGB(165, 220, 212); sp.Brightness = 2.4; sp.Range = 54; sp.Angle = 120; sp.Shadows = (z == 2); sp.Parent = lamp
	end

	-- 6 SpawnLocations in central staging plaza (smooth 20-30 player spawning!)
	local spawns = Instance.new("Folder"); spawns.Name = "Spawns"; spawns.Parent = root
	for i, off in ipairs({ Vector3.new(-8, 0.6, 18), Vector3.new(0, 0.6, 18), Vector3.new(8, 0.6, 18), Vector3.new(-8, 0.6, 26), Vector3.new(0, 0.6, 26), Vector3.new(8, 0.6, 26) }) do
		local sp = Instance.new("SpawnLocation")
		sp.Name = "LobbySpawn_" .. i
		sp.Anchored = true
		sp.Size = Vector3.new(5, 0.2, 5)
		sp.CFrame = CFrame.new(off)
		sp.Color = Color3.fromRGB(42, 54, 52)
		sp.Material = Enum.Material.DiamondPlate
		sp.Neutral = true
		sp.Parent = spawns
	end

	-- 2. North Wall: 3 Staging Elevator Bays
	local bays = Instance.new("Folder"); bays.Name = "StagingElevators"; bays.Parent = root
	buildElevatorBay(bays, "ElevatorBay_Solo", -28, "BAY 01 // SOLO EXPRESS (1P)", 1, 5, Color3.fromRGB(242, 176, 62))
	buildElevatorBay(bays, "ElevatorBay_CrewA", 0, "BAY 02 // CREW DEPLOY (1-4P)", 4, 15, Color3.fromRGB(88, 236, 168))
	buildElevatorBay(bays, "ElevatorBay_CrewB", 28, "BAY 03 // CREW DEPLOY (1-4P)", 4, 15, Color3.fromRGB(108, 224, 196))

	-- 3. West Wing: Aegis Requisition CRT Station (Prop_Lobby_CRTTerminal)
	local reqFolder = Instance.new("Model"); reqFolder.Name = "RequisitionStation"; reqFolder.Parent = root
	local desk = makePart(reqFolder, "DeskAnchor", Vector3.new(8, 3.2, 4.2), CFrame.new(-42, 2.1, -6) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(44, 50, 48), Enum.Material.CorrodedMetal)
	reqFolder.PrimaryPart = desk
	local crtModel = tryLoadUploadedModel("Prop_Lobby_CRTTerminal", "Prop_Lobby_CRTTerminal")
	if crtModel then
		local bcf, bsz = crtModel:GetBoundingBox()
		crtModel:PivotTo(CFrame.new(-42, 0.5 + bsz.Y * 0.5, -6) * CFrame.Angles(0, math.rad(90), 0) * bcf:Inverse() * crtModel:GetPivot())
		crtModel.Parent = reqFolder
		desk.Transparency = 1
	end
	local reqPrompt = Instance.new("ProximityPrompt")
	reqPrompt.ActionText = "Open Aegis Requisition CRT"
	reqPrompt.ObjectText = "48h Cosmetic Catalog & Loadout [B]"
	reqPrompt.HoldDuration = 0.2
	reqPrompt.MaxActivationDistance = 11
	reqPrompt.RequiresLineOfSight = false
	reqPrompt.Parent = desk
	CollectionService:AddTag(reqFolder, "LobbyRequisitionCRT")
	addSignBoard(root, "West_RequisitionSign", CFrame.new(-54.8, 10, -6) * CFrame.Angles(0, math.rad(-90), 0), Vector3.new(14, 3.5, 0.3), "AEGIS REQUISITION CRT", "SPEND BLACK-BOX TELEMETRY ON 1970s RIG SKINS, CRT PALETTES, CHIRPS & RAIL-CAR DECOR (ZERO P2W)", Color3.fromRGB(242, 176, 62))

	-- 4. East Wing: Interactive UGC Try-On Locker Rack (Prop_Lobby_UGCRack + 5 Rig Pedestals)
	local ugcFolder = Instance.new("Folder"); ugcFolder.Name = "UGCTryOnRack"; ugcFolder.Parent = root
	local rackModel = tryLoadUploadedModel("Prop_Lobby_UGCRack", "Prop_Lobby_UGCRack")
	if rackModel then
		local bcf, bsz = rackModel:GetBoundingBox()
		rackModel:PivotTo(CFrame.new(47, 0.5 + bsz.Y * 0.5, -6) * CFrame.Angles(0, math.rad(-90), 0) * bcf:Inverse() * rackModel:GetPivot())
		rackModel.Parent = ugcFolder
	end

	local rigTemplates = ServerStorage:FindFirstChild("LobbyRigTemplates") or Instance.new("Folder")
	rigTemplates.Name = "LobbyRigTemplates"
	rigTemplates.Parent = ServerStorage

	local ugcSpecs = {
		{ Key = "UGC_AcousticHeadset", Asset = "Rig_AcousticHeadset", Label = "Acoustic Sonar Headset (75 R$)", Z = -20, Col = Color3.fromRGB(95, 235, 195) },
		{ Key = "UGC_OpticVisor", Asset = "Rig_OpticVisor", Label = "Optic UV Visor (85 R$)", Z = -13, Col = Color3.fromRGB(165, 110, 255) },
		{ Key = "UGC_LinemanBackpack", Asset = "Rig_LinemanBackpack", Label = "Lineman Copper Pack (120 R$)", Z = -6, Col = Color3.fromRGB(245, 168, 52) },
		{ Key = "UGC_AegisHardhat", Asset = "Rig_AegisHardhat", Label = "1974 Aegis Hardhat (65 R$)", Z = 1, Col = Color3.fromRGB(245, 200, 72) },
		{ Key = "UGC_SwitchboardPager", Asset = "Rig_SwitchboardPager", Label = "Switchboard Pager (55 R$)", Z = 8, Col = Color3.fromRGB(115, 210, 195) },
	}
	for _, spec in ipairs(ugcSpecs) do
		local ped = Instance.new("Model")
		ped.Name = "TryOn_" .. spec.Asset
		ped:SetAttribute("UGCKey", spec.Key)
		ped:SetAttribute("RigTemplateName", spec.Asset)
		ped.Parent = ugcFolder

		local base = makePart(ped, "Pedestal", Vector3.new(3.6, 2.8, 3.6), CFrame.new(42, 1.9, spec.Z), Color3.fromRGB(36, 42, 42), Enum.Material.Metal)
		ped.PrimaryPart = base
		makePart(ped, "RingGlow", Vector3.new(3.7, 0.14, 3.7), CFrame.new(42, 3.35, spec.Z), spec.Col, Enum.Material.Neon, false)

		local loadedRig = tryLoadUploadedModel(spec.Asset, spec.Asset)
		if loadedRig then
			local tmplCopy = loadedRig:Clone()
			tmplCopy.Parent = rigTemplates
			local bcf, bsz = loadedRig:GetBoundingBox()
			loadedRig:PivotTo(CFrame.new(42, 3.55 + bsz.Y * 0.5, spec.Z) * CFrame.Angles(0, math.rad(-90), 0) * bcf:Inverse() * loadedRig:GetPivot())
			loadedRig.Parent = ped
		else
			makePart(ped, "FallbackProp", Vector3.new(1.8, 1.4, 1.6), CFrame.new(42, 4.3, spec.Z), spec.Col, Enum.Material.Metal, false)
		end

		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Try On / Acquire UGC"
		prompt.ObjectText = spec.Label
		prompt.HoldDuration = 0.2
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = base
		CollectionService:AddTag(ped, "UGCTryOnProp")
	end
	addSignBoard(root, "East_UGCSign", CFrame.new(54.8, 10, -6) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(18, 3.5, 0.3), "AEGIS UGC TRY-ON LOCKER", "INTERACT WITH ANY SPLIT-SENSE RIG TO TRY IT ON YOUR AVATAR LIVE", Color3.fromRGB(108, 224, 196))

	-- 5. South Wall: 1974 Aegis Dispatch Briefing Board
	addSignBoard(
		root,
		"South_BriefingBoard",
		CFrame.new(0, 9.5, 42.8) * CFrame.Angles(0, math.rad(180), 0),
		Vector3.new(34, 9.5, 0.4),
		"RELAY STATION 9-B // CREW BRIEFING (1-4P)",
		"ACOUSTIC (EAR): 60-stud sonar rings through walls | OPTIC (EYE): [F] UV beam reveals ciphers & freezes Pale Static\nLINEMAN (HANDS): Clamps Surge Relays & revives allies | SWITCHBOARD (VOICE): [G] CCTV & Cantor Waveform\nCONTROLS: [1/2/3] Solo Hot-Swap  |  [Q] Walkie-Talkie Callout Wheel  |  [B] Requisition Shop  |  [M] Ambient Mute",
		Color3.fromRGB(242, 176, 62)
	)

	return root
end

return LobbyMapBuilder

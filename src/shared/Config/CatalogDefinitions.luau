--!strict
-- Typed registry for Dead Air non-P2W Robux Gamepasses, DevProducts, Bundles,
-- Lobby UGC Try-On Accessories, and deterministic 48h rotating Black-Box Telemetry shop.
-- Set Id fields to published Roblox Creator Hub IDs before live release (0 = Studio test stub).

export type ProductKind = "Gamepass" | "DevProduct" | "UGC" | "TelemetryCosmetic"

export type CatalogEntry = {
	Id: number,
	Key: string,
	DisplayName: string,
	Kind: ProductKind,
	RobuxPrice: number?,
	TelemetryPrice: number?,
	Category: string,
	Description: string,
}

local CatalogDefinitions = {}

-- Place IDs for Two-Place Universe TeleportService handoff (populate RunPlaceId upon publish)
CatalogDefinitions.Universe = {
	RunPlaceId = 96872326465220, -- Current Dead Air Run Place ID
	LobbyPlaceId = 0, -- Populate once Surface Lobby Place is published
}

CatalogDefinitions.DevProducts = {
	EmergencySurgeRevive = {
		Id = 0,
		Key = "EmergencySurgeRevive",
		DisplayName = "Emergency Surge Revive",
		Kind = "DevProduct",
		RobuxPrice = 35,
		Category = "Revive",
		Description = "Revive mid-sector w/ 5s invuln. Capped 1/run; locked in Escape climax; forfeits Zero-Death/Hardcore S.",
	},
	GiftSurgeRevive = {
		Id = 0,
		Key = "GiftSurgeRevive",
		DisplayName = "Gift Emergency Surge Revive",
		Kind = "DevProduct",
		RobuxPrice = 35,
		Category = "Gifting",
		Description = "Rescue a Downed or Signal Ghost teammate (counts toward recipient's 1/run cap).",
	},
	Crew2xTelemetry = {
		Id = 0,
		Key = "Crew2xTelemetry",
		DisplayName = "Crew 2x Telemetry Booster",
		Kind = "DevProduct",
		RobuxPrice = 49,
		Category = "Social",
		Description = "+100% earned Black-Box Telemetry for the entire 1-4P lobby for 1 run.",
	},
	TelemetryPack_500 = {
		Id = 0,
		Key = "TelemetryPack_500",
		DisplayName = "500 Black-Box Telemetry",
		Kind = "DevProduct",
		RobuxPrice = 79,
		Category = "Currency",
		Description = "Direct cosmetic requisition credit (non-P2W).",
	},
	TelemetryPack_1500 = {
		Id = 0,
		Key = "TelemetryPack_1500",
		DisplayName = "1,500 Black-Box Telemetry",
		Kind = "DevProduct",
		RobuxPrice = 199,
		Category = "Currency",
		Description = "Direct cosmetic requisition credit (non-P2W).",
	},
	TelemetryPack_4000 = {
		Id = 0,
		Key = "TelemetryPack_4000",
		DisplayName = "4,000 Black-Box Telemetry",
		Kind = "DevProduct",
		RobuxPrice = 449,
		Category = "Currency",
		Description = "Direct cosmetic requisition credit (non-P2W).",
	},
} :: { [string]: CatalogEntry }

CatalogDefinitions.Gamepasses = {
	VIP_SeniorContractor = {
		Id = 0,
		Key = "VIP_SeniorContractor",
		DisplayName = "Aegis Senior Contractor (VIP)",
		Kind = "Gamepass",
		RobuxPrice = 299,
		Category = "Pass",
		Description = "+25% Telemetry, Gold Callsign, Brass & Bakelite Rig finish, Elevator Tape Deck priority.",
	},
	CustomRunModifiers = {
		Id = 0,
		Key = "CustomRunModifiers",
		DisplayName = "Custom Run Modifiers Panel",
		Kind = "Gamepass",
		RobuxPrice = 199,
		Category = "Pass",
		Description = "Host run mutators (Permanent Blackout, Double Cantor, Fast UV Overheat) shared with whole lobby.",
	},
	RailCarCustomization = {
		Id = 0,
		Key = "RailCarCustomization",
		DisplayName = "Rail-Car & Rig Customization Pack",
		Kind = "Gamepass",
		RobuxPrice = 149,
		Category = "Pass",
		Description = "4 saved Rig cosmetic presets + Armored Rail-Car cabin decor slots.",
	},
	PortableCassetteDeck = {
		Id = 0,
		Key = "PortableCassetteDeck",
		DisplayName = "Portable Cassette Deck",
		Kind = "Gamepass",
		RobuxPrice = 99,
		Category = "Pass",
		Description = "Play unlocked 1970s dark-ambient cassette tapes in the staging elevator & Airlocks.",
	},
} :: { [string]: CatalogEntry }

CatalogDefinitions.UGCAccessories = {
	UGC_AcousticHeadset = {
		Id = 0,
		Key = "UGC_AcousticHeadset",
		DisplayName = "Acoustic Directional Sonar Headset",
		Kind = "UGC",
		RobuxPrice = 75,
		Category = "UGC",
		Description = "Published from assets/exports/rigs/rig_acoustic_headset.glb (432 tris, UGC-safe).",
	},
	UGC_OpticVisor = {
		Id = 0,
		Key = "UGC_OpticVisor",
		DisplayName = "Optic UV Spectrometer Visor",
		Kind = "UGC",
		RobuxPrice = 85,
		Category = "UGC",
		Description = "Published from assets/exports/rigs/rig_optic_visor.glb (368 tris, UGC-safe).",
	},
	UGC_LinemanBackpack = {
		Id = 0,
		Key = "UGC_LinemanBackpack",
		DisplayName = "Lineman Copper Grounding Backpack",
		Kind = "UGC",
		RobuxPrice = 120,
		Category = "UGC",
		Description = "Published from assets/exports/rigs/rig_lineman_backpack.glb (404 tris, UGC-safe).",
	},
	UGC_AegisHardhat = {
		Id = 0,
		Key = "UGC_AegisHardhat",
		DisplayName = "1974 Aegis Grid Salvage Hardhat",
		Kind = "UGC",
		RobuxPrice = 65,
		Category = "UGC",
		Description = "Published from assets/exports/rigs/rig_aegis_hardhat.glb (492 tris, UGC-safe).",
	},
	UGC_SwitchboardPager = {
		Id = 0,
		Key = "UGC_SwitchboardPager",
		DisplayName = "Handheld Switchboard Pager",
		Kind = "UGC",
		RobuxPrice = 55,
		Category = "UGC",
		Description = "Published from assets/exports/rigs/rig_switchboard_pager.glb (236 tris, UGC-safe).",
	},
} :: { [string]: CatalogEntry }

-- Rotating 48h Black-Box Telemetry Cosmetic Pool (zero loot boxes, transparent direct buy)
CatalogDefinitions.RotatingPool = {
	{ Id = 0, Key = "Skin_WeatheredBrass", DisplayName = "Weathered Brass Rig Finish", Kind = "TelemetryCosmetic", TelemetryPrice = 950, Category = "RigSkin", Description = "1974 oxidized brass chassis finish." },
	{ Id = 0, Key = "Skin_SovietBakelite", DisplayName = "Bakelite Charcoal Rig Finish", Kind = "TelemetryCosmetic", TelemetryPrice = 850, Category = "RigSkin", Description = "Matte insulated bakelite rig trim." },
	{ Id = 0, Key = "CRT_1979Amber", DisplayName = "1979 Amber CRT Phosphor", Kind = "TelemetryCosmetic", TelemetryPrice = 400, Category = "CRTPalette", Description = "Warm amber oscilloscope & terminal palette." },
	{ Id = 0, Key = "CRT_IceBlue", DisplayName = "Ice-Blue Oscilloscope Palette", Kind = "TelemetryCosmetic", TelemetryPrice = 450, Category = "CRTPalette", Description = "Cold deep-bedrock phosphor tint." },
	{ Id = 0, Key = "Chirp_GeigerClick", DisplayName = "Geiger Click Radio Chirp", Kind = "TelemetryCosmetic", TelemetryPrice = 250, Category = "RadioChirp", Description = "Crisp dosimeter click on walkie-talkie callouts." },
	{ Id = 0, Key = "Chirp_MorsePulse", DisplayName = "Morse Pulse Radio Chirp", Kind = "TelemetryCosmetic", TelemetryPrice = 200, Category = "RadioChirp", Description = "4.7 Hz telegraph tone on callouts." },
	{ Id = 0, Key = "Decor_TurbineBobble", DisplayName = "Mini Copper Turbine Bobblehead", Kind = "TelemetryCosmetic", TelemetryPrice = 350, Category = "RailCarDecor", Description = "Dashboard decor for the Armored Rail-Car." },
	{ Id = 0, Key = "Title_ChiefEngineer", DisplayName = "Callsign: CHIEF ENGINEER", Kind = "TelemetryCosmetic", TelemetryPrice = 300, Category = "Callsign", Description = "Surface lobby radio callsign badge." },
} :: { CatalogEntry }

-- Cosmetic visual/audio lookup tables (M6.1)
export type CRTPaletteStyle = {
	Key: string,
	DisplayName: string,
	ChassisBg: Color3,
	ChassisHeader: Color3,
	CRTScreenBg: Color3,
	SlotBg: Color3,
	SlotBorder: Color3,
	Accent: Color3,
	Primary: Color3,
	TextPrimary: Color3,
	TextMuted: Color3,
}

CatalogDefinitions.CosmeticCategories = {
	"RigSkin",
	"CRTPalette",
	"RadioChirp",
	"RailCarDecor",
	"Callsign",
} :: { string }

CatalogDefinitions.RigSkinSuffixes = {
	Skin_WeatheredBrass = "WeatheredBrass",
	Skin_SovietBakelite = "SovietBakelite",
} :: { [string]: string }

CatalogDefinitions.CRTPalettes = {
	Default = {
		Key = "Default",
		DisplayName = "Aegis Tactical Slate",
		ChassisBg = Color3.fromRGB(12, 21, 30),
		ChassisHeader = Color3.fromRGB(17, 32, 46),
		CRTScreenBg = Color3.fromRGB(7, 16, 26),
		SlotBg = Color3.fromRGB(20, 38, 54),
		SlotBorder = Color3.fromRGB(62, 148, 188),
		Accent = Color3.fromRGB(246, 178, 46),
		Primary = Color3.fromRGB(84, 210, 236),
		TextPrimary = Color3.fromRGB(228, 244, 252),
		TextMuted = Color3.fromRGB(146, 184, 204),
	},
	CRT_1979Amber = {
		Key = "CRT_1979Amber",
		DisplayName = "1979 Amber CRT Phosphor",
		ChassisBg = Color3.fromRGB(22, 16, 10),
		ChassisHeader = Color3.fromRGB(34, 24, 13),
		CRTScreenBg = Color3.fromRGB(16, 11, 5),
		SlotBg = Color3.fromRGB(38, 27, 15),
		SlotBorder = Color3.fromRGB(178, 124, 42),
		Accent = Color3.fromRGB(255, 196, 76),
		Primary = Color3.fromRGB(248, 178, 58),
		TextPrimary = Color3.fromRGB(255, 234, 192),
		TextMuted = Color3.fromRGB(196, 156, 98),
	},
	CRT_IceBlue = {
		Key = "CRT_IceBlue",
		DisplayName = "Ice-Blue Oscilloscope",
		ChassisBg = Color3.fromRGB(10, 16, 24),
		ChassisHeader = Color3.fromRGB(15, 25, 38),
		CRTScreenBg = Color3.fromRGB(6, 11, 19),
		SlotBg = Color3.fromRGB(19, 31, 46),
		SlotBorder = Color3.fromRGB(72, 148, 204),
		Accent = Color3.fromRGB(124, 218, 255),
		Primary = Color3.fromRGB(116, 212, 255),
		TextPrimary = Color3.fromRGB(222, 242, 255),
		TextMuted = Color3.fromRGB(142, 182, 212),
	},
} :: { [string]: CRTPaletteStyle }

CatalogDefinitions.RadioChirps = {
	Default = "RadioChirp",
	Chirp_GeigerClick = "Chirp_GeigerClick",
	Chirp_MorsePulse = "Chirp_MorsePulse",
} :: { [string]: string }

CatalogDefinitions.CallsignTitles = {
	Title_ChiefEngineer = "CHIEF ENGINEER",
} :: { [string]: string }

function CatalogDefinitions.FindCosmeticByKey(key: string): CatalogEntry?
	for _, entry in ipairs(CatalogDefinitions.RotatingPool) do
		if entry.Key == key then
			return entry
		end
	end
	return nil
end

function CatalogDefinitions.GetCRTPalette(key: string?): CRTPaletteStyle
	if key and CatalogDefinitions.CRTPalettes[key] then
		return CatalogDefinitions.CRTPalettes[key]
	end
	return CatalogDefinitions.CRTPalettes.Default
end

-- Deterministic 48-hour UTC epoch rotation returning 6 active shop slots across all servers
function CatalogDefinitions.GetActiveRotation(utcSeconds: number?): { CatalogEntry }
	local now = utcSeconds or os.time()
	local bucket = math.floor(now / (48 * 3600))
	local pool = CatalogDefinitions.RotatingPool
	local n = #pool
	local selected: { CatalogEntry } = {}
	for i = 0, math.min(5, n - 1) do
		local idx = ((bucket * 3 + i) % n) + 1
		table.insert(selected, pool[idx])
	end
	return selected
end

return CatalogDefinitions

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

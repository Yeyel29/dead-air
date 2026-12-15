--!strict
-- Typed registry for Blender -> Open Cloud -> Roblox Studio assets.
-- An AssetId of 0 signals the greybox placeholder should remain active.

export type AssetCategory = "HeroProp" | "ModularKit" | "SplitSenseRig" | "Entity" | "LobbyProp"

export type AssetEntry = {
	AssetId: number,
	Category: AssetCategory,
	ExportFile: string,
	PivotRule: "FloorCenter" | "WallBackCenter" | "GridCorner" | "R15Attachment",
	Notes: string?,
}

local AssetManifest = {}

AssetManifest.Entries = {
	-- Milestone 0 Calibration Prop
	SurgeRelayBox = {
		AssetId = 86219148031256,
		Category = "HeroProp",
		ExportFile = "assets/exports/props/surge_relay_box.glb",
		PivotRule = "WallBackCenter",
		Notes = "Calibrated wall-mounted 1974 high-voltage surge relay box (2.68 x 1.38 x 3.65 studs, 1,132 tris)",
	},

	-- Milestone 2.3 Sector 1 Hero Machinery & Interactables
	Prop_S1_HydroTurbine = {
		AssetId = 113221966353432,
		Category = "HeroProp",
		ExportFile = "assets/exports/props/prop_s1_hydro_turbine.glb",
		PivotRule = "FloorCenter",
	},
	Prop_S1_BreakerPanel = {
		AssetId = 105040647156963,
		Category = "HeroProp",
		ExportFile = "assets/exports/props/prop_s1_breaker_panel.glb",
		PivotRule = "WallBackCenter",
	},
	Prop_S1_CassetteDeck = {
		AssetId = 91616325451588,
		Category = "HeroProp",
		ExportFile = "assets/exports/props/prop_s1_cassette_deck.glb",
		PivotRule = "FloorCenter",
	},
	Prop_S1_TelemetryReel = {
		AssetId = 119945531490630,
		Category = "HeroProp",
		ExportFile = "assets/exports/props/prop_s1_telemetry_reel.glb",
		PivotRule = "FloorCenter",
	},
	Prop_S1_AirlockWorkbench = {
		AssetId = 137822765425639,
		Category = "HeroProp",
		ExportFile = "assets/exports/props/prop_s1_airlock_workbench.glb",
		PivotRule = "FloorCenter",
	},

	-- Milestone 3A Sector 2 Hero Props & Pale Static Entity
	Prop_RailCar = {
		AssetId = 124906352759549,
		Category = "HeroProp",
		ExportFile = "assets/exports/sector2/prop_rail_car.glb",
		PivotRule = "FloorCenter",
	},
	Prop_S2_RelayDish = {
		AssetId = 97729948741932,
		Category = "HeroProp",
		ExportFile = "assets/exports/sector2/prop_s2_relay_dish.glb",
		PivotRule = "FloorCenter",
	},
	Prop_S2_CCTVCam = {
		AssetId = 129106391455168,
		Category = "HeroProp",
		ExportFile = "assets/exports/sector2/prop_s2_cctv_cam.glb",
		PivotRule = "WallBackCenter",
	},
	Entity_PaleStatic = {
		AssetId = 133877141870830,
		Category = "Entity",
		ExportFile = "assets/exports/sector2/entity_pale_static_v2.glb",
		PivotRule = "FloorCenter",
		Notes = "Redesigned articulated Pale Static (1,548 tris, 1024 PBR, antennae + ribcage + static core + claws)",
	},
	Entity_LineEater = {
		AssetId = 106360286796668,
		Category = "Entity",
		ExportFile = "assets/exports/props/entity_line_eater.glb",
		PivotRule = "FloorCenter",
		Notes = "Grid Parasite (2,228 tris, 1024 PBR, burst breaker jaws, hazard stripes, 6 clamp legs, cable coils)",
	},
	Entity_Disjointed = {
		AssetId = 106772890643416,
		Category = "Entity",
		ExportFile = "assets/exports/sector2/entity_disjointed.glb",
		PivotRule = "FloorCenter",
		Notes = "Entity-074 The Disjointed / Cantor (1,712 tris, 1024 PBR, studded shoulders, split crimson jaw, tar ooze)",
	},

	-- Milestone 3B Sector 3 Hero Props
	Prop_S3_ServerBank = {
		AssetId = 131734730609462,
		Category = "HeroProp",
		ExportFile = "assets/exports/sector3/prop_s3_server_bank.glb",
		PivotRule = "FloorCenter",
	},
	Prop_S3_AscentLever = {
		AssetId = 91862177409892,
		Category = "HeroProp",
		ExportFile = "assets/exports/sector3/prop_s3_ascent_lever.glb",
		PivotRule = "WallBackCenter",
	},

	-- Milestone 4 Surface Lobby Hero Props
	Prop_Lobby_CRTTerminal = {
		AssetId = 88497347482923,
		Category = "LobbyProp",
		ExportFile = "assets/exports/lobby/prop_lobby_crt_terminal.glb",
		PivotRule = "FloorCenter",
	},
	Prop_Lobby_UGCRack = {
		AssetId = 90095220575428,
		Category = "LobbyProp",
		ExportFile = "assets/exports/lobby/prop_lobby_ugc_rack.glb",
		PivotRule = "FloorCenter",
	},

	-- Milestone 2.1 Modular Industrial Kit (10 pieces, <= 250 tris each)
	Kit_PipeStraight_16 = {
		AssetId = 132290170891245,
		Category = "ModularKit",
		ExportFile = "assets/exports/kit/kit_pipe_straight_16.glb",
		PivotRule = "GridCorner",
	},
	Kit_PipeElbow_90 = {
		AssetId = 125894877038756,
		Category = "ModularKit",
		ExportFile = "assets/exports/kit/kit_pipe_elbow_90.glb",
		PivotRule = "GridCorner",
	},
	Kit_PipeTee_Valve = {
		AssetId = 102065268547273,
		Category = "ModularKit",
		ExportFile = "assets/exports/kit/kit_pipe_tee.glb",
		PivotRule = "GridCorner",
	},
	Kit_CableTray_16 = {
		AssetId = 91207530241115,
		Category = "ModularKit",
		ExportFile = "assets/exports/kit/kit_cable_tray_16.glb",
		PivotRule = "GridCorner",
	},
	Kit_FloorGrate_8x8 = {
		AssetId = 73362103248803,
		Category = "ModularKit",
		ExportFile = "assets/exports/kit/kit_floor_grate_8x8.glb",
		PivotRule = "FloorCenter",
	},
	Kit_Pillar_12 = {
		AssetId = 89288437637546,
		Category = "ModularKit",
		ExportFile = "assets/exports/kit/kit_pillar_12.glb",
		PivotRule = "FloorCenter",
	},
	Kit_Railing_8 = {
		AssetId = 115854863977147,
		Category = "ModularKit",
		ExportFile = "assets/exports/kit/kit_railing_8.glb",
		PivotRule = "FloorCenter",
	},
	Kit_WallVent = {
		AssetId = 90742044978685,
		Category = "ModularKit",
		ExportFile = "assets/exports/kit/kit_wall_vent.glb",
		PivotRule = "WallBackCenter",
	},
	Kit_CagedLamp = {
		AssetId = 83504520271285,
		Category = "ModularKit",
		ExportFile = "assets/exports/kit/kit_caged_lamp.glb",
		PivotRule = "GridCorner",
	},
	Kit_DoorFrame_10 = {
		AssetId = 122304056810486,
		Category = "ModularKit",
		ExportFile = "assets/exports/kit/kit_door_frame_10.glb",
		PivotRule = "FloorCenter",
	},

	-- Milestone 2.2 UGC-Safe Split-Sense Rigs (<= 4,000 tris, single 1024 PBR atlas)
	Rig_AcousticHeadset = {
		AssetId = 102031086871452,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/rig_acoustic_headset.glb",
		PivotRule = "R15Attachment",
	},
	Rig_OpticVisor = {
		AssetId = 77235642430901,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/rig_optic_visor.glb",
		PivotRule = "R15Attachment",
	},
	Rig_LinemanBackpack = {
		AssetId = 84084146147762,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/rig_lineman_backpack.glb",
		PivotRule = "R15Attachment",
	},
	Rig_AegisHardhat = {
		AssetId = 92997575942727,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/rig_aegis_hardhat.glb",
		PivotRule = "R15Attachment",
	},
	Rig_SwitchboardPager = {
		AssetId = 74032642870458,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/rig_switchboard_pager.glb",
		PivotRule = "R15Attachment",
	},

	-- Milestone 6.1 Full Blender PBR Cosmetic Skins & Rail-Car Decor
	Prop_Decor_TurbineBobble = {
		AssetId = 103413444335744,
		Category = "HeroProp",
		ExportFile = "assets/exports/sector2/prop_decor_turbine_bobble.glb",
		PivotRule = "FloorCenter",
		Notes = "Mini Copper Hydro-Turbine Dashboard Bobblehead (1,232 tris, baked 1024 PBR)",
	},
	Rig_AcousticHeadset_WeatheredBrass = {
		AssetId = 110699855247911,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/skins/rig_acoustic_headset_weathered_brass.glb",
		PivotRule = "R15Attachment",
	},
	Rig_OpticVisor_WeatheredBrass = {
		AssetId = 108418704942480,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/skins/rig_optic_visor_weathered_brass.glb",
		PivotRule = "R15Attachment",
	},
	Rig_LinemanBackpack_WeatheredBrass = {
		AssetId = 90152553446803,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/skins/rig_lineman_backpack_weathered_brass.glb",
		PivotRule = "R15Attachment",
	},
	Rig_AegisHardhat_WeatheredBrass = {
		AssetId = 103679443119786,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/skins/rig_aegis_hardhat_weathered_brass.glb",
		PivotRule = "R15Attachment",
	},
	Rig_SwitchboardPager_WeatheredBrass = {
		AssetId = 122838720402139,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/skins/rig_switchboard_pager_weathered_brass.glb",
		PivotRule = "R15Attachment",
	},
	Rig_AcousticHeadset_SovietBakelite = {
		AssetId = 138121553675252,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/skins/rig_acoustic_headset_soviet_bakelite.glb",
		PivotRule = "R15Attachment",
	},
	Rig_OpticVisor_SovietBakelite = {
		AssetId = 103615638199337,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/skins/rig_optic_visor_soviet_bakelite.glb",
		PivotRule = "R15Attachment",
	},
	Rig_LinemanBackpack_SovietBakelite = {
		AssetId = 107051293530272,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/skins/rig_lineman_backpack_soviet_bakelite.glb",
		PivotRule = "R15Attachment",
	},
	Rig_AegisHardhat_SovietBakelite = {
		AssetId = 120032096671829,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/skins/rig_aegis_hardhat_soviet_bakelite.glb",
		PivotRule = "R15Attachment",
	},
	Rig_SwitchboardPager_SovietBakelite = {
		AssetId = 110975980655256,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/skins/rig_switchboard_pager_soviet_bakelite.glb",
		PivotRule = "R15Attachment",
	},
} :: { [string]: AssetEntry }

-- Skeletal Animation Clip IDs (0 = unpublished fallback; populated in M6.2)
AssetManifest.Animations = {
	PaleStatic_IdleStalk = 0,
	PaleStatic_UVFreezeSnap = 0,
	PaleStatic_DarkPhase = 0,
	PaleStatic_Lunge = 0,
} :: { [string]: number }

function AssetManifest.GetAnimationUri(key: string): string?
	local id = AssetManifest.Animations[key]
	if not id or id <= 0 then
		return nil
	end
	return "rbxassetid://" .. tostring(id)
end

function AssetManifest.GetRigTemplateName(baseRigName: string, skinSuffix: string?): string
	if skinSuffix and skinSuffix ~= "" then
		local candidate = baseRigName .. "_" .. skinSuffix
		if AssetManifest.Entries[candidate] then
			return candidate
		end
	end
	return baseRigName
end

function AssetManifest.Get(key: string): AssetEntry?
	return AssetManifest.Entries[key]
end

function AssetManifest.IsUploaded(key: string): boolean
	local entry = AssetManifest.Entries[key]
	return entry ~= nil and entry.AssetId > 0
end

function AssetManifest.GetAssetUri(key: string): string?
	local entry = AssetManifest.Entries[key]
	if not entry or entry.AssetId <= 0 then
		return nil
	end
	return "rbxassetid://" .. tostring(entry.AssetId)
end

function AssetManifest.Count(): number
	local total = 0
	for _ in pairs(AssetManifest.Entries) do
		total += 1
	end
	return total
end

return AssetManifest

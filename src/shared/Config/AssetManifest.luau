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

	-- Milestone 2.2 UGC-Safe Split-Sense Rigs (<= 4,000 tris, single 1024 PBR atlas)
	Rig_AcousticHeadset = {
		AssetId = 0,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/rig_acoustic_headset.glb",
		PivotRule = "R15Attachment",
	},
	Rig_OpticVisor = {
		AssetId = 0,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/rig_optic_visor.glb",
		PivotRule = "R15Attachment",
	},
	Rig_LinemanBackpack = {
		AssetId = 0,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/rig_lineman_backpack.glb",
		PivotRule = "R15Attachment",
	},
	Rig_AegisHardhat = {
		AssetId = 0,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/rig_aegis_hardhat.glb",
		PivotRule = "R15Attachment",
	},
	Rig_SwitchboardPager = {
		AssetId = 0,
		Category = "SplitSenseRig",
		ExportFile = "assets/exports/rigs/rig_switchboard_pager.glb",
		PivotRule = "R15Attachment",
	},
} :: { [string]: AssetEntry }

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

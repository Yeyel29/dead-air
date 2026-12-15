--!strict
-- Single source of truth for Relay Station 9-B expanded multi-room facility coordinates.
-- Used by FacilityMapController ([Tab] Tactical Blueprint Map) to render accurate 1:1 room schematics.

export type RoomRect = {
	Id: string,
	Label: string,
	X1: number,
	Z1: number,
	X2: number,
	Z2: number,
	Accent: Color3?,
}

export type SectorBlueprint = {
	SectorNum: number,
	Code: string,
	Title: string,
	MinX: number,
	MaxX: number,
	MinZ: number,
	MaxZ: number,
	Rooms: { RoomRect },
}

local FacilityLayout = {}

FacilityLayout.Sectors = {
	[1] = {
		SectorNum = 1,
		Code = "S-01",
		Title = "SECTOR 1 // HYDRO-ELECTRIC INTAKE",
		MinX = 22,
		MaxX = 138,
		MinZ = -12,
		MaxZ = 98,
		Rooms = {
			{ Id = "Entry", Label = "ENTRY\nSPAWN", X1 = 72, Z1 = -8, X2 = 88, Z2 = 8 },
			{ Id = "SouthCorr", Label = "INTAKE\nSPINE", X1 = 72, Z1 = 8, X2 = 88, Z2 = 40 },
			{ Id = "WestPass", Label = "", X1 = 60, Z1 = 14, X2 = 72, Z2 = 28 },
			{ Id = "EastPass", Label = "", X1 = 88, Z1 = 14, X2 = 100, Z2 = 28 },
			{ Id = "CentralHall", Label = "TURBINE\nHALL", X1 = 60, Z1 = 40, X2 = 100, Z2 = 76, Accent = Color3.fromRGB(78, 195, 220) },
			{ Id = "WestWork", Label = "CHAIN-LINK\nWORKSHOP", X1 = 26, Z1 = 10, X2 = 60, Z2 = 42, Accent = Color3.fromRGB(242, 176, 54) },
			{ Id = "WestQuar", Label = "QUARANTINE\nCORRIDOR", X1 = 26, Z1 = 42, X2 = 60, Z2 = 74, Accent = Color3.fromRGB(215, 130, 62) },
			{ Id = "EastRadio", Label = "RADIO &\nCONTROL", X1 = 100, Z1 = 10, X2 = 134, Z2 = 42, Accent = Color3.fromRGB(92, 212, 185) },
			{ Id = "EastPump", Label = "AUX PUMP\nWING", X1 = 100, Z1 = 42, X2 = 134, Z2 = 74, Accent = Color3.fromRGB(78, 195, 220) },
			{ Id = "Airlock12", Label = "AIRLOCK\n1-2", X1 = 72, Z1 = 76, X2 = 88, Z2 = 94, Accent = Color3.fromRGB(88, 236, 168) },
		},
	},
	[2] = {
		SectorNum = 2,
		Code = "S-02",
		Title = "SECTOR 2 // RELAY ARRAY & ARCHIVE",
		MinX = 22,
		MaxX = 138,
		MinZ = 90,
		MaxZ = 182,
		Rooms = {
			{ Id = "Gallery", Label = "RAIL-CAR &\nGALLERY", X1 = 60, Z1 = 94, X2 = 100, Z2 = 162, Accent = Color3.fromRGB(78, 195, 220) },
			{ Id = "WestCageS", Label = "QUARANTINE\nSTORAGE", X1 = 26, Z1 = 102, X2 = 60, Z2 = 130, Accent = Color3.fromRGB(215, 130, 62) },
			{ Id = "WestCageN", Label = "WEST DISH\nCAGE", X1 = 26, Z1 = 130, X2 = 60, Z2 = 158, Accent = Color3.fromRGB(186, 136, 255) },
			{ Id = "EastArch", Label = "SIGNAL\nARCHIVE", X1 = 100, Z1 = 102, X2 = 134, Z2 = 130, Accent = Color3.fromRGB(242, 176, 54) },
			{ Id = "EastCourt", Label = "DEEP ARRAY\nCOURTYARD", X1 = 100, Z1 = 130, X2 = 134, Z2 = 158, Accent = Color3.fromRGB(186, 136, 255) },
			{ Id = "Airlock23", Label = "AIRLOCK\n2-3", X1 = 72, Z1 = 162, X2 = 88, Z2 = 178, Accent = Color3.fromRGB(88, 236, 168) },
		},
	},
	[3] = {
		SectorNum = 3,
		Code = "S-03",
		Title = "SECTOR 3 // DEEP BEDROCK SERVER CORE",
		MinX = 22,
		MaxX = 138,
		MinZ = 174,
		MaxZ = 258,
		Rooms = {
			{ Id = "CoreSpine", Label = "CENTRAL\nMAINFRAME", X1 = 60, Z1 = 178, X2 = 100, Z2 = 236, Accent = Color3.fromRGB(78, 195, 220) },
			{ Id = "WestCool", Label = "COOLING\nVAULT", X1 = 26, Z1 = 184, X2 = 60, Z2 = 232, Accent = Color3.fromRGB(92, 182, 235) },
			{ Id = "EastTape", Label = "TAPE ARCHIVE\nVAULT", X1 = 100, Z1 = 184, X2 = 134, Z2 = 232, Accent = Color3.fromRGB(92, 212, 185) },
			{ Id = "ElevBay", Label = "FREIGHT\nELEVATOR", X1 = 72, Z1 = 236, X2 = 88, Z2 = 254, Accent = Color3.fromRGB(242, 176, 54) },
		},
	},
}

function FacilityLayout.GetSectorForZ(z: number): number
	if z > 170 then
		return 3
	elseif z > 90 then
		return 2
	end
	return 1
end

function FacilityLayout.GetBlueprint(sectorNum: number): SectorBlueprint
	return FacilityLayout.Sectors[sectorNum] or FacilityLayout.Sectors[1]
end

return FacilityLayout

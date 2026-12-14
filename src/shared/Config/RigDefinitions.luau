--!strict
-- Stat tables, sensory constants, and 1-4 player rig scaling for Dead Air.

export type RigRole = "Acoustic" | "Optic" | "Switchboard" | "Lineman" | "HotSwap"
export type FieldModule = "Acoustic" | "Optic" | "Lineman"

export type RoleMetadata = {
	DisplayName: string,
	Title: string,
	WalkSpeedMultiplier: number,
	AccentColor: Color3,
	Summary: string,
}

local RigDefinitions = {}

RigDefinitions.BaseWalkSpeed = 14
RigDefinitions.HotSwapSwitchDelay = 1.5 -- Seconds analog relay click-over lockout

RigDefinitions.HotSwapModules = {
	"Acoustic",
	"Optic",
	"Lineman",
} :: { FieldModule }

RigDefinitions.Optic = {
	MaxHeat = 100,
	HeatPerSecond = 25, -- Reaches 100 after 4.0s continuous beam
	CoolPerSecond = 20, -- Cools back down smoothly when off
	OverheatLockoutSeconds = 5.0,
	BeamRange = 48,
	BeamAngle = 38,
	NoiseRadiusStuds = 35,
	UVColor = Color3.fromRGB(150, 95, 255),
}

RigDefinitions.Acoustic = {
	SonarRangeStuds = 60,
	VisibilityRadiusStuds = 18,
	SonarPulseInterval = 2.2,
	SonarRingColor = Color3.fromRGB(95, 235, 195),
}

RigDefinitions.Lineman = {
	HelmetLampRange = 22,
	HelmetLampAngle = 55,
	ClampChannelSeconds = 2.0,
	ReviveTetherSeconds = 3.0,
}

RigDefinitions.Switchboard = {
	BackpackPlantDelay = 2.0,
	RailCarO2DrainPerSecond = 1.2,
}

RigDefinitions.Roles = {
	Acoustic = {
		DisplayName = "THE ACOUSTIC",
		Title = "The Ear",
		WalkSpeedMultiplier = 1.0,
		AccentColor = Color3.fromRGB(95, 235, 195),
		Summary = "60-stud through-wall sonar pulses | 18-stud monochrome static vision",
	},
	Optic = {
		DisplayName = "THE OPTIC",
		Title = "The Eye",
		WalkSpeedMultiplier = 1.0,
		AccentColor = Color3.fromRGB(165, 110, 255),
		Summary = "4.0s UV spectrometer reveals ciphers & freezes Pale Static | Loud cooling fan",
	},
	Lineman = {
		DisplayName = "THE LINEMAN",
		Title = "The Hands",
		WalkSpeedMultiplier = 0.88,
		AccentColor = Color3.fromRGB(245, 168, 52),
		Summary = "Exclusive clamp/splice/revive authority | 0.88x carry speed, dim helmet lamp",
	},
	Switchboard = {
		DisplayName = "THE SWITCHBOARD",
		Title = "The Voice",
		WalkSpeedMultiplier = 1.0,
		AccentColor = Color3.fromRGB(115, 210, 195),
		Summary = "CCTV, waveform analyzer, power routing & cipher manuals",
	},
	HotSwap = {
		DisplayName = "ANALOG HOT-SWAP RIG",
		Title = "Solo Salvage Rig",
		WalkSpeedMultiplier = 1.0,
		AccentColor = Color3.fromRGB(235, 195, 95),
		Summary = "1 active module at a time (Acoustic / Optic / Lineman) with 1.5s switch lockout",
	},
} :: { [RigRole]: RoleMetadata }

-- Ordered assignment list when 2-4 players join a Run server
RigDefinitions.CoopRoleOrder = {
	"Optic",
	"Lineman",
	"Acoustic",
	"Switchboard",
} :: { RigRole }

function RigDefinitions.IsValidHotSwapModule(moduleName: any): boolean
	return moduleName == "Acoustic" or moduleName == "Optic" or moduleName == "Lineman"
end

function RigDefinitions.IsValidRole(role: any): boolean
	return RigDefinitions.Roles[role] ~= nil
end

return RigDefinitions

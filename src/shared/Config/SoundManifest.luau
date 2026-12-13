--!strict
-- Logical sound cue registry for Dead Air.
-- Swap placeholder Roblox audio IDs here without touching gameplay controllers.

export type SoundGroupName = "Ambient" | "Entities" | "RigSFX" | "UI" | "VoiceRadio"

export type SoundEntry = {
	SoundId: number, -- 0 = silent/unassigned placeholder until Creator Store or custom ID is set
	Group: SoundGroupName,
	Volume: number,
	Looped: boolean,
	RollOffMin: number,
	RollOffMax: number,
}

local SoundManifest = {}

SoundManifest.Groups = {
	"Ambient",
	"Entities",
	"RigSFX",
	"UI",
	"VoiceRadio",
} :: { SoundGroupName }

SoundManifest.Entries = {
	CarrierHum_4_7Hz = {
		SoundId = 0,
		Group = "Ambient",
		Volume = 0.35,
		Looped = true,
		RollOffMin = 10,
		RollOffMax = 90,
	},
	AmbientDrip = {
		SoundId = 0,
		Group = "Ambient",
		Volume = 0.25,
		Looped = true,
		RollOffMin = 6,
		RollOffMax = 45,
	},
	RigHotSwapClick = {
		SoundId = 0,
		Group = "RigSFX",
		Volume = 0.6,
		Looped = false,
		RollOffMin = 4,
		RollOffMax = 25,
	},
	SonarPing = {
		SoundId = 0,
		Group = "RigSFX",
		Volume = 0.55,
		Looped = false,
		RollOffMin = 6,
		RollOffMax = 60,
	},
	OpticFanHum = {
		SoundId = 0,
		Group = "RigSFX",
		Volume = 0.45,
		Looped = true,
		RollOffMin = 5,
		RollOffMax = 35,
	},
	OpticOverheatHiss = {
		SoundId = 0,
		Group = "RigSFX",
		Volume = 0.7,
		Looped = false,
		RollOffMin = 6,
		RollOffMax = 40,
	},
	RelayClamp = {
		SoundId = 0,
		Group = "RigSFX",
		Volume = 0.65,
		Looped = false,
		RollOffMin = 6,
		RollOffMax = 35,
	},
	BreakerPrimeWhine = {
		SoundId = 0,
		Group = "RigSFX",
		Volume = 0.6,
		Looped = true,
		RollOffMin = 8,
		RollOffMax = 50,
	},
	LineEaterArc = {
		SoundId = 0,
		Group = "Entities",
		Volume = 0.85,
		Looped = false,
		RollOffMin = 12,
		RollOffMax = 80,
	},
	RadioChirp = {
		SoundId = 0,
		Group = "VoiceRadio",
		Volume = 0.5,
		Looped = false,
		RollOffMin = 8,
		RollOffMax = 60,
	},
	CRTKeyClack = {
		SoundId = 0,
		Group = "UI",
		Volume = 0.45,
		Looped = false,
		RollOffMin = 4,
		RollOffMax = 20,
	},
} :: { [string]: SoundEntry }

function SoundManifest.Get(key: string): SoundEntry?
	return SoundManifest.Entries[key]
end

function SoundManifest.GetSoundUri(key: string): string?
	local entry = SoundManifest.Entries[key]
	if not entry or entry.SoundId <= 0 then
		return nil
	end
	return "rbxassetid://" .. tostring(entry.SoundId)
end

return SoundManifest

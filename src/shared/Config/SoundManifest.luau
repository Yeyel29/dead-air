--!strict
-- Logical sound cue registry for Dead Air.
-- All IDs are verified free Roblox Creator Store assets (ProSoundEffects / APMOfficial).

export type SoundGroupName = "Ambient" | "Entities" | "RigSFX" | "UI" | "VoiceRadio"

export type SoundEntry = {
	SoundId: number,
	Group: SoundGroupName,
	Volume: number,
	Looped: boolean,
	RollOffMin: number,
	RollOffMax: number,
	PlaybackSpeed: number?,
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
	-- Deep subterranean 4.7 Hz carrier drone (APMOfficial: Heavy Drone 48)
	CarrierHum_4_7Hz = {
		SoundId = 1843827739,
		Group = "Ambient",
		Volume = 0.22,
		Looped = true,
		RollOffMin = 10,
		RollOffMax = 90,
		PlaybackSpeed = 0.85,
	},
	-- Cavernous pipe drips (ProSoundEffects: Water Drips Into Filled Bowl Cave 8)
	AmbientDrip = {
		SoundId = 9126190860,
		Group = "Ambient",
		Volume = 0.26,
		Looped = true,
		RollOffMin = 6,
		RollOffMax = 45,
		PlaybackSpeed = 1.0,
	},
	-- Heavy industrial rig toggle latch (ProSoundEffects: Toggle Switch Metal Industrial 66)
	RigHotSwapClick = {
		SoundId = 9120098454,
		Group = "RigSFX",
		Volume = 0.65,
		Looped = false,
		RollOffMin = 4,
		RollOffMax = 25,
		PlaybackSpeed = 1.0,
	},
	-- Acoustic harmonic sonar echo (ProSoundEffects: Beeps Harmonics 4)
	SonarPing = {
		SoundId = 9113395145,
		Group = "RigSFX",
		Volume = 0.5,
		Looped = false,
		RollOffMin = 6,
		RollOffMax = 60,
		PlaybackSpeed = 1.2,
	},
	-- Optic UV ballast/fan hum (ProSoundEffects: Pod Idle Constant Tone 1)
	OpticFanHum = {
		SoundId = 9125767459,
		Group = "RigSFX",
		Volume = 0.34,
		Looped = true,
		RollOffMin = 5,
		RollOffMax = 35,
		PlaybackSpeed = 1.15,
	},
	-- Optic thermal lockout vent hiss (ProSoundEffects: Medium Pressure Air Release 6)
	OpticOverheatHiss = {
		SoundId = 9116496074,
		Group = "RigSFX",
		Volume = 0.65,
		Looped = false,
		RollOffMin = 6,
		RollOffMax = 40,
		PlaybackSpeed = 1.25,
	},
	-- Lineman insulated relay clamp snap (ProSoundEffects: Fuse Box Switch Clicks 4)
	RelayClamp = {
		SoundId = 9114543680,
		Group = "RigSFX",
		Volume = 0.65,
		Looped = false,
		RollOffMin = 6,
		RollOffMax = 35,
		PlaybackSpeed = 1.0,
	},
	-- Breaker transformer priming whine (ProSoundEffects: Pod Idle Constant Tone 2)
	BreakerPrimeWhine = {
		SoundId = 9125767444,
		Group = "RigSFX",
		Volume = 0.45,
		Looped = true,
		RollOffMin = 8,
		RollOffMax = 50,
		PlaybackSpeed = 1.4,
	},
	-- Line-Eater high-voltage surge arc (ProSoundEffects: Lightning Flashes Electrical Burst 13)
	LineEaterArc = {
		SoundId = 9116275998,
		Group = "Entities",
		Volume = 0.85,
		Looped = false,
		RollOffMin = 12,
		RollOffMax = 80,
		PlaybackSpeed = 1.0,
	},
	-- Radio squelch chirp (ProSoundEffects: Static Many Various Length Bursts 24)
	RadioChirp = {
		SoundId = 9119583983,
		Group = "VoiceRadio",
		Volume = 0.42,
		Looped = false,
		RollOffMin = 8,
		RollOffMax = 60,
		PlaybackSpeed = 1.1,
	},
	-- Cosmetic Radio Chirp: Geiger Click (ProSoundEffects: Radio Bandwave 4)
	Chirp_GeigerClick = {
		SoundId = 9118014318,
		Group = "VoiceRadio",
		Volume = 0.48,
		Looped = false,
		RollOffMin = 8,
		RollOffMax = 60,
		PlaybackSpeed = 1.65,
	},
	-- Cosmetic Radio Chirp: Morse Pulse (ProSoundEffects: Graphics Beeps Rapid Monotone Beeps 2)
	Chirp_MorsePulse = {
		SoundId = 9114651908,
		Group = "VoiceRadio",
		Volume = 0.44,
		Looped = false,
		RollOffMin = 8,
		RollOffMax = 60,
		PlaybackSpeed = 1.2,
	},
	-- CRT terminal keypress beep (ProSoundEffects: Cordless Phone Rapid Dialing 2)
	CRTKeyClack = {
		SoundId = 9113941308,
		Group = "UI",
		Volume = 0.38,
		Looped = false,
		RollOffMin = 4,
		RollOffMax = 20,
		PlaybackSpeed = 1.0,
	},
	-- Tactile analog toggle click for HUD buttons (ProSoundEffects: Switch Click Toggle 2)
	UIButtonClick = {
		SoundId = 9119717523,
		Group = "UI",
		Volume = 0.4,
		Looped = false,
		RollOffMin = 4,
		RollOffMax = 20,
		PlaybackSpeed = 1.0,
	},
	-- Objective / terminal confirmation chime (ProSoundEffects: Musical Beeps Cluster 1)
	UIConfirmBeep = {
		SoundId = 9125706329,
		Group = "UI",
		Volume = 0.42,
		Looped = false,
		RollOffMin = 4,
		RollOffMax = 20,
		PlaybackSpeed = 1.0,
	},
	-- Server Core lockdown / escape klaxon (ProSoundEffects: Damage Zone Alarm 2)
	LockdownAlarm = {
		SoundId = 9114024787,
		Group = "Entities",
		Volume = 0.3,
		Looped = true,
		RollOffMin = 15,
		RollOffMax = 120,
		PlaybackSpeed = 0.9,
	},
	-- Defibrillator / Emergency Surge discharge (ProSoundEffects: Lightning Flashes Electrical Burst 11)
	SelfDefibSurge = {
		SoundId = 9116276051,
		Group = "RigSFX",
		Volume = 0.78,
		Looped = false,
		RollOffMin = 6,
		RollOffMax = 45,
		PlaybackSpeed = 1.05,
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

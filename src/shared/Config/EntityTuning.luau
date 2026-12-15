--!strict
-- Entity tuning, Downed/Signal Ghost constants, and 8-slot Anti-Silence Callout Wheel definitions.

local EntityTuning = {}

EntityTuning.LineEater = {
	BlackoutSeconds = 15.0,
	LethalRadiusStuds = 12.0,
	ArcDurationSeconds = 2.6,
	SoloAggressionMultiplier = 0.85,
}

EntityTuning.PaleStatic = {
	PatrolSpeed = 7.5,
	HuntSpeed = 11.2,
	DarkPhaseSpeed = 19.5,
	DarkPhaseSeconds = 1.35,
	LungeSeconds = 0.68,
	DetectionRadius = 38.0,
	AttackRadius = 3.4,
	UVFreezeRange = 48.0,
	UVFreezeAngleDeg = 55.0,
	AttackCooldown = 6.5,
}

EntityTuning.Cantor = {
	PatrolSpeed = 7.0,
	StalkSpeed = 9.5,
	LungeRadius = 3.8,
	WaveformDetectRange = 55.0,
	AttackCooldown = 7.0,
	MimicLines = {
		"OVER HERE... CLAMP THE RELAY...",
		"WAIT FOR ME... CORRIDOR C...",
		"POWER NOW... I'M AT BREAKER B...",
		"DON'T LEAVE ME IN THE DARK...",
	},
}

EntityTuning.Health = {
	BleedoutSeconds = 8.0, -- Dev testing value (restore to 25.0 for M4 release)
	DownedCrawlMultiplier = 0.35,
	LinemanReviveSeconds = 3.0,
	SoloSelfDefibSeconds = 2.0,
	ReviveInvulnSeconds = 5.0,
	AirlockReviveHealthFrac = 0.5,
}

EntityTuning.SignalGhost = {
	PingCooldownSeconds = 6.0,
	PingWords = { "LEFT", "FAKE", "POWER", "RUN" },
}

-- 8-slot Diegetic Walkie-Talkie Callout Wheel (Anti-Silence UX)
EntityTuning.Callouts = {
	{ Id = 1, Label = "Hold UV Here", Short = "HOLD UV", Color = Color3.fromRGB(165, 115, 255) },
	{ Id = 2, Label = "Footsteps / Entity Near", Short = "ENTITY NEAR!", Color = Color3.fromRGB(255, 110, 75) },
	{ Id = 3, Label = "Clamp Relay / Cut Breaker", Short = "CLAMP RELAY", Color = Color3.fromRGB(245, 175, 55) },
	{ Id = 4, Label = "Route Power Now!", Short = "POWER NOW!", Color = Color3.fromRGB(95, 235, 175) },
	{ Id = 5, Label = "Fake Teammate! (Mimic)", Short = "MIMIC / FAKE!", Color = Color3.fromRGB(255, 80, 95) },
	{ Id = 6, Label = "Seal Bulkhead", Short = "SEAL DOOR", Color = Color3.fromRGB(120, 210, 215) },
	{ Id = 7, Label = "Need Revive / Tether", Short = "NEED REVIVE!", Color = Color3.fromRGB(255, 195, 65) },
	{ Id = 8, Label = "Move to Airlock", Short = "TO AIRLOCK", Color = Color3.fromRGB(115, 240, 185) },
}

return EntityTuning

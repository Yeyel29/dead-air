--!strict
-- Client audio mixer and cue playback controller backed by SoundManifest.
-- Creates structured SoundGroups, subterranean reverb, and 2D/3D/looped playback APIs.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundManifest = require(Shared.Config.SoundManifest)

local SoundServiceController = {}

local soundGroups: { [string]: SoundGroup } = {}
local activeLoops: { [string]: Sound } = {}
local started = false
local ambientMuted = false

local GROUP_DEFAULT_VOLUMES: { [string]: number } = {
	Ambient = 0.75,
	Entities = 1.0,
	RigSFX = 0.9,
	UI = 0.85,
	VoiceRadio = 0.9,
}

local function getOrCreateGroup(name: string): SoundGroup
	local existing = SoundService:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = GROUP_DEFAULT_VOLUMES[name] or 1.0
	group.Parent = SoundService

	if name == "Ambient" or name == "Entities" then
		local reverb = Instance.new("ReverbSoundEffect")
		reverb.DecayTime = 2.6
		reverb.Density = 0.8
		reverb.Diffusion = 0.75
		reverb.DryLevel = 0
		reverb.WetLevel = -10
		reverb.Parent = group
	end

	return group
end

local function configureSound(sound: Sound, entry: SoundManifest.SoundEntry, volumeScale: number?)
	sound.SoundId = "rbxassetid://" .. tostring(entry.SoundId)
	sound.Volume = entry.Volume * (volumeScale or 1)
	sound.Looped = entry.Looped
	sound.PlaybackSpeed = entry.PlaybackSpeed or 1
	sound.RollOffMinDistance = entry.RollOffMin
	sound.RollOffMaxDistance = entry.RollOffMax
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.SoundGroup = soundGroups[entry.Group]
end

function SoundServiceController.Play2D(key: string, volumeScale: number?)
	if not started then
		SoundServiceController.Start()
	end
	local entry = SoundManifest.Get(key)
	if not entry or entry.SoundId <= 0 then
		return
	end

	local sound = Instance.new("Sound")
	sound.Name = "SFX_" .. key
	configureSound(sound, entry, volumeScale)
	sound.Looped = false
	sound.Parent = SoundService
	sound:Play()

	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, 10)
end

function SoundServiceController.Play3D(key: string, worldPosition: Vector3, volumeScale: number?)
	if not started then
		SoundServiceController.Start()
	end
	local entry = SoundManifest.Get(key)
	if not entry or entry.SoundId <= 0 then
		return
	end

	local emitter = Instance.new("Part")
	emitter.Name = "AudioEmitter_" .. key
	emitter.Size = Vector3.new(0.4, 0.4, 0.4)
	emitter.Position = worldPosition
	emitter.Anchored = true
	emitter.CanCollide = false
	emitter.CanQuery = false
	emitter.CanTouch = false
	emitter.Transparency = 1
	emitter.Parent = Workspace

	local sound = Instance.new("Sound")
	sound.Name = "SFX3D_" .. key
	configureSound(sound, entry, volumeScale)
	sound.Looped = false
	sound.Parent = emitter
	sound:Play()

	sound.Ended:Connect(function()
		emitter:Destroy()
	end)
	Debris:AddItem(emitter, 12)
end

function SoundServiceController.SetLoopActive(key: string, active: boolean, volumeScale: number?)
	if not started then
		SoundServiceController.Start()
	end

	local existing = activeLoops[key]
	if not active then
		if existing then
			existing:Stop()
			existing:Destroy()
			activeLoops[key] = nil
		end
		return
	end

	local entry = SoundManifest.Get(key)
	if not entry or entry.SoundId <= 0 then
		return
	end

	if existing then
		existing.Volume = entry.Volume * (volumeScale or 1)
		if not existing.IsPlaying then
			existing:Play()
		end
		return
	end

	local sound = Instance.new("Sound")
	sound.Name = "Loop_" .. key
	configureSound(sound, entry, volumeScale)
	sound.Looped = true
	sound.Parent = SoundService
	sound:Play()
	activeLoops[key] = sound
end

function SoundServiceController.IsAmbientMuted(): boolean
	return ambientMuted
end

function SoundServiceController.ToggleAmbientMute(): boolean
	if not started then
		SoundServiceController.Start()
	end
	ambientMuted = not ambientMuted
	local ambGroup = soundGroups["Ambient"]
	if ambGroup then
		ambGroup.Volume = if ambientMuted then 0 else (GROUP_DEFAULT_VOLUMES["Ambient"] or 0.75)
	end
	return ambientMuted
end

function SoundServiceController.Start()
	if started then
		return
	end
	started = true

	for _, groupName in ipairs(SoundManifest.Groups) do
		soundGroups[groupName] = getOrCreateGroup(groupName)
	end

	-- Start baseline subterranean ambiance immediately
	SoundServiceController.SetLoopActive("CarrierHum_4_7Hz", true)
	SoundServiceController.SetLoopActive("AmbientDrip", true)
end

return SoundServiceController

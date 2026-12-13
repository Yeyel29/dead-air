--!strict
-- Centralized RemoteEvent / RemoteFunction contract for Dead Air.
-- Server calls EnsureAll() on boot; clients read via GetEvent() / GetFunction().

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "DeadAirRemotes"

local Remotes = {}

Remotes.EventNames = {
	-- Split-Sense Rig state & Solo Hot-Swap
	RigSwitchRequested = "RigSwitchRequested",
	RigStateUpdated = "RigStateUpdated",
	OpticBeamToggled = "OpticBeamToggled",
	SonarPulseEmitted = "SonarPulseEmitted",

	-- Diegetic Panic Tasks (Turbines, Surge Relays, 2.5s Handshake, CRT)
	TaskActionRequested = "TaskActionRequested",
	TaskStateUpdated = "TaskStateUpdated",

	-- Entities, Health, Signal Ghost & Anti-Silence Callout Wheel
	EntityAlert = "EntityAlert",
	PlayerStatusUpdated = "PlayerStatusUpdated",
	CalloutBroadcast = "CalloutBroadcast",
	GhostPingRequested = "GhostPingRequested",
}

Remotes.FunctionNames = {
	GetMatchSnapshot = "GetMatchSnapshot",
}

local function getOrCreateFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end

	if RunService:IsServer() then
		local folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
		return folder
	end

	local waited = ReplicatedStorage:WaitForChild(FOLDER_NAME, 15)
	assert(waited and waited:IsA("Folder"), "[Dead Air][Remotes] Timed out waiting for DeadAirRemotes folder")
	return waited
end

function Remotes.EnsureAll(): Folder
	assert(RunService:IsServer(), "[Dead Air][Remotes] EnsureAll() must only be called on the server")
	local folder = getOrCreateFolder()

	for _, eventName in pairs(Remotes.EventNames) do
		if not folder:FindFirstChild(eventName) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = eventName
			remote.Parent = folder
		end
	end

	for _, funcName in pairs(Remotes.FunctionNames) do
		if not folder:FindFirstChild(funcName) then
			local remote = Instance.new("RemoteFunction")
			remote.Name = funcName
			remote.Parent = folder
		end
	end

	return folder
end

function Remotes.GetEvent(name: string): RemoteEvent
	local folder = getOrCreateFolder()
	local inst = folder:WaitForChild(name, 15)
	assert(inst and inst:IsA("RemoteEvent"), `[Dead Air][Remotes] Missing RemoteEvent '{name}'`)
	return inst
end

function Remotes.GetFunction(name: string): RemoteFunction
	local folder = getOrCreateFolder()
	local inst = folder:WaitForChild(name, 15)
	assert(inst and inst:IsA("RemoteFunction"), `[Dead Air][Remotes] Missing RemoteFunction '{name}'`)
	return inst
end

return Remotes

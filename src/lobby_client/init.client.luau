--!strict
-- Surface Lobby Place Client Bootstrap (lobby.project.json)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)
print("[Dead Air][LobbyClient] Bootstrapped | Surface Lobby Ready")

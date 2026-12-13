--!strict
-- Dead Air client bootstrap (Rojo entrypoint)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local AssetManifest = require(Shared.Config.AssetManifest)
local Remotes = require(Shared.Net.Remotes)

Remotes.GetEvent(Remotes.EventNames.RigStateUpdated)
print(string.format("[Dead Air][Client] Bootstrapped | Assets registered: %d", AssetManifest.Count()))

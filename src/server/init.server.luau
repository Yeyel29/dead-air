--!strict
-- Dead Air server bootstrap (Rojo entrypoint)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local AssetManifest = require(Shared.Config.AssetManifest)
local Remotes = require(Shared.Net.Remotes)

Remotes.EnsureAll()
print(string.format("[Dead Air][Server] Bootstrapped | Assets registered: %d", AssetManifest.Count()))

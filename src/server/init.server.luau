--!strict
-- Dead Air server bootstrap (Rojo entrypoint)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local AssetManifest = require(Shared.Config.AssetManifest)
local Remotes = require(Shared.Net.Remotes)

local Services = script:WaitForChild("Services")
local MatchDirectorService = require(Services.MatchDirectorService)

Remotes.EnsureAll()
MatchDirectorService.Start()

print(string.format("[Dead Air][Server] Bootstrapped | Assets registered: %d | M1.1 MatchDirector + RigService active", AssetManifest.Count()))

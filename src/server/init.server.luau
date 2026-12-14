--!strict
-- Dead Air server bootstrap (Rojo entrypoint)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local AssetManifest = require(Shared.Config.AssetManifest)
local Remotes = require(Shared.Net.Remotes)

local Services = script:WaitForChild("Services")
local MatchDirectorService = require(Services.MatchDirectorService)
local TaskEngineService = require(Services.TaskEngineService)

Remotes.EnsureAll()
MatchDirectorService.Start()
TaskEngineService.Start()

print(string.format("[Dead Air][Server] Bootstrapped | Assets: %d | MatchDirector + RigService + TaskEngine active", AssetManifest.Count()))

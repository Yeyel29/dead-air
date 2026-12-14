--!strict
-- Dead Air server bootstrap (Rojo entrypoint)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local AssetManifest = require(Shared.Config.AssetManifest)
local Remotes = require(Shared.Net.Remotes)

local Services = script:WaitForChild("Services")
local MatchDirectorService = require(Services.MatchDirectorService)
local TaskEngineService = require(Services.TaskEngineService)
local HealthAndGhostService = require(Services.HealthAndGhostService)
local EntityAIService = require(Services.EntityAIService)

Remotes.EnsureAll()
MatchDirectorService.Start()
TaskEngineService.Start()
HealthAndGhostService.Start()
EntityAIService.Start()

print(string.format("[Dead Air][Server] Bootstrapped | Assets: %d | M1 Complete (Match + Rig + Task + Health/Ghost + Line-Eater)", AssetManifest.Count()))

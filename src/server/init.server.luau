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
local ServerCoreService = require(Services.ServerCoreService)

Remotes.EnsureAll()
MatchDirectorService.Start()
TaskEngineService.Start()
HealthAndGhostService.Start()
EntityAIService.Start()
ServerCoreService.Start()

print(string.format("[Dead Air][Server] Bootstrapped | Assets: %d | Full 3-Sector Run Active (M3)", AssetManifest.Count()))

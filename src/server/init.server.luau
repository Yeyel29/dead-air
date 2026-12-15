--!strict
-- Dead Air Run Place Server Bootstrap (default.project.json / run.project.json)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local AssetManifest = require(Shared.Config.AssetManifest)
local Remotes = require(Shared.Net.Remotes)

local SharedServices = ServerScriptService:WaitForChild("SharedServices")
local Services = script:WaitForChild("Services")
local MatchDirectorService = require(Services.MatchDirectorService)
local TaskEngineService = require(Services.TaskEngineService)
local HealthAndGhostService = require(Services.HealthAndGhostService)
local EntityAIService = require(Services.EntityAIService)
local ServerCoreService = require(Services.ServerCoreService)
local MonetizationService = require(SharedServices.MonetizationService)

Remotes.EnsureAll()
MatchDirectorService.Start()
TaskEngineService.Start()
HealthAndGhostService.Start()
EntityAIService.Start()
ServerCoreService.Start()
MonetizationService.Start()

-- Wire Run Completion Telemetry Awards, S/A/B/C Grading Counters & Capped Emergency Surge Revive guardrails
HealthAndGhostService.SetOnPlayerDeathCallback(ServerCoreService.RecordDeath)
EntityAIService.SetOnLineEaterEruptionCallback(ServerCoreService.RecordSurge)
TaskEngineService.SetOnReelCollectedCallback(ServerCoreService.RecordReel)

ServerCoreService.SetOnRunCompleted(function(players, telemetryEarned, _grade)
	for _, p in ipairs(players) do
		MonetizationService.AwardTelemetry(p, telemetryEarned)
	end
end)

MonetizationService.SetRunHooks(function(targetPlayer)
	ServerCoreService.MarkPaidReviveUsed()
	HealthAndGhostService.RevivePlayer(targetPlayer, 1.0, false)
end, function()
	return ServerCoreService.IsEscapePhase()
end)

print(string.format("[Dead Air][Server] Bootstrapped | Assets: %d | Full 3-Sector + Monetization Active (M4)", AssetManifest.Count()))

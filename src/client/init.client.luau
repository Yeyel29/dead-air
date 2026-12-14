--!strict
-- Dead Air client bootstrap (Rojo entrypoint)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local AssetManifest = require(Shared.Config.AssetManifest)
local Remotes = require(Shared.Net.Remotes)

local Controllers = script:WaitForChild("Controllers")
local SensoryFilterController = require(Controllers.SensoryFilterController)
local DiegeticTaskUI = require(Controllers.DiegeticTaskUI)

Remotes.GetEvent(Remotes.EventNames.RigStateUpdated)
SensoryFilterController.Start()
DiegeticTaskUI.Start()

print(string.format("[Dead Air][Client] Bootstrapped | Assets: %d | SensoryFilter + DiegeticTaskUI active", AssetManifest.Count()))

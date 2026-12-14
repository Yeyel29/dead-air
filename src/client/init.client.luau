--!strict
-- Dead Air client bootstrap (Rojo entrypoint)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local AssetManifest = require(Shared.Config.AssetManifest)
local Remotes = require(Shared.Net.Remotes)

local Controllers = script:WaitForChild("Controllers")
local SensoryFilterController = require(Controllers.SensoryFilterController)

Remotes.GetEvent(Remotes.EventNames.RigStateUpdated)
SensoryFilterController.Start()

print(string.format("[Dead Air][Client] Bootstrapped | Assets registered: %d | M1.1 SensoryFilterController active", AssetManifest.Count()))

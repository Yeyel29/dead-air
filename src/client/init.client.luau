--!strict
-- Dead Air Run Place Client Bootstrap (default.project.json / run.project.json)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local AssetManifest = require(Shared.Config.AssetManifest)
local Remotes = require(Shared.Net.Remotes)

local Controllers = script:WaitForChild("Controllers")
local SensoryFilterController = require(Controllers.SensoryFilterController)
local DiegeticTaskUI = require(Controllers.DiegeticTaskUI)
local CalloutWheelController = require(Controllers.CalloutWheelController)
local GhostCamController = require(Controllers.GhostCamController)
local SwitchboardController = require(Controllers.SwitchboardController)
local CRTAndDebriefUI = require(Controllers.CRTAndDebriefUI)
local ShopAndGiftingController = require(Controllers.ShopAndGiftingController)

Remotes.GetEvent(Remotes.EventNames.RigStateUpdated)
SensoryFilterController.Start()
DiegeticTaskUI.Start()
CalloutWheelController.Start()
GhostCamController.Start()
SwitchboardController.Start()
CRTAndDebriefUI.Start()
ShopAndGiftingController.Start()

print(string.format("[Dead Air][Client] Bootstrapped | Assets: %d | Full Client + Requisition CRT Active (M4)", AssetManifest.Count()))

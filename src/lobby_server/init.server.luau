--!strict
-- Surface Lobby Place Server Bootstrap (lobby.project.json):
-- Handles 1-4P Staging Elevator queues + TeleportService:ReserveServer handoff to Run Place.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SharedServices = ServerScriptService:WaitForChild("SharedServices")
local CatalogDefinitions = require(Shared.Config.CatalogDefinitions)
local Remotes = require(Shared.Net.Remotes)
local MonetizationService = require(SharedServices.MonetizationService)

Remotes.EnsureAll()
MonetizationService.Start()

local function launchPartyToRunPlace(party: { Player }, modifiers: { [string]: boolean }?)
	if #party == 0 or CatalogDefinitions.Universe.RunPlaceId <= 0 then
		return
	end
	local ok, err = pcall(function()
		local accessCode = TeleportService:ReserveServer(CatalogDefinitions.Universe.RunPlaceId)
		local opts = Instance.new("TeleportOptions")
		opts.ReservedServerAccessCode = accessCode
		opts:SetTeleportData({
			PartySize = #party,
			Modifiers = modifiers or {},
		})
		TeleportService:TeleportAsync(CatalogDefinitions.Universe.RunPlaceId, party, opts)
	end)
	if not ok then
		warn("[Dead Air][Lobby] TeleportAsync skipped/failed (expected in unpublished Studio): " .. tostring(err))
	end
end

local function bindStagingElevators()
	local function setup(inst: Instance)
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			return
		end
		prompt.Triggered:Connect(function(player: Player)
			launchPartyToRunPlace({ player }, {})
		end)
	end
	for _, inst in ipairs(CollectionService:GetTagged("LobbyStagingElevator")) do
		setup(inst)
	end
	CollectionService:GetInstanceAddedSignal("LobbyStagingElevator"):Connect(setup)
end

bindStagingElevators()
print("[Dead Air][LobbyServer] Bootstrapped | RunPlaceId=" .. tostring(CatalogDefinitions.Universe.RunPlaceId))

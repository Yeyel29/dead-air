--!strict
-- Server-authoritative Match Director for Dead Air (M1.1 foundation):
-- Scales 1P (Solo Hot-Swap) vs 2-4P (Co-op Split-Sense Rigs), binds Airlock
-- Workbench role swaps, and serves match snapshots to joining clients.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RigDefinitions = require(Shared.Config.RigDefinitions)
local Remotes = require(Shared.Net.Remotes)

local RigService = require(script.Parent.RigService)

local MatchDirectorService = {}

local started = false
local currentSector = "Sector1_HydroIntake"

local function reconcileLobbyRoles()
	local activePlayers = Players:GetPlayers()
	local count = #activePlayers
	if count == 0 then
		return
	end

	if count == 1 then
		local solo = activePlayers[1]
		local current = RigService.GetState(solo)
		if not current or current.ActiveRole ~= "HotSwap" then
			RigService.AssignRole(solo, "HotSwap")
		end
		return
	end

	-- 2-4P Co-op: assign distinct roles in CoopRoleOrder (Optic, Lineman, Acoustic, Switchboard)
	for index, player in ipairs(activePlayers) do
		local current = RigService.GetState(player)
		if not current or current.ActiveRole == "HotSwap" then
			local role = RigDefinitions.CoopRoleOrder[index] or "Lineman"
			RigService.AssignRole(player, role)
		end
	end
end

local function bindWorkbenchPrompts()
	local function setupWorkbench(inst: Instance)
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			return
		end
		prompt.Triggered:Connect(function(player: Player)
			local state = RigService.GetState(player)
			if not state then
				return
			end
			if state.ActiveRole == "HotSwap" then
				-- Solo players already carry all 3 field modules on their Hot-Swap Rig
				return
			end
			-- Cycle through Optic -> Lineman -> Acoustic -> Switchboard at Airlock Workbench
			local order = RigDefinitions.CoopRoleOrder
			local nextIdx = 1
			for i, role in ipairs(order) do
				if role == state.ActiveRole then
					nextIdx = (i % #order) + 1
					break
				end
			end
			RigService.AssignRole(player, order[nextIdx])
		end)
	end

	for _, inst in ipairs(CollectionService:GetTagged("AirlockWorkbench")) do
		setupWorkbench(inst)
	end
	CollectionService:GetInstanceAddedSignal("AirlockWorkbench"):Connect(setupWorkbench)

	-- Bind Dev Test Warp button to jump straight to Sector 2 Rail-Car Bay during M3A testing
	local function setupDevWarp(inst: Instance)
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function(player: Player)
				local char = player.Character
				if char then
					char:PivotTo(CFrame.new(80, 4.5, 102))
				end
			end)
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("DevWarpToSector2")) do
		setupDevWarp(inst)
	end
	CollectionService:GetInstanceAddedSignal("DevWarpToSector2"):Connect(setupDevWarp)
end

function MatchDirectorService.GetCurrentSector(): string
	return currentSector
end

function MatchDirectorService.Start()
	if started then
		return
	end
	started = true

	RigService.Start()
	bindWorkbenchPrompts()

	local snapshotFn = Remotes.GetFunction(Remotes.FunctionNames.GetMatchSnapshot)
	snapshotFn.OnServerInvoke = function(player: Player)
		local state = RigService.GetState(player)
		return {
			Sector = currentSector,
			PlayerCount = #Players:GetPlayers(),
			ActiveRole = if state then state.ActiveRole else "HotSwap",
			EffectiveModule = RigService.GetEffectiveModule(player) or "Acoustic",
		}
	end

	Players.PlayerAdded:Connect(function()
		-- Brief defer so simultaneous 2P Local Server joins assign Co-op roles cleanly
		task.delay(0.25, reconcileLobbyRoles)
	end)

	Players.PlayerRemoving:Connect(function()
		task.defer(reconcileLobbyRoles)
	end)

	reconcileLobbyRoles()
end

return MatchDirectorService

--!strict
-- Shared Server-Authoritative Monetization, DataStore Profile & Cosmetics Service (M6.1):
-- Mapped into ServerScriptService.SharedServices across BOTH Run Place and Surface Lobby Place.
-- - MarketplaceService.ProcessReceipt idempotency (100-receipt ring buffer via DataStore:UpdateAsync)
-- - Capped 1/run Emergency Surge Revive (locked during Sector 3 Escape climax, forfeits Zero-Death / Hardcore S)
-- - Gamepass ownership cache + live sync, In-Run Teammate Gifting w/ token fallback
-- - Single-currency Black-Box Telemetry wallet, 48h rotating cosmetic catalog, and persistent EquippedCosmetics

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CatalogDefinitions = require(Shared.Config.CatalogDefinitions)
local Remotes = require(Shared.Net.Remotes)

export type PlayerEconomyProfile = {
	Telemetry: number,
	ReviveTokens: number,
	OwnedCosmetics: { [string]: boolean },
	EquippedCosmetics: { [string]: string },
	ProcessedReceipts: { string },
}

local MonetizationService = {}

local started = false
local profileStore: DataStore? = nil
local profiles: { [number]: PlayerEconomyProfile } = {}
local ownedPasses: { [number]: { [string]: boolean } } = {}
local revivesUsedThisRun: { [number]: number } = {}
local pendingGiftTarget: { [number]: { TargetUserId: number, ExpiresAt: number } } = {}

local onReviveGranted: ((targetPlayer: Player) -> ())? = nil
local isEscapePhaseFn: (() -> boolean)? = nil

local function defaultProfile(): PlayerEconomyProfile
	return {
		Telemetry = 0,
		ReviveTokens = 0,
		OwnedCosmetics = {},
		EquippedCosmetics = {},
		ProcessedReceipts = {},
	}
end

local function hasReceipt(list: { string }, receiptId: string): boolean
	for _, id in ipairs(list) do
		if id == receiptId then
			return true
		end
	end
	return false
end

local function recordReceipt(list: { string }, receiptId: string)
	table.insert(list, receiptId)
	while #list > 100 do
		table.remove(list, 1)
	end
end

local function syncPlayerAttributes(player: Player)
	local prof = profiles[player.UserId]
	if not prof then
		return
	end
	player:SetAttribute("BlackBoxTelemetry", prof.Telemetry)
	player:SetAttribute("ReviveTokens", prof.ReviveTokens)
	player:SetAttribute("RevivesUsedThisRun", revivesUsedThisRun[player.UserId] or 0)

	local ownedKeys: { string } = {}
	for key, owned in pairs(prof.OwnedCosmetics) do
		if owned then
			table.insert(ownedKeys, key)
		end
	end
	table.sort(ownedKeys)
	player:SetAttribute("OwnedCosmeticsJson", HttpService:JSONEncode(ownedKeys))

	for _, category in ipairs(CatalogDefinitions.CosmeticCategories) do
		player:SetAttribute("Equipped_" .. category, prof.EquippedCosmetics[category] or "")
	end
end

local function persistCosmeticMutation(userId: number, mutator: (PlayerEconomyProfile) -> ())
	if not profileStore then
		return
	end
	task.spawn(function()
		pcall(function()
			(profileStore :: DataStore):UpdateAsync("u_" .. tostring(userId), function(old: any)
				local data: PlayerEconomyProfile = if typeof(old) == "table" then old else defaultProfile()
				data.OwnedCosmetics = if typeof(data.OwnedCosmetics) == "table" then data.OwnedCosmetics else {}
				data.EquippedCosmetics = if typeof(data.EquippedCosmetics) == "table" then data.EquippedCosmetics else {}
				data.ProcessedReceipts = if typeof(data.ProcessedReceipts) == "table" then data.ProcessedReceipts else {}
				mutator(data)
				return data
			end)
		end)
	end)
end

local function loadPlayerProfile(player: Player)
	local prof = defaultProfile()
	local loadedFromStore = false
	if profileStore then
		local ok, saved = pcall(function()
			return (profileStore :: DataStore):GetAsync("u_" .. tostring(player.UserId))
		end)
		if ok and typeof(saved) == "table" then
			loadedFromStore = true
			prof.Telemetry = tonumber(saved.Telemetry) or 0
			prof.ReviveTokens = tonumber(saved.ReviveTokens) or 0
			prof.OwnedCosmetics = if typeof(saved.OwnedCosmetics) == "table" then saved.OwnedCosmetics else {}
			prof.EquippedCosmetics = if typeof(saved.EquippedCosmetics) == "table" then saved.EquippedCosmetics else {}
			prof.ProcessedReceipts = if typeof(saved.ProcessedReceipts) == "table" then saved.ProcessedReceipts else {}
		end
	end

	-- Studio QA convenience: grant starting test Telemetry when DataStore has no balance yet
	if RunService:IsStudio() and not loadedFromStore and prof.Telemetry == 0 then
		prof.Telemetry = 2500
	end

	profiles[player.UserId] = prof
	revivesUsedThisRun[player.UserId] = 0

	ownedPasses[player.UserId] = {}
	for key, entry in pairs(CatalogDefinitions.Gamepasses) do
		if entry.Id > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, entry.Id)
			end)
			ownedPasses[player.UserId][key] = ok and owns == true
		else
			ownedPasses[player.UserId][key] = false
		end
	end

	syncPlayerAttributes(player)
end

function MonetizationService.GetEquipped(player: Player, category: string): string
	local prof = profiles[player.UserId]
	if not prof then
		return ""
	end
	return prof.EquippedCosmetics[category] or ""
end

function MonetizationService.AwardTelemetry(player: Player, baseAmount: number)
	local prof = profiles[player.UserId]
	if not prof or baseAmount <= 0 then
		return
	end
	local vipMult = if ownedPasses[player.UserId] and ownedPasses[player.UserId].VIP_SeniorContractor then 1.25 else 1.0
	local total = math.floor(baseAmount * vipMult + 0.5)
	prof.Telemetry += total
	syncPlayerAttributes(player)

	persistCosmeticMutation(player.UserId, function(data)
		data.Telemetry = (tonumber(data.Telemetry) or 0) + total
	end)
end

function MonetizationService.CanUsePaidRevive(targetPlayer: Player): (boolean, string?)
	if isEscapePhaseFn and isEscapePhaseFn() then
		return false, "PAID REVIVES ARE LOCKED DURING SECTOR 3 ESCAPE CLIMAX"
	end
	local used = revivesUsedThisRun[targetPlayer.UserId] or 0
	if used >= 1 then
		return false, "MAX 1 PAID EMERGENCY SURGE REVIVE PER RUN REACHED"
	end
	return true, nil
end

function MonetizationService.SetRunHooks(reviveFn: (Player) -> (), escapeCheckFn: () -> boolean)
	onReviveGranted = reviveFn
	isEscapePhaseFn = escapeCheckFn
end

local function findDevProductKeyById(productId: number): string?
	for key, entry in pairs(CatalogDefinitions.DevProducts) do
		if entry.Id > 0 and entry.Id == productId then
			return key
		end
	end
	return nil
end

local function handleProcessReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
	local userId = receiptInfo.PlayerId
	local purchaseId = tostring(receiptInfo.PurchaseId)
	local productKey = findDevProductKeyById(receiptInfo.ProductId)
	if not productKey then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local buyer = Players:GetPlayerByUserId(userId)
	local alreadyProcessed = false

	if profileStore then
		local ok = pcall(function()
			(profileStore :: DataStore):UpdateAsync("u_" .. tostring(userId), function(old: any)
				local data: PlayerEconomyProfile = if typeof(old) == "table" then old else defaultProfile()
				data.ProcessedReceipts = data.ProcessedReceipts or {}
				if hasReceipt(data.ProcessedReceipts, purchaseId) then
					alreadyProcessed = true
					return data
				end
				recordReceipt(data.ProcessedReceipts, purchaseId)

				if productKey == "TelemetryPack_500" then
					data.Telemetry = (data.Telemetry or 0) + 500
				elseif productKey == "TelemetryPack_1500" then
					data.Telemetry = (data.Telemetry or 0) + 1500
				elseif productKey == "TelemetryPack_4000" then
					data.Telemetry = (data.Telemetry or 0) + 4000
				elseif productKey == "EmergencySurgeRevive" or productKey == "GiftSurgeRevive" then
					data.ReviveTokens = (data.ReviveTokens or 0) + 1
				end
				return data
			end)
		end)
		if not ok then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
	end

	if alreadyProcessed then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local prof = profiles[userId]
	if prof then
		if productKey == "TelemetryPack_500" then
			prof.Telemetry += 500
		elseif productKey == "TelemetryPack_1500" then
			prof.Telemetry += 1500
		elseif productKey == "TelemetryPack_4000" then
			prof.Telemetry += 4000
		elseif productKey == "EmergencySurgeRevive" and buyer then
			local canUse = MonetizationService.CanUsePaidRevive(buyer)
			if canUse and onReviveGranted then
				revivesUsedThisRun[userId] = (revivesUsedThisRun[userId] or 0) + 1
				onReviveGranted(buyer)
			else
				prof.ReviveTokens += 1
			end
		elseif productKey == "GiftSurgeRevive" then
			local pending = pendingGiftTarget[userId]
			pendingGiftTarget[userId] = nil
			local target = if pending and os.clock() <= pending.ExpiresAt then Players:GetPlayerByUserId(pending.TargetUserId) else nil
			if target and MonetizationService.CanUsePaidRevive(target) and onReviveGranted then
				revivesUsedThisRun[target.UserId] = (revivesUsedThisRun[target.UserId] or 0) + 1
				onReviveGranted(target)
			else
				prof.ReviveTokens += 1
			end
		end
		if buyer then
			syncPlayerAttributes(buyer)
		end
	end

	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function sendToast(player: Player, msg: string, color: Color3?)
	Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireClient(player, {
		Type = "Toast",
		Message = msg,
		Color = color or Color3.fromRGB(95, 240, 175),
	})
end

function MonetizationService.Start()
	if started then
		return
	end
	started = true

	pcall(function()
		profileStore = DataStoreService:GetDataStore("DeadAir_PlayerProfile_v1")
	end)

	MarketplaceService.ProcessReceipt = handleProcessReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		if not purchased then
			return
		end
		ownedPasses[player.UserId] = ownedPasses[player.UserId] or {}
		for key, entry in pairs(CatalogDefinitions.Gamepasses) do
			if entry.Id == passId then
				ownedPasses[player.UserId][key] = true
			end
		end
	end)

	local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)
	actionRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if typeof(payload) ~= "table" then
			return
		end

		if payload.Action == "BuyTelemetryCosmetic" then
			local key = tostring(payload.Key or "")
			local prof = profiles[player.UserId]
			if not prof then
				return
			end
			local item = CatalogDefinitions.FindCosmeticByKey(key)
			if not item or not item.TelemetryPrice then
				return
			end

			if prof.OwnedCosmetics[key] then
				-- Toggle equip/unequip when clicking an already-owned item
				if prof.EquippedCosmetics[item.Category] == key then
					prof.EquippedCosmetics[item.Category] = ""
					syncPlayerAttributes(player)
					persistCosmeticMutation(player.UserId, function(data)
						data.EquippedCosmetics[item.Category] = ""
					end)
					sendToast(player, "RESET TO DEFAULT: " .. string.upper(item.Category), Color3.fromRGB(242, 176, 62))
				else
					prof.EquippedCosmetics[item.Category] = key
					syncPlayerAttributes(player)
					persistCosmeticMutation(player.UserId, function(data)
						data.EquippedCosmetics[item.Category] = key
					end)
					sendToast(player, "EQUIPPED: " .. item.DisplayName, Color3.fromRGB(95, 240, 175))
				end
				return
			end

			-- Verify item is in active 48h rotation before purchase
			local inRotation = false
			for _, rotItem in ipairs(CatalogDefinitions.GetActiveRotation()) do
				if rotItem.Key == key then
					inRotation = true
					break
				end
			end
			if not inRotation then
				return
			end

			local price = item.TelemetryPrice
			if prof.Telemetry < price then
				sendToast(
					player,
					string.format("NEED %d BLACK-BOX TELEMETRY (HAVE %d)", price, prof.Telemetry),
					Color3.fromRGB(255, 110, 75)
				)
				return
			end

			prof.Telemetry -= price
			prof.OwnedCosmetics[key] = true
			prof.EquippedCosmetics[item.Category] = key -- Auto-equip on purchase for immediate feedback
			syncPlayerAttributes(player)

			persistCosmeticMutation(player.UserId, function(data)
				data.Telemetry = math.max(0, (tonumber(data.Telemetry) or 0) - price)
				data.OwnedCosmetics[key] = true
				data.EquippedCosmetics[item.Category] = key
			end)

			sendToast(player, "REQUISITIONED & EQUIPPED: " .. item.DisplayName, Color3.fromRGB(95, 240, 175))

		elseif payload.Action == "EquipCosmetic" then
			local prof = profiles[player.UserId]
			if not prof then
				return
			end
			local category = tostring(payload.Category or "")
			local key = tostring(payload.Key or "")
			if key == "" then
				prof.EquippedCosmetics[category] = ""
				syncPlayerAttributes(player)
				persistCosmeticMutation(player.UserId, function(data)
					data.EquippedCosmetics[category] = ""
				end)
				sendToast(player, "RESET TO DEFAULT: " .. string.upper(category), Color3.fromRGB(242, 176, 62))
				return
			end

			local item = CatalogDefinitions.FindCosmeticByKey(key)
			if not item or not prof.OwnedCosmetics[key] then
				return
			end
			prof.EquippedCosmetics[item.Category] = key
			syncPlayerAttributes(player)
			persistCosmeticMutation(player.UserId, function(data)
				data.EquippedCosmetics[item.Category] = key
			end)
			sendToast(player, "EQUIPPED: " .. item.DisplayName, Color3.fromRGB(95, 240, 175))

		elseif payload.Action == "SetGiftTarget" and typeof(payload.TargetUserId) == "number" then
			pendingGiftTarget[player.UserId] = {
				TargetUserId = payload.TargetUserId,
				ExpiresAt = os.clock() + 45,
			}
		end
	end)

	Players.PlayerAdded:Connect(loadPlayerProfile)
	Players.PlayerRemoving:Connect(function(player: Player)
		profiles[player.UserId] = nil
		ownedPasses[player.UserId] = nil
		revivesUsedThisRun[player.UserId] = nil
		pendingGiftTarget[player.UserId] = nil
	end)

	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(loadPlayerProfile, p)
	end
end

return MonetizationService

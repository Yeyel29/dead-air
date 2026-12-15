--!strict
-- Server-authoritative Sector 3 Deep Bedrock Server Core, Escape Climax & S/A/B/C Grading (M3B):
-- - Task Family C: 3 Corrupted Server Banks (3 stages each, 7.5s per stage, PC typing & Mobile 4x3 keypad)
-- - Main Trunk Breaker: Triggers Full Lockdown Override (crimson alarm lighting + Escape Elevator unlocked)
-- - Manual Ascent Lever: Computes official S/A/B/C Telemetry Grade & awards Black-Box Telemetry

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local RigService = require(script.Parent.RigService)

type ServerBankState = {
	Model: Model,
	Prompt: ProximityPrompt,
	Stage: number, -- 1..3
	Completed: boolean,
	OccupiedBy: Player?,
	TargetCommand: string,
	TypedProgress: number,
	StageEndsAt: number,
}

local ServerCoreService = {}

local started = false
local banks: { [string]: ServerBankState } = {}
local totalBanks = 0
local lockdownActive = false
local runEscaped = false
local runStartedAt = os.clock()

-- Run telemetry counters for S/A/B/C grading
local totalDeaths = 0
local totalSurges = 0
local totalReels = 0
local paidReviveUsed = false
local onRunCompletedCallback: ((players: { Player }, telemetryEarned: number, grade: string) -> ())? = nil

local STAGE_COMMANDS = {
	"PURGE-04",
	"CUT-9B",
	"SEVER-12",
	"LOCK-79",
	"KILL-47",
	"HALT-09",
	"FLUSH-9B",
	"NULL-04",
}
local STAGE_DURATION = 7.5
local TYPO_PENALTY = 0.5

local function isPlayerAlive(player: Player): boolean
	local status = player:GetAttribute("PlayerStatus")
	return status == nil or status == "Alive"
end

local function setLockMovement(player: Player, locked: boolean)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	if locked then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
	else
		hum.JumpPower = 50
		hum.JumpHeight = 7.2
		RigService.RefreshCharacterMovement(player)
	end
end

local function setStripColor(model: Model, color: Color3)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "AccentStrip" then
			d.Color = color
			local pl = d:FindFirstChildOfClass("PointLight")
			if pl then
				pl.Color = color
			end
		end
	end
end

local function getBanksPurged(): number
	local n = 0
	for _, b in pairs(banks) do
		if b.Completed then
			n += 1
		end
	end
	return n
end

local function sendToast(player: Player?, msg: string, color: Color3?)
	local remote = Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated)
	local payload = { Type = "Toast", Message = msg, Color = color or Color3.fromRGB(245, 175, 65) }
	if player then
		remote:FireClient(player, payload)
	else
		remote:FireAllClients(payload)
	end
end

local function closeBankSession(b: ServerBankState)
	local p = b.OccupiedBy
	b.OccupiedBy = nil
	if not b.Completed then
		b.Prompt.Enabled = true
	end
	if p then
		setLockMovement(p, false)
		Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireClient(p, {
			Type = "CRTClosed",
			BankId = b.Model.Name,
			Completed = b.Completed,
		})
	end
end

local function startNextStage(b: ServerBankState, player: Player)
	b.TargetCommand = STAGE_COMMANDS[math.random(1, #STAGE_COMMANDS)]
	b.TypedProgress = 0
	b.StageEndsAt = os.clock() + STAGE_DURATION

	Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireClient(player, {
		Type = "CRTStage",
		BankId = b.Model.Name,
		Stage = b.Stage,
		TotalStages = 3,
		Command = b.TargetCommand,
		Typed = 0,
		Duration = STAGE_DURATION,
	})
end

local function computeGrade(elapsedSec: number): (string, number, number, { [string]: number })
	local basePts = 1000
	local reelPts = totalReels * 250
	local deathBonus = if totalDeaths == 0 and not paidReviveUsed then 500 else math.max(-450, -150 * totalDeaths)
	local surgePenalty = -50 * totalSurges
	local timeBonus = if elapsedSec < 1080 then math.floor(400 * (1 - elapsedSec / 1080)) else 0
	local score = math.max(0, basePts + reelPts + deathBonus + surgePenalty + timeBonus)

	local grade = "C"
	if score >= 2200 then
		grade = "S"
	elseif score >= 1700 then
		grade = "A"
	elseif score >= 1200 then
		grade = "B"
	end
	local telemetry = math.floor(score / 10)
	return grade, score, telemetry, {
		Base = basePts,
		Reels = reelPts,
		DeathAdj = deathBonus,
		SurgePenalty = surgePenalty,
		TimeBonus = timeBonus,
	}
end

local function triggerFullLockdown()
	if lockdownActive then
		return
	end
	lockdownActive = true
	workspace:SetAttribute("RunPhase", "Escape")

	-- Shift Sector 3 lights to flashing crimson emergency alarm
	local s3 = workspace:FindFirstChild("Sector3_ServerCore")
	if s3 then
		for _, d in ipairs(s3:GetDescendants()) do
			if d:IsA("SpotLight") then
				d.Color = Color3.fromRGB(255, 65, 55)
				d.Brightness = 2.8
			end
		end
	end

	Remotes.GetEvent(Remotes.EventNames.EntityAlert):FireAllClients({
		Type = "FullLockdown",
		Message = "FULL LOCKDOWN OVERRIDE! SPRINT TO THE CENTRAL FREIGHT ELEVATOR & PULL THE ASCENT LEVER!",
	})
end

function ServerCoreService.IsEscapePhase(): boolean
	return lockdownActive
end

function ServerCoreService.RecordDeath()
	totalDeaths += 1
end

function ServerCoreService.RecordSurge()
	totalSurges += 1
end

function ServerCoreService.RecordReel()
	totalReels += 1
end

function ServerCoreService.MarkPaidReviveUsed()
	paidReviveUsed = true
end

function ServerCoreService.SetOnRunCompleted(cb: (players: { Player }, telemetryEarned: number, grade: string) -> ())
	onRunCompletedCallback = cb
end

local function bindServerBanks()
	local function setup(inst: Instance)
		if not inst:IsA("Model") or banks[inst.Name] then
			return
		end
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			return
		end
		totalBanks += 1
		local state: ServerBankState = {
			Model = inst,
			Prompt = prompt,
			Stage = 1,
			Completed = false,
			OccupiedBy = nil,
			TargetCommand = "",
			TypedProgress = 0,
			StageEndsAt = 0,
		}
		banks[inst.Name] = state
		prompt.HoldDuration = 0.25

		prompt.Triggered:Connect(function(player: Player)
			if state.Completed or state.OccupiedBy ~= nil or not isPlayerAlive(player) then
				return
			end
			for _, other in pairs(banks) do
				if other.OccupiedBy == player then
					return
				end
			end
			state.OccupiedBy = player
			state.Prompt.Enabled = false
			setLockMovement(player, true)
			startNextStage(state, player)
		end)
	end

	for _, inst in ipairs(CollectionService:GetTagged("CorruptedServerBank")) do
		setup(inst)
	end
	CollectionService:GetInstanceAddedSignal("CorruptedServerBank"):Connect(setup)
end

local function bindMainTrunkAndElevator()
	local function setupTrunk(inst: Instance)
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			return
		end
		prompt.Triggered:Connect(function(player: Player)
			if lockdownActive or not isPlayerAlive(player) then
				return
			end
			if getBanksPurged() < totalBanks then
				sendToast(player, string.format("PURGE ALL 3 SERVER BANKS FIRST (%d/%d)!", getBanksPurged(), totalBanks), Color3.fromRGB(255, 130, 65))
				return
			end
			if inst:IsA("Model") then
				setStripColor(inst, Color3.fromRGB(255, 65, 55))
			end
			prompt.Enabled = false
			triggerFullLockdown()
		end)
	end

	local function setupLever(inst: Instance)
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			return
		end
		prompt.Triggered:Connect(function(player: Player)
			if runEscaped or not isPlayerAlive(player) then
				return
			end
			if not lockdownActive then
				sendToast(player, "SEVER THE MAIN TRUNK BREAKER BEFORE ASCENDING!", Color3.fromRGB(255, 130, 65))
				return
			end
			runEscaped = true
			prompt.Enabled = false
			local elapsed = os.clock() - runStartedAt
			local grade, score, telemetry, breakdown = computeGrade(elapsed)

			Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireAllClients({
				Type = "RunDebrief",
				Grade = grade,
				Score = score,
				Telemetry = telemetry,
				ElapsedSeconds = math.floor(elapsed),
				Breakdown = breakdown,
				HardcoreEligible = (totalDeaths == 0 and not paidReviveUsed),
			})

			if onRunCompletedCallback then
				onRunCompletedCallback(Players:GetPlayers(), telemetry, grade)
			end
		end)
	end

	for _, inst in ipairs(CollectionService:GetTagged("MainTrunkBreaker")) do
		setupTrunk(inst)
	end
	CollectionService:GetInstanceAddedSignal("MainTrunkBreaker"):Connect(setupTrunk)

	for _, inst in ipairs(CollectionService:GetTagged("AscentLever")) do
		setupLever(inst)
	end
	CollectionService:GetInstanceAddedSignal("AscentLever"):Connect(setupLever)

	-- Dev Test Warp directly into Sector 3 Server Core
	local function setupDevWarp3(inst: Instance)
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function(player: Player)
				if player.Character then
					player.Character:PivotTo(CFrame.new(80, 4.5, 186))
				end
			end)
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("DevWarpToSector3")) do
		setupDevWarp3(inst)
	end
	CollectionService:GetInstanceAddedSignal("DevWarpToSector3"):Connect(setupDevWarp3)
end

function ServerCoreService.Start()
	if started then
		return
	end
	started = true
	workspace:SetAttribute("RunPhase", "Active")

	bindServerBanks()
	bindMainTrunkAndElevator()

	local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)
	actionRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local action = payload.Action
		if action == "CRTChar" then
			local b = banks[tostring(payload.BankId or "")]
			if not b or b.OccupiedBy ~= player or b.Completed then
				return
			end
			local ch = string.upper(tostring(payload.Char or ""))
			local expected = string.sub(b.TargetCommand, b.TypedProgress + 1, b.TypedProgress + 1)
			if ch == expected then
				b.TypedProgress += 1
				if b.TypedProgress >= #b.TargetCommand then
					if b.Stage >= 3 then
						b.Completed = true
						b.Model:SetAttribute("Completed", true)
						b.Prompt.Enabled = false
						setStripColor(b.Model, Color3.fromRGB(85, 240, 175))
						closeBankSession(b)
						local done = getBanksPurged()
						if done >= totalBanks then
							sendToast(nil, "1979 COVER-UP MEMO UNLOCKED: SEVER MAIN TRUNK BREAKER NOW!", Color3.fromRGB(255, 120, 75))
						else
							sendToast(nil, string.format("%s PURGED (%d/%d)!", b.Model.Name, done, totalBanks), Color3.fromRGB(95, 240, 175))
						end
					else
						b.Stage += 1
						startNextStage(b, player)
					end
				else
					Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireClient(player, {
						Type = "CRTProgress",
						BankId = b.Model.Name,
						Typed = b.TypedProgress,
						Typo = false,
						Remaining = math.max(0, b.StageEndsAt - os.clock()),
					})
				end
			else
				-- Typo penalty: -0.5s without wiping typed string
				b.StageEndsAt -= TYPO_PENALTY
				Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireClient(player, {
					Type = "CRTProgress",
					BankId = b.Model.Name,
					Typed = b.TypedProgress,
					Typo = true,
					Remaining = math.max(0, b.StageEndsAt - os.clock()),
				})
			end
		elseif action == "CRTAbort" then
			for _, b in pairs(banks) do
				if b.OccupiedBy == player then
					closeBankSession(b)
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		for _, b in pairs(banks) do
			if b.OccupiedBy == player then
				closeBankSession(b)
			end
		end
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, b in pairs(banks) do
			if b.OccupiedBy and not b.Completed then
				local p = b.OccupiedBy
				if not isPlayerAlive(p) then
					b.TypedProgress = 0
					closeBankSession(b)
				elseif now >= b.StageEndsAt then
					sendToast(p, "CRT OVERRIDE TIMED OUT — STAGE RESET!", Color3.fromRGB(255, 95, 70))
					b.TypedProgress = 0
					closeBankSession(b)
				end
			end
		end
	end)
end

return ServerCoreService

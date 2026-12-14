--!strict
-- Server-authoritative Entity AI Service (M1.3 — The Line-Eater):
-- Listens to TaskEngineService grid faults; when power is routed without clamping
-- Surge Relays (or on Grid Arc), The Line-Eater erupts with procedural high-voltage
-- Beam arcs, inflicts a lethal hit within 12 studs, and blacks out Sector 1 for 15s.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EntityTuning = require(Shared.Config.EntityTuning)
local Remotes = require(Shared.Net.Remotes)

local HealthAndGhostService = require(script.Parent.HealthAndGhostService)
local TaskEngineService = require(script.Parent.TaskEngineService)

local EntityAIService = {}

local started = false
local blackoutActive = false

local function spawnLineEaterArcVFX(originPos: Vector3)
	local folder = Instance.new("Folder")
	folder.Name = "LineEater_EruptionVFX"
	folder.Parent = workspace

	local core = Instance.new("Part")
	core.Name = "ArcCore"
	core.Anchored = true
	core.CanCollide = false
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(2.4, 2.4, 2.4)
	core.Position = originPos
	core.Material = Enum.Material.Neon
	core.Color = Color3.fromRGB(115, 225, 255)
	core.Parent = folder

	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(125, 225, 255)
	flash.Brightness = 8
	flash.Range = 36
	flash.Shadows = true
	flash.Parent = core

	local centerAtt = Instance.new("Attachment")
	centerAtt.Parent = core

	-- Procedural high-voltage lightning Beam tendrils radiating outward
	local offsets = {
		Vector3.new(8, 3, -4),
		Vector3.new(-8, 2, -5),
		Vector3.new(0, 5, -9),
		Vector3.new(5, -3, -7),
		Vector3.new(-5, -3, -7),
	}
	for i, off in ipairs(offsets) do
		local tip = Instance.new("Part")
		tip.Name = "ArcTip_" .. tostring(i)
		tip.Anchored = true
		tip.CanCollide = false
		tip.Transparency = 1
		tip.Size = Vector3.new(0.4, 0.4, 0.4)
		tip.Position = originPos + off
		tip.Parent = folder

		local tipAtt = Instance.new("Attachment")
		tipAtt.Parent = tip

		local beam = Instance.new("Beam")
		beam.Attachment0 = centerAtt
		beam.Attachment1 = tipAtt
		beam.Color = ColorSequence.new(Color3.fromRGB(140, 235, 255), Color3.fromRGB(255, 195, 70))
		beam.Width0 = 0.65
		beam.Width1 = 0.12
		beam.LightEmission = 1
		beam.CurveSize0 = math.random(-4, 4)
		beam.CurveSize1 = math.random(-4, 4)
		beam.Parent = core
	end

	task.delay(EntityTuning.LineEater.ArcDurationSeconds, function()
		folder:Destroy()
	end)
end

local function triggerSector1Blackout()
	if blackoutActive then
		return
	end
	blackoutActive = true

	local sector = workspace:FindFirstChild("Sector1_HydroIntake")
	local savedLights: { { Light: SpotLight, PrevEnabled: boolean } } = {}
	if sector then
		for _, d in ipairs(sector:GetDescendants()) do
			if d:IsA("SpotLight") then
				table.insert(savedLights, { Light = d, PrevEnabled = d.Enabled })
				d.Enabled = false
			end
		end
	end

	Remotes.GetEvent(Remotes.EventNames.EntityAlert):FireAllClients({
		Type = "LineEaterBlackout",
		Duration = EntityTuning.LineEater.BlackoutSeconds,
		Message = "THE LINE-EATER ERUPTED! 15s SECTOR BLACKOUT!",
	})

	task.delay(EntityTuning.LineEater.BlackoutSeconds, function()
		for _, item in ipairs(savedLights) do
			if item.Light.Parent then
				item.Light.Enabled = item.PrevEnabled
			end
		end
		blackoutActive = false
		Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated):FireAllClients({
			Type = "Toast",
			Message = "EMERGENCY GRID POWER RESTORED.",
			Color = Color3.fromRGB(130, 225, 200),
		})
	end)
end

function EntityAIService.TriggerLineEaterEruption(originPos: Vector3)
	spawnLineEaterArcVFX(originPos)
	triggerSector1Blackout()

	-- Inflict lethal hit to any player within 12 studs of the erupting conduit
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			if (root.Position - originPos).Magnitude <= EntityTuning.LineEater.LethalRadiusStuds then
				HealthAndGhostService.InflictLethalHit(player, "THE LINE-EATER")
			end
		end
	end
end

function EntityAIService.Start()
	if started then
		return
	end
	started = true

	TaskEngineService.SetOnGridFaultCallback(function(originPos: Vector3, _offender: Player?, _reason: string)
		EntityAIService.TriggerLineEaterEruption(originPos)
	end)
end

return EntityAIService

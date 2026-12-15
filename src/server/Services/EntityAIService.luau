--!strict
-- Server-authoritative Entity AI Service (M3A — All 3 Entities):
-- 1. The Line-Eater: Erupts on unclamped grid faults (procedural Beam arcs, 15s blackout, 12-stud hit)
-- 2. The Pale Static: Light-locked stalker in Sector 2; freezes immediately under Optic UV beam until UV overheats
-- 3. The Cantor: Avatar & vocal mimic in Sector 2; emits distorted chat bubbles & flat-top waveform spike on CCTV/Pager

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetManifest = require(Shared.Config.AssetManifest)
local EntityTuning = require(Shared.Config.EntityTuning)
local Remotes = require(Shared.Net.Remotes)

local HealthAndGhostService = require(script.Parent.HealthAndGhostService)
local RigService = require(script.Parent.RigService)
local TaskEngineService = require(script.Parent.TaskEngineService)

local EntityAIService = {}

local started = false
local blackoutActive = false

-- Sector 2 live entity instances & state
local paleStaticModel: Model? = nil
local paleStaticState = "Patrol" -- Patrol | Hunt | Frozen | DarkPhase | Lunge | Cooldown
local paleStaticCooldownEndsAt = 0
local paleStaticDarkPhaseEndsAt = 0
local paleStaticDarkPhaseTarget: Vector3? = nil
local paleStaticLungeEndsAt = 0
local paleStaticWpIdx = 1

type PaleStaticAnimRig = {
	Animator: Animator,
	Tracks: { [string]: AnimationTrack },
	CurrentKey: string?,
}
local paleStaticAnim: PaleStaticAnimRig? = nil
local paleStaticFreezeToken = 0

local cantorModel: Model? = nil
local cantorCooldownEndsAt = 0
local cantorWpIdx = 1
local cantorLastSpeechAt = 0

local sonarTick = 0
local waveformTick = 0
local onLineEaterEruptionCb: (() -> ())? = nil

function EntityAIService.SetOnLineEaterEruptionCallback(cb: () -> ())
	onLineEaterEruptionCb = cb
end

local SECTOR2_WAYPOINTS = {
	-- Multi-room figure-8 patrol passing cleanly through Sector 2's wide doorways
	Vector3.new(80, 3.8, 115),   -- Central Gallery South
	Vector3.new(60, 3.8, 115),   -- West South Doorway
	Vector3.new(44, 3.8, 115),   -- West Quarantine Storage
	Vector3.new(44, 3.8, 130),   -- Chain-Link Security Gate
	Vector3.new(44, 3.8, 147),   -- West Dish Cage (visible through mesh!)
	Vector3.new(60, 3.8, 147),   -- West North Doorway
	Vector3.new(80, 3.8, 147),   -- Central Gallery North
	Vector3.new(100, 3.8, 147),  -- East North Doorway
	Vector3.new(117, 3.8, 147),  -- East Deep-Array Courtyard
	Vector3.new(117, 3.8, 130),  -- East Internal Divider Doorway
	Vector3.new(117, 3.8, 115),  -- East Signal Archive
	Vector3.new(100, 3.8, 115),  -- East South Doorway
}

local function spawnLineEaterArcVFX(originPos: Vector3)
	local folder = Instance.new("Folder")
	folder.Name = "LineEater_EruptionVFX"
	folder.Parent = workspace

	-- Spawn the redesigned 3D PBR Line-Eater Grid Parasite lunging out of the tripped breaker!
	local templates = ServerStorage:FindFirstChild("DeadAirEntityTemplates")
	local leTemplate = templates and templates:FindFirstChild("Entity_LineEater")
	local leModel: Model? = nil
	if leTemplate and leTemplate:IsA("Model") then
		local clone = leTemplate:Clone()
		clone.Name = "LineEater_ParasiteInstance"
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("PackageLink") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				if string.find(d.Name, "LE_Beacon", 1, true) then
					d.Material = Enum.Material.Neon
					d.Color = Color3.fromRGB(255, 190, 45)
				end
			end
		end
		local bcf, bsz = clone:GetBoundingBox()
		local floorY = math.max(0.5, originPos.Y - 2.5)
		local spawnCf = CFrame.new(originPos.X, floorY + bsz.Y * 0.5, originPos.Z - 2.2)
		clone:PivotTo(spawnCf * bcf:Inverse() * clone:GetPivot())
		clone.Parent = folder
		leModel = clone

		-- Thrash jaws & scuttle forward briefly during eruption!
		task.spawn(function()
			local headPart = clone:FindFirstChild("LE_Head_Mesh", true)
			local headBase = if headPart and headPart:IsA("BasePart") then headPart.CFrame else nil
			local startT = os.clock()
			while clone.Parent and (os.clock() - startT) < EntityTuning.LineEater.ArcDurationSeconds do
				local el = os.clock() - startT
				if headPart and headPart:IsA("BasePart") and headBase then
					headPart.CFrame = headBase * CFrame.Angles(math.sin(el * 26) * math.rad(14), math.cos(el * 19) * math.rad(10), 0)
				end
				task.wait(0.03)
			end
		end)
	end

	local core = Instance.new("Part")
	core.Name = "ArcCore"
	core.Anchored = true
	core.CanCollide = false
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(1.4, 1.4, 1.4)
	core.Position = originPos
	core.Material = Enum.Material.Neon
	core.Color = Color3.fromRGB(115, 225, 255)
	core.Transparency = if leModel then 0.45 else 0
	core.Parent = folder

	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(125, 225, 255)
	flash.Brightness = 8
	flash.Range = 36
	flash.Shadows = true
	flash.Parent = core

	local centerAtt = Instance.new("Attachment")
	centerAtt.Parent = core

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

local function triggerSectorBlackout(sectorName: string)
	if blackoutActive then
		return
	end
	blackoutActive = true

	local sector = workspace:FindFirstChild(sectorName)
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
	if onLineEaterEruptionCb then
		onLineEaterEruptionCb()
	end
	spawnLineEaterArcVFX(originPos)
	local sectorName = if originPos.Z > 94 then "Sector2_RelayArray" else "Sector1_HydroIntake"
	triggerSectorBlackout(sectorName)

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

local function hasLineOfSight(fromPos: Vector3, toPos: Vector3, ignoreInstances: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignoreInstances
	local diff = toPos - fromPos
	local res = workspace:Raycast(fromPos, diff, params)
	return res == nil
end

local function isEntityFrozenByOpticUV(entityModel: Model, entityPos: Vector3): boolean
	local cosThreshold = math.cos(math.rad(EntityTuning.PaleStatic.UVFreezeAngleDeg))
	for _, player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute("PlayerStatus") ~= "Alive" then
			continue
		end
		if RigService.GetEffectiveModule(player) ~= "Optic" or player:GetAttribute("IsOpticBeamActive") ~= true then
			continue
		end
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		if not head or not head:IsA("BasePart") then
			continue
		end
		local toEntity = entityPos - head.Position
		local flatTo = Vector3.new(toEntity.X, 0, toEntity.Z)
		local headLook = Vector3.new(head.CFrame.LookVector.X, 0, head.CFrame.LookVector.Z)
		local aimAttr = player:GetAttribute("OpticAimDir")
		local camLook = if typeof(aimAttr) == "Vector3" then Vector3.new(aimAttr.X, 0, aimAttr.Z) else Vector3.zero
		local dist = toEntity.Magnitude
		if dist <= EntityTuning.PaleStatic.UVFreezeRange and dist > 0.1 and flatTo.Magnitude > 0.05 then
			local unitTo = flatTo.Unit
			local headDot = if headLook.Magnitude > 0.05 then headLook.Unit:Dot(unitTo) else -1
			local camDot = if camLook.Magnitude > 0.05 then camLook.Unit:Dot(unitTo) else -1
			local chestPos = entityPos + Vector3.new(0, 2.2, 0)
			if math.max(headDot, camDot) >= cosThreshold and (hasLineOfSight(head.Position, chestPos, { char, entityModel }) or hasLineOfSight(head.Position, entityPos, { char, entityModel })) then
				return true
			end
		end
	end
	return false
end

local function findNearestAlivePlayerInSector2(pos: Vector3, maxDist: number): (Player?, Vector3?)
	local bestPlayer: Player? = nil
	local bestPos: Vector3? = nil
	local bestDist = maxDist
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("PlayerStatus") ~= "Alive" then
			continue
		end
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and root.Position.X >= 60 and root.Position.X <= 100 and root.Position.Z >= 118 and root.Position.Z <= 162 then
			local d = (root.Position - pos).Magnitude
			if d < bestDist then
				bestDist = d
				bestPlayer = p
				bestPos = root.Position
			end
		end
	end
	return bestPlayer, bestPos
end

local function moveEntityToward(model: Model, targetPos: Vector3, speed: number, dt: number)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local cur = root.Position
	local flatTarget = Vector3.new(targetPos.X, cur.Y, targetPos.Z)
	local diff = flatTarget - cur
	local dist = diff.Magnitude
	if dist < 0.25 then
		return
	end
	local dir = diff.Unit
	local step = math.min(dist, speed * dt)

	-- Wall-slide obstacle avoidance so entities smoothly funnel through doorways instead of clipping walls
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { model }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(cur + Vector3.new(0, 1.0, 0), dir * (step + 1.5), rayParams)
	if hit and hit.Instance.CanCollide then
		local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
		if n.Magnitude > 0.05 then
			n = n.Unit
			local slide = dir - n * dir:Dot(n)
			if slide.Magnitude > 0.05 then
				dir = slide.Unit
			else
				dir = Vector3.new(-n.Z, 0, n.X)
			end
		end
	end

	local rawNext = cur + dir * step
	-- Clamp inside expanded Sector 2 multi-room wing bounds; look ahead along dir so lookAt never gets NaN!
	local nextPos = Vector3.new(
		math.clamp(rawNext.X, 28, 132),
		cur.Y,
		math.clamp(rawNext.Z, 104, 156)
	)
	model:PivotTo(CFrame.lookAt(nextPos, nextPos + dir * 2))
end

local function ensurePaleStaticAnimator(model: Model): PaleStaticAnimRig?
	if paleStaticAnim and paleStaticAnim.Animator.Parent and paleStaticAnim.Animator:IsDescendantOf(model) then
		return paleStaticAnim
	end

	-- Find existing Animator inside the imported SkinnedMesh rig or attach AnimationController + Animator
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	if not animator then
		local animCtrl = model:FindFirstChildWhichIsA("AnimationController", true)
		if not animCtrl then
			animCtrl = Instance.new("AnimationController")
			animCtrl.Name = "PaleStatic_AnimationController"
			animCtrl.Parent = model
		end
		animator = Instance.new("Animator")
		animator.Parent = animCtrl
	end
	if not animator then
		return nil
	end

	local tracks: { [string]: AnimationTrack } = {}
	local clipSpecs = {
		{ Key = "IdleStalk", ManifestKey = "PaleStatic_IdleStalk", Looped = true, Priority = Enum.AnimationPriority.Movement },
		{ Key = "UVFreezeSnap", ManifestKey = "PaleStatic_UVFreezeSnap", Looped = false, Priority = Enum.AnimationPriority.Action },
		{ Key = "DarkPhase", ManifestKey = "PaleStatic_DarkPhase", Looped = true, Priority = Enum.AnimationPriority.Action },
		{ Key = "Lunge", ManifestKey = "PaleStatic_Lunge", Looped = false, Priority = Enum.AnimationPriority.Action2 },
	}
	for _, spec in ipairs(clipSpecs) do
		local uri = AssetManifest.GetAnimationUri(spec.ManifestKey)
		if uri then
			local anim = Instance.new("Animation")
			anim.Name = spec.Key
			anim.AnimationId = uri
			local ok, track = pcall(function()
				return (animator :: Animator):LoadAnimation(anim)
			end)
			if ok and track then
				track.Looped = spec.Looped
				track.Priority = spec.Priority
				tracks[spec.Key] = track
			end
		end
	end

	paleStaticAnim = {
		Animator = animator,
		Tracks = tracks,
		CurrentKey = nil,
	}
	return paleStaticAnim
end

local function setPaleStaticAnimation(model: Model, animKey: string, speed: number?)
	local rig = ensurePaleStaticAnimator(model)
	if not rig then
		return
	end
	local track = rig.Tracks[animKey]
	if not track then
		return
	end

	if rig.CurrentKey == animKey and track.IsPlaying then
		if speed ~= nil and animKey ~= "UVFreezeSnap" then
			track:AdjustSpeed(speed)
		end
		return
	end

	for key, other in pairs(rig.Tracks) do
		if key ~= animKey and other.IsPlaying then
			other:Stop(0.12)
		end
	end

	rig.CurrentKey = animKey
	track:Play(0.1, 1, speed or 1)

	-- UVFreezeSnap snaps rapidly into agonized recoil then locks rigidly in place while UV is held
	if animKey == "UVFreezeSnap" then
		paleStaticFreezeToken += 1
		local myTok = paleStaticFreezeToken
		task.delay(0.32, function()
			if paleStaticFreezeToken == myTok and paleStaticState == "Frozen" and track.IsPlaying then
				track:AdjustSpeed(0)
			end
		end)
	end
end

local function setPaleStaticAppearance(model: Model, color: Color3, transparency: number)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("MeshPart") then
			if not string.find(d.Name, "PS_Eyes", 1, true) then
				d.Color = color
				local sa = d:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					sa.Color = color
				end
			end
			d.Transparency = transparency
		end
	end
end

local function pickDarkPhaseFlankPos(currentPos: Vector3): Vector3
	local angle = math.rad(math.random(0, 359))
	local dist = math.random(10, 15)
	return Vector3.new(
		math.clamp(currentPos.X + math.cos(angle) * dist, 29, 131),
		currentPos.Y,
		math.clamp(currentPos.Z + math.sin(angle) * dist, 105, 155)
	)
end

local function refreshSector2Entities()
	if not paleStaticModel or not paleStaticModel.Parent then
		for _, inst in ipairs(CollectionService:GetTagged("PaleStaticEntity")) do
			if inst:IsA("Model") and inst.PrimaryPart then
				paleStaticModel = inst
				break
			end
		end
	end
	if not cantorModel or not cantorModel.Parent then
		for _, inst in ipairs(CollectionService:GetTagged("CantorEntity")) do
			if inst:IsA("Model") and inst.PrimaryPart then
				cantorModel = inst
				break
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

	RunService.Heartbeat:Connect(function(dt: number)
		refreshSector2Entities()
		local now = os.clock()
		local soloMult = if #Players:GetPlayers() <= 1 then EntityTuning.LineEater.SoloAggressionMultiplier else 1.0

		-- 1. The Pale Static (Light-Locked Stalker w/ IdleStalk, UVFreezeSnap, DarkPhase, Lunge)
		if paleStaticModel and paleStaticModel.PrimaryPart then
			local pos = paleStaticModel.PrimaryPart.Position
			local frozen = isEntityFrozenByOpticUV(paleStaticModel, pos)

			if frozen then
				if paleStaticState ~= "Frozen" then
					paleStaticState = "Frozen"
					paleStaticDarkPhaseEndsAt = 0
					paleStaticModel:SetAttribute("AIState", "Frozen")
					setPaleStaticAppearance(paleStaticModel, Color3.fromRGB(165, 115, 255), 0)
					setPaleStaticAnimation(paleStaticModel, "UVFreezeSnap", 1.1)
				end
			else
				if paleStaticState == "Frozen" then
					-- Breaking out of UV freeze triggers DarkPhase shadow-blink flank!
					paleStaticState = "DarkPhase"
					paleStaticDarkPhaseEndsAt = now + EntityTuning.PaleStatic.DarkPhaseSeconds
					paleStaticDarkPhaseTarget = pickDarkPhaseFlankPos(pos)
					setPaleStaticAppearance(paleStaticModel, Color3.fromRGB(140, 155, 170), 0.62)
					setPaleStaticAnimation(paleStaticModel, "DarkPhase", 1.2)
				end

				if now < paleStaticLungeEndsAt then
					paleStaticState = "Lunge"
				elseif now < paleStaticDarkPhaseEndsAt and paleStaticDarkPhaseTarget then
					paleStaticState = "DarkPhase"
					moveEntityToward(paleStaticModel, paleStaticDarkPhaseTarget, EntityTuning.PaleStatic.DarkPhaseSpeed * soloMult, dt)
					if (Vector3.new(paleStaticDarkPhaseTarget.X, pos.Y, paleStaticDarkPhaseTarget.Z) - pos).Magnitude < 1.2 then
						paleStaticDarkPhaseEndsAt = 0
					end
				elseif now < paleStaticCooldownEndsAt then
					if paleStaticState == "DarkPhase" or paleStaticState == "Lunge" then
						setPaleStaticAppearance(paleStaticModel, Color3.fromRGB(220, 232, 238), 0)
					end
					paleStaticState = "Cooldown"
					setPaleStaticAnimation(paleStaticModel, "IdleStalk", 0.5)
				else
					if paleStaticState == "DarkPhase" or paleStaticState == "Lunge" then
						setPaleStaticAppearance(paleStaticModel, Color3.fromRGB(220, 232, 238), 0)
					end
					local targetPlayer, targetPos = findNearestAlivePlayerInSector2(pos, EntityTuning.PaleStatic.DetectionRadius)
					if targetPlayer and targetPos and targetPlayer.Character then
						local flatDist = (Vector3.new(targetPos.X, pos.Y, targetPos.Z) - pos).Magnitude
						if flatDist <= EntityTuning.PaleStatic.AttackRadius and hasLineOfSight(pos, targetPos, { paleStaticModel, targetPlayer.Character }) then
							paleStaticState = "Lunge"
							paleStaticLungeEndsAt = now + EntityTuning.PaleStatic.LungeSeconds
							paleStaticCooldownEndsAt = now + EntityTuning.PaleStatic.AttackCooldown
							setPaleStaticAnimation(paleStaticModel, "Lunge", 1.15)
							HealthAndGhostService.InflictLethalHit(targetPlayer, "THE PALE STATIC")
						else
							paleStaticState = "Hunt"
							setPaleStaticAnimation(paleStaticModel, "IdleStalk", 1.35)
							moveEntityToward(paleStaticModel, targetPos, EntityTuning.PaleStatic.HuntSpeed * soloMult, dt)
						end
					else
						paleStaticState = "Patrol"
						setPaleStaticAnimation(paleStaticModel, "IdleStalk", 0.85)
						local wp = SECTOR2_WAYPOINTS[paleStaticWpIdx]
						moveEntityToward(paleStaticModel, wp, EntityTuning.PaleStatic.PatrolSpeed * soloMult, dt)
						if (Vector3.new(wp.X, pos.Y, wp.Z) - pos).Magnitude < 1.5 then
							paleStaticWpIdx = (paleStaticWpIdx % #SECTOR2_WAYPOINTS) + 1
						end
					end
				end
				paleStaticModel:SetAttribute("AIState", paleStaticState)
			end
		end

		-- 2. The Cantor (Vocal & Avatar Mimic)
		if cantorModel and cantorModel.PrimaryPart then
			local pos = cantorModel.PrimaryPart.Position
			-- Periodically emit distorted mimic speech bubble
			if now - cantorLastSpeechAt >= 5.5 then
				cantorLastSpeechAt = now
				local lbl = cantorModel:FindFirstChild("MimicSpeechLabel", true)
				if lbl and lbl:IsA("TextLabel") then
					local lines = EntityTuning.Cantor.MimicLines
					lbl.Text = lines[math.random(1, #lines)]
				end
			end

			if now >= cantorCooldownEndsAt then
				local targetPlayer, targetPos = findNearestAlivePlayerInSector2(pos, 32)
				if targetPlayer and targetPos and targetPlayer.Character then
					cantorModel:SetAttribute("AIState", "Hunt")
					moveEntityToward(cantorModel, targetPos, EntityTuning.Cantor.StalkSpeed * soloMult, dt)
					local flatDist = (Vector3.new(targetPos.X, pos.Y, targetPos.Z) - pos).Magnitude
					if flatDist <= EntityTuning.Cantor.LungeRadius and hasLineOfSight(pos, targetPos, { cantorModel, targetPlayer.Character }) then
						cantorModel:SetAttribute("AIState", "Lunge")
						HealthAndGhostService.InflictLethalHit(targetPlayer, "THE CANTOR")
						cantorCooldownEndsAt = now + EntityTuning.Cantor.AttackCooldown
					end
				else
					cantorModel:SetAttribute("AIState", "Patrol")
					local wp = SECTOR2_WAYPOINTS[((cantorWpIdx + 1) % #SECTOR2_WAYPOINTS) + 1]
					moveEntityToward(cantorModel, wp, EntityTuning.Cantor.PatrolSpeed * soloMult, dt)
					if (Vector3.new(wp.X, pos.Y, wp.Z) - pos).Magnitude < 1.5 then
						cantorWpIdx = (cantorWpIdx % #SECTOR2_WAYPOINTS) + 1
					end
				end
			else
				cantorModel:SetAttribute("AIState", "Cooldown")
			end
		end

		-- 3. Periodic Acoustic Sonar Pings + Switchboard/Pager Waveform Sync
		sonarTick += dt
		if sonarTick >= 2.0 then
			sonarTick = 0
			local sonarRemote = Remotes.GetEvent(Remotes.EventNames.SonarPulseEmitted)
			for _, p in ipairs(Players:GetPlayers()) do
				if RigService.GetEffectiveModule(p) ~= "Acoustic" then
					continue
				end
				local char = p.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if not root or not root:IsA("BasePart") then
					continue
				end
				if paleStaticModel and paleStaticModel.PrimaryPart and (paleStaticModel.PrimaryPart.Position - root.Position).Magnitude <= 60 then
					sonarRemote:FireClient(p, {
						Position = paleStaticModel.PrimaryPart.Position,
						Label = if paleStaticState == "Frozen" then "PALE STATIC (UV LOCKED)" else "PALE STATIC STALKING!",
						Kind = "Threat",
					})
				end
				if cantorModel and cantorModel.PrimaryPart and (cantorModel.PrimaryPart.Position - root.Position).Magnitude <= 60 then
					sonarRemote:FireClient(p, {
						Position = cantorModel.PrimaryPart.Position,
						Label = "4.7 Hz DOUBLE-ECHO (MIMIC!)",
						Kind = "Threat",
					})
				end
			end
		end

		waveformTick += dt
		if waveformTick >= 0.6 then
			waveformTick = 0
			local cantorPos = if cantorModel and cantorModel.PrimaryPart then cantorModel.PrimaryPart.Position else nil
			for _, p in ipairs(Players:GetPlayers()) do
				local char = p.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				local mimicDetected = false
				if cantorPos and root and root:IsA("BasePart") then
					mimicDetected = (cantorPos - root.Position).Magnitude <= EntityTuning.Cantor.WaveformDetectRange
				end
				p:SetAttribute("CantorWaveformSpike", mimicDetected)
			end
		end
	end)
end

return EntityAIService

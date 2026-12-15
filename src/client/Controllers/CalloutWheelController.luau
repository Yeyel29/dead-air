--!strict
-- Anti-Silence 8-Slot Walkie-Talkie Callout Wheel (M5 Polished):
-- Press [Q] (or tap bottom-right [Q] RADIO dock button) to broadcast 1 of 8 quick callouts
-- with 3D world-space directional markers and RadioChirp squelch audio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CatalogDefinitions = require(Shared.Config.CatalogDefinitions)
local EntityTuning = require(Shared.Config.EntityTuning)
local Remotes = require(Shared.Net.Remotes)

local SoundServiceController = require(script.Parent.SoundServiceController)
local RetroTheme = require(script.Parent.Parent.UI.RetroTheme)

local CalloutWheelController = {}

local localPlayer = Players.LocalPlayer
local started = false
local wheelVisible = false

local wheelFrame: Frame
local radioFeedFrame: Frame
local radioFeedLabel: TextLabel

local function spawnCalloutMarker(pos: Vector3, sender: string, shortText: string, color: Color3)
	local part = Instance.new("Part")
	part.Name = "CalloutMarker"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Position = pos + Vector3.new(0, 4.2, 0)
	part.Parent = workspace

	local bb = Instance.new("BillboardGui")
	bb.AlwaysOnTop = true
	bb.Size = UDim2.fromOffset(180, 44)
	bb.MaxDistance = 140
	bb.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = RetroTheme.Colors.ChassisBg
	lbl.BackgroundTransparency = 0.14
	lbl.Font = RetroTheme.Font
	lbl.TextSize = 12
	lbl.TextWrapped = true
	lbl.TextColor3 = color
	lbl.Text = string.format("[%s]\n%s", string.upper(sender), shortText)
	lbl.Parent = bb
	RetroTheme.MakeCorner(lbl, 4)
	RetroTheme.MakeStroke(lbl, color, 1.5)

	task.delay(3.5, function()
		part:Destroy()
	end)
end

local function setWheelVisible(visible: boolean)
	if visible then
		RetroTheme.CloseOtherModals("Callout")
	end
	wheelVisible = visible
	RetroTheme.SetModalVisible(wheelFrame, visible)
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeadAir_CalloutUI"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	-- Bottom-right unified dock slot 1: [Q] RADIO (126 x 44 desktop, 104 x 44 stacked on compact phone)
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "RadioDockBtn"
	toggleBtn.AnchorPoint = Vector2.new(1, 1)
	toggleBtn.Position = UDim2.new(1, -18, 1, -18)
	toggleBtn.Size = UDim2.fromOffset(126, 44)
	toggleBtn.TextSize = 12
	toggleBtn.Text = "[Q] RADIO"
	toggleBtn.Parent = gui
	RetroTheme.StyleButton(toggleBtn, "default", false)

	-- 8-slot Callout Wheel (2x4 grid with 44px mobile-safe buttons)
	wheelFrame = Instance.new("Frame")
	wheelFrame.Name = "CalloutWheelPanel"
	wheelFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	wheelFrame.Position = UDim2.fromScale(0.5, 0.52)
	wheelFrame.Size = UDim2.fromOffset(448, 258)
	wheelFrame.Visible = false
	wheelFrame.Parent = gui
	RetroTheme.StylePanel(wheelFrame, RetroTheme.Colors.Teal, 7)

	RetroTheme.MakeHeaderBar(wheelFrame, "WALKIE-TALKIE CALLOUTS", RetroTheme.Colors.Amber, "[Q] / [ESC]")

	local gridHolder = Instance.new("Frame")
	gridHolder.Position = UDim2.fromOffset(12, 42)
	gridHolder.Size = UDim2.new(1, -24, 1, -54)
	gridHolder.BackgroundTransparency = 1
	gridHolder.Parent = wheelFrame

	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.CellSize = UDim2.new(0.5, -5, 0, 44)
	grid.CellPadding = UDim2.fromOffset(10, 8)
	grid.Parent = gridHolder

	local calloutRemote = Remotes.GetEvent(Remotes.EventNames.CalloutBroadcast)
	for _, entry in ipairs(EntityTuning.Callouts) do
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = entry.Id
		btn.TextSize = 12
		btn.TextWrapped = true
		btn.Text = string.format("[%d] %s", entry.Id, entry.Label)
		btn.Parent = gridHolder
		RetroTheme.StyleButton(btn, "default", true)
		btn.TextColor3 = entry.Color

		btn.MouseButton1Click:Connect(function()
			calloutRemote:FireServer(entry.Id)
			setWheelVisible(false)
		end)
	end

	toggleBtn.MouseButton1Click:Connect(function()
		if localPlayer:GetAttribute("PlayerStatus") == "SignalGhost" then
			return
		end
		setWheelVisible(not wheelVisible)
	end)

	-- Radio Chirp Feed Banner (cleanly above unified dock)
	radioFeedFrame = Instance.new("Frame")
	radioFeedFrame.AnchorPoint = Vector2.new(1, 1)
	radioFeedFrame.Position = UDim2.new(1, -18, 1, -72)
	radioFeedFrame.Size = UDim2.fromOffset(368, 32)
	radioFeedFrame.Visible = false
	radioFeedFrame.Parent = gui
	RetroTheme.StylePanel(radioFeedFrame, RetroTheme.Colors.Teal, 4)

	radioFeedLabel = Instance.new("TextLabel")
	radioFeedLabel.Position = UDim2.fromOffset(10, 0)
	radioFeedLabel.Size = UDim2.new(1, -20, 1, 0)
	radioFeedLabel.BackgroundTransparency = 1
	radioFeedLabel.Font = RetroTheme.Font
	radioFeedLabel.TextSize = 12
	radioFeedLabel.TextXAlignment = Enum.TextXAlignment.Left
	radioFeedLabel.TextColor3 = RetroTheme.Colors.Teal
	radioFeedLabel.Text = ""
	radioFeedLabel.Parent = radioFeedFrame

	RetroTheme.RegisterModal("Callout", function()
		if wheelVisible then
			setWheelVisible(false)
		end
	end)

	RetroTheme.AttachResponsiveScale(gui, function(compact: boolean)
		if compact then
			toggleBtn.Position = UDim2.new(1, -14, 1, -14)
			toggleBtn.Size = UDim2.fromOffset(104, 44)
			radioFeedFrame.Position = UDim2.new(1, -126, 1, -14)
			radioFeedFrame.Size = UDim2.fromOffset(270, 32)
		else
			toggleBtn.Position = UDim2.new(1, -18, 1, -18)
			toggleBtn.Size = UDim2.fromOffset(126, 44)
			radioFeedFrame.Position = UDim2.new(1, -18, 1, -72)
			radioFeedFrame.Size = UDim2.fromOffset(368, 32)
		end
	end)
end

local feedToken = 0

function CalloutWheelController.Start()
	if started then
		return
	end
	started = true

	buildUI()

	local calloutRemote = Remotes.GetEvent(Remotes.EventNames.CalloutBroadcast)
	calloutRemote.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local chirpKey = tostring(payload.ChirpKey or "")
		local soundCue = CatalogDefinitions.RadioChirps[chirpKey] or "RadioChirp"
		SoundServiceController.Play2D(soundCue)

		local pos = payload.Position
		local sender = tostring(payload.Sender or "CREW")
		local shortText = tostring(payload.Short or "CALLOUT")
		local label = tostring(payload.Label or shortText)
		local color = if typeof(payload.Color) == "Color3" then payload.Color else RetroTheme.Colors.Teal

		if typeof(pos) == "Vector3" then
			spawnCalloutMarker(pos, sender, shortText, color)
		end

		feedToken += 1
		local myToken = feedToken
		radioFeedLabel.Text = string.format("[RADIO] %s: %s", sender, label)
		radioFeedLabel.TextColor3 = color
		radioFeedFrame.Visible = true
		task.delay(3.5, function()
			if feedToken == myToken then
				radioFeedFrame.Visible = false
			end
		end)
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			if localPlayer:GetAttribute("PlayerStatus") == "SignalGhost" then
				return
			end
			SoundServiceController.Play2D("UIButtonClick", 0.7)
			setWheelVisible(not wheelVisible)
		elseif input.KeyCode == Enum.KeyCode.Escape and wheelVisible then
			setWheelVisible(false)
		end
	end)
end

return CalloutWheelController

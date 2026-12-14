--!strict
-- Anti-Silence 8-Slot Walkie-Talkie Callout Wheel (M1.3):
-- Press [Q] (or tap HUD Radio button) to broadcast 1 of 8 quick callouts
-- with 3D world-space directional markers and a radio chirp feed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EntityTuning = require(Shared.Config.EntityTuning)
local Remotes = require(Shared.Net.Remotes)

local CalloutWheelController = {}

local localPlayer = Players.LocalPlayer
local started = false
local wheelVisible = false

local wheelFrame: Frame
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
	bb.Size = UDim2.fromOffset(175, 42)
	bb.MaxDistance = 140
	bb.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(10, 15, 14)
	lbl.BackgroundTransparency = 0.22
	lbl.Font = Enum.Font.Code
	lbl.TextSize = 12
	lbl.TextWrapped = true
	lbl.TextColor3 = color
	lbl.Text = string.format("[%s]\n%s", string.upper(sender), shortText)
	lbl.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = lbl

	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 1.5
	stroke.Parent = lbl

	task.delay(3.5, function()
		part:Destroy()
	end)
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeadAir_CalloutUI"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	-- Bottom-right compact Radio toggle button (Mobile + PC reminder)
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.AnchorPoint = Vector2.new(1, 1)
	toggleBtn.Position = UDim2.new(1, -18, 1, -18)
	toggleBtn.Size = UDim2.fromOffset(146, 36)
	toggleBtn.BackgroundColor3 = Color3.fromRGB(16, 26, 24)
	toggleBtn.Font = Enum.Font.Code
	toggleBtn.TextSize = 12
	toggleBtn.TextColor3 = Color3.fromRGB(150, 235, 200)
	toggleBtn.Text = "[Q] RADIO CALLOUT"
	toggleBtn.Parent = gui

	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 4)
	tc.Parent = toggleBtn
	local ts = Instance.new("UIStroke")
	ts.Color = Color3.fromRGB(70, 125, 112)
	ts.Thickness = 1.5
	ts.Parent = toggleBtn

	-- 8-slot Callout Wheel (2x4 compact radial-style panel)
	wheelFrame = Instance.new("Frame")
	wheelFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	wheelFrame.Position = UDim2.fromScale(0.5, 0.54)
	wheelFrame.Size = UDim2.fromOffset(420, 224)
	wheelFrame.BackgroundColor3 = Color3.fromRGB(11, 17, 16)
	wheelFrame.BackgroundTransparency = 0.08
	wheelFrame.Visible = false
	wheelFrame.Parent = gui

	local wc = Instance.new("UICorner")
	wc.CornerRadius = UDim.new(0, 6)
	wc.Parent = wheelFrame
	local ws = Instance.new("UIStroke")
	ws.Color = Color3.fromRGB(95, 175, 150)
	ws.Thickness = 2
	ws.Parent = wheelFrame

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(12, 6)
	title.Size = UDim2.new(1, -24, 0, 20)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.Code
	title.TextSize = 13
	title.TextColor3 = Color3.fromRGB(245, 185, 70)
	title.Text = "WALKIE-TALKIE CALLOUTS ([Q] TO CLOSE)"
	title.Parent = wheelFrame

	local gridHolder = Instance.new("Frame")
	gridHolder.Position = UDim2.fromOffset(10, 32)
	gridHolder.Size = UDim2.new(1, -20, 1, -42)
	gridHolder.BackgroundTransparency = 1
	gridHolder.Parent = wheelFrame

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -5, 0, 40)
	grid.CellPadding = UDim2.fromOffset(8, 6)
	grid.Parent = gridHolder

	local calloutRemote = Remotes.GetEvent(Remotes.EventNames.CalloutBroadcast)
	for _, entry in ipairs(EntityTuning.Callouts) do
		local btn = Instance.new("TextButton")
		btn.BackgroundColor3 = Color3.fromRGB(20, 30, 28)
		btn.Font = Enum.Font.Code
		btn.TextSize = 12
		btn.TextWrapped = true
		btn.TextColor3 = entry.Color
		btn.Text = string.format("[%d] %s", entry.Id, entry.Label)
		btn.Parent = gridHolder

		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 4)
		bc.Parent = btn

		btn.MouseButton1Click:Connect(function()
			calloutRemote:FireServer(entry.Id)
			wheelVisible = false
			wheelFrame.Visible = false
		end)
	end

	toggleBtn.MouseButton1Click:Connect(function()
		if localPlayer:GetAttribute("PlayerStatus") == "SignalGhost" then
			return
		end
		wheelVisible = not wheelVisible
		wheelFrame.Visible = wheelVisible
	end)

	-- Radio Chirp Feed Banner (bottom-right above button)
	radioFeedLabel = Instance.new("TextLabel")
	radioFeedLabel.AnchorPoint = Vector2.new(1, 1)
	radioFeedLabel.Position = UDim2.new(1, -18, 1, -62)
	radioFeedLabel.Size = UDim2.fromOffset(300, 26)
	radioFeedLabel.BackgroundColor3 = Color3.fromRGB(10, 16, 15)
	radioFeedLabel.BackgroundTransparency = 0.2
	radioFeedLabel.Font = Enum.Font.Code
	radioFeedLabel.TextSize = 12
	radioFeedLabel.TextColor3 = Color3.fromRGB(140, 235, 200)
	radioFeedLabel.Visible = false
	radioFeedLabel.Parent = gui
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
		local pos = payload.Position
		local sender = tostring(payload.Sender or "CREW")
		local shortText = tostring(payload.Short or "CALLOUT")
		local label = tostring(payload.Label or shortText)
		local color = if typeof(payload.Color) == "Color3" then payload.Color else Color3.fromRGB(140, 235, 200)

		if typeof(pos) == "Vector3" then
			spawnCalloutMarker(pos, sender, shortText, color)
		end

		feedToken += 1
		local myToken = feedToken
		radioFeedLabel.Text = string.format(" [RADIO] %s: %s ", sender, label)
		radioFeedLabel.TextColor3 = color
		radioFeedLabel.Visible = true
		task.delay(3.5, function()
			if feedToken == myToken then
				radioFeedLabel.Visible = false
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
			wheelVisible = not wheelVisible
			wheelFrame.Visible = wheelVisible
		elseif input.KeyCode == Enum.KeyCode.Escape and wheelVisible then
			wheelVisible = false
			wheelFrame.Visible = false
		end
	end)
end

return CalloutWheelController

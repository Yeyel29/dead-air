--!strict
-- Client-side Switchboard Rail-Car Console & Solo Handheld Pager Controller (M3A):
-- Press [G] (Solo/Field Pager quick-glance) or interact with the Armored Rail-Car Console
-- to inspect Sector 2 CCTV feeds, live Cantor Waveform Analyzer (flat-top synthetic spike),
-- and Rail-Car O2 level.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local SwitchboardController = {}

local localPlayer = Players.LocalPlayer
local started = false
local consoleOpen = false

local cams: { BasePart } = {}
local camIdx = 1

local panel: Frame
local camTitleLbl: TextLabel
local waveStatusLbl: TextLabel
local waveBars: { Frame } = {}

local function refreshCams()
	cams = {}
	for _, inst in ipairs(CollectionService:GetTagged("Sector2CCTV")) do
		if inst:IsA("BasePart") then
			table.insert(cams, inst)
		end
	end
	table.sort(cams, function(a, b)
		return a.Name < b.Name
	end)
end

local function applyCam()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if not consoleOpen then
		if localPlayer:GetAttribute("PlayerStatus") ~= "SignalGhost" then
			cam.CameraType = Enum.CameraType.Custom
		end
		return
	end
	if #cams == 0 then
		refreshCams()
	end
	if #cams == 0 then
		return
	end
	camIdx = ((camIdx - 1) % #cams) + 1
	local target = cams[camIdx]
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = target.CFrame
	camTitleLbl.Text = string.format("SWITCHBOARD CCTV // %s (%d/%d)", tostring(target:GetAttribute("CamLabel") or target.Name), camIdx, #cams)
end

local function setConsoleOpen(open: boolean)
	if localPlayer:GetAttribute("PlayerStatus") ~= "Alive" then
		open = false
	end
	consoleOpen = open
	panel.Visible = open
	applyCam()
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeadAir_SwitchboardUI"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	-- Bottom-right Pager quick button (above Callout button)
	local pagerBtn = Instance.new("TextButton")
	pagerBtn.AnchorPoint = Vector2.new(1, 1)
	pagerBtn.Position = UDim2.new(1, -172, 1, -18)
	pagerBtn.Size = UDim2.fromOffset(156, 36)
	pagerBtn.BackgroundColor3 = Color3.fromRGB(16, 26, 24)
	pagerBtn.Font = Enum.Font.Code
	pagerBtn.TextSize = 12
	pagerBtn.TextColor3 = Color3.fromRGB(115, 225, 210)
	pagerBtn.Text = "[G] PAGER / CCTV"
	pagerBtn.Parent = gui

	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 4)
	pc.Parent = pagerBtn
	local ps = Instance.new("UIStroke")
	ps.Color = Color3.fromRGB(65, 130, 125)
	ps.Thickness = 1.5
	ps.Parent = pagerBtn

	pagerBtn.MouseButton1Click:Connect(function()
		setConsoleOpen(not consoleOpen)
	end)

	-- Switchboard CCTV + Cantor Waveform Analyzer Panel (Bottom-Center)
	panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -24)
	panel.Size = UDim2.fromOffset(480, 152)
	panel.BackgroundColor3 = Color3.fromRGB(10, 16, 16)
	panel.BackgroundTransparency = 0.08
	panel.Visible = false
	panel.Parent = gui

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = panel
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(95, 195, 180)
	s.Thickness = 2
	s.Parent = panel

	camTitleLbl = Instance.new("TextLabel")
	camTitleLbl.Position = UDim2.fromOffset(12, 8)
	camTitleLbl.Size = UDim2.new(1, -90, 0, 20)
	camTitleLbl.BackgroundTransparency = 1
	camTitleLbl.Font = Enum.Font.Code
	camTitleLbl.TextSize = 13
	camTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	camTitleLbl.TextColor3 = Color3.fromRGB(130, 235, 220)
	camTitleLbl.Text = "SWITCHBOARD CCTV // SECTOR 2"
	camTitleLbl.Parent = panel

	local closeBtn = Instance.new("TextButton")
	closeBtn.Position = UDim2.new(1, -76, 0, 6)
	closeBtn.Size = UDim2.fromOffset(66, 24)
	closeBtn.BackgroundColor3 = Color3.fromRGB(65, 24, 24)
	closeBtn.Font = Enum.Font.Code
	closeBtn.TextSize = 11
	closeBtn.TextColor3 = Color3.fromRGB(255, 210, 205)
	closeBtn.Text = "[G] EXIT"
	closeBtn.Parent = panel
	closeBtn.MouseButton1Click:Connect(function()
		setConsoleOpen(false)
	end)

	-- Waveform Analyzer Strip (16 live oscilloscope bars)
	local waveBox = Instance.new("Frame")
	waveBox.Position = UDim2.fromOffset(12, 34)
	waveBox.Size = UDim2.new(1, -24, 0, 52)
	waveBox.BackgroundColor3 = Color3.fromRGB(7, 13, 12)
	waveBox.Parent = panel

	waveBars = {}
	for i = 1, 16 do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0, 0.5)
		bar.Position = UDim2.new((i - 1) / 16, 4, 0.5, 0)
		bar.Size = UDim2.new(1 / 16, -8, 0.4, 0)
		bar.BackgroundColor3 = Color3.fromRGB(80, 235, 165)
		bar.BorderSizePixel = 0
		bar.Parent = waveBox
		waveBars[i] = bar
	end

	waveStatusLbl = Instance.new("TextLabel")
	waveStatusLbl.Position = UDim2.fromOffset(12, 90)
	waveStatusLbl.Size = UDim2.new(1, -24, 0, 20)
	waveStatusLbl.BackgroundTransparency = 1
	waveStatusLbl.Font = Enum.Font.Code
	waveStatusLbl.TextSize = 12
	waveStatusLbl.TextColor3 = Color3.fromRGB(95, 235, 175)
	waveStatusLbl.Text = "WAVEFORM: NORMAL BIOMETRIC CARRIER"
	waveStatusLbl.Parent = panel

	local prevBtn = Instance.new("TextButton")
	prevBtn.Position = UDim2.fromOffset(12, 114)
	prevBtn.Size = UDim2.fromOffset(130, 28)
	prevBtn.BackgroundColor3 = Color3.fromRGB(22, 36, 36)
	prevBtn.Font = Enum.Font.Code
	prevBtn.TextSize = 12
	prevBtn.TextColor3 = Color3.fromRGB(215, 235, 235)
	prevBtn.Text = "< [A] PREV CAM"
	prevBtn.Parent = panel
	prevBtn.MouseButton1Click:Connect(function()
		camIdx -= 1
		applyCam()
	end)

	local nextBtn = Instance.new("TextButton")
	nextBtn.Position = UDim2.new(1, -142, 0, 114)
	nextBtn.Size = UDim2.fromOffset(130, 28)
	nextBtn.BackgroundColor3 = Color3.fromRGB(22, 36, 36)
	nextBtn.Font = Enum.Font.Code
	nextBtn.TextSize = 12
	nextBtn.TextColor3 = Color3.fromRGB(215, 235, 235)
	nextBtn.Text = "NEXT CAM [D] >"
	nextBtn.Parent = panel
	nextBtn.MouseButton1Click:Connect(function()
		camIdx += 1
		applyCam()
	end)
end

function SwitchboardController.Start()
	if started then
		return
	end
	started = true

	buildUI()
	refreshCams()

	-- Open console when interacting with Rail-Car Console ProximityPrompt
	local function bindRailConsole(inst: Instance)
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function()
				setConsoleOpen(true)
			end)
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("RailCarConsole")) do
		bindRailConsole(inst)
	end
	CollectionService:GetInstanceAddedSignal("RailCarConsole"):Connect(bindRailConsole)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.G then
			setConsoleOpen(not consoleOpen)
		elseif consoleOpen then
			if input.KeyCode == Enum.KeyCode.Escape then
				setConsoleOpen(false)
			elseif input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
				camIdx -= 1
				applyCam()
			elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
				camIdx += 1
				applyCam()
			end
		end
	end)

	-- Animate live Cantor Waveform Analyzer (smooth green sine vs jagged red flat-top spike!)
	RunService.RenderStepped:Connect(function()
		if not consoleOpen then
			return
		end
		if localPlayer:GetAttribute("PlayerStatus") ~= "Alive" then
			setConsoleOpen(false)
			return
		end
		local now = os.clock()
		local mimicSpike = localPlayer:GetAttribute("CantorWaveformSpike") == true
		if mimicSpike then
			waveStatusLbl.Text = "!! FLAT-TOP SYNTHETIC SPIKE — THE CANTOR DETECTED !!"
			waveStatusLbl.TextColor3 = Color3.fromRGB(255, 85, 70)
		else
			waveStatusLbl.Text = "WAVEFORM: NORMAL BIOMETRIC CARRIER (CLEAR)"
			waveStatusLbl.TextColor3 = Color3.fromRGB(95, 235, 175)
		end

		for i, bar in ipairs(waveBars) do
			if mimicSpike then
				-- Flat-topped synthetic square-wave spikes
				local sq = if math.sin(now * 9 + i * 0.7) >= 0 then 0.92 else 0.14
				bar.Size = UDim2.new(1 / 16, -8, sq, 0)
				bar.BackgroundColor3 = Color3.fromRGB(255, 78, 65)
			else
				local s = 0.25 + (math.sin(now * 4 + i * 0.55) * 0.5 + 0.5) * 0.5
				bar.Size = UDim2.new(1 / 16, -8, s, 0)
				bar.BackgroundColor3 = Color3.fromRGB(80, 235, 165)
			end
		end
	end)
end

return SwitchboardController

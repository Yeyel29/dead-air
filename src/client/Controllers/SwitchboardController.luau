--!strict
-- Client-side Switchboard Rail-Car Console & Solo Handheld Pager Controller (M5 Polished):
-- Press [G] (or tap bottom-right [G] PAGER dock button) to inspect Sector 2 CCTV feeds
-- and live 16-bar Cantor Waveform Analyzer (flat-top synthetic spike detection).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local SoundServiceController = require(script.Parent.SoundServiceController)
local RetroTheme = require(script.Parent.Parent.UI.RetroTheme)

local SwitchboardController = {}

local localPlayer = Players.LocalPlayer
local started = false
local consoleOpen = false

local cams: { BasePart } = {}
local camIdx = 1

local panel: Frame
local camTitleLbl: TextLabel
local camCountLbl: TextLabel?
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
		camTitleLbl.Text = "SWITCHBOARD // NO SECTOR 2 FEED"
		if camCountLbl then
			camCountLbl.Text = "OFFLINE"
		end
		return
	end
	camIdx = ((camIdx - 1) % #cams) + 1
	local target = cams[camIdx]
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = target.CFrame
	camTitleLbl.Text = "SWITCHBOARD // " .. string.upper(tostring(target:GetAttribute("CamLabel") or target.Name))
	if camCountLbl then
		camCountLbl.Text = string.format("CAM %d/%d", camIdx, #cams)
	end
end

local function setConsoleOpen(open: boolean)
	if localPlayer:GetAttribute("PlayerStatus") ~= "Alive" then
		open = false
	end
	if open then
		RetroTheme.CloseOtherModals("Switchboard")
	end
	consoleOpen = open
	RetroTheme.SetModalVisible(panel, open)
	applyCam()
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeadAir_SwitchboardUI"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	-- Bottom-right unified dock slot 2: [G] PAGER (126 x 44 desktop, 104 x 44 stacked on compact phone)
	local pagerBtn = Instance.new("TextButton")
	pagerBtn.Name = "PagerDockBtn"
	pagerBtn.AnchorPoint = Vector2.new(1, 1)
	pagerBtn.Position = UDim2.new(1, -154, 1, -18)
	pagerBtn.Size = UDim2.fromOffset(126, 44)
	pagerBtn.TextSize = 12
	pagerBtn.Text = "[G] PAGER"
	pagerBtn.Parent = gui
	RetroTheme.StyleButton(pagerBtn, "default", false)

	pagerBtn.MouseButton1Click:Connect(function()
		setConsoleOpen(not consoleOpen)
	end)

	-- Switchboard CCTV + Cantor Waveform Analyzer Panel (Bottom-Center)
	panel = Instance.new("Frame")
	panel.Name = "SwitchboardPanel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -74)
	panel.Size = UDim2.fromOffset(504, 182)
	panel.Visible = false
	panel.Parent = gui
	RetroTheme.StylePanel(panel, RetroTheme.Colors.Teal, 7)

	camTitleLbl, camCountLbl = RetroTheme.MakeHeaderBar(
		panel,
		"SWITCHBOARD // SECTOR 2 CCTV",
		RetroTheme.Colors.Teal,
		"CAM 1/1"
	)

	-- Recessed CRT Waveform Analyzer Strip (16 live oscilloscope bars + scanlines)
	local waveBox = Instance.new("Frame")
	waveBox.Position = UDim2.fromOffset(12, 42)
	waveBox.Size = UDim2.new(1, -24, 0, 56)
	waveBox.Parent = panel
	RetroTheme.StyleCRTScreen(waveBox, RetroTheme.Colors.SlotBorder)

	waveBars = {}
	for i = 1, 16 do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0, 0.5)
		bar.Position = UDim2.new((i - 1) / 16, 4, 0.5, 0)
		bar.Size = UDim2.new(1 / 16, -8, 0.4, 0)
		bar.BackgroundColor3 = RetroTheme.Colors.Success
		bar.BorderSizePixel = 0
		bar.Parent = waveBox
		RetroTheme.MakeCorner(bar, 2)
		waveBars[i] = bar
	end

	waveStatusLbl = Instance.new("TextLabel")
	waveStatusLbl.Position = UDim2.fromOffset(12, 102)
	waveStatusLbl.Size = UDim2.new(1, -24, 0, 20)
	waveStatusLbl.BackgroundTransparency = 1
	waveStatusLbl.Font = RetroTheme.Font
	waveStatusLbl.TextSize = 12
	waveStatusLbl.TextColor3 = RetroTheme.Colors.Success
	waveStatusLbl.Text = "WAVEFORM: NORMAL BIOMETRIC CARRIER (CLEAR)"
	waveStatusLbl.Parent = panel

	local prevBtn = Instance.new("TextButton")
	prevBtn.Position = UDim2.fromOffset(12, 126)
	prevBtn.Size = UDim2.fromOffset(146, 44)
	prevBtn.TextSize = 12
	prevBtn.Text = "< [A] PREV CAM"
	prevBtn.Parent = panel
	RetroTheme.StyleButton(prevBtn, "default", false)
	prevBtn.MouseButton1Click:Connect(function()
		camIdx -= 1
		applyCam()
	end)

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(0.5, 0)
	closeBtn.Position = UDim2.new(0.5, 0, 0, 126)
	closeBtn.Size = UDim2.fromOffset(140, 44)
	closeBtn.TextSize = 12
	closeBtn.Text = "[G] / [ESC] EXIT"
	closeBtn.Parent = panel
	RetroTheme.StyleButton(closeBtn, "danger", false)
	closeBtn.MouseButton1Click:Connect(function()
		setConsoleOpen(false)
	end)

	local nextBtn = Instance.new("TextButton")
	nextBtn.Position = UDim2.new(1, -158, 0, 126)
	nextBtn.Size = UDim2.fromOffset(146, 44)
	nextBtn.TextSize = 12
	nextBtn.Text = "NEXT CAM [D] >"
	nextBtn.Parent = panel
	RetroTheme.StyleButton(nextBtn, "default", false)
	nextBtn.MouseButton1Click:Connect(function()
		camIdx += 1
		applyCam()
	end)

	RetroTheme.RegisterModal("Switchboard", function()
		if consoleOpen then
			setConsoleOpen(false)
		end
	end)

	RetroTheme.AttachResponsiveScale(gui, function(compact: boolean)
		if compact then
			pagerBtn.Position = UDim2.new(1, -14, 1, -66)
			pagerBtn.Size = UDim2.fromOffset(104, 44)
		else
			pagerBtn.Position = UDim2.new(1, -154, 1, -18)
			pagerBtn.Size = UDim2.fromOffset(126, 44)
		end
	end)
end

function SwitchboardController.Start()
	if started then
		return
	end
	started = true

	buildUI()
	refreshCams()

	local function bindRailConsole(inst: Instance)
		local prompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function()
				SoundServiceController.Play2D("UIButtonClick")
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
			SoundServiceController.Play2D("UIButtonClick", 0.7)
			setConsoleOpen(not consoleOpen)
		elseif consoleOpen then
			if input.KeyCode == Enum.KeyCode.Escape then
				setConsoleOpen(false)
			elseif input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
				SoundServiceController.Play2D("UIButtonClick", 0.65)
				camIdx -= 1
				applyCam()
			elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
				SoundServiceController.Play2D("UIButtonClick", 0.65)
				camIdx += 1
				applyCam()
			end
		end
	end)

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
			waveStatusLbl.Text = "!! CANTOR DETECTED: FLAT-TOP SYNTHETIC SPIKE !!"
			waveStatusLbl.TextColor3 = RetroTheme.Colors.Danger
		else
			waveStatusLbl.Text = "WAVEFORM: NORMAL BIOMETRIC CARRIER (CLEAR)"
			waveStatusLbl.TextColor3 = RetroTheme.Colors.Success
		end

		for i, bar in ipairs(waveBars) do
			if mimicSpike then
				local sq = if math.sin(now * 9 + i * 0.7) >= 0 then 0.9 else 0.14
				bar.Size = UDim2.new(1 / 16, -8, sq, 0)
				bar.BackgroundColor3 = RetroTheme.Colors.Danger
			else
				local s = 0.25 + (math.sin(now * 4 + i * 0.55) * 0.5 + 0.5) * 0.5
				bar.Size = UDim2.new(1 / 16, -8, s, 0)
				bar.BackgroundColor3 = RetroTheme.Colors.Success
			end
		end
	end)
end

return SwitchboardController

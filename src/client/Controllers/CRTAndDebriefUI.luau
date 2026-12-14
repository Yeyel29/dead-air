--!strict
-- Client-side Task Family C (Timed CRT Override Typing + Mobile/Console 4x3 Diegetic Keypad)
-- and Final S/A/B/C Run Debrief Screen (M3B).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local CRTAndDebriefUI = {}

local localPlayer = Players.LocalPlayer
local started = false

-- CRT Purge state
local activeBankId: string? = nil
local currentCommand = ""
local typedCount = 0
local stageEndsAt = 0
local stageDuration = 7.5

local crtPanel: Frame
local crtTitle: TextLabel
local crtCommandLbl: TextLabel
local crtTimerFill: Frame
local crtStatusLbl: TextLabel
local keypadButtons: { TextButton } = {}

-- Run Debrief modal
local debriefFrame: Frame
local debriefGradeLbl: TextLabel
local debriefDetailsLbl: TextLabel

local KEYCODE_TO_CHAR: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.A] = "A", [Enum.KeyCode.B] = "B", [Enum.KeyCode.C] = "C", [Enum.KeyCode.D] = "D",
	[Enum.KeyCode.E] = "E", [Enum.KeyCode.F] = "F", [Enum.KeyCode.G] = "G", [Enum.KeyCode.H] = "H",
	[Enum.KeyCode.I] = "I", [Enum.KeyCode.J] = "J", [Enum.KeyCode.K] = "K", [Enum.KeyCode.L] = "L",
	[Enum.KeyCode.M] = "M", [Enum.KeyCode.N] = "N", [Enum.KeyCode.O] = "O", [Enum.KeyCode.P] = "P",
	[Enum.KeyCode.Q] = "Q", [Enum.KeyCode.R] = "R", [Enum.KeyCode.S] = "S", [Enum.KeyCode.T] = "T",
	[Enum.KeyCode.U] = "U", [Enum.KeyCode.V] = "V", [Enum.KeyCode.W] = "W", [Enum.KeyCode.X] = "X",
	[Enum.KeyCode.Y] = "Y", [Enum.KeyCode.Z] = "Z",
	[Enum.KeyCode.Zero] = "0", [Enum.KeyCode.One] = "1", [Enum.KeyCode.Two] = "2",
	[Enum.KeyCode.Three] = "3", [Enum.KeyCode.Four] = "4", [Enum.KeyCode.Five] = "5",
	[Enum.KeyCode.Six] = "6", [Enum.KeyCode.Seven] = "7", [Enum.KeyCode.Eight] = "8",
	[Enum.KeyCode.Nine] = "9", [Enum.KeyCode.Minus] = "-",
}

local function refreshCommandDisplay()
	local donePart = string.sub(currentCommand, 1, typedCount)
	local nextChar = string.sub(currentCommand, typedCount + 1, typedCount + 1)
	local restPart = string.sub(currentCommand, typedCount + 2)
	crtCommandLbl.Text = string.format("[%s] >%s< %s", donePart, nextChar, restPart)

	-- Populate 4x3 Adaptive Diegetic Keypad with the next required key highlighted in amber!
	local decoys = { "A", "B", "C", "E", "G", "H", "K", "L", "N", "P", "R", "S", "T", "U", "V", "-", "0", "1", "2", "4", "7", "9" }
	local targetSlot = ((typedCount * 5 + #currentCommand) % #keypadButtons) + 1
	for i, btn in ipairs(keypadButtons) do
		if i == targetSlot and nextChar ~= "" then
			btn.Text = nextChar
			btn.BackgroundColor3 = Color3.fromRGB(165, 108, 28)
			btn.TextColor3 = Color3.fromRGB(255, 245, 210)
		else
			local ch = decoys[((i * 3 + typedCount) % #decoys) + 1]
			if ch == nextChar then
				ch = "X"
			end
			btn.Text = ch
			btn.BackgroundColor3 = Color3.fromRGB(20, 32, 30)
			btn.TextColor3 = Color3.fromRGB(165, 205, 195)
		end
	end
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeadAir_CRTAndDebriefUI"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	-- 1. Family C: 1979 Timed CRT Override Terminal + Adaptive 4x3 Keypad
	crtPanel = Instance.new("Frame")
	crtPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	crtPanel.Position = UDim2.fromScale(0.5, 0.5)
	crtPanel.Size = UDim2.fromOffset(440, 336)
	crtPanel.BackgroundColor3 = Color3.fromRGB(9, 15, 13)
	crtPanel.BackgroundTransparency = 0.04
	crtPanel.Visible = false
	crtPanel.Parent = gui

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = crtPanel
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(95, 215, 165)
	s.Thickness = 2
	s.Parent = crtPanel

	crtTitle = Instance.new("TextLabel")
	crtTitle.Position = UDim2.fromOffset(14, 10)
	crtTitle.Size = UDim2.new(1, -28, 0, 22)
	crtTitle.BackgroundTransparency = 1
	crtTitle.Font = Enum.Font.Code
	crtTitle.TextSize = 14
	crtTitle.TextColor3 = Color3.fromRGB(245, 185, 70)
	crtTitle.Text = "1979 MAINFRAME CRT OVERRIDE // STAGE 1/3"
	crtTitle.Parent = crtPanel

	crtCommandLbl = Instance.new("TextLabel")
	crtCommandLbl.Position = UDim2.fromOffset(14, 38)
	crtCommandLbl.Size = UDim2.new(1, -28, 0, 48)
	crtCommandLbl.BackgroundColor3 = Color3.fromRGB(6, 22, 16)
	crtCommandLbl.Font = Enum.Font.Code
	crtCommandLbl.TextSize = 24
	crtCommandLbl.TextColor3 = Color3.fromRGB(115, 245, 185)
	crtCommandLbl.Text = "PURGE-04"
	crtCommandLbl.Parent = crtPanel

	local tBg = Instance.new("Frame")
	tBg.Position = UDim2.fromOffset(14, 94)
	tBg.Size = UDim2.new(1, -28, 0, 10)
	tBg.BackgroundColor3 = Color3.fromRGB(26, 36, 32)
	tBg.Parent = crtPanel

	crtTimerFill = Instance.new("Frame")
	crtTimerFill.Size = UDim2.fromScale(1, 1)
	crtTimerFill.BackgroundColor3 = Color3.fromRGB(245, 175, 55)
	crtTimerFill.BorderSizePixel = 0
	crtTimerFill.Parent = tBg

	crtStatusLbl = Instance.new("TextLabel")
	crtStatusLbl.Position = UDim2.fromOffset(14, 108)
	crtStatusLbl.Size = UDim2.new(1, -28, 0, 18)
	crtStatusLbl.BackgroundTransparency = 1
	crtStatusLbl.Font = Enum.Font.Code
	crtStatusLbl.TextSize = 11
	crtStatusLbl.TextColor3 = Color3.fromRGB(175, 205, 196)
	crtStatusLbl.Text = "PC: TYPE COMMAND DIRECTLY | MOBILE/CONSOLE: TAP HIGHLIGHTED KEY"
	crtStatusLbl.Parent = crtPanel

	-- 4x3 Diegetic 1970s Keypad
	local padHolder = Instance.new("Frame")
	padHolder.Position = UDim2.fromOffset(14, 132)
	padHolder.Size = UDim2.new(1, -28, 0, 162)
	padHolder.BackgroundTransparency = 1
	padHolder.Parent = crtPanel

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.25, -6, 0, 48)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.Parent = padHolder

	local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)
	keypadButtons = {}
	for i = 1, 12 do
		local btn = Instance.new("TextButton")
		btn.BackgroundColor3 = Color3.fromRGB(20, 32, 30)
		btn.Font = Enum.Font.Code
		btn.TextSize = 18
		btn.TextColor3 = Color3.fromRGB(185, 220, 210)
		btn.Text = tostring(i)
		btn.Parent = padHolder
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 4)
		bc.Parent = btn

		btn.MouseButton1Click:Connect(function()
			if activeBankId then
				actionRemote:FireServer({ Action = "CRTChar", BankId = activeBankId, Char = btn.Text })
			end
		end)
		keypadButtons[i] = btn
	end

	local abortBtn = Instance.new("TextButton")
	abortBtn.Position = UDim2.fromOffset(14, 302)
	abortBtn.Size = UDim2.new(1, -28, 0, 26)
	abortBtn.BackgroundColor3 = Color3.fromRGB(64, 24, 22)
	abortBtn.Font = Enum.Font.Code
	abortBtn.TextSize = 12
	abortBtn.TextColor3 = Color3.fromRGB(255, 215, 210)
	abortBtn.Text = "[ESC] ABORT TERMINAL"
	abortBtn.Parent = crtPanel
	abortBtn.MouseButton1Click:Connect(function()
		if activeBankId then
			actionRemote:FireServer({ Action = "CRTAbort" })
		end
	end)

	-- 2. Final S/A/B/C Run Debrief Screen
	debriefFrame = Instance.new("Frame")
	debriefFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	debriefFrame.Position = UDim2.fromScale(0.5, 0.5)
	debriefFrame.Size = UDim2.fromOffset(480, 300)
	debriefFrame.BackgroundColor3 = Color3.fromRGB(10, 16, 15)
	debriefFrame.BackgroundTransparency = 0.04
	debriefFrame.Visible = false
	debriefFrame.Parent = gui

	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(0, 8)
	dc.Parent = debriefFrame
	local ds = Instance.new("UIStroke")
	ds.Color = Color3.fromRGB(245, 185, 65)
	ds.Thickness = 2
	ds.Parent = debriefFrame

	local dh = Instance.new("TextLabel")
	dh.Position = UDim2.fromOffset(16, 12)
	dh.Size = UDim2.new(1, -32, 0, 24)
	dh.BackgroundTransparency = 1
	dh.Font = Enum.Font.Code
	dh.TextSize = 16
	dh.TextColor3 = Color3.fromRGB(120, 240, 185)
	dh.Text = "ELEVATOR EXTRACTION COMPLETE // AEGS-9B DEBRIEF"
	dh.Parent = debriefFrame

	debriefGradeLbl = Instance.new("TextLabel")
	debriefGradeLbl.Position = UDim2.fromOffset(16, 44)
	debriefGradeLbl.Size = UDim2.new(1, -32, 0, 64)
	debriefGradeLbl.BackgroundTransparency = 1
	debriefGradeLbl.Font = Enum.Font.Code
	debriefGradeLbl.TextSize = 48
	debriefGradeLbl.TextColor3 = Color3.fromRGB(255, 205, 65)
	debriefGradeLbl.Text = "RANK: S"
	debriefGradeLbl.Parent = debriefFrame

	debriefDetailsLbl = Instance.new("TextLabel")
	debriefDetailsLbl.Position = UDim2.fromOffset(20, 114)
	debriefDetailsLbl.Size = UDim2.new(1, -40, 0, 134)
	debriefDetailsLbl.BackgroundTransparency = 1
	debriefDetailsLbl.Font = Enum.Font.Code
	debriefDetailsLbl.TextSize = 14
	debriefDetailsLbl.TextWrapped = true
	debriefDetailsLbl.TextYAlignment = Enum.TextYAlignment.Top
	debriefDetailsLbl.TextXAlignment = Enum.TextXAlignment.Left
	debriefDetailsLbl.TextColor3 = Color3.fromRGB(215, 235, 228)
	debriefDetailsLbl.Text = ""
	debriefDetailsLbl.Parent = debriefFrame

	local closeDebrief = Instance.new("TextButton")
	closeDebrief.Position = UDim2.fromOffset(16, 258)
	closeDebrief.Size = UDim2.new(1, -32, 0, 30)
	closeDebrief.BackgroundColor3 = Color3.fromRGB(36, 78, 66)
	closeDebrief.Font = Enum.Font.Code
	closeDebrief.TextSize = 13
	closeDebrief.TextColor3 = Color3.fromRGB(240, 255, 248)
	closeDebrief.Text = "CLOSE DEBRIEF"
	closeDebrief.Parent = debriefFrame
	closeDebrief.MouseButton1Click:Connect(function()
		debriefFrame.Visible = false
	end)
end

function CRTAndDebriefUI.Start()
	if started then
		return
	end
	started = true

	buildUI()

	local taskRemote = Remotes.GetEvent(Remotes.EventNames.TaskStateUpdated)
	local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)

	taskRemote.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		if data.Type == "CRTStage" then
			activeBankId = tostring(data.BankId)
			currentCommand = tostring(data.Command or "")
			typedCount = tonumber(data.Typed) or 0
			stageDuration = tonumber(data.Duration) or 7.5
			stageEndsAt = os.clock() + stageDuration
			crtTitle.Text = string.format("%s // STAGE %d/%d", string.upper(activeBankId), data.Stage or 1, data.TotalStages or 3)
			crtStatusLbl.TextColor3 = Color3.fromRGB(175, 205, 196)
			crtStatusLbl.Text = "PC: TYPE COMMAND DIRECTLY | MOBILE: TAP HIGHLIGHTED KEY"
			crtPanel.Visible = true
			refreshCommandDisplay()
		elseif data.Type == "CRTProgress" then
			if activeBankId == tostring(data.BankId) then
				typedCount = tonumber(data.Typed) or typedCount
				stageEndsAt = os.clock() + (tonumber(data.Remaining) or 0)
				if data.Typo then
					crtStatusLbl.Text = "TYPO! -0.5s PENALTY (STRING PRESERVED)"
					crtStatusLbl.TextColor3 = Color3.fromRGB(255, 90, 70)
				end
				refreshCommandDisplay()
			end
		elseif data.Type == "CRTClosed" then
			activeBankId = nil
			crtPanel.Visible = false
		elseif data.Type == "RunDebrief" then
			local bd = data.Breakdown or {}
			debriefGradeLbl.Text = string.format("RANK: %s  (%d PTS)", tostring(data.Grade or "C"), tonumber(data.Score) or 0)
			debriefDetailsLbl.Text = string.format(
				"BLACK-BOX TELEMETRY EARNED: +%d\nCLEAR TIME: %ds  |  HARDCORE S-BOARD: %s\n\n" ..
				"• Base Completion:  +%d\n• Telemetry Reels:  +%d\n• Death Adjustment: %+d\n• Grid Surges:      %+d\n• Time Bonus:       +%d",
				tonumber(data.Telemetry) or 0,
				tonumber(data.ElapsedSeconds) or 0,
				if data.HardcoreEligible then "ELIGIBLE" else "DISQUALIFIED",
				tonumber(bd.Base) or 1000,
				tonumber(bd.Reels) or 0,
				tonumber(bd.DeathAdj) or 0,
				tonumber(bd.SurgePenalty) or 0,
				tonumber(bd.TimeBonus) or 0
			)
			debriefFrame.Visible = true
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not activeBankId then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			actionRemote:FireServer({ Action = "CRTAbort" })
			return
		end
		if gameProcessed then
			return
		end
		local ch = KEYCODE_TO_CHAR[input.KeyCode]
		if ch then
			actionRemote:FireServer({ Action = "CRTChar", BankId = activeBankId, Char = ch })
		end
	end)

	RunService.RenderStepped:Connect(function()
		if activeBankId and stageEndsAt > 0 then
			local rem = math.max(0, stageEndsAt - os.clock())
			crtTimerFill.Size = UDim2.fromScale(math.clamp(rem / stageDuration, 0, 1), 1)
		end
	end)
end

return CRTAndDebriefUI

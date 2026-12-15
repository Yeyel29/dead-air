--!strict
-- Client-side Task Family C (Timed CRT Override Typing + Mobile/Console 4x3 Diegetic Keypad)
-- and Final S/A/B/C Run Debrief Screen (M5 Polished with RichText command cue & CRTKeyClack audio).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local SoundServiceController = require(script.Parent.SoundServiceController)
local RetroTheme = require(script.Parent.Parent.UI.RetroTheme)

local CRTAndDebriefUI = {}

local localPlayer = Players.LocalPlayer
local started = false

local activeBankId: string? = nil
local currentCommand = ""
local typedCount = 0
local stageEndsAt = 0
local stageDuration = 7.5

local crtPanel: Frame
local crtTitle: TextLabel
local crtStageLbl: TextLabel?
local crtCommandLbl: TextLabel
local crtTimerFill: Frame
local crtStatusLbl: TextLabel
local keypadButtons: { TextButton } = {}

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

	-- RichText highlights completed phosphor green, active amber cursor key, and remaining muted text
	local cursorSegment = if nextChar ~= ""
		then string.format('<font color="#F2B03E"><u>%s</u></font>', nextChar)
		else ""
	crtCommandLbl.Text = string.format(
		'<font color="#58ECA8">%s</font>%s<font color="#7BA297">%s</font>',
		donePart,
		cursorSegment,
		restPart
	)

	local decoys = { "A", "B", "C", "E", "G", "H", "K", "L", "N", "P", "R", "S", "T", "U", "V", "-", "0", "1", "2", "4", "7", "9" }
	local targetSlot = ((typedCount * 5 + #currentCommand) % #keypadButtons) + 1
	for i, btn in ipairs(keypadButtons) do
		if i == targetSlot and nextChar ~= "" then
			btn.Text = nextChar
			btn.BackgroundColor3 = RetroTheme.Colors.Amber
			btn.TextColor3 = RetroTheme.Colors.ChassisBg
		else
			local ch = decoys[((i * 3 + typedCount) % #decoys) + 1]
			if ch == nextChar then
				ch = "X"
			end
			btn.Text = ch
			btn.BackgroundColor3 = RetroTheme.Colors.SlotBg
			btn.TextColor3 = RetroTheme.Colors.TextPrimary
		end
	end
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeadAir_CRTAndDebriefUI"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui
	RetroTheme.AttachResponsiveScale(gui)

	-- 1. Family C: 1979 Timed CRT Override Terminal + Adaptive 4x3 Keypad
	crtPanel = Instance.new("Frame")
	crtPanel.Name = "CRTOverridePanel"
	crtPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	crtPanel.Position = UDim2.fromScale(0.5, 0.5)
	crtPanel.Size = UDim2.fromOffset(458, 376)
	crtPanel.Visible = false
	crtPanel.Parent = gui
	RetroTheme.StylePanel(crtPanel, RetroTheme.Colors.Teal, 7)

	crtTitle, crtStageLbl = RetroTheme.MakeHeaderBar(
		crtPanel,
		"1979 MAINFRAME CRT OVERRIDE",
		RetroTheme.Colors.Amber,
		"STAGE 1/3"
	)

	local crtWell = Instance.new("Frame")
	crtWell.Position = UDim2.fromOffset(14, 42)
	crtWell.Size = UDim2.new(1, -28, 0, 54)
	crtWell.Parent = crtPanel
	RetroTheme.StyleCRTScreen(crtWell, RetroTheme.Colors.Teal)

	crtCommandLbl = Instance.new("TextLabel")
	crtCommandLbl.Size = UDim2.fromScale(1, 1)
	crtCommandLbl.BackgroundTransparency = 1
	crtCommandLbl.Font = RetroTheme.Font
	crtCommandLbl.TextSize = 26
	crtCommandLbl.RichText = true
	crtCommandLbl.TextColor3 = RetroTheme.Colors.Success
	crtCommandLbl.Text = "PURGE-04"
	crtCommandLbl.Parent = crtWell

	local tBg = Instance.new("Frame")
	tBg.Position = UDim2.fromOffset(14, 104)
	tBg.Size = UDim2.new(1, -28, 0, 12)
	tBg.BackgroundColor3 = RetroTheme.Colors.CRTScreenBg
	tBg.BorderSizePixel = 0
	tBg.Parent = crtPanel
	RetroTheme.MakeCorner(tBg, 3)

	crtTimerFill = Instance.new("Frame")
	crtTimerFill.Size = UDim2.fromScale(1, 1)
	crtTimerFill.BackgroundColor3 = RetroTheme.Colors.Amber
	crtTimerFill.BorderSizePixel = 0
	crtTimerFill.Parent = tBg
	RetroTheme.MakeCorner(crtTimerFill, 3)

	crtStatusLbl = Instance.new("TextLabel")
	crtStatusLbl.Position = UDim2.fromOffset(14, 122)
	crtStatusLbl.Size = UDim2.new(1, -28, 0, 18)
	crtStatusLbl.BackgroundTransparency = 1
	crtStatusLbl.Font = RetroTheme.Font
	crtStatusLbl.TextSize = 11
	crtStatusLbl.TextColor3 = RetroTheme.Colors.TextMuted
	crtStatusLbl.Text = "PC: TYPE COMMAND DIRECTLY | MOBILE: TAP HIGHLIGHTED KEY"
	crtStatusLbl.Parent = crtPanel

	local padHolder = Instance.new("Frame")
	padHolder.Position = UDim2.fromOffset(14, 146)
	padHolder.Size = UDim2.new(1, -28, 0, 166)
	padHolder.BackgroundTransparency = 1
	padHolder.Parent = crtPanel

	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.CellSize = UDim2.new(0.25, -6, 0, 48)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.Parent = padHolder

	local actionRemote = Remotes.GetEvent(Remotes.EventNames.TaskActionRequested)
	keypadButtons = {}
	for i = 1, 12 do
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = i
		btn.AutoButtonColor = false
		btn.BackgroundColor3 = RetroTheme.Colors.SlotBg
		btn.Font = RetroTheme.Font
		btn.TextSize = 18
		btn.TextColor3 = RetroTheme.Colors.TextPrimary
		btn.Text = tostring(i)
		btn.BorderSizePixel = 0
		btn.Parent = padHolder
		RetroTheme.MakeCorner(btn, 4)
		RetroTheme.MakeStroke(btn, RetroTheme.Colors.SlotBorder, 1.2, 0.25)

		btn.MouseButton1Click:Connect(function()
			if activeBankId then
				SoundServiceController.Play2D("CRTKeyClack")
				actionRemote:FireServer({ Action = "CRTChar", BankId = activeBankId, Char = btn.Text })
			end
		end)
		keypadButtons[i] = btn
	end

	local abortBtn = Instance.new("TextButton")
	abortBtn.Position = UDim2.fromOffset(14, 320)
	abortBtn.Size = UDim2.new(1, -28, 0, 44)
	abortBtn.TextSize = 12
	abortBtn.Text = "[ESC] ABORT TERMINAL"
	abortBtn.Parent = crtPanel
	RetroTheme.StyleButton(abortBtn, "danger", false)
	abortBtn.MouseButton1Click:Connect(function()
		if activeBankId then
			actionRemote:FireServer({ Action = "CRTAbort" })
		end
	end)

	-- 2. Final S/A/B/C Run Debrief Screen
	debriefFrame = Instance.new("Frame")
	debriefFrame.Name = "RunDebriefModal"
	debriefFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	debriefFrame.Position = UDim2.fromScale(0.5, 0.5)
	debriefFrame.Size = UDim2.fromOffset(500, 340)
	debriefFrame.Visible = false
	debriefFrame.Parent = gui
	RetroTheme.StylePanel(debriefFrame, RetroTheme.Colors.Amber, 8)

	RetroTheme.MakeHeaderBar(debriefFrame, "EXTRACTION COMPLETE // AEGS-9B DEBRIEF", RetroTheme.Colors.Success, "[ESC]")

	local gradeWell = Instance.new("Frame")
	gradeWell.Position = UDim2.fromOffset(16, 44)
	gradeWell.Size = UDim2.new(1, -32, 0, 68)
	gradeWell.Parent = debriefFrame
	RetroTheme.StyleCRTScreen(gradeWell, RetroTheme.Colors.Amber)

	debriefGradeLbl = Instance.new("TextLabel")
	debriefGradeLbl.Size = UDim2.fromScale(1, 1)
	debriefGradeLbl.BackgroundTransparency = 1
	debriefGradeLbl.Font = RetroTheme.Font
	debriefGradeLbl.TextSize = 38
	debriefGradeLbl.TextColor3 = RetroTheme.Colors.Amber
	debriefGradeLbl.Text = "RANK: S"
	debriefGradeLbl.Parent = gradeWell

	debriefDetailsLbl = Instance.new("TextLabel")
	debriefDetailsLbl.Position = UDim2.fromOffset(20, 122)
	debriefDetailsLbl.Size = UDim2.new(1, -40, 0, 152)
	debriefDetailsLbl.BackgroundTransparency = 1
	debriefDetailsLbl.Font = RetroTheme.Font
	debriefDetailsLbl.TextSize = 14
	debriefDetailsLbl.TextWrapped = true
	debriefDetailsLbl.TextYAlignment = Enum.TextYAlignment.Top
	debriefDetailsLbl.TextXAlignment = Enum.TextXAlignment.Left
	debriefDetailsLbl.TextColor3 = RetroTheme.Colors.TextPrimary
	debriefDetailsLbl.Text = ""
	debriefDetailsLbl.Parent = debriefFrame

	local closeDebrief = Instance.new("TextButton")
	closeDebrief.Position = UDim2.fromOffset(16, 284)
	closeDebrief.Size = UDim2.new(1, -32, 0, 44)
	closeDebrief.TextSize = 13
	closeDebrief.Text = "[ESC] CLOSE DEBRIEF"
	closeDebrief.Parent = debriefFrame
	RetroTheme.StyleButton(closeDebrief, "success", false)
	closeDebrief.MouseButton1Click:Connect(function()
		RetroTheme.SetModalVisible(debriefFrame, false)
	end)

	RetroTheme.RegisterModal("Debrief", function()
		if debriefFrame.Visible then
			RetroTheme.SetModalVisible(debriefFrame, false)
		end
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
			crtTitle.Text = string.upper(activeBankId) .. " // OVERRIDE"
			if crtStageLbl then
				crtStageLbl.Text = string.format("STAGE %d/%d", data.Stage or 1, data.TotalStages or 3)
			end
			crtStatusLbl.TextColor3 = RetroTheme.Colors.TextMuted
			crtStatusLbl.Text = "PC: TYPE COMMAND DIRECTLY | MOBILE: TAP HIGHLIGHTED KEY"
			if not crtPanel.Visible then
				RetroTheme.SetModalVisible(crtPanel, true)
			else
				SoundServiceController.Play2D("UIConfirmBeep", 0.85)
			end
			refreshCommandDisplay()
		elseif data.Type == "CRTProgress" then
			if activeBankId == tostring(data.BankId) then
				typedCount = tonumber(data.Typed) or typedCount
				stageEndsAt = os.clock() + (tonumber(data.Remaining) or 0)
				if data.Typo then
					crtStatusLbl.Text = "TYPO: -0.5s PENALTY (STRING PRESERVED)"
					crtStatusLbl.TextColor3 = RetroTheme.Colors.Danger
				end
				refreshCommandDisplay()
			end
		elseif data.Type == "CRTClosed" then
			activeBankId = nil
			RetroTheme.SetModalVisible(crtPanel, false)
		elseif data.Type == "RunDebrief" then
			SoundServiceController.SetLoopActive("LockdownAlarm", false)
			SoundServiceController.Play2D("UIConfirmBeep", 1.1)
			local bd = data.Breakdown or {}
			debriefGradeLbl.Text = string.format("RANK: %s  (%d PTS)", tostring(data.Grade or "C"), tonumber(data.Score) or 0)
			debriefDetailsLbl.Text = string.format(
				"BLACK-BOX TELEMETRY EARNED: +%d\nCLEAR TIME: %ds  |  HARDCORE S-BOARD: %s\n\n" ..
				"- Base Completion:  +%d\n- Telemetry Reels:  +%d\n- Death Adjustment: %+d\n- Grid Surges:      %+d\n- Time Bonus:       +%d",
				tonumber(data.Telemetry) or 0,
				tonumber(data.ElapsedSeconds) or 0,
				if data.HardcoreEligible then "ELIGIBLE" else "DISQUALIFIED",
				tonumber(bd.Base) or 1000,
				tonumber(bd.Reels) or 0,
				tonumber(bd.DeathAdj) or 0,
				tonumber(bd.SurgePenalty) or 0,
				tonumber(bd.TimeBonus) or 0
			)
			RetroTheme.CloseOtherModals("Debrief")
			RetroTheme.SetModalVisible(debriefFrame, true)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if debriefFrame.Visible and input.KeyCode == Enum.KeyCode.Escape then
			RetroTheme.SetModalVisible(debriefFrame, false)
			return
		end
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
			SoundServiceController.Play2D("CRTKeyClack")
			actionRemote:FireServer({ Action = "CRTChar", BankId = activeBankId, Char = ch })
		end
	end)

	RunService.RenderStepped:Connect(function()
		if activeBankId and stageEndsAt > 0 then
			local rem = math.max(0, stageEndsAt - os.clock())
			crtTimerFill.Size = UDim2.fromScale(math.clamp(rem / stageDuration, 0, 1), 1)
			crtTimerFill.BackgroundColor3 = if rem <= 2.2 then RetroTheme.Colors.Danger else RetroTheme.Colors.Amber
		end
	end)
end

return CRTAndDebriefUI

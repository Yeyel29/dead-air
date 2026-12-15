--!strict
-- Shared 1974 Aegis Relay Station 9-B Analog Industrial CRT UI Kit.
-- Centralizes palette, typography, CRT scanlines, responsive scaling, tactile hover/click feedback, and modal pops.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CatalogDefinitions = require(Shared.Config.CatalogDefinitions)
local SoundServiceController = require(script.Parent.Parent.Controllers.SoundServiceController)

local RetroTheme = {}

RetroTheme.Colors = {
	ChassisBg = Color3.fromRGB(11, 17, 16),
	ChassisHeader = Color3.fromRGB(16, 26, 24),
	CRTScreenBg = Color3.fromRGB(6, 13, 11),
	SlotBg = Color3.fromRGB(19, 30, 28),
	SlotHover = Color3.fromRGB(30, 48, 44),
	SlotActive = Color3.fromRGB(46, 86, 74),
	SlotBorder = Color3.fromRGB(58, 102, 92),
	BorderBright = Color3.fromRGB(108, 212, 188),
	TextPrimary = Color3.fromRGB(224, 242, 235),
	TextMuted = Color3.fromRGB(148, 182, 172),
	Teal = Color3.fromRGB(108, 224, 196),
	Amber = Color3.fromRGB(242, 176, 62),
	AmberBg = Color3.fromRGB(44, 32, 14),
	AmberHover = Color3.fromRGB(66, 48, 20),
	Violet = Color3.fromRGB(186, 136, 255),
	VioletBg = Color3.fromRGB(42, 28, 66),
	VioletHover = Color3.fromRGB(62, 42, 94),
	Danger = Color3.fromRGB(242, 86, 72),
	DangerBg = Color3.fromRGB(58, 20, 18),
	DangerHover = Color3.fromRGB(84, 28, 26),
	Success = Color3.fromRGB(88, 236, 168),
}

RetroTheme.Font = Enum.Font.Code

-- Live CRTPalette theme registry (M6.1): tracks panels, headers, CRT screens, and borders for instant re-tinting
type ThemedEntry = {
	Inst: Instance,
	Role: "Panel" | "HeaderBar" | "CRTScreen" | "PanelStroke" | "CRTScreenStroke",
}
local themedElements: { ThemedEntry } = {}
local paletteListeners: { (CatalogDefinitions.CRTPaletteStyle) -> () } = {}

local function trackThemed(inst: Instance, role: "Panel" | "HeaderBar" | "CRTScreen" | "PanelStroke" | "CRTScreenStroke")
	table.insert(themedElements, { Inst = inst, Role = role })
end

function RetroTheme.OnPaletteChanged(cb: (CatalogDefinitions.CRTPaletteStyle) -> ())
	table.insert(paletteListeners, cb)
end

function RetroTheme.ApplyCRTPalette(paletteKey: string?)
	local pal = CatalogDefinitions.GetCRTPalette(paletteKey)
	RetroTheme.Colors.ChassisBg = pal.ChassisBg
	RetroTheme.Colors.ChassisHeader = pal.ChassisHeader
	RetroTheme.Colors.CRTScreenBg = pal.CRTScreenBg
	RetroTheme.Colors.SlotBg = pal.SlotBg
	RetroTheme.Colors.SlotBorder = pal.SlotBorder
	RetroTheme.Colors.Teal = pal.Primary
	RetroTheme.Colors.TextPrimary = pal.TextPrimary
	RetroTheme.Colors.TextMuted = pal.TextMuted

	for i = #themedElements, 1, -1 do
		local entry = themedElements[i]
		if not entry.Inst.Parent then
			table.remove(themedElements, i)
			continue
		end
		if entry.Role == "Panel" and entry.Inst:IsA("Frame") then
			entry.Inst.BackgroundColor3 = pal.ChassisBg
		elseif entry.Role == "HeaderBar" and entry.Inst:IsA("Frame") then
			entry.Inst.BackgroundColor3 = pal.ChassisHeader
		elseif entry.Role == "CRTScreen" and entry.Inst:IsA("Frame") then
			entry.Inst.BackgroundColor3 = pal.CRTScreenBg
		elseif entry.Role == "PanelStroke" and entry.Inst:IsA("UIStroke") then
			entry.Inst.Color = pal.SlotBorder
		elseif entry.Role == "CRTScreenStroke" and entry.Inst:IsA("UIStroke") then
			entry.Inst.Color = pal.Primary
		end
	end

	for _, cb in ipairs(paletteListeners) do
		cb(pal)
	end
end

do
	local lp = Players.LocalPlayer
	if lp then
		local function syncPalette()
			RetroTheme.ApplyCRTPalette(tostring(lp:GetAttribute("Equipped_CRTPalette") or ""))
		end
		lp:GetAttributeChangedSignal("Equipped_CRTPalette"):Connect(syncPalette)
		task.defer(syncPalette)
	end
end

function RetroTheme.MakeCorner(parent: Instance, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

function RetroTheme.MakeStroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- Responsive UIScale keeps desktop sharp while preventing overlap on phone screens
function RetroTheme.AttachResponsiveScale(gui: ScreenGui, onLayoutChange: ((isCompact: boolean) -> ())?): UIScale
	local uiScale = Instance.new("UIScale")
	uiScale.Name = "ResponsiveScale"
	uiScale.Parent = gui

	local function updateScale()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize
		local minDim = math.min(vp.X / 1280, vp.Y / 720)
		local scale = math.clamp(minDim, 0.72, 1.04)
		uiScale.Scale = scale
		if onLayoutChange then
			local effectiveWidth = vp.X / math.max(scale, 0.1)
			onLayoutChange(effectiveWidth < 920)
		end
	end

	updateScale()
	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		local newCam = Workspace.CurrentCamera
		if newCam then
			updateScale()
			newCam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
		end
	end)

	return uiScale
end

-- Modal exclusivity coordinator so center overlays never stack on top of each other
local registeredModals: { [string]: () -> () } = {}

function RetroTheme.RegisterModal(id: string, closeFn: () -> ())
	registeredModals[id] = closeFn
end

function RetroTheme.CloseOtherModals(exceptId: string)
	for id, closeFn in pairs(registeredModals) do
		if id ~= exceptId then
			closeFn()
		end
	end
end

-- Styled 1970s matte steel instrumentation chassis
function RetroTheme.StylePanel(frame: Frame, accentColor: Color3?, radius: number?): UIStroke
	frame.BackgroundColor3 = RetroTheme.Colors.ChassisBg
	frame.BackgroundTransparency = 0.06
	frame.BorderSizePixel = 0
	RetroTheme.MakeCorner(frame, radius or 6)
	trackThemed(frame, "Panel")

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 222, 220)),
	})
	grad.Parent = frame

	local stroke = RetroTheme.MakeStroke(frame, accentColor or RetroTheme.Colors.SlotBorder, 1.8)
	if not accentColor or accentColor == RetroTheme.Colors.SlotBorder then
		trackThemed(stroke, "PanelStroke")
	end
	return stroke
end

-- Recessed CRT phosphor display well with subtle horizontal scanlines
function RetroTheme.StyleCRTScreen(frame: Frame, borderColor: Color3?)
	frame.BackgroundColor3 = RetroTheme.Colors.CRTScreenBg
	frame.BackgroundTransparency = 0
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	RetroTheme.MakeCorner(frame, 4)
	trackThemed(frame, "CRTScreen")
	local stroke = RetroTheme.MakeStroke(frame, borderColor or RetroTheme.Colors.SlotBorder, 1.2, 0.15)
	trackThemed(stroke, "CRTScreenStroke")

	local scanOverlay = Instance.new("Frame")
	scanOverlay.Name = "Scanlines"
	scanOverlay.Size = UDim2.fromScale(1, 1)
	scanOverlay.BackgroundTransparency = 1
	scanOverlay.ZIndex = 12
	scanOverlay.Parent = frame

	for i = 1, 10 do
		local line = Instance.new("Frame")
		line.Position = UDim2.fromScale(0, (i - 0.5) / 10)
		line.Size = UDim2.new(1, 0, 0, 1)
		line.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		line.BackgroundTransparency = 0.72
		line.BorderSizePixel = 0
		line.ZIndex = 12
		line.Parent = scanOverlay
	end
end

-- Bezel header strip with status LED, uppercase title, and optional right telemetry readout
function RetroTheme.MakeHeaderBar(
	panel: Frame,
	titleText: string,
	accentColor: Color3?,
	rightText: string?
): (TextLabel, TextLabel?, Frame)
	local accent = accentColor or RetroTheme.Colors.Teal

	local bar = Instance.new("Frame")
	bar.Name = "HeaderBar"
	bar.Size = UDim2.new(1, 0, 0, 32)
	bar.BackgroundColor3 = RetroTheme.Colors.ChassisHeader
	bar.BorderSizePixel = 0
	bar.Parent = panel
	RetroTheme.MakeCorner(bar, 5)
	trackThemed(bar, "HeaderBar")

	-- Square off bottom edge of header bar and add subtle divider rule
	local rule = Instance.new("Frame")
	rule.Position = UDim2.new(0, 0, 1, -1)
	rule.Size = UDim2.new(1, 0, 0, 1)
	rule.BackgroundColor3 = accent
	rule.BackgroundTransparency = 0.55
	rule.BorderSizePixel = 0
	rule.Parent = bar

	local led = Instance.new("Frame")
	led.Name = "StatusLED"
	led.AnchorPoint = Vector2.new(0, 0.5)
	led.Position = UDim2.new(0, 11, 0.5, 0)
	led.Size = UDim2.fromOffset(7, 7)
	led.BackgroundColor3 = accent
	led.BorderSizePixel = 0
	led.Parent = bar
	RetroTheme.MakeCorner(led, 4)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Position = UDim2.fromOffset(25, 0)
	titleLbl.Size = UDim2.new(if rightText then 0.62 else 1, -34, 1, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = RetroTheme.Font
	titleLbl.TextSize = 13
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = accent
	titleLbl.Text = titleText
	titleLbl.Parent = bar

	local rightLbl: TextLabel? = nil
	if rightText ~= nil then
		local r = Instance.new("TextLabel")
		r.Name = "RightReadout"
		r.Position = UDim2.new(0.62, 0, 0, 0)
		r.Size = UDim2.new(0.38, -12, 1, 0)
		r.BackgroundTransparency = 1
		r.Font = RetroTheme.Font
		r.TextSize = 12
		r.TextXAlignment = Enum.TextXAlignment.Right
		r.TextColor3 = RetroTheme.Colors.Amber
		r.Text = rightText
		r.Parent = bar
		rightLbl = r
	end

	return titleLbl, rightLbl, led
end

export type ButtonVariant = "default" | "accent" | "danger" | "violet" | "success"

local VARIANT_STYLES: { [ButtonVariant]: { Base: Color3, Hover: Color3, Stroke: Color3, Text: Color3 } } = {
	default = {
		Base = RetroTheme.Colors.SlotBg,
		Hover = RetroTheme.Colors.SlotHover,
		Stroke = RetroTheme.Colors.SlotBorder,
		Text = RetroTheme.Colors.TextPrimary,
	},
	accent = {
		Base = RetroTheme.Colors.AmberBg,
		Hover = RetroTheme.Colors.AmberHover,
		Stroke = RetroTheme.Colors.Amber,
		Text = Color3.fromRGB(255, 224, 150),
	},
	danger = {
		Base = RetroTheme.Colors.DangerBg,
		Hover = RetroTheme.Colors.DangerHover,
		Stroke = RetroTheme.Colors.Danger,
		Text = Color3.fromRGB(255, 214, 208),
	},
	violet = {
		Base = RetroTheme.Colors.VioletBg,
		Hover = RetroTheme.Colors.VioletHover,
		Stroke = RetroTheme.Colors.Violet,
		Text = Color3.fromRGB(235, 218, 255),
	},
	success = {
		Base = RetroTheme.Colors.SlotActive,
		Hover = Color3.fromRGB(58, 108, 92),
		Stroke = RetroTheme.Colors.Success,
		Text = Color3.fromRGB(238, 255, 246),
	},
}

-- Tactile 1974 console button with hover tween and optional mechanical click SFX
function RetroTheme.StyleButton(btn: TextButton, variant: ButtonVariant?, silent: boolean?)
	local style = VARIANT_STYLES[variant or "default"]
	btn.AutoButtonColor = false
	btn.BackgroundColor3 = style.Base
	btn.Font = RetroTheme.Font
	btn.TextColor3 = style.Text
	btn.BorderSizePixel = 0

	RetroTheme.MakeCorner(btn, 4)
	RetroTheme.MakeStroke(btn, style.Stroke, 1.3, 0.2)

	local tweenInfo = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, tweenInfo, { BackgroundColor3 = style.Hover }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, tweenInfo, { BackgroundColor3 = style.Base }):Play()
	end)
	if not silent then
		btn.MouseButton1Click:Connect(function()
			SoundServiceController.Play2D("UIButtonClick")
		end)
	end
end

-- Crisp physical terminal pop-in/out without lingering motion
function RetroTheme.SetModalVisible(frame: Frame, visible: boolean)
	local scale = frame:FindFirstChild("ModalPopScale") :: UIScale?
	if not scale then
		scale = Instance.new("UIScale")
		scale.Name = "ModalPopScale"
		scale.Scale = 1
		scale.Parent = frame
	end

	if visible then
		frame.Visible = true
		scale.Scale = 0.94
		TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	else
		frame.Visible = false
		scale.Scale = 1
	end
end

return RetroTheme

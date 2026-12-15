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
	ChassisBg = Color3.fromRGB(12, 21, 30),
	ChassisHeader = Color3.fromRGB(17, 32, 46),
	CRTScreenBg = Color3.fromRGB(7, 16, 26),
	SlotBg = Color3.fromRGB(20, 38, 54),
	SlotHover = Color3.fromRGB(30, 62, 86),
	SlotActive = Color3.fromRGB(32, 96, 118),
	SlotBorder = Color3.fromRGB(62, 148, 188),
	BorderBright = Color3.fromRGB(108, 220, 244),
	TextPrimary = Color3.fromRGB(228, 244, 252),
	TextMuted = Color3.fromRGB(146, 184, 204),
	Teal = Color3.fromRGB(84, 210, 236),
	InfoBg = Color3.fromRGB(18, 56, 82),
	InfoHover = Color3.fromRGB(28, 82, 118),
	Amber = Color3.fromRGB(246, 178, 46),
	AmberBg = Color3.fromRGB(50, 36, 14),
	AmberHover = Color3.fromRGB(76, 54, 20),
	Violet = Color3.fromRGB(186, 136, 255),
	VioletBg = Color3.fromRGB(42, 28, 66),
	VioletHover = Color3.fromRGB(62, 42, 94),
	Danger = Color3.fromRGB(244, 84, 74),
	DangerBg = Color3.fromRGB(62, 20, 20),
	DangerHover = Color3.fromRGB(92, 28, 28),
	Success = Color3.fromRGB(84, 236, 168),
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

-- Styled 1974 Tactical Industrial Hybrid chassis (Photo-8 beveled slate frame + 4 amber corner/edge clasps)
function RetroTheme.StylePanel(frame: Frame, accentColor: Color3?, radius: number?): UIStroke
	frame.BackgroundColor3 = RetroTheme.Colors.ChassisBg
	frame.BackgroundTransparency = 0.05
	frame.BorderSizePixel = 0
	RetroTheme.MakeCorner(frame, radius or 6)
	trackThemed(frame, "Panel")

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 216, 228)),
	})
	grad.Parent = frame

	local stroke = RetroTheme.MakeStroke(frame, accentColor or RetroTheme.Colors.SlotBorder, 2.0)
	if not accentColor or accentColor == RetroTheme.Colors.SlotBorder then
		trackThemed(stroke, "PanelStroke")
	end

	-- Signature Photo-8 Tactical Amber Edge Clasps (top/bottom horizontal + left/right side tabs)
	local claspCol = RetroTheme.Colors.Amber
	local claspSpecs = {
		{ Name = "ClaspTop", Anchor = Vector2.new(0.5, 0), Pos = UDim2.new(0.5, 0, 0, -2), Sz = UDim2.fromOffset(38, 3) },
		{ Name = "ClaspBot", Anchor = Vector2.new(0.5, 1), Pos = UDim2.new(0.5, 0, 1, 2), Sz = UDim2.fromOffset(38, 3) },
		{ Name = "ClaspLeft", Anchor = Vector2.new(0, 0.5), Pos = UDim2.new(0, -2, 0.5, 0), Sz = UDim2.fromOffset(3, 24) },
		{ Name = "ClaspRight", Anchor = Vector2.new(1, 0.5), Pos = UDim2.new(1, 2, 0.5, 0), Sz = UDim2.fromOffset(3, 24) },
	}
	for _, spec in ipairs(claspSpecs) do
		if not frame:FindFirstChild(spec.Name) then
			local c = Instance.new("Frame")
			c.Name = spec.Name
			c.AnchorPoint = spec.Anchor
			c.Position = spec.Pos
			c.Size = spec.Sz
			c.BackgroundColor3 = claspCol
			c.BorderSizePixel = 0
			c.ZIndex = 9
			c.Parent = frame
			RetroTheme.MakeCorner(c, 1)
		end
	end

	return stroke
end

-- Reusable Photo-8 Segmented Tactical Progress / Heat / Bleedout Meter
export type SegmentedBarHandle = {
	Container: Frame,
	SetFraction: (frac: number, overrideColor: Color3?) -> (),
}

function RetroTheme.MakeSegmentedBar(
	parent: Instance,
	pos: UDim2,
	size: UDim2,
	numSegments: number?,
	defaultColor: Color3?
): SegmentedBarHandle
	local count = math.clamp(numSegments or 10, 4, 20)
	local baseFill = defaultColor or RetroTheme.Colors.Teal

	local holder = Instance.new("Frame")
	holder.Name = "SegmentedBar"
	holder.Position = pos
	holder.Size = size
	holder.BackgroundColor3 = RetroTheme.Colors.CRTScreenBg
	holder.BorderSizePixel = 0
	holder.Parent = parent
	RetroTheme.MakeCorner(holder, 3)
	RetroTheme.MakeStroke(holder, RetroTheme.Colors.SlotBorder, 1.2, 0.2)

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 3)
	pad.PaddingRight = UDim.new(0, 3)
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingBottom = UDim.new(0, 2)
	pad.Parent = holder

	local segs: { Frame } = {}
	for i = 1, count do
		local seg = Instance.new("Frame")
		seg.Name = "Seg" .. i
		seg.Position = UDim2.new((i - 1) / count, 1, 0, 0)
		seg.Size = UDim2.new(1 / count, -2, 1, 0)
		seg.BackgroundColor3 = Color3.fromRGB(22, 38, 50)
		seg.BorderSizePixel = 0
		seg.Parent = holder
		RetroTheme.MakeCorner(seg, 2)
		segs[i] = seg
	end

	local function setFraction(frac: number, overrideColor: Color3?)
		local clamped = math.clamp(frac, 0, 1)
		local litCount = math.floor(clamped * count + 0.001)
		if clamped > 0.01 and litCount == 0 then
			litCount = 1
		end
		local col = overrideColor or baseFill
		for i, seg in ipairs(segs) do
			if i <= litCount then
				seg.BackgroundColor3 = col
				seg.BackgroundTransparency = 0
			else
				seg.BackgroundColor3 = Color3.fromRGB(22, 38, 50)
				seg.BackgroundTransparency = 0.25
			end
		end
	end

	return {
		Container = holder,
		SetFraction = setFraction,
	}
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

export type ButtonVariant = "default" | "accent" | "danger" | "violet" | "success" | "info"

local VARIANT_STYLES: { [ButtonVariant]: { Base: Color3, Hover: Color3, Press: Color3, Stroke: Color3, Text: Color3 } } = {
	default = {
		Base = RetroTheme.Colors.SlotBg,
		Hover = RetroTheme.Colors.SlotHover,
		Press = Color3.fromRGB(14, 28, 42),
		Stroke = RetroTheme.Colors.SlotBorder,
		Text = RetroTheme.Colors.TextPrimary,
	},
	info = {
		Base = RetroTheme.Colors.InfoBg,
		Hover = RetroTheme.Colors.InfoHover,
		Press = Color3.fromRGB(14, 42, 66),
		Stroke = RetroTheme.Colors.Teal,
		Text = Color3.fromRGB(224, 248, 255),
	},
	accent = {
		Base = RetroTheme.Colors.AmberBg,
		Hover = RetroTheme.Colors.AmberHover,
		Press = Color3.fromRGB(36, 24, 10),
		Stroke = RetroTheme.Colors.Amber,
		Text = Color3.fromRGB(255, 228, 156),
	},
	danger = {
		Base = RetroTheme.Colors.DangerBg,
		Hover = RetroTheme.Colors.DangerHover,
		Press = Color3.fromRGB(44, 14, 14),
		Stroke = RetroTheme.Colors.Danger,
		Text = Color3.fromRGB(255, 214, 208),
	},
	violet = {
		Base = RetroTheme.Colors.VioletBg,
		Hover = RetroTheme.Colors.VioletHover,
		Press = Color3.fromRGB(30, 18, 48),
		Stroke = RetroTheme.Colors.Violet,
		Text = Color3.fromRGB(235, 218, 255),
	},
	success = {
		Base = RetroTheme.Colors.SlotActive,
		Hover = Color3.fromRGB(44, 124, 138),
		Press = Color3.fromRGB(22, 68, 82),
		Stroke = RetroTheme.Colors.Success,
		Text = Color3.fromRGB(238, 255, 246),
	},
}

-- Tactile 4-state industrial console button (Normal / Hover / Click / Top Bevel Highlight)
function RetroTheme.StyleButton(btn: TextButton, variant: ButtonVariant?, silent: boolean?)
	local style = VARIANT_STYLES[variant or "default"]
	btn.AutoButtonColor = false
	btn.BackgroundColor3 = style.Base
	btn.Font = RetroTheme.Font
	btn.TextColor3 = style.Text
	btn.BorderSizePixel = 0

	RetroTheme.MakeCorner(btn, 4)
	RetroTheme.MakeStroke(btn, style.Stroke, 1.5, 0.15)

	-- Subtle top bevel sheen strip matching Photo-8 glossy tactile buttons
	if not btn:FindFirstChild("TopSheen") then
		local sheen = Instance.new("Frame")
		sheen.Name = "TopSheen"
		sheen.Position = UDim2.fromOffset(3, 1)
		sheen.Size = UDim2.new(1, -6, 0, 2)
		sheen.BackgroundColor3 = Color3.fromRGB(220, 245, 255)
		sheen.BackgroundTransparency = 0.78
		sheen.BorderSizePixel = 0
		sheen.Parent = btn
	end

	local tweenInfo = TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, tweenInfo, { BackgroundColor3 = style.Hover }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, tweenInfo, { BackgroundColor3 = style.Base }):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		btn.BackgroundColor3 = style.Press
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(btn, tweenInfo, { BackgroundColor3 = style.Hover }):Play()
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

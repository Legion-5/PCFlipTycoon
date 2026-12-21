--!strict
-- One design system for all UI. The HUD uses the modern tokens; the in-game
-- computer (M3) uses Theme.Retro only.

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local Colors = table.freeze({
	-- HUD (modern)
	Ink = hex("1E2430"), -- panel background
	InkSoft = hex("2A3242"), -- raised surface, button idle
	InkHover = hex("343E52"),
	Line = hex("3E4960"), -- strokes and dividers
	Text = hex("F5F2EC"),
	TextDim = hex("AEB4C0"),
	Accent = hex("F2A33A"), -- amber: primary actions, cash
	AccentHover = hex("F7B85E"),
	AccentPressed = hex("C9842A"),
	AccentText = hex("1E2430"), -- text drawn on the accent colour
	Success = hex("3FA66B"),
	Danger = hex("D9534F"),
	Warning = hex("E8C547"),
	Info = hex("5B8DD6"),
	Xp = hex("7C6CF0"),
	Star = hex("FFD25E"),

	-- World palette (docs/GDD.md 12)
	Wall = hex("EDE6DA"),
	Oak = hex("8A5A3B"),
	Carpet = hex("4E6B72"),
	Screen = hex("2D5C8F"),
	Pad = hex("D8D2C6"),
	Curb = hex("B9B1A3"),
})

local Fonts = table.freeze({
	Body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Regular),
	Medium = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium),
	Bold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
	Heavy = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold),
	Mono = Font.new("rbxasset://fonts/families/BuilderMono.json", Enum.FontWeight.Regular),
})

local TextSize = table.freeze({
	Small = 16,
	Body = 20,
	Label = 22,
	Title = 28,
	Huge = 44,
})

local Radius = table.freeze({
	Small = UDim.new(0, 8),
	Medium = UDim.new(0, 12),
	Large = UDim.new(0, 18),
	Pill = UDim.new(1, 0),
})

local Spacing = table.freeze({
	XS = 4,
	S = 8,
	M = 12,
	L = 16,
	XL = 24,
})

local Motion = table.freeze({
	Fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Normal = TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	Slow = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	Pop = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	FadeOut = TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
})

-- Retro old-OS style, used only inside the in-game computer.
local Retro = table.freeze({
	Desktop = hex("2F7F7A"),
	WindowFace = hex("C3C0B8"),
	WindowShadow = hex("6E6B64"),
	WindowHighlight = hex("F4F1EA"),
	TitleBar = hex("1F3A6B"),
	TitleBarInactive = hex("7B8494"),
	TitleText = hex("FFFFFF"),
	Text = hex("101010"),
	TextDim = hex("4A4A4A"),
	Field = hex("FBFAF6"), -- sunken white panels (lists, text areas)
	Selection = hex("1F3A6B"), -- selected row (same as the title bar)
	SelectionText = hex("FFFFFF"),
	Link = hex("1F3A6B"),
	Good = hex("2E7D4F"),
	Bad = hex("B23A36"),
	Taskbar = hex("C3C0B8"),
	BootBackground = hex("000000"),
	BootText = hex("C8C8C8"),
	Wallpaper = hex("3A938D"), -- watermark text on the desktop
	Font = Font.new("rbxasset://fonts/families/Inconsolata.json", Enum.FontWeight.Regular),
	FontBold = Font.new("rbxasset://fonts/families/Inconsolata.json", Enum.FontWeight.Bold),
	-- Stars and arrows: Inconsolata lacks these glyphs, so symbols use Builder Sans.
	SymbolFont = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
	-- Placeholder part icons: a coloured tile with a short code (docs/ASSETS.md).
	Category = table.freeze({
		CPU = hex("3E6FB0"),
		Motherboard = hex("2E8B57"),
		RAM = hex("7A4FB5"),
		GPU = hex("C0392B"),
		Storage = hex("8E6E3C"),
		PSU = hex("D08A1E"),
		Case = hex("4F5B6B"),
		Cooler = hex("2A9BB5"),
		JunkPC = hex("6B6457"),
	} :: { [string]: Color3 }),
	CategoryCode = table.freeze({
		CPU = "CPU",
		Motherboard = "MB",
		RAM = "RAM",
		GPU = "GPU",
		Storage = "HDD",
		PSU = "PSU",
		Case = "CASE",
		Cooler = "FAN",
		JunkPC = "PC",
	} :: { [string]: string }),
	Condition = table.freeze({
		Broken = hex("B23A36"),
		Poor = hex("C76A1E"),
		Fair = hex("A88A12"),
		Good = hex("2E7D4F"),
		Mint = hex("2A7FA8"),
	} :: { [string]: Color3 }),
	-- App icon tiles on the desktop.
	AppColors = table.freeze({
		Marketplace = hex("F2A33A"),
		MyListings = hex("3E6FB0"),
		Messages = hex("2E8B57"),
		Bank = hex("7A4FB5"),
		Diagnostics = hex("2A9BB5"),
		Jobs = hex("C76A1E"),
	} :: { [string]: Color3 }),
})

return table.freeze({
	Colors = Colors,
	Fonts = Fonts,
	TextSize = TextSize,
	Radius = Radius,
	Spacing = Spacing,
	Motion = Motion,
	Retro = Retro,
	TouchTarget = 56, -- minimum button height in design units (>= 44 px after scaling)
	StrokeThickness = 1.5,
	PanelTransparency = 0.08,
	HudTransparency = 0.28, -- always-on HUD (stats pill, settings, hints): lighter, minimal (GDD 12)
})

--!strict
-- Building blocks for the in-game computer's retro old-OS look (Theme.Retro).
-- The HUD uses UI/Components instead. Buttons here have hover, press and
-- gamepad-selection states, and are at least Retro.TouchTarget tall where
-- they are the main way to act (44 px or more after UI scaling).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local IconConfig = require(Shared.IconConfig)
local TweenUtil = require(Shared.Util.TweenUtil)
local Trove = require(Shared.Util.Trove)

local Components = require(script.Parent.Components)

local R = Theme.Retro
local make = Components.make

local Retro = {}

Retro.TouchTarget = 48 -- design units; the desktop scales with the HUD scale (>= 0.8 on touch)
Retro.Bevel = 2 -- px of the light / dark edge
Retro.TextSize = 20
Retro.SmallText = 17
Retro.TitleText = 24

local function edge(name: string, color: Color3, size: UDim2, position: UDim2, anchor: Vector2): Frame
	return make("Frame", {
		Name = name,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Size = size,
		Position = position,
		AnchorPoint = anchor,
		ZIndex = 2,
	})
end

export type Bevel = { set: (raised: boolean) -> () }

-- Adds the classic 3D edge: light top-left, dark bottom-right (raised), or
-- the other way round (sunken / pressed).
function Retro.bevel(frame: GuiObject, raised: boolean): Bevel
	local b = Retro.Bevel
	local top = edge("BevelTop", R.WindowHighlight, UDim2.new(1, 0, 0, b), UDim2.new(), Vector2.zero)
	local left = edge("BevelLeft", R.WindowHighlight, UDim2.new(0, b, 1, 0), UDim2.new(), Vector2.zero)
	local bottom = edge("BevelBottom", R.WindowShadow, UDim2.new(1, 0, 0, b), UDim2.fromScale(0, 1), Vector2.new(0, 1))
	local right = edge("BevelRight", R.WindowShadow, UDim2.new(0, b, 1, 0), UDim2.fromScale(1, 0), Vector2.new(1, 0))
	for _, e in { top, left, bottom, right } do
		e.Parent = frame
	end
	local function set(isRaised: boolean)
		local light = if isRaised then R.WindowHighlight else R.WindowShadow
		local dark = if isRaised then R.WindowShadow else R.WindowHighlight
		top.BackgroundColor3 = light
		left.BackgroundColor3 = light
		bottom.BackgroundColor3 = dark
		right.BackgroundColor3 = dark
	end
	set(raised)
	return { set = set }
end

export type LabelOptions = {
	text: string,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	bold: boolean?,
	textSize: number?,
	color: Color3?,
	alignX: Enum.TextXAlignment?,
	alignY: Enum.TextYAlignment?,
	wrap: boolean?,
	layoutOrder: number?,
	name: string?,
	autoY: boolean?,
	font: Font?,
}

function Retro.label(options: LabelOptions): TextLabel
	return make("TextLabel", {
		Name = options.name or "Label",
		BackgroundTransparency = 1,
		Text = options.text,
		Size = options.size or UDim2.new(1, 0, 0, (options.textSize or Retro.TextSize) + 6),
		Position = options.position or UDim2.new(),
		AnchorPoint = options.anchor or Vector2.zero,
		FontFace = options.font or (if options.bold then R.FontBold else R.Font),
		TextSize = options.textSize or Retro.TextSize,
		TextColor3 = options.color or R.Text,
		TextXAlignment = options.alignX or Enum.TextXAlignment.Left,
		TextYAlignment = options.alignY or Enum.TextYAlignment.Center,
		TextWrapped = options.wrap == true,
		TextTruncate = if options.wrap then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd,
		AutomaticSize = if options.autoY then Enum.AutomaticSize.Y else Enum.AutomaticSize.None,
		LayoutOrder = options.layoutOrder or 0,
	})
end

export type ButtonStyle = "Normal" | "Primary" | "Danger"

export type ButtonOptions = {
	text: string,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	style: ButtonStyle?,
	textSize: number?,
	layoutOrder: number?,
	name: string?,
	onActivated: () -> (),
}

local FACES: { [ButtonStyle]: { idle: Color3, hover: Color3, text: Color3 } } = {
	Normal = { idle = R.WindowFace, hover = R.WindowFace:Lerp(Color3.new(1, 1, 1), 0.3), text = R.Text },
	Primary = { idle = Theme.Colors.Accent, hover = Theme.Colors.AccentHover, text = R.Text },
	Danger = { idle = R.Bad, hover = R.Bad:Lerp(Color3.new(1, 1, 1), 0.15), text = R.TitleText },
}

local sounds = { click = function() end, hover = function() end }

-- The desktop sets these once (avoids requiring the SoundController here).
function Retro.setSoundHooks(click: () -> (), hover: () -> ())
	sounds.click = click
	sounds.hover = hover
end

export type RetroButton = TextButton

function Retro.button(options: ButtonOptions): TextButton
	local face = FACES[options.style or "Normal"]
	local button: TextButton = make("TextButton", {
		Name = options.name or "Button",
		Size = options.size,
		Position = options.position or UDim2.new(),
		AnchorPoint = options.anchor or Vector2.zero,
		BackgroundColor3 = face.idle,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = options.layoutOrder or 0,
		Selectable = true,
	})
	local label = Retro.label({
		name = "Text",
		text = options.text,
		size = UDim2.fromScale(1, 1),
		bold = true,
		textSize = options.textSize or Retro.TextSize,
		color = face.text,
		alignX = Enum.TextXAlignment.Center,
	})
	label.Parent = button
	local bevel = Retro.bevel(button, true)

	local hovered = false
	local pressed = false
	local function render()
		TweenUtil.play(button, Theme.Motion.Fast, { BackgroundColor3 = if hovered then face.hover else face.idle })
		bevel.set(not pressed)
		label.Position = if pressed then UDim2.fromOffset(1, 1) else UDim2.new()
	end
	button.MouseEnter:Connect(function()
		hovered = true
		sounds.hover()
		render()
	end)
	button.MouseLeave:Connect(function()
		hovered = false
		pressed = false
		render()
	end)
	button.SelectionGained:Connect(function()
		hovered = true
		render()
	end)
	button.SelectionLost:Connect(function()
		hovered = false
		render()
	end)
	button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pressed = true
			render()
		end
	end)
	button.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pressed = false
			render()
		end
	end)
	button.Activated:Connect(function()
		sounds.click()
		options.onActivated()
	end)
	return button
end

-- Changes a Retro.button's text.
function Retro.setButtonText(button: TextButton, text: string)
	local label = button:FindFirstChild("Text")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

-- A sunken white panel (list backgrounds, text areas).
function Retro.field(props: { [string]: any }?): Frame
	local frame: Frame = make("Frame", {
		Name = "Field",
		BackgroundColor3 = R.Field,
		BorderSizePixel = 0,
	})
	if props then
		for key, value in props do
			if key ~= "Parent" then
				(frame :: any)[key] = value
			end
		end
	end
	Retro.bevel(frame, false)
	if props and props.Parent then
		frame.Parent = props.Parent
	end
	return frame
end

-- A part icon: the uploaded image from IconConfig, or until there is one a
-- coloured tile with a short code (docs/ASSETS.md).
function Retro.categoryTile(category: string, size: number): Frame
	local tile: Frame = make("Frame", {
		Name = "Icon",
		BackgroundColor3 = R.Category[category] or R.WindowShadow,
		Size = UDim2.fromOffset(size, size),
		BorderSizePixel = 0,
	})
	Retro.bevel(tile, true)
	local image = IconConfig.forCategory(category)
	if image then
		make("ImageLabel", {
			Name = "Image",
			BackgroundTransparency = 1,
			Image = image,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1, 1),
			Parent = tile,
		})
		return tile
	end
	local code = Retro.label({
		text = R.CategoryCode[category] or "?",
		size = UDim2.fromScale(1, 1),
		bold = true,
		textSize = math.floor(size * 0.3),
		color = R.TitleText,
		alignX = Enum.TextXAlignment.Center,
	})
	code.Parent = tile
	return tile
end

function Retro.conditionColor(condition: string): Color3
	return R.Condition[condition] or R.Text
end

-- "★ 4.5" as a small label (Builder Sans, which has the star glyph).
function Retro.rating(rating: number, textSize: number?): TextLabel
	local label = Retro.label({
		name = "Rating",
		text = string.format("★ %.1f", rating),
		font = R.SymbolFont,
		textSize = textSize or Retro.SmallText,
		color = Theme.Colors.AccentPressed,
	})
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, (textSize or Retro.SmallText) + 6)
	return label
end

export type SliderOptions = {
	min: number,
	max: number,
	value: number,
	marker: number?, -- a tick on the track, e.g. the market price
	markerText: string?,
	position: UDim2?,
	onChanged: (number) -> (),
}

Retro.SliderHeight = 82

-- [-] track [+] for whole numbers, with an optional marked value. The buttons
-- step by about 1 % of the range, so big prices don't take forever.
function Retro.slider(options: SliderOptions): Frame
	local low, high = options.min, math.max(options.min, options.max)
	local value = math.clamp(options.value, low, high)
	local step = math.max(1, math.floor((high - low) / 100 + 0.5))
	local trove = Trove.new()
	local size = Retro.TouchTarget
	local frame: Frame = make("Frame", {
		Name = "Slider",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, Retro.SliderHeight),
		Position = options.position or UDim2.new(),
	})
	local track: TextButton = make("TextButton", {
		Name = "Track",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -2 * (size + 16), 0, size),
		Position = UDim2.new(0.5, 0, 0, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		Selectable = false,
		Parent = frame,
	})
	local rail = Retro.field({ Name = "Rail", Size = UDim2.new(1, 0, 0, 12), Position = UDim2.fromScale(0, 0.5), AnchorPoint = Vector2.new(0, 0.5), Parent = track })
	local function fraction(v: number): number
		return if high > low then (v - low) / (high - low) else 0
	end
	local marker = options.marker
	if marker and marker >= low and marker <= high then
		make("Frame", {
			Name = "Marker",
			BackgroundColor3 = R.Good,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(4, 34),
			Position = UDim2.fromScale(fraction(marker), 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Parent = track,
		})
		local text = Retro.label({
			name = "MarkerText",
			text = options.markerText or "",
			size = UDim2.fromOffset(160, 22),
			position = UDim2.new(fraction(marker), 0, 1, 4),
			anchor = Vector2.new(0.5, 0),
			alignX = Enum.TextXAlignment.Center,
			textSize = Retro.SmallText,
			color = R.Good,
		})
		text.Parent = track
	end
	local knob: Frame = make("Frame", { Name = "Knob", BackgroundColor3 = R.WindowFace, BorderSizePixel = 0, Size = UDim2.fromOffset(20, 38), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Parent = track })
	Retro.bevel(knob, true)

	local function set(new: number)
		local rounded = math.clamp(math.floor(new + 0.5), low, high)
		if rounded ~= value then
			value = rounded
			knob.Position = UDim2.fromScale(fraction(value), 0.5)
			options.onChanged(value)
		end
	end
	knob.Position = UDim2.fromScale(fraction(value), 0.5)
	local function fromScreen(x: number)
		local width = track.AbsoluteSize.X
		if width > 0 then
			set(low + math.clamp((x - track.AbsolutePosition.X) / width, 0, 1) * (high - low))
		end
	end
	local dragging = false
	trove:Connect(track.InputBegan, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			fromScreen(input.Position.X)
		end
	end)
	trove:Connect(UserInputService.InputChanged, function(input: InputObject)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromScreen(input.Position.X)
		end
	end)
	trove:Connect(UserInputService.InputEnded, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	frame.Destroying:Once(function()
		trove:Clean()
	end)
	Retro.button({ name = "Minus", text = "-", size = UDim2.fromOffset(size, size), textSize = 26, onActivated = function()
		set(value - step)
	end }).Parent = frame
	Retro.button({ name = "Plus", text = "+", size = UDim2.fromOffset(size, size), position = UDim2.fromScale(1, 0), anchor = Vector2.new(1, 0), textSize = 26, onActivated = function()
		set(value + step)
	end }).Parent = frame
	return frame
end

-- A vertical scrolling list with a UIListLayout.
function Retro.scrollList(gap: number): ScrollingFrame
	local scroll: ScrollingFrame = make("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 10,
		ScrollBarImageColor3 = R.WindowShadow,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		Selectable = false,
	}, {
		Components.list(Enum.FillDirection.Vertical, gap, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top),
	})
	return scroll
end

return Retro

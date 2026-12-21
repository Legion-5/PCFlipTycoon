--!strict
-- Reusable UI building blocks in the HUD style from Theme. Every button has
-- hover, press and gamepad-selection states and plays the UI sounds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local TweenUtil = require(Shared.Util.TweenUtil)
local Trove = require(Shared.Util.Trove)

local Colors = Theme.Colors

local Components = {}

type Props = { [string]: any }

local soundHooks = {
	click = function() end,
	hover = function() end,
}

-- SoundController calls this once so components can play sounds without a
-- circular require.
function Components.setSoundHooks(click: () -> (), hover: () -> ())
	soundHooks.click = click
	soundHooks.hover = hover
end

-- Creates an instance, sets properties, parents children; Parent is set last.
function Components.make(className: string, props: Props?, children: { Instance }?): any
	local instance = Instance.new(className)
	local parent: Instance? = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				(instance :: any)[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

local make = Components.make

function Components.corner(radius: UDim?): UICorner
	return make("UICorner", { CornerRadius = radius or Theme.Radius.Medium })
end

function Components.stroke(color: Color3?, thickness: number?): UIStroke
	return make("UIStroke", {
		Color = color or Colors.Line,
		Thickness = thickness or Theme.StrokeThickness,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Components.padding(all: number): UIPadding
	local p = UDim.new(0, all)
	return make("UIPadding", { PaddingTop = p, PaddingBottom = p, PaddingLeft = p, PaddingRight = p })
end

function Components.list(direction: Enum.FillDirection, gap: number, hAlign: Enum.HorizontalAlignment?, vAlign: Enum.VerticalAlignment?): UIListLayout
	return make("UIListLayout", {
		FillDirection = direction,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Center,
	})
end

export type LabelOptions = {
	text: string,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	font: Font?,
	textSize: number?,
	color: Color3?,
	alignX: Enum.TextXAlignment?,
	layoutOrder: number?,
	autoX: boolean?,
	name: string?,
}

function Components.label(options: LabelOptions): TextLabel
	return make("TextLabel", {
		Name = options.name or "Label",
		BackgroundTransparency = 1,
		Text = options.text,
		Size = options.size or UDim2.new(1, 0, 0, (options.textSize or Theme.TextSize.Body) + 6),
		Position = options.position or UDim2.new(),
		AnchorPoint = options.anchor or Vector2.zero,
		FontFace = options.font or Theme.Fonts.Body,
		TextSize = options.textSize or Theme.TextSize.Body,
		TextColor3 = options.color or Colors.Text,
		TextXAlignment = options.alignX or Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = options.layoutOrder or 0,
		AutomaticSize = if options.autoX then Enum.AutomaticSize.X else Enum.AutomaticSize.None,
	})
end

export type ButtonStyle = "Primary" | "Secondary" | "Ghost" | "Danger"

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

type StyleColors = { idle: Color3, hover: Color3, pressed: Color3, text: Color3, transparency: number }

local STYLES: { [ButtonStyle]: StyleColors } = {
	Primary = { idle = Colors.Accent, hover = Colors.AccentHover, pressed = Colors.AccentPressed, text = Colors.AccentText, transparency = 0 },
	Secondary = { idle = Colors.InkSoft, hover = Colors.InkHover, pressed = Colors.Ink, text = Colors.Text, transparency = 0 },
	Ghost = { idle = Colors.InkSoft, hover = Colors.InkHover, pressed = Colors.Ink, text = Colors.Text, transparency = 0.35 },
	Danger = { idle = Colors.Danger, hover = Colors.Danger:Lerp(Color3.new(1, 1, 1), 0.15), pressed = Colors.Danger:Lerp(Color3.new(0, 0, 0), 0.2), text = Colors.Text, transparency = 0 },
}

-- Mouse, touch, or A on a controller: the inputs that press a button.
function Components.isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.ButtonA
end

-- A button with hover, press and gamepad selection feedback. Its height should
-- be at least Theme.TouchTarget so it stays tappable on phones.
function Components.button(options: ButtonOptions): TextButton
	local styleName: ButtonStyle = options.style or "Secondary"
	local style = STYLES[styleName]
	local scale = make("UIScale", { Scale = 1 })
	local button: TextButton = make("TextButton", {
		Name = options.name or "Button",
		Size = options.size,
		Position = options.position or UDim2.new(),
		AnchorPoint = options.anchor or Vector2.zero,
		BackgroundColor3 = style.idle,
		BackgroundTransparency = style.transparency,
		AutoButtonColor = false,
		Text = options.text,
		FontFace = Theme.Fonts.Bold,
		TextSize = options.textSize or Theme.TextSize.Label,
		TextColor3 = style.text,
		LayoutOrder = options.layoutOrder or 0,
		Selectable = true,
	}, { Components.corner(Theme.Radius.Medium), scale })

	local hovered = false
	local function setColor(color: Color3)
		TweenUtil.play(button, Theme.Motion.Fast, { BackgroundColor3 = color })
	end
	local function enter()
		if not hovered then
			hovered = true
			setColor(style.hover)
			soundHooks.hover()
		end
	end
	local function leave()
		hovered = false
		setColor(style.idle)
		TweenUtil.play(scale, Theme.Motion.Fast, { Scale = 1 })
	end

	button.MouseEnter:Connect(enter)
	button.MouseLeave:Connect(leave)
	button.SelectionGained:Connect(enter)
	button.SelectionLost:Connect(leave)
	button.InputBegan:Connect(function(input: InputObject)
		if Components.isPress(input) then
			setColor(style.pressed)
			TweenUtil.play(scale, Theme.Motion.Fast, { Scale = 0.94 })
		end
	end)
	button.InputEnded:Connect(function(input: InputObject)
		if Components.isPress(input) then
			setColor(if hovered then style.hover else style.idle)
			TweenUtil.play(scale, Theme.Motion.Pop, { Scale = 1 })
		end
	end)
	button.Activated:Connect(function()
		soundHooks.click()
		options.onActivated()
	end)
	return button
end

export type SliderOptions = {
	label: string,
	min: number,
	max: number,
	step: number,
	value: number,
	format: (number) -> string,
	layoutOrder: number?,
	onChanged: (number) -> (),
}

export type Slider = {
	frame: Frame,
	minusButton: TextButton,
	setValue: (value: number, silent: boolean?) -> (),
	destroy: () -> (),
}

-- Label + value, then [-] track [+]. Drag the track with mouse or touch; the
-- -/+ buttons work everywhere, including gamepad.
function Components.slider(options: SliderOptions): Slider
	local trove = Trove.new()
	local value = options.value
	local target = Theme.TouchTarget

	local frame: Frame = make("Frame", {
		Name = options.label,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, target + 30),
		LayoutOrder = options.layoutOrder or 0,
	})
	local title = Components.label({ text = options.label, size = UDim2.new(0.7, 0, 0, 26), font = Theme.Fonts.Medium })
	title.Parent = frame
	local valueText = Components.label({
		text = options.format(value),
		size = UDim2.new(0.3, 0, 0, 26),
		position = UDim2.fromScale(1, 0),
		anchor = Vector2.new(1, 0),
		alignX = Enum.TextXAlignment.Right,
		color = Colors.Accent,
		font = Theme.Fonts.Bold,
	})
	valueText.Parent = frame

	local track: TextButton = make("TextButton", {
		Name = "Track",
		AutoButtonColor = false,
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -2 * (target + 12), 0, target),
		Position = UDim2.new(0.5, 0, 0, 30),
		AnchorPoint = Vector2.new(0.5, 0),
		Selectable = false,
		Parent = frame,
	})
	local rail: Frame = make("Frame", {
		Name = "Rail",
		BackgroundColor3 = Colors.InkSoft,
		Size = UDim2.new(1, 0, 0, 10),
		Position = UDim2.fromScale(0, 0.5),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = track,
	}, { Components.corner(Theme.Radius.Pill) })
	local fill: Frame = make("Frame", {
		Name = "Fill",
		BackgroundColor3 = Colors.Accent,
		Size = UDim2.fromScale(0, 1),
		Parent = rail,
	}, { Components.corner(Theme.Radius.Pill) })
	local knob: Frame = make("Frame", {
		Name = "Knob",
		BackgroundColor3 = Colors.Text,
		Size = UDim2.fromOffset(28, 28),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Parent = rail,
	}, { Components.corner(Theme.Radius.Pill), Components.stroke(Colors.Accent, 2) })

	local function fraction(v: number): number
		return (v - options.min) / (options.max - options.min)
	end

	local function snap(v: number): number
		local stepped = options.min + math.floor((v - options.min) / options.step + 0.5) * options.step
		-- Round off float noise (0.85000000000001) before it's shown or saved.
		stepped = math.floor(stepped * 1e4 + 0.5) / 1e4
		return math.clamp(stepped, options.min, options.max)
	end

	local function render(animate: boolean)
		local f = fraction(value)
		valueText.Text = options.format(value)
		if animate then
			TweenUtil.play(fill, Theme.Motion.Fast, { Size = UDim2.fromScale(f, 1) })
			TweenUtil.play(knob, Theme.Motion.Fast, { Position = UDim2.fromScale(f, 0.5) })
		else
			fill.Size = UDim2.fromScale(f, 1)
			knob.Position = UDim2.fromScale(f, 0.5)
		end
	end

	local function setValue(newValue: number, silent: boolean?)
		local snapped = snap(newValue)
		if snapped == value then
			return
		end
		value = snapped
		render(true)
		if not silent then
			options.onChanged(value)
		end
	end

	local function setFromScreenX(x: number)
		local width = rail.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local f = math.clamp((x - rail.AbsolutePosition.X) / width, 0, 1)
		setValue(options.min + f * (options.max - options.min))
	end

	local dragging = false
	trove:Connect(track.InputBegan, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromScreenX(input.Position.X)
		end
	end)
	trove:Connect(UserInputService.InputChanged, function(input: InputObject)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromScreenX(input.Position.X)
		end
	end)
	trove:Connect(UserInputService.InputEnded, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	local minus = Components.button({
		name = "Minus",
		text = "–",
		size = UDim2.fromOffset(target, target),
		position = UDim2.new(0, 0, 0, 30),
		textSize = Theme.TextSize.Title,
		onActivated = function()
			setValue(value - options.step)
		end,
	})
	minus.Parent = frame
	local plus = Components.button({
		name = "Plus",
		text = "+",
		size = UDim2.fromOffset(target, target),
		position = UDim2.new(1, 0, 0, 30),
		anchor = Vector2.new(1, 0),
		textSize = Theme.TextSize.Title,
		onActivated = function()
			setValue(value + options.step)
		end,
	})
	plus.Parent = frame

	render(false)
	trove:Add(frame)

	return {
		frame = frame,
		minusButton = minus,
		setValue = setValue,
		destroy = function()
			trove:Clean()
		end,
	}
end

-- Panel background in the HUD style.
function Components.panel(props: Props?): Frame
	local frame: Frame = make("Frame", {
		BackgroundColor3 = Colors.Ink,
		BackgroundTransparency = Theme.PanelTransparency,
	}, { Components.corner(Theme.Radius.Large), Components.stroke() })
	if props then
		for key, v in props do
			if key ~= "Parent" then
				(frame :: any)[key] = v
			end
		end
		if props.Parent then
			frame.Parent = props.Parent
		end
	end
	return frame
end

return Components

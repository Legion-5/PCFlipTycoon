--!strict
-- The in-game computer's desktop (GDD 8, screens 11–12): boot screen, desktop
-- icons, draggable windows, taskbar with clock and cash. Retro old-OS style
-- (Theme.Retro). Apps live in UI/Apps and return an AppDef.
--
-- Layout is in design units (1280×720 like the HUD) inside a "canvas" that is
-- scaled with the HUD scale, so it fills the screen at any size. Windows that
-- don't fit shrink to the canvas (on phones they are effectively maximised).
--
-- Back (Backspace / gamepad B) closes the top pop-up, then the top window,
-- then the PC itself (PCController registers that last step).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local UI = script.Parent.Parent.UI
local Components = require(UI.Components)
local Retro = require(UI.Retro)
local AppTypes = require(UI.Apps.AppTypes)
local UIController = require(script.Parent.UIController)
local InputController = require(script.Parent.InputController)
local AnimationController = require(script.Parent.AnimationController)
local SoundController = require(script.Parent.SoundController)
local ToastController = require(script.Parent.ToastController)

local APPS: { AppTypes.AppDef } = {
	require(UI.Apps.Marketplace),
	require(UI.Apps.MyListings),
	require(UI.Apps.Messages),
	require(UI.Apps.Bank),
	require(UI.Apps.Diagnostics),
	require(UI.Apps.Jobs), -- hidden until a neighbour needs help (setAppVisible)
}

local R = Theme.Retro
local make = Components.make
local player = Players.LocalPlayer

local DesktopController = {}

DesktopController.Opened = Signal.new() :: Signal.Signal<>

local TASKBAR_H = 56
local ICON_TILE = 72
local ICON_W = 112
local ICON_H = 112
local MARGIN = 12
local CASCADE = 28
local BOOT_LINES = {
	"KERB BIOS v2.1  (c) Kerb Systems",
	"Memory test ............ 524288K OK",
	"Detecting drives ....... Clickodeath 80GB",
	"Starting KerbOS ...",
}

local screen: ScreenGui
local fade: Frame
local canvas: Frame
local canvasScale: UIScale
local windowsLayer: Frame
local taskButtons: Frame
local clockLabel: TextLabel
local cashLabel: TextLabel
local boot: Frame
local bootText: TextLabel
local firstIcon: GuiObject? = nil
local iconsFrame: Frame
local exitButtonRef: TextButton? = nil
local badges: { [string]: TextLabel } = {}

local isOpen = false
local booted = false
local openToken = 0
local sessionTrove = Trove.new()

type Window = {
	def: AppTypes.AppDef,
	frame: Frame,
	titleBar: Frame,
	titleLabel: TextLabel,
	closeButton: TextButton,
	content: Frame,
	taskButton: TextButton,
	app: AppTypes.App?,
	trove: Trove.Trove,
	popBack: () -> (),
	closed: boolean,
}

local windows: { Window } = {}
local zCounter = 10

-- Metrics --------------------------------------------------------------------

local function isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- Title bars get bigger on touch so the close button stays >= 44 px.
local function titleHeight(): number
	return if isTouch() then 64 else 44
end

local function canvasSize(): Vector2
	return canvas.AbsoluteSize / math.max(canvasScale.Scale, 1e-3)
end

local function workArea(): Vector2
	local size = canvasSize()
	return Vector2.new(size.X, size.Y - TASKBAR_H)
end

-- Fits the canvas to the screen in design units, and keeps the desktop icons
-- below Roblox's top bar buttons (the desktop ignores the GUI inset).
local function fitCanvas()
	local scale = UIController.getScale()
	canvasScale.Scale = scale
	local screenSize = screen.AbsoluteSize
	canvas.Size = UDim2.fromOffset(screenSize.X / scale, screenSize.Y / scale)
	local inset = GuiService.TopbarInset
	local top = (inset.Max.Y + 8) / scale
	iconsFrame.Position = UDim2.fromOffset(16, top)
	iconsFrame.Size = UDim2.new(0, ICON_W, 1, -(TASKBAR_H + top + 8))
end

-- Windows --------------------------------------------------------------------

local function topWindow(): Window?
	local best: Window? = nil
	for _, w in windows do
		if not best or w.frame.ZIndex > best.frame.ZIndex then
			best = w
		end
	end
	return best
end

local function renderActive()
	local top = topWindow()
	for _, w in windows do
		local active = w == top
		w.titleBar.BackgroundColor3 = if active then R.TitleBar else R.TitleBarInactive
		w.taskButton.BackgroundColor3 = if active then R.WindowHighlight else R.WindowFace
	end
end

local function focus(w: Window)
	zCounter += 1
	w.frame.ZIndex = zCounter
	renderActive()
end

local function windowSize(def: AppTypes.AppDef): Vector2
	local area = workArea()
	return Vector2.new(
		math.min(def.size.X, area.X - MARGIN * 2),
		math.min(def.size.Y, area.Y - MARGIN * 2)
	)
end

local function layoutWindow(w: Window)
	local th = titleHeight()
	w.titleBar.Size = UDim2.new(1, -8, 0, th)
	w.closeButton.Size = UDim2.fromOffset(th - 4, th - 8)
	w.titleLabel.Size = UDim2.new(1, -(th + 12), 1, 0)
	w.content.Position = UDim2.fromOffset(6, th + 8)
	w.content.Size = UDim2.new(1, -12, 1, -(th + 14))
end

local function clampWindow(w: Window)
	local area = workArea()
	local size = w.frame.AbsoluteSize / math.max(canvasScale.Scale, 1e-3)
	local pos = w.frame.Position
	local x = math.clamp(pos.X.Offset, 0, math.max(0, area.X - size.X))
	local y = math.clamp(pos.Y.Offset, 0, math.max(0, area.Y - size.Y))
	w.frame.Position = UDim2.fromOffset(x, y)
end

local function resizeWindow(w: Window)
	local size = windowSize(w.def)
	w.frame.Size = UDim2.fromOffset(size.X, size.Y)
	layoutWindow(w)
	clampWindow(w)
	local app = w.app
	if app and app.onResize then
		local th = titleHeight()
		app.onResize(Vector2.new(size.X - 12, size.Y - th - 14))
	end
end

local closeWindow: (w: Window) -> ()

local function makeDraggable(w: Window)
	local dragging: InputObject? = nil
	local startPointer = Vector2.zero
	local startPos = Vector2.zero
	w.trove:Connect(w.titleBar.InputBegan, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			startPointer = Vector2.new(input.Position.X, input.Position.Y)
			startPos = Vector2.new(w.frame.Position.X.Offset, w.frame.Position.Y.Offset)
			focus(w)
		end
	end)
	w.trove:Connect(UserInputService.InputChanged, function(input: InputObject)
		if not dragging then
			return
		end
		local moved = input.UserInputType == Enum.UserInputType.MouseMovement
			or (input.UserInputType == Enum.UserInputType.Touch and input == dragging)
		if moved then
			local delta = (Vector2.new(input.Position.X, input.Position.Y) - startPointer) / math.max(canvasScale.Scale, 1e-3)
			w.frame.Position = UDim2.fromOffset(startPos.X + delta.X, startPos.Y + delta.Y)
			clampWindow(w)
		end
	end)
	w.trove:Connect(UserInputService.InputEnded, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input == dragging then
			dragging = nil
		end
	end)
end

-- A modal question laid over a window's content.
local function confirmIn(w: Window, title: string, body: string, okText: string, onAnswer: (boolean) -> ())
	local overlay: TextButton = make("TextButton", {
		Name = "Modal",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		Selectable = false,
		Parent = w.content,
	})
	local box: Frame = make("Frame", {
		Name = "Box",
		BackgroundColor3 = R.WindowFace,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(440, 230),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Active = true,
		Parent = overlay,
	})
	Retro.bevel(box, true)
	local bar: Frame = make("Frame", {
		Name = "Bar",
		BackgroundColor3 = R.TitleBar,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -8, 0, 36),
		Position = UDim2.fromOffset(4, 4),
		Parent = box,
	})
	Retro.label({ text = title, size = UDim2.new(1, -16, 1, 0), position = UDim2.fromOffset(10, 0), bold = true, color = R.TitleText }).Parent = bar
	Retro.label({
		text = body,
		size = UDim2.new(1, -32, 0, 96),
		position = UDim2.fromOffset(16, 48),
		wrap = true,
		alignY = Enum.TextYAlignment.Top,
	}).Parent = box

	local answered = false
	local popBack: () -> () = function() end
	local function answer(yes: boolean)
		if answered then
			return
		end
		answered = true
		popBack()
		overlay:Destroy()
		onAnswer(yes)
	end
	local ok = Retro.button({
		name = "Ok",
		text = okText,
		style = "Primary",
		size = UDim2.fromOffset(180, Retro.TouchTarget + 8),
		position = UDim2.new(0.5, -8, 1, -12),
		anchor = Vector2.new(1, 1),
		onActivated = function()
			answer(true)
		end,
	})
	ok.Parent = box
	Retro.button({
		name = "Cancel",
		text = "Cancel",
		size = UDim2.fromOffset(180, Retro.TouchTarget + 8),
		position = UDim2.new(0.5, 8, 1, -12),
		anchor = Vector2.new(0, 1),
		onActivated = function()
			answer(false)
		end,
	}).Parent = box
	overlay.Activated:Connect(function()
		answer(false)
	end)
	popBack = InputController.pushMenu(function()
		answer(false)
	end)
	SoundController.playUi("Open")
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = ok
	end
end

local function openApp(def: AppTypes.AppDef)
	for _, w in windows do
		if w.def.id == def.id then
			focus(w)
			return
		end
	end

	local trove = Trove.new()
	local frame: Frame = make("Frame", {
		Name = def.id,
		BackgroundColor3 = R.WindowFace,
		BorderSizePixel = 0,
		Active = true,
		Parent = windowsLayer,
	})
	trove:Add(frame)
	Retro.bevel(frame, true)
	local titleBar: Frame = make("Frame", {
		Name = "TitleBar",
		BackgroundColor3 = R.TitleBar,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(4, 4),
		Active = true,
		Parent = frame,
	})
	local titleLabel = Retro.label({
		name = "Title",
		text = def.title,
		size = UDim2.new(1, -60, 1, 0),
		position = UDim2.fromOffset(10, 0),
		bold = true,
		textSize = Retro.TextSize,
		color = R.TitleText,
	})
	titleLabel.Parent = titleBar
	local content: Frame = make("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = frame,
	})

	local w: Window
	local closeButton = Retro.button({
		name = "Close",
		text = "X",
		size = UDim2.fromOffset(40, 36),
		position = UDim2.new(1, -4, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		onActivated = function()
			closeWindow(w)
		end,
	})
	closeButton.Parent = titleBar

	local taskButton = Retro.button({
		name = def.id,
		text = def.iconLabel,
		size = UDim2.fromOffset(150, TASKBAR_H - 12),
		textSize = Retro.SmallText,
		onActivated = function()
			focus(w)
		end,
	})
	taskButton.Parent = taskButtons
	trove:Add(taskButton)

	w = {
		def = def,
		frame = frame,
		titleBar = titleBar,
		titleLabel = titleLabel,
		closeButton = closeButton,
		content = content,
		taskButton = taskButton,
		app = nil,
		trove = trove,
		popBack = function() end,
		closed = false,
	}
	table.insert(windows, w)

	-- Size and cascade position.
	local size = windowSize(def)
	local area = workArea()
	local offset = (#windows - 1) * CASCADE
	frame.Size = UDim2.fromOffset(size.X, size.Y)
	frame.Position = UDim2.fromOffset(
		math.max(0, (area.X - size.X) / 2 + offset),
		math.max(0, (area.Y - size.Y) / 2 + offset)
	)
	layoutWindow(w)
	clampWindow(w)
	makeDraggable(w)
	trove:Connect(frame.InputBegan, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			focus(w)
		end
	end)
	w.popBack = InputController.pushMenu(function()
		closeWindow(w)
	end)
	focus(w)

	local context: AppTypes.AppContext = {
		content = content,
		setTitle = function(title: string)
			titleLabel.Text = title
		end,
		close = function()
			closeWindow(w)
		end,
		confirm = function(title: string, body: string, okText: string, onAnswer: (boolean) -> ())
			confirmIn(w, title, body, okText, onAnswer)
		end,
		toast = function(text: string, kind: Types.ToastKind?)
			ToastController.show(text, kind)
		end,
		playSound = function(category: string, name: string)
			SoundController.play(category, name)
		end,
		pushBack = function(close: () -> ()): () -> ()
			return InputController.pushMenu(close)
		end,
	}
	local app = def.create(context)
	w.app = app
	resizeWindow(w)

	-- Open animation: grow from 92 % with a fade of the content.
	local pop: UIScale = make("UIScale", { Scale = 0.92, Parent = frame })
	TweenUtil.play(pop, Theme.Motion.Pop, { Scale = 1 })
	SoundController.playUi("Open")

	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		local first = if app.firstSelection then app.firstSelection() else nil
		GuiService.SelectedObject = first or closeButton
	end
end

closeWindow = function(w: Window)
	if w.closed then
		return
	end
	w.closed = true
	w.popBack()
	local index = table.find(windows, w)
	if index then
		table.remove(windows, index)
	end
	if w.app then
		local ok, err = pcall(w.app.destroy)
		if not ok then
			warn("[Desktop] app destroy failed: " .. tostring(err))
		end
	end
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(w.frame) then
		GuiService.SelectedObject = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then firstIcon else nil
	end
	SoundController.playUi("Close")
	local scale = w.frame:FindFirstChildOfClass("UIScale")
	if scale then
		TweenUtil.play(scale, Theme.Motion.Fast, { Scale = 0.94 })
	end
	task.delay(Theme.Motion.Fast.Time, function()
		w.trove:Clean()
	end)
	renderActive()
end

local function closeAllWindows()
	for i = #windows, 1, -1 do
		closeWindow(windows[i])
	end
end

-- Desktop shell ---------------------------------------------------------------

local function refreshClock()
	clockLabel.Text = os.date("%H:%M") :: string
end

local function refreshCash()
	local cash = player:GetAttribute("Cash")
	cashLabel.Text = Format.money(if type(cash) == "number" then cash else 0)
end

local function buildIcon(def: AppTypes.AppDef, order: number): TextButton
	local button: TextButton = make("TextButton", {
		Name = def.id,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = R.Selection,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(ICON_W, ICON_H),
		LayoutOrder = order,
		Selectable = true,
	})
	local tile: Frame = make("Frame", {
		Name = "Tile",
		BackgroundColor3 = R.AppColors[def.id] or R.WindowFace,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(ICON_TILE, ICON_TILE),
		Position = UDim2.new(0.5, 0, 0, 4),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = button,
	})
	Retro.bevel(tile, true)
	Retro.label({
		text = def.iconCode,
		size = UDim2.fromScale(1, 1),
		bold = true,
		textSize = 22,
		color = R.Text,
		alignX = Enum.TextXAlignment.Center,
	}).Parent = tile
	local caption = Retro.label({
		name = "Caption",
		text = def.iconLabel,
		size = UDim2.new(1, 0, 0, 28),
		position = UDim2.new(0, 0, 0, ICON_TILE + 8),
		textSize = Retro.SmallText,
		color = R.TitleText,
		alignX = Enum.TextXAlignment.Center,
	})
	caption.TextStrokeTransparency = 0.4
	caption.Parent = button

	-- How many new things the app has (DesktopController.setBadge).
	local badge = Retro.label({
		name = "Badge",
		text = "",
		size = UDim2.fromOffset(28, 28),
		position = UDim2.new(0.5, ICON_TILE / 2 + 4, 0, 0),
		anchor = Vector2.new(0.5, 0),
		bold = true,
		textSize = Retro.SmallText,
		color = R.TitleText,
		alignX = Enum.TextXAlignment.Center,
	})
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = R.Bad
	badge.BorderSizePixel = 0
	badge.ZIndex = 4
	badge.Visible = false
	badge.Parent = button
	badges[def.id] = badge

	local function setHover(on: boolean)
		TweenUtil.play(button, Theme.Motion.Fast, { BackgroundTransparency = if on then 0.6 else 1 })
	end
	button.MouseEnter:Connect(function()
		setHover(true)
		SoundController.playUi("Hover")
	end)
	button.MouseLeave:Connect(function()
		setHover(false)
	end)
	button.SelectionGained:Connect(function()
		setHover(true)
	end)
	button.SelectionLost:Connect(function()
		setHover(false)
	end)
	button.Activated:Connect(function()
		SoundController.playUi("Click")
		openApp(def)
	end)
	return button
end

local exitHandler: () -> () = function() end

function DesktopController.init()
	Retro.setSoundHooks(function()
		SoundController.playUi("Click")
	end, function()
		SoundController.playUi("Hover")
	end)

	-- Under the HUD (10) so toasts stay visible; above the touch sprint button (5).
	screen = UIController.newScreen("PCFlipDesktop", 8, true)
	screen.Enabled = false

	fade = make("Frame", {
		Name = "Fade",
		BackgroundColor3 = R.Desktop,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 100,
		Parent = screen,
	})
	canvas = make("Frame", {
		Name = "Canvas",
		BackgroundColor3 = R.Desktop,
		BorderSizePixel = 0,
		Parent = screen,
	})
	canvasScale = make("UIScale", { Parent = canvas })

	local wallpaper = Retro.label({
		name = "Wallpaper",
		text = "KerbOS",
		size = UDim2.new(1, 0, 0, 120),
		position = UDim2.new(0.5, 0, 0.5, -TASKBAR_H / 2),
		anchor = Vector2.new(0.5, 0.5),
		bold = true,
		textSize = 110,
		color = R.Wallpaper,
		alignX = Enum.TextXAlignment.Center,
	})
	wallpaper.Parent = canvas

	iconsFrame = make("Frame", {
		Name = "Icons",
		BackgroundTransparency = 1,
		Size = UDim2.new(0, ICON_W, 1, -(TASKBAR_H + 16)),
		Position = UDim2.fromOffset(16, 8),
		Parent = canvas,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Wraps = true,
		}),
	})
	for i, def in APPS do
		local icon = buildIcon(def, i)
		icon.Parent = iconsFrame
		if i == 1 then
			firstIcon = icon
		end
	end

	windowsLayer = make("Frame", {
		Name = "Windows",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, -TASKBAR_H),
		Parent = canvas,
	})

	-- Taskbar
	local taskbar: Frame = make("Frame", {
		Name = "Taskbar",
		BackgroundColor3 = R.Taskbar,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, TASKBAR_H),
		Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1),
		Parent = canvas,
	})
	Retro.bevel(taskbar, true)
	local exitButton = Retro.button({
		name = "Exit",
		text = "Shut down",
		style = "Primary",
		size = UDim2.fromOffset(150, TASKBAR_H - 8),
		position = UDim2.fromOffset(6, 4),
		onActivated = function()
			exitHandler()
		end,
	})
	exitButton.Parent = taskbar
	exitButtonRef = exitButton
	taskButtons = make("Frame", {
		Name = "Tasks",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -(150 + 12 + 250), 1, -12),
		Position = UDim2.fromOffset(166, 6),
		ClipsDescendants = true,
		Parent = taskbar,
	}, { Components.list(Enum.FillDirection.Horizontal, 6) })
	local tray = Retro.field({
		Name = "Tray",
		Size = UDim2.fromOffset(236, TASKBAR_H - 14),
		Position = UDim2.new(1, -7, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = R.WindowFace,
		Parent = taskbar,
	})
	cashLabel = Retro.label({
		name = "Cash",
		text = "$0",
		size = UDim2.new(0.55, -8, 1, 0),
		position = UDim2.fromOffset(10, 0),
		bold = true,
		color = R.Good,
	})
	cashLabel.Parent = tray
	clockLabel = Retro.label({
		name = "Clock",
		text = "00:00",
		size = UDim2.new(0.45, -10, 1, 0),
		position = UDim2.new(1, -10, 0, 0),
		anchor = Vector2.new(1, 0),
		alignX = Enum.TextXAlignment.Right,
	})
	clockLabel.Parent = tray

	-- Boot screen (first open each session)
	boot = make("Frame", {
		Name = "Boot",
		BackgroundColor3 = R.BootBackground,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 100,
		Parent = screen,
	}, { Components.padding(48) })
	bootText = make("TextLabel", {
		Name = "Log",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		FontFace = R.Font,
		TextSize = 24,
		TextColor3 = R.BootText,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 101,
		Parent = boot,
	})

	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if isOpen then
			fitCanvas()
			for _, w in windows do
				resizeWindow(w)
			end
		end
	end)
	UIController.ScaleChanged:Connect(function()
		if isOpen then
			fitCanvas()
			for _, w in windows do
				resizeWindow(w)
			end
		end
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		for _, w in windows do
			resizeWindow(w)
		end
	end)
end

function DesktopController.isOpen(): boolean
	return isOpen
end

-- Shows the desktop. `onExit` runs when the player shuts the PC down from the
-- taskbar. The first open each session plays the BIOS boot.
function DesktopController.open(onExit: () -> ())
	if isOpen then
		return
	end
	isOpen = true
	openToken += 1
	local token = openToken
	exitHandler = onExit
	screen.Enabled = true
	AnimationController.setTyping(true)
	DesktopController.Opened:Fire()
	fitCanvas()
	refreshClock()
	refreshCash()
	sessionTrove:Connect(player:GetAttributeChangedSignal("Cash"), refreshCash)
	sessionTrove:Add(task.spawn(function()
		while true do
			task.wait(Config.PC.ClockRefreshSeconds)
			refreshClock()
		end
	end))

	local fadeInfo = TweenInfo.new(Config.PC.DesktopFadeSeconds, Enum.EasingStyle.Quad)
	if not booted then
		booted = true
		boot.Visible = true
		boot.BackgroundTransparency = 0
		bootText.TextTransparency = 0
		bootText.Text = ""
		fade.BackgroundTransparency = 1
		SoundController.play("PC", "HardDrive")
		task.spawn(function()
			for i, line in BOOT_LINES do
				if token ~= openToken then
					return
				end
				bootText.Text ..= (if i > 1 then "\n" else "") .. line
				task.wait(Config.PC.BootLineSeconds)
			end
			task.wait(Config.PC.BootHoldSeconds)
			if token ~= openToken then
				return
			end
			SoundController.play("PC", "Startup")
			TweenUtil.play(boot, fadeInfo, { BackgroundTransparency = 1 })
			local out = TweenUtil.play(bootText, fadeInfo, { TextTransparency = 1 })
			out.Completed:Once(function()
				boot.Visible = false
			end)
		end)
	else
		boot.Visible = false
		fade.BackgroundTransparency = 0
		TweenUtil.play(fade, fadeInfo, { BackgroundTransparency = 1 })
	end

	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = firstIcon
	end
end

-- Closes every window and fades the desktop out. Calls `done` when hidden.
function DesktopController.close(done: (() -> ())?)
	if not isOpen then
		if done then
			done()
		end
		return
	end
	isOpen = false
	AnimationController.setTyping(false)
	openToken += 1
	local token = openToken
	closeAllWindows()
	sessionTrove:Clean()
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(screen) then
		GuiService.SelectedObject = nil
	end
	boot.Visible = false
	local out = TweenUtil.play(fade, TweenInfo.new(Config.PC.DesktopFadeSeconds, Enum.EasingStyle.Quad), { BackgroundTransparency = 0 })
	out.Completed:Once(function()
		if token == openToken then
			screen.Enabled = false
		end
		if done then
			done()
		end
	end)
end

-- For the tutorial: an app's icon, its open window, the Shut down button and
-- the listing picked in KerbSide.
function DesktopController.icon(id: string): GuiObject?
	local icon = iconsFrame:FindFirstChild(id)
	return if icon and icon:IsA("GuiObject") then icon else nil
end

function DesktopController.window(id: string): GuiObject?
	for _, w in windows do
		if w.def.id == id then
			return w.frame
		end
	end
	return nil
end

-- The title bar of the window in front (the tutorial hint sits on it).
function DesktopController.topTitleBar(): GuiObject?
	local top = topWindow()
	return if top and not top.closed then top.titleBar else nil
end

function DesktopController.exitButton(): GuiObject?
	return exitButtonRef
end

function DesktopController.selectedListing(): string?
	local window = DesktopController.window("Marketplace")
	local app = window and window:FindFirstChild("Marketplace", true)
	local id = app and app:GetAttribute("Selected")
	return if type(id) == "string" then id else nil
end

-- Shows or hides an app's icon. An open window stays open.
function DesktopController.setAppVisible(id: string, visible: boolean)
	local icon = DesktopController.icon(id)
	if icon then
		icon.Visible = visible
	end
end

-- Shows a number on an app's icon; 0 hides it.
function DesktopController.setBadge(id: string, count: number)
	local badge = badges[id]
	if badge then
		badge.Text = tostring(math.min(count, 99))
		badge.Visible = count > 0
	end
end

-- Opens an app by id (e.g. from the tutorial in M8).
function DesktopController.openApp(id: string)
	for _, def in APPS do
		if def.id == id then
			openApp(def)
			return
		end
	end
end

return DesktopController

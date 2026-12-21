--!strict
-- The always-on HUD (minimal style, GDD 12): one slim pill in the top-left
-- with cash (counts up/down with a floating +$/-$), seller rating and level
-- with a thin XP bar, plus a round settings button on the left rail.
-- All values come from player attributes the server sets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local IconConfig = require(Shared.IconConfig)
local Format = require(Shared.Util.Format)
local TweenUtil = require(Shared.Util.TweenUtil)
local Progression = require(Shared.Progression)

local Components = require(script.Parent.Parent.UI.Components)
local UIController = require(script.Parent.UIController)
local SoundController = require(script.Parent.SoundController)

local HudController = {}

local player = Players.LocalPlayer
local Colors = Theme.Colors
local PILL_HEIGHT = Theme.TouchTarget -- the settings button (a touch target)
local STATS_HEIGHT = 40 -- the stats pill: not tappable, so it can be slimmer
local ICON = 26
local XP_BAR_WIDTH = 64
-- On short screens (phones in landscape, in design units) the menu buttons sit
-- side by side between the objective card and the joystick.
local SHORT_BELOW = 520
local OBJECTIVE_HEIGHT = 74 -- the objective card (ObjectiveController)

local cashLabel: TextLabel
local cashPill: Frame
local floatLayer: Frame
local levelLabel: TextLabel
local xpFill: Frame
local xpText: TextLabel
local ratingLabel: TextLabel
local displayedCash = 0
local displayedXp: number? = nil
local displayedRating: number? = nil
local ratingGroup: Frame
local xpPill: Frame -- the level group inside the stats pill
local belowStats: Frame
local menuRail: Frame
local stopCashTween: (() -> ())? = nil
local onSettingsPressed: () -> () = function() end
local worldGroups: { GuiObject } = {} -- hidden while the in-game PC is open

local function pill(name: string, layoutOrder: number): Frame
	return Components.make("Frame", {
		Name = name,
		BackgroundColor3 = Colors.Ink,
		BackgroundTransparency = Theme.PanelTransparency,
		Size = UDim2.fromOffset(0, PILL_HEIGHT),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = layoutOrder,
	}, {
		Components.corner(Theme.Radius.Pill),
		Components.stroke(),
		Components.make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 18) }),
		Components.list(Enum.FillDirection.Horizontal, Theme.Spacing.S),
	})
end

local function badge(text: string, color: Color3, textColor: Color3): Frame
	return Components.make("Frame", {
		Name = "Badge",
		BackgroundColor3 = color,
		Size = UDim2.fromOffset(PILL_HEIGHT - 16, PILL_HEIGHT - 16),
		LayoutOrder = 0,
	}, {
		Components.corner(Theme.Radius.Pill),
		Components.label({
			text = text,
			size = UDim2.fromScale(1, 1),
			font = Theme.Fonts.Heavy,
			textSize = Theme.TextSize.Label,
			color = textColor,
			alignX = Enum.TextXAlignment.Center,
		}),
	})
end

-- The badge as an icon image (IconConfig) when there is one, else the glyph.
local function iconBadge(key: string, glyph: string, color: Color3, textColor: Color3): GuiObject
	local image = IconConfig.hud(key)
	if not image then
		return badge(glyph, color, textColor)
	end
	return Components.make("ImageLabel", {
		Name = "Badge",
		BackgroundTransparency = 1,
		Image = image,
		ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromOffset(PILL_HEIGHT - 12, PILL_HEIGHT - 12),
		LayoutOrder = 0,
	})
end

-- Swaps a button's glyph for its icon image, when there is one.
local function iconOnButton(button: TextButton, key: string)
	local image = IconConfig.hud(key)
	if not image then
		return
	end
	button.Text = ""
	Components.make("ImageLabel", {
		Name = "Icon",
		BackgroundTransparency = 1,
		Image = image,
		ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromScale(0.7, 0.7),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = button,
	})
end

-- Floating "+$2" and "+15 XP" texts appear right of the stats pill, side by side
-- when several change at once (a sale), and drift up as they fade. They have
-- their own layer, so they never stretch the pill or hide behind the
-- objective card below it.
local FLOAT_START = 30 -- design units right of the pill, which swells a little as it bumps
local FLOAT_GAP = 12
local FLOAT_RISE = 14
local statsPill: Frame
local liveFloats: { TextLabel } = {}

local function float(name: string, message: string, color: Color3)
	local text = Components.label({
		name = name,
		text = message,
		size = UDim2.fromOffset(0, STATS_HEIGHT),
		font = Theme.Fonts.Heavy,
		textSize = Theme.TextSize.Label,
		color = color,
		autoX = true,
	})
	text.TextTruncate = Enum.TextTruncate.None
	Components.make("UIStroke", { Color = Colors.Ink, Thickness = 1.5, Transparency = 0.3, Parent = text })
	local scale = UIController.getScale()
	local x = statsPill.AbsoluteSize.X / scale + FLOAT_START
	for _, other in liveFloats do
		x = math.max(x, other.Position.X.Offset + other.AbsoluteSize.X / scale + FLOAT_GAP)
	end
	text.Position = UDim2.fromOffset(x, 0)
	text.Parent = floatLayer
	table.insert(liveFloats, text)
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenUtil.play(text:FindFirstChildOfClass("UIStroke") :: UIStroke, info, { Transparency = 1 })
	local tween = TweenUtil.play(text, info, { Position = UDim2.fromOffset(x, -FLOAT_RISE), TextTransparency = 1 })
	tween.Completed:Once(function()
		local index = table.find(liveFloats, text)
		if index then
			table.remove(liveFloats, index)
		end
		text:Destroy()
	end)
end

local function floatDelta(delta: number)
	float("CashFloat", Format.signedMoney(delta), if delta >= 0 then Colors.Success else Colors.Danger)
end

-- A quick pop. Each group has its own UIScale inside the scaled pill, so 1 is
-- "normal".
local function bump(group: Frame)
	local scale = group:FindFirstChildOfClass("UIScale")
	if scale then
		local up = TweenUtil.play(scale, Theme.Motion.Fast, { Scale = Config.Effects.BumpScale })
		up.Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed then
				TweenUtil.play(scale, Theme.Motion.Pop, { Scale = 1 })
			end
		end)
	end
end

local function setCash(cash: number, animate: boolean)
	if stopCashTween then
		stopCashTween()
		stopCashTween = nil
	end
	local delta = cash - displayedCash
	if not animate or delta == 0 then
		displayedCash = cash
		cashLabel.Text = Format.money(cash)
		return
	end
	local from = displayedCash
	displayedCash = cash
	stopCashTween = TweenUtil.number(from, cash, TweenInfo.new(Config.UI.CashCountSeconds, Enum.EasingStyle.Quad), function(v: number)
		cashLabel.Text = Format.money(math.floor(v + 0.5))
	end)
	floatDelta(delta)
	if delta > 0 then
		SoundController.play("UI", "Cash")
	end
	bump(cashPill)
end

local function refreshLevel()
	local xp = player:GetAttribute("XP")
	local xpNumber = if type(xp) == "number" then xp else 0
	local before = displayedXp
	displayedXp = xpNumber
	if before and xpNumber > before then
		float("XpFloat", `+{xpNumber - before} XP`, Colors.Xp)
		bump(xpPill)
	end
	local level = Progression.levelForXp(xpNumber)
	levelLabel.Text = `Lv {level}`
	local progress = Progression.levelProgress(xpNumber)
	if before and level > Progression.levelForXp(before) then
		-- Fill up first, then start the new level from empty.
		local full = TweenUtil.play(xpFill, Theme.Motion.Normal, { Size = UDim2.fromScale(1, 1) })
		full.Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed then
				xpFill.Size = UDim2.fromScale(0, 1)
				TweenUtil.play(xpFill, Theme.Motion.Slow, { Size = UDim2.fromScale(progress, 1) })
			end
		end)
	else
		TweenUtil.play(xpFill, Theme.Motion.Normal, { Size = UDim2.fromScale(progress, 1) })
	end
	if level >= Config.Progression.MaxLevel then
		xpText.Text = "MAX"
	else
		xpText.Text = `{Format.number(xpNumber - Progression.xpForLevel(level))} / {Format.number(Progression.xpForLevel(level + 1) - Progression.xpForLevel(level))} XP`
	end
end

local function refreshRating()
	local rating = player:GetAttribute("Rating")
	local value = if type(rating) == "number" then rating else Config.Economy.StartRating
	ratingLabel.Text = string.format("%.1f", value)
	-- Only changes the player can see in the rounded number.
	local shown = math.floor(value * 10 + 0.5) / 10
	local before = displayedRating
	displayedRating = shown
	if before and math.abs(shown - before) > 0.01 then
		float("RatingFloat", string.format("%+.1f rating", shown - before), if shown > before then Colors.Star else Colors.Danger)
		bump(ratingGroup)
	end
end

function HudController.init()
	local hud = UIController.getHud()

	-- Top-left: one slim, see-through pill with cash · rating · level.
	local left: Frame = Components.make("Frame", {
		Name = "TopLeft",
		BackgroundColor3 = Colors.Ink,
		BackgroundTransparency = Theme.HudTransparency,
		Size = UDim2.fromOffset(0, STATS_HEIGHT),
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.fromOffset(16, 12),
		Parent = hud,
	}, {
		Components.corner(Theme.Radius.Pill),
		Components.make("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 16) }),
		Components.list(Enum.FillDirection.Horizontal, Theme.Spacing.S, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
	})
	UIController.scaled(left)
	statsPill = left
	table.insert(worldGroups, left)

	-- Same position and scale as the stats pill, but no layout.
	floatLayer = Components.make("Frame", {
		Name = "CashFloats",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 0),
		Position = UDim2.fromOffset(16, 12),
		Parent = hud,
	})
	UIController.scaled(floatLayer)
	table.insert(worldGroups, floatLayer)

	local function group(name: string, order: number): Frame
		return Components.make("Frame", {
			Name = name,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(0, STATS_HEIGHT),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = order,
			Parent = left,
		}, { Components.list(Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center) })
	end
	local function divider(order: number)
		Components.make("Frame", {
			Name = "Divider",
			BackgroundColor3 = Colors.Text,
			BackgroundTransparency = 0.85,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(2, 18), -- 1 unit can vanish below 100% scale
			LayoutOrder = order,
			Parent = left,
		})
	end
	local function value(name: string, text: string, size: number): TextLabel
		local label = Components.label({
			name = name,
			text = text,
			size = UDim2.fromOffset(0, STATS_HEIGHT),
			font = Theme.Fonts.Heavy,
			textSize = size,
			color = Colors.Text,
			autoX = true,
			layoutOrder = 1,
		})
		label.TextTruncate = Enum.TextTruncate.None
		return label
	end

	cashPill = group("Cash", 1)
	local cashIcon = iconBadge("Cash", "$", Colors.Accent, Colors.AccentText)
	cashIcon.Size = UDim2.fromOffset(ICON, ICON)
	cashIcon.Parent = cashPill
	cashLabel = value("Amount", Format.money(0), Theme.TextSize.Label)
	cashLabel.Parent = cashPill
	-- Own UIScale used only for the "bump" when cash changes.
	Components.make("UIScale", { Scale = 1, Parent = cashPill })

	divider(2)
	ratingGroup = group("Rating", 3)
	local star = iconBadge("Star", "★", Colors.Star, Colors.AccentText)
	star.Size = UDim2.fromOffset(ICON - 2, ICON - 2)
	star.Parent = ratingGroup
	ratingLabel = value("Value", "3.0", Theme.TextSize.Body)
	ratingLabel.Parent = ratingGroup
	Components.make("UIScale", { Scale = 1, Parent = ratingGroup })

	divider(4)
	xpPill = group("Level", 5)
	Components.make("UIScale", { Scale = 1, Parent = xpPill })
	local levelColumn: Frame = Components.make("Frame", {
		Name = "Xp",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(XP_BAR_WIDTH, STATS_HEIGHT),
		Parent = xpPill,
	})
	levelLabel = Components.label({
		name = "Level",
		text = "Lv 1",
		size = UDim2.new(1, 0, 0, 18),
		position = UDim2.fromOffset(0, 5),
		font = Theme.Fonts.Heavy,
		textSize = Theme.TextSize.Small,
		color = Colors.Text,
	})
	levelLabel.Parent = levelColumn
	local xpTrack: Frame = Components.make("Frame", {
		Name = "Track",
		BackgroundColor3 = Colors.Text,
		BackgroundTransparency = 0.8,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 4),
		Position = UDim2.new(0, 0, 1, -11),
		Parent = levelColumn,
	}, { Components.corner(Theme.Radius.Pill) })
	xpFill = Components.make("Frame", {
		Name = "Fill",
		BackgroundColor3 = Colors.Xp,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		Parent = xpTrack,
	}, { Components.corner(Theme.Radius.Pill) })
	-- The exact numbers aren't shown (minimal); the label is kept for "MAX".
	xpText = Components.label({ name = "XpText", text = "", size = UDim2.fromOffset(0, 0) })
	xpText.Visible = false
	xpText.Parent = levelColumn

	-- Space under the stats for the objective tracker.
	belowStats = Components.make("Frame", {
		Name = "BelowStats",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(10, 10),
		Position = UDim2.fromOffset(16, 12 + STATS_HEIGHT + 10),
		Parent = hud,
	})
	UIController.scaled(belowStats)
	table.insert(worldGroups, belowStats)

	-- Left menu rail (vertically centred). The top-right corner is avoided on
	-- purpose: Roblox's player list sits there and swallows clicks.
	local rail: Frame = Components.make("Frame", {
		Name = "LeftRail",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(PILL_HEIGHT, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.new(0, 16, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = hud,
	}, { Components.list(Enum.FillDirection.Vertical, Theme.Spacing.S) })
	UIController.scaled(rail)
	table.insert(worldGroups, rail)
	menuRail = rail
	local function layoutRail()
		local scale = UIController.getScale()
		local short = hud.AbsoluteSize.Y / scale < SHORT_BELOW
		local list = rail:FindFirstChildOfClass("UIListLayout")
		if list then
			list.FillDirection = if short then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		end
		rail.AutomaticSize = if short then Enum.AutomaticSize.X else Enum.AutomaticSize.Y
		rail.Size = if short then UDim2.fromOffset(0, PILL_HEIGHT) else UDim2.fromOffset(PILL_HEIGHT, 0)
		rail.AnchorPoint = if short then Vector2.zero else Vector2.new(0, 0.5)
		rail.Position = if short
			then UDim2.fromOffset(16, belowStats.Position.Y.Offset + OBJECTIVE_HEIGHT * scale + 4)
			else UDim2.new(0, 16, 0.5, 0)
	end
	hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutRail)
	UIController.ScaleChanged:Connect(layoutRail)
	layoutRail()
	-- Settings stays last as more menu buttons are added.
	HudController.addMenuButton("Settings", "Settings", "⚙", 100, function()
		onSettingsPressed()
	end)
end

-- A round button on the left menu rail. `icon` is a key of IconConfig.Hud.
function HudController.addMenuButton(name: string, icon: string, glyph: string, order: number, onActivated: () -> ()): TextButton
	local button = Components.button({
		name = name,
		text = glyph,
		size = UDim2.fromOffset(PILL_HEIGHT, PILL_HEIGHT),
		style = "Ghost",
		textSize = Theme.TextSize.Title,
		layoutOrder = order,
		onActivated = onActivated,
	})
	button.BackgroundTransparency = Theme.HudTransparency
	local corner = button:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = Theme.Radius.Pill
	end
	iconOnButton(button, icon)
	button.Parent = menuRail
	return button
end

function HudController.start()
	local cash = player:GetAttribute("Cash")
	setCash(if type(cash) == "number" then cash else 0, false)
	refreshLevel()
	refreshRating()

	player:GetAttributeChangedSignal("Cash"):Connect(function()
		local value = player:GetAttribute("Cash")
		if type(value) == "number" then
			setCash(value, true)
		end
	end)
	player:GetAttributeChangedSignal("XP"):Connect(refreshLevel)
	player:GetAttributeChangedSignal("Rating"):Connect(refreshRating)
end

-- Hides the stats and the menu rail (the in-game PC shows its own cash in the
-- taskbar). Toasts stay visible.
function HudController.setWorldHudVisible(visible: boolean)
	for _, group in worldGroups do
		group.Visible = visible
	end
end

function HudController.addBelowStats(gui: GuiObject)
	gui.Parent = belowStats
end

function HudController.setSettingsHandler(handler: () -> ())
	onSettingsPressed = handler
end

return HudController

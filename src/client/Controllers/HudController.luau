--!strict
-- The always-on HUD: cash (counts up/down with a floating +$/-$), level with
-- an XP bar, seller rating, and the settings button.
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
local PILL_HEIGHT = Theme.TouchTarget

local cashLabel: TextLabel
local cashPill: Frame
local floatLayer: Frame
local levelLabel: TextLabel
local xpFill: Frame
local xpText: TextLabel
local ratingLabel: TextLabel
local displayedCash = 0
local displayedXp: number? = nil
local xpPill: Frame
local belowStats: Frame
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

-- The floating "+$2" lives in its own layer over the top-left group, outside
-- the pills' list layout, so it never stretches the cash pill. Its width
-- follows its text.
local FLOAT_X = 60 -- design units from the left of the cash pill
local FLOAT_RISE = 30

local function float(name: string, message: string, color: Color3, x: number)
	local text = Components.label({
		name = name,
		text = message,
		size = UDim2.fromOffset(0, 30),
		position = UDim2.fromOffset(x, PILL_HEIGHT + 4),
		font = Theme.Fonts.Heavy,
		textSize = Theme.TextSize.Label,
		color = color,
		autoX = true,
	})
	text.TextTruncate = Enum.TextTruncate.None
	text.TextTransparency = 0
	text.Parent = floatLayer
	local tween = TweenUtil.play(text, TweenInfo.new(1.1, Enum.EasingStyle.Quint), {
		Position = UDim2.fromOffset(x, PILL_HEIGHT + 4 + FLOAT_RISE),
		TextTransparency = 1,
	})
	tween.Completed:Once(function()
		text:Destroy()
	end)
end

local function floatDelta(delta: number)
	float("CashFloat", Format.signedMoney(delta), if delta >= 0 then Colors.Success else Colors.Danger, FLOAT_X)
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
	-- Bump. This UIScale sits inside the already-scaled group, so 1 is "normal".
	local scale = cashPill:FindFirstChildOfClass("UIScale")
	if scale then
		local up = TweenUtil.play(scale, Theme.Motion.Fast, { Scale = 1.08 })
		up.Completed:Once(function()
			TweenUtil.play(scale, Theme.Motion.Pop, { Scale = 1 })
		end)
	end
end

local function refreshLevel()
	local xp = player:GetAttribute("XP")
	local xpNumber = if type(xp) == "number" then xp else 0
	local before = displayedXp
	displayedXp = xpNumber
	if before and xpNumber > before then
		local x = (xpPill.AbsolutePosition.X - floatLayer.AbsolutePosition.X) / UIController.getScale() + FLOAT_X
		float("XpFloat", `+{xpNumber - before} XP`, Colors.Xp, x)
	end
	local level = Progression.levelForXp(xpNumber)
	levelLabel.Text = tostring(level)
	local progress = Progression.levelProgress(xpNumber)
	TweenUtil.play(xpFill, Theme.Motion.Normal, { Size = UDim2.fromScale(progress, 1) })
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
end

function HudController.init()
	local hud = UIController.getHud()

	-- Top-left group: cash, level, rating.
	local left: Frame = Components.make("Frame", {
		Name = "TopLeft",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, PILL_HEIGHT),
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.fromOffset(16, 12),
		Parent = hud,
	}, { Components.list(Enum.FillDirection.Horizontal, Theme.Spacing.M) })
	UIController.scaled(left)
	table.insert(worldGroups, left)

	-- Same position and scale as the top-left group, but no layout.
	floatLayer = Components.make("Frame", {
		Name = "CashFloats",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 0),
		Position = UDim2.fromOffset(16, 12),
		Parent = hud,
	})
	UIController.scaled(floatLayer)
	table.insert(worldGroups, floatLayer)

	cashPill = pill("Cash", 1)
	cashPill.Parent = left
	iconBadge("Cash", "$", Colors.Accent, Colors.AccentText).Parent = cashPill
	cashLabel = Components.label({
		name = "Amount",
		text = Format.money(0),
		size = UDim2.fromOffset(0, PILL_HEIGHT),
		font = Theme.Fonts.Heavy,
		textSize = Theme.TextSize.Title,
		color = Colors.Text,
		autoX = true,
		layoutOrder = 1,
	})
	cashLabel.TextTruncate = Enum.TextTruncate.None
	cashLabel.Parent = cashPill
	-- Own UIScale used only for the "bump" when cash changes.
	Components.make("UIScale", { Scale = 1, Parent = cashPill })

	local levelPill = pill("Level", 2)
	levelPill.Parent = left
	xpPill = levelPill
	local levelBadge = badge("1", Colors.Xp, Colors.Text)
	levelBadge.Parent = levelPill
	levelLabel = levelBadge:FindFirstChild("Label") :: TextLabel
	local xpColumn: Frame = Components.make("Frame", {
		Name = "Xp",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(150, PILL_HEIGHT),
		LayoutOrder = 1,
		Parent = levelPill,
	})
	xpText = Components.label({
		text = "0 / 0 XP",
		size = UDim2.new(1, 0, 0, 20),
		position = UDim2.fromOffset(0, 8),
		textSize = Theme.TextSize.Small,
		color = Colors.TextDim,
		font = Theme.Fonts.Medium,
	})
	xpText.Parent = xpColumn
	local xpTrack: Frame = Components.make("Frame", {
		Name = "Track",
		BackgroundColor3 = Colors.InkSoft,
		Size = UDim2.new(1, 0, 0, 10),
		Position = UDim2.new(0, 0, 1, -16),
		Parent = xpColumn,
	}, { Components.corner(Theme.Radius.Pill) })
	xpFill = Components.make("Frame", {
		Name = "Fill",
		BackgroundColor3 = Colors.Xp,
		Size = UDim2.fromScale(0, 1),
		Parent = xpTrack,
	}, { Components.corner(Theme.Radius.Pill) })

	local ratingPill = pill("Rating", 3)
	ratingPill.Parent = left
	iconBadge("Star", "★", Colors.Star, Colors.AccentText).Parent = ratingPill
	ratingLabel = Components.label({
		name = "Value",
		text = "3.0",
		size = UDim2.fromOffset(0, PILL_HEIGHT),
		font = Theme.Fonts.Heavy,
		textSize = Theme.TextSize.Title,
		autoX = true,
		layoutOrder = 1,
	})
	ratingLabel.TextTruncate = Enum.TextTruncate.None
	ratingLabel.Parent = ratingPill

	-- Space under the stats for the objective tracker.
	belowStats = Components.make("Frame", {
		Name = "BelowStats",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(10, 10),
		Position = UDim2.fromOffset(16, 12 + PILL_HEIGHT + 12),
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
	local gear = Components.button({
		name = "Settings",
		text = "⚙",
		size = UDim2.fromOffset(PILL_HEIGHT, PILL_HEIGHT),
		style = "Secondary",
		textSize = Theme.TextSize.Title,
		onActivated = function()
			onSettingsPressed()
		end,
	})
	iconOnButton(gear, "Settings")
	gear.LayoutOrder = 100 -- settings stays last as more menu buttons are added
	gear.Parent = rail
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

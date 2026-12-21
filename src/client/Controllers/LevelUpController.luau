--!strict
-- The level-up moment: a banner with the new level and what it unlocked. It
-- never blocks input.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local IconConfig = require(Shared.IconConfig)
local Net = require(Shared.Net)
local PartCatalog = require(Shared.PartCatalog)
local Objectives = require(Shared.Objectives)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.UI.Components)
local UIController = require(script.Parent.UIController)
local SoundController = require(script.Parent.SoundController)
local EffectsController = require(script.Parent.EffectsController)

local LevelUpController = {}

local Colors = Theme.Colors
local SIZE = Vector2.new(460, 150)
local SHOW_SECONDS = 4.5
local SPARKS = 18

local screen: ScreenGui

-- "like the T5-2460 and RN 665": names the player will recognise in KerbSide.
local function examples(tier: number): string
	local names = {}
	for _, category in { "CPU", "GPU" } do
		for _, def in PartCatalog.byCategory(category :: any) do
			if def.tier == tier then
				table.insert(names, def.name)
				break
			end
		end
	end
	return table.concat(names, " and ")
end

local function show(level: number, tier: number?)
	local card: CanvasGroup = Components.make("CanvasGroup", {
		Name = "LevelUp",
		BackgroundColor3 = Colors.Ink,
		GroupTransparency = 1,
		Size = UDim2.fromOffset(SIZE.X, SIZE.Y),
		Position = UDim2.fromScale(0.5, 0.3),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = screen,
	}, { Components.corner(Theme.Radius.Large), Components.stroke(Colors.Xp, 3) })
	local scale = UIController.scaled(card)
	local levelIcon = IconConfig.hud("Level")
	if levelIcon then
		Components.make("ImageLabel", {
			Name = "Icon",
			BackgroundTransparency = 1,
			Image = levelIcon,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(52, 52),
			Position = UDim2.fromOffset(16, 16),
			Parent = card,
		})
	end
	Components.label({ text = "LEVEL UP!", size = UDim2.new(1, 0, 0, 26), position = UDim2.fromOffset(0, 14), font = Theme.Fonts.Heavy, textSize = Theme.TextSize.Label, color = Colors.Xp, alignX = Enum.TextXAlignment.Center }).Parent = card
	Components.label({ text = `Level {level}`, size = UDim2.new(1, 0, 0, 50), position = UDim2.fromOffset(0, 38), font = Theme.Fonts.Heavy, textSize = Theme.TextSize.Huge, alignX = Enum.TextXAlignment.Center }).Parent = card
	local text = Components.label({
		text = if tier then `Better parts on KerbSide, like the {examples(tier)}!` else `Next: {Objectives.nextUnlock(level)}`,
		size = UDim2.new(1, -32, 0, 44),
		position = UDim2.fromOffset(16, 94),
		font = Theme.Fonts.Medium,
		color = if tier then Colors.Accent else Colors.TextDim,
		alignX = Enum.TextXAlignment.Center,
	})
	text.TextWrapped = true
	text.Parent = card

	SoundController.playUi("LevelUp")
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		EffectsController.burst("LevelUp", root.Position)
	end
	local full = UIController.getScale()
	scale.Scale = full * 0.7
	TweenUtil.play(card, Theme.Motion.Normal, { GroupTransparency = 0 })
	TweenUtil.play(scale, Theme.Motion.Pop, { Scale = full })
	-- A burst of confetti behind the card.
	for i = 1, SPARKS do
		local angle = i / SPARKS * 2 * math.pi
		local bit: Frame = Components.make("Frame", {
			BackgroundColor3 = if i % 3 == 0 then Colors.Accent elseif i % 3 == 1 then Colors.Xp else Colors.Success,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(12, 8),
			Rotation = math.random(0, 180),
			Position = UDim2.fromScale(0.5, 0.3),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 0,
			Parent = screen,
		})
		local reach = math.random(200, 330) * full
		local fly = TweenUtil.play(bit, TweenInfo.new(1.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, math.cos(angle) * reach, 0.3, math.sin(angle) * reach * 0.6),
			Rotation = math.random(180, 540),
			BackgroundTransparency = 1,
		})
		fly.Completed:Once(function()
			bit:Destroy()
		end)
	end
	task.delay(SHOW_SECONDS, function()
		local out = TweenUtil.play(card, Theme.Motion.Slow, { GroupTransparency = 1 })
		out.Completed:Once(function()
			card:Destroy()
		end)
	end)
end

function LevelUpController.init()
	screen = UIController.newScreen("PCFlipLevelUp", 30)
	Net.event("LevelUp").OnClientEvent:Connect(function(level: unknown, tier: unknown)
		if type(level) == "number" then
			show(level, if type(tier) == "number" then tier else nil)
		end
	end)
end

return LevelUpController

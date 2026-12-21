--!strict
-- Loading screen shown from the first frame until the player's data is
-- loaded and their character stands on their plot. Fades out smoothly.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.UI.Components)

local LoadingController = {}

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local group: CanvasGroup? = nil
local barTween: Tween? = nil
local shownAt = 0

function LoadingController.show()
	shownAt = os.clock()
	local screen = Instance.new("ScreenGui")
	screen.Name = "PCFlipLoading"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 1000
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local canvas: CanvasGroup = Components.make("CanvasGroup", {
		Name = "Fade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Ink,
		BorderSizePixel = 0,
		Parent = screen,
	})

	local center: Frame = Components.make("Frame", {
		Name = "Center",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(520, 260),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = canvas,
	}, { Components.make("UIAspectRatioConstraint", { AspectRatio = 2 }) })

	Components.label({
		text = "BUILD A PC",
		size = UDim2.new(1, 0, 0, 72),
		font = Theme.Fonts.Heavy,
		textSize = 64,
		alignX = Enum.TextXAlignment.Center,
		color = Theme.Colors.Accent,
	}).Parent = center
	Components.label({
		text = "EMPIRE",
		size = UDim2.new(1, 0, 0, 30),
		position = UDim2.fromOffset(0, 70),
		font = Theme.Fonts.Bold,
		textSize = Theme.TextSize.Title,
		alignX = Enum.TextXAlignment.Center,
		color = Theme.Colors.TextDim,
	}).Parent = center

	local track: Frame = Components.make("Frame", {
		Name = "Track",
		BackgroundColor3 = Theme.Colors.InkSoft,
		Size = UDim2.new(0.8, 0, 0, 8),
		Position = UDim2.new(0.5, 0, 0, 140),
		AnchorPoint = Vector2.new(0.5, 0),
		ClipsDescendants = true,
		Parent = center,
	}, { Components.corner(Theme.Radius.Pill) })
	local bar: Frame = Components.make("Frame", {
		Name = "Bar",
		BackgroundColor3 = Theme.Colors.Accent,
		Size = UDim2.fromScale(0.3, 1),
		Position = UDim2.fromScale(-0.3, 0),
		Parent = track,
	}, { Components.corner(Theme.Radius.Pill) })
	barTween = TweenUtil.play(
		bar,
		TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1),
		{ Position = UDim2.fromScale(1, 0) }
	)

	local tips = Config.UI.LoadingTips
	Components.label({
		text = "Tip: " .. tips[math.random(1, #tips)],
		size = UDim2.new(1, 0, 0, 28),
		position = UDim2.fromOffset(0, 170),
		textSize = Theme.TextSize.Body,
		alignX = Enum.TextXAlignment.Center,
		color = Theme.Colors.TextDim,
	}).Parent = center

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
	group = canvas
end

-- Waits until the character is in the world on the player's plot (or a
-- timeout), so the fade-out reveals the bedroom rather than the default spawn.
local function waitForSpawn(deadline: number)
	local character: Model? = player.Character
	if not character then
		local thread = coroutine.running()
		local done = false
		local connection: RBXScriptConnection
		local function finish(spawned: Model?)
			if not done then
				done = true
				connection:Disconnect()
				task.spawn(thread, spawned)
			end
		end
		connection = player.CharacterAdded:Connect(finish)
		task.delay(math.max(0, deadline - os.clock()), finish, nil)
		character = coroutine.yield() :: Model?
	end
	if character then
		character:WaitForChild("HumanoidRootPart", math.max(0, deadline - os.clock()))
	end
	-- PlotService moves the character one frame after it spawns.
	task.wait(0.2)
end

-- Fades the loading screen out once the minimum time has passed.
function LoadingController.finish()
	local screen = gui
	local canvas = group
	if not screen or not canvas then
		return
	end
	gui = nil
	group = nil

	waitForSpawn(os.clock() + Config.UI.LoadingMaxSeconds)
	local remaining = Config.UI.LoadingMinSeconds - (os.clock() - shownAt)
	if remaining > 0 then
		task.wait(remaining)
	end

	local tween = TweenUtil.play(canvas, Theme.Motion.FadeOut, { GroupTransparency = 1 })
	tween.Completed:Once(function()
		if barTween then
			barTween:Cancel()
			barTween = nil
		end
		screen:Destroy()
	end)
end

return LoadingController

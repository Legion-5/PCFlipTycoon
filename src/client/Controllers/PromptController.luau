--!strict
-- Our own look for every ProximityPrompt (GDD 8, screen 9 "Prompt card"), in
-- the HUD style from Theme: a dark pill with a key cap and the action text.
--
-- Every prompt in the world is switched to Style = Custom on this client, and
-- ProximityPromptService.PromptShown / PromptHidden draw and remove our card.
-- Several prompts on the same object (a box on the bench: Open + Pick up)
-- stack in one card list. The key cap follows the input type: the keyboard
-- key, the gamepad button image, or "TAP" on touch (tap or click the card).
-- Hold prompts fill the card with a progress bar.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local IconConfig = require(Shared.IconConfig)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.UI.Components)
local UIController = require(script.Parent.UIController)

local PromptController = {}

local Colors = Theme.Colors
local make = Components.make
local player = Players.LocalPlayer

local CARD_W = 250
local CARD_H = 60
local KEY_SIZE = 44
local GAP = 6
local STUDS_UP = 1.2 -- above the prompt's part

type Card = {
	prompt: ProximityPrompt,
	frame: TextButton,
	group: CanvasGroup,
	scale: UIScale,
	fill: Frame,
	trove: Trove.Trove,
	order: number,
}

type Stack = {
	gui: BillboardGui,
	list: Frame,
	uiScale: UIScale,
	cards: { Card },
}

local stacks: { [Instance]: Stack } = {}
local cards: { [ProximityPrompt]: Card } = {}
local orderCounter = 0
local screenFolder: Folder

local function adorneeOf(prompt: ProximityPrompt): Instance?
	local parent = prompt.Parent
	if parent and (parent:IsA("BasePart") or parent:IsA("Attachment") or parent:IsA("Model")) then
		return parent
	end
	return nil
end

local function layoutStack(stack: Stack)
	local count = #stack.cards
	local scale = UIController.getScale()
	stack.uiScale.Scale = scale
	stack.gui.Size = UDim2.fromOffset(CARD_W * scale, (count * CARD_H + math.max(0, count - 1) * GAP) * scale)
end

local function getStack(adornee: Instance): Stack
	local existing = stacks[adornee]
	if existing then
		return existing
	end
	local gui: BillboardGui = make("BillboardGui", {
		Name = "Prompt_" .. adornee.Name,
		Adornee = adornee,
		AlwaysOnTop = true,
		LightInfluence = 0,
		StudsOffsetWorldSpace = Vector3.new(0, STUDS_UP, 0),
		ResetOnSpawn = false,
		ClipsDescendants = false,
		Active = true,
		Parent = screenFolder,
	})
	local list: Frame = make("Frame", {
		Name = "List",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(CARD_W, CARD_H),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = gui,
	}, { Components.list(Enum.FillDirection.Vertical, GAP, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top) })
	local uiScale: UIScale = make("UIScale", { Parent = list })
	local stack: Stack = { gui = gui, list = list, uiScale = uiScale, cards = {} }
	stacks[adornee] = stack
	return stack
end

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): (string?, string?)
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		local image = UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode)
		if image and image ~= "" then
			return nil, image
		end
		return UserInputService:GetStringForKeyCode(prompt.GamepadKeyCode), nil
	elseif inputType == Enum.ProximityPromptInputType.Touch then
		local tap = IconConfig.hud("Tap")
		return if tap then nil else "TAP", tap
	end
	local text = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
	if text == "" then
		text = prompt.KeyboardKeyCode.Name
	end
	return text, nil
end

local function removeCard(prompt: ProximityPrompt)
	local card = cards[prompt]
	if not card then
		return
	end
	cards[prompt] = nil
	card.trove:Clean() -- connections only; the frame fades out below
	local frame = card.frame
	TweenUtil.play(card.scale, Theme.Motion.Fast, { Scale = 0.85 })
	local fade = TweenUtil.play(card.group, Theme.Motion.Fast, { GroupTransparency = 1 })
	fade.Completed:Once(function()
		frame:Destroy()
		for target, stack in stacks do
			local index = table.find(stack.cards, card)
			if index then
				table.remove(stack.cards, index)
				if #stack.cards == 0 then
					stack.gui:Destroy()
					stacks[target] = nil
				else
					layoutStack(stack)
				end
				break
			end
		end
	end)
end

local function addCard(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	if cards[prompt] then
		removeCard(prompt)
	end
	local adornee = adorneeOf(prompt)
	if not adornee then
		return
	end
	local stack = getStack(adornee)
	local trove = Trove.new()
	orderCounter += 1

	-- A TextButton (tap / click target) holding a CanvasGroup (fades as one).
	local button: TextButton = make("TextButton", {
		Name = prompt.Name,
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(CARD_W, CARD_H),
		-- The main action (E / gamepad X) goes on top of a stack.
		LayoutOrder = (if prompt.KeyboardKeyCode == Enum.KeyCode.E then 0 else 1000) + orderCounter,
		Selectable = false,
	})
	local group: CanvasGroup = make("CanvasGroup", {
		Name = "Card",
		BackgroundColor3 = Colors.Ink,
		BackgroundTransparency = Theme.PanelTransparency,
		Size = UDim2.fromScale(1, 1),
		GroupTransparency = 1,
		Parent = button,
	}, { Components.corner(Theme.Radius.Pill), Components.stroke() })
	local scale: UIScale = make("UIScale", { Scale = 0.8, Parent = button })

	-- Hold progress fill (behind the content)
	local fill: Frame = make("Frame", {
		Name = "Fill",
		BackgroundColor3 = Colors.Accent,
		BackgroundTransparency = 0.65,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		Parent = group,
	})

	-- Key cap
	local key: Frame = make("Frame", {
		Name = "Key",
		BackgroundColor3 = Colors.Accent,
		Size = UDim2.fromOffset(KEY_SIZE, KEY_SIZE),
		Position = UDim2.new(0, 8, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = group,
	}, { Components.corner(Theme.Radius.Medium) })
	local text, image = keyText(prompt, inputType)
	if image then
		make("ImageLabel", {
			BackgroundTransparency = 1,
			Image = image,
			Size = UDim2.fromScale(0.8, 0.8),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Parent = key,
		})
	else
		local label = Components.label({
			text = text or "?",
			size = UDim2.fromScale(1, 1),
			font = Theme.Fonts.Heavy,
			textSize = if text and #text > 1 then Theme.TextSize.Small else Theme.TextSize.Label,
			color = Colors.AccentText,
			alignX = Enum.TextXAlignment.Center,
		})
		label.TextTruncate = Enum.TextTruncate.None
		label.Parent = key
	end

	-- Texts
	local hasObject = prompt.ObjectText ~= ""
	local action = Components.label({
		name = "Action",
		text = prompt.ActionText,
		size = UDim2.new(1, -(KEY_SIZE + 26), 0, 26),
		position = UDim2.new(0, KEY_SIZE + 18, if hasObject then 0 else 0.5, if hasObject then 6 else -13),
		font = Theme.Fonts.Bold,
		textSize = Theme.TextSize.Label,
	})
	action.Parent = group
	local object = Components.label({
		name = "Object",
		text = prompt.ObjectText,
		size = UDim2.new(1, -(KEY_SIZE + 26), 0, 20),
		position = UDim2.fromOffset(KEY_SIZE + 18, 33),
		textSize = Theme.TextSize.Small,
		color = Colors.TextDim,
	})
	object.Visible = hasObject
	object.Parent = group

	trove:Connect(prompt:GetPropertyChangedSignal("ActionText"), function()
		action.Text = prompt.ActionText
	end)
	trove:Connect(prompt:GetPropertyChangedSignal("ObjectText"), function()
		object.Text = prompt.ObjectText
	end)

	-- Hold progress
	local fillTween: Tween? = nil
	trove:Connect(prompt.PromptButtonHoldBegan, function()
		if prompt.HoldDuration > 0 then
			fill.Size = UDim2.fromScale(0, 1)
			fillTween = TweenUtil.play(fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
		end
		TweenUtil.play(scale, Theme.Motion.Fast, { Scale = 0.95 })
	end)
	trove:Connect(prompt.PromptButtonHoldEnded, function()
		if fillTween then
			fillTween:Cancel()
			fillTween = nil
		end
		TweenUtil.play(fill, Theme.Motion.Fast, { Size = UDim2.fromScale(0, 1) })
		TweenUtil.play(scale, Theme.Motion.Pop, { Scale = 1 })
	end)
	trove:Connect(prompt.Triggered, function()
		-- A quick "pressed" flash on the key cap.
		key.BackgroundColor3 = Colors.Text
		TweenUtil.play(key, Theme.Motion.Normal, { BackgroundColor3 = Colors.Accent })
		local bump = TweenUtil.play(scale, Theme.Motion.Fast, { Scale = 1.08 })
		bump.Completed:Once(function()
			TweenUtil.play(scale, Theme.Motion.Pop, { Scale = 1 })
		end)
	end)

	-- Tap or click the card to use it (touch has no key to press).
	if prompt.ClickablePrompt then
		trove:Connect(button.InputBegan, function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldBegin()
			end
		end)
		trove:Connect(button.InputEnded, function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldEnd()
			end
		end)
		trove:Connect(button.MouseEnter, function()
			TweenUtil.play(group, Theme.Motion.Fast, { BackgroundColor3 = Colors.InkHover })
		end)
		trove:Connect(button.MouseLeave, function()
			TweenUtil.play(group, Theme.Motion.Fast, { BackgroundColor3 = Colors.Ink })
		end)
	end

	local card: Card = { prompt = prompt, frame = button, group = group, scale = scale, fill = fill, trove = trove, order = orderCounter }
	cards[prompt] = card
	table.insert(stack.cards, card)
	button.Parent = stack.list
	layoutStack(stack)

	-- Appear: pop up and fade in.
	TweenUtil.play(group, Theme.Motion.Normal, { GroupTransparency = 0 })
	TweenUtil.play(scale, Theme.Motion.Pop, { Scale = 1 })
end

local function makeCustom(instance: Instance)
	if instance:IsA("ProximityPrompt") then
		instance.Style = Enum.ProximityPromptStyle.Custom
	end
end

function PromptController.init()
	screenFolder = make("Folder", { Name = "PCFlipPrompts" })
	-- BillboardGuis in PlayerGui draw for this player only and survive respawns.
	screenFolder.Parent = player:WaitForChild("PlayerGui")

	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
		if prompt.Style == Enum.ProximityPromptStyle.Custom then
			addCard(prompt, inputType)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(removeCard)
	UIController.ScaleChanged:Connect(function()
		for _, stack in stacks do
			layoutStack(stack)
		end
	end)

	Workspace.DescendantAdded:Connect(makeCustom)
	for _, descendant in Workspace:GetDescendants() do
		makeCustom(descendant)
	end
end

return PromptController

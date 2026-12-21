--!strict
-- The Store: the game passes, opened from the HUD's left rail. It never opens
-- by itself. Roblox handles the purchase; the server says what's owned through
-- player attributes (shared/Passes).

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local IconConfig = require(Shared.IconConfig)
local Passes = require(Shared.Passes)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.UI.Components)
local UIController = require(script.Parent.UIController)
local InputController = require(script.Parent.InputController)
local SoundController = require(script.Parent.SoundController)
local HudController = require(script.Parent.HudController)
local ToastController = require(script.Parent.ToastController)

local StoreController = {}

local M = Config.Monetisation
local Colors = Theme.Colors
local make = Components.make
local player = Players.LocalPlayer

local WIDTH = 560
-- Compact enough for a phone in landscape (about 410 design units high).
local HEADER_H = 68
local CARD_H = 86
local CARD_GAP = 8
local FOOTER_H = 28
local BUTTON_W = 132
local ROBUX = utf8.char(0xE002) -- the Robux sign in Roblox's fonts

type Card = { button: TextButton, price: number?, forSale: boolean }

local screen: ScreenGui
local dim: TextButton
local panel: CanvasGroup
local panelScale: UIScale
local cards: { [string]: Card } = {}
local isOpen = false
local pricesLoaded = false
local popMenu: (() -> ())? = nil

local function refreshCard(key: string)
	local pass = M.Passes[key]
	local card = cards[key]
	local owned = Passes.owns(player, key)
	local canBuy = not owned and pass.Id ~= 0 and card.forSale
	card.button.Text = if owned
		then "Owned"
		elseif pass.Id == 0 or not card.forSale then "Soon"
		else `{ROBUX} {card.price or pass.Price}`
	card.button.Interactable = canBuy
	card.button.BackgroundColor3 = if owned then Colors.Success elseif canBuy then Colors.Accent else Colors.InkSoft
	card.button.TextColor3 = if owned then Colors.Text elseif canBuy then Colors.AccentText else Colors.TextDim
end

-- Prices can differ per player, so they're asked on the client.
local function loadPrices()
	if pricesLoaded then
		return
	end
	pricesLoaded = true
	for key, pass in M.Passes do
		if pass.Id ~= 0 then
			task.spawn(function()
				local ok, info = pcall(function(): any
					return MarketplaceService:GetProductInfo(pass.Id, Enum.InfoType.GamePass)
				end)
				if not ok or type(info) ~= "table" then
					pricesLoaded = false -- keep the default price and try again next time
					return
				end
				cards[key].forSale = info.IsForSale ~= false
				if type(info.PriceInRobux) == "number" then
					cards[key].price = info.PriceInRobux
				end
				refreshCard(key)
			end)
		end
	end
end

local function buy(key: string)
	local pass = M.Passes[key]
	if pass.Id == 0 or Passes.owns(player, key) then
		return
	end
	local ok = pcall(function()
		MarketplaceService:PromptGamePassPurchase(player, pass.Id)
	end)
	if not ok then
		ToastController.show("The shop isn't answering. Try again in a moment.", "Warning")
	end
end

function StoreController.close()
	if not isOpen then
		return
	end
	isOpen = false
	if popMenu then
		popMenu()
		popMenu = nil
	end
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(screen) then
		GuiService.SelectedObject = nil
	end
	SoundController.playUi("Close")
	TweenUtil.play(dim, Theme.Motion.Normal, { BackgroundTransparency = 1 })
	TweenUtil.play(panelScale, Theme.Motion.Normal, { Scale = UIController.getScale() * 0.92 })
	local fade = TweenUtil.play(panel, Theme.Motion.Normal, { GroupTransparency = 1 })
	fade.Completed:Once(function()
		if not isOpen then
			screen.Enabled = false
		end
	end)
end

function StoreController.open()
	if isOpen then
		return
	end
	isOpen = true
	loadPrices()
	screen.Enabled = true
	dim.BackgroundTransparency = 1
	panel.GroupTransparency = 1
	panelScale.Scale = UIController.getScale() * 0.92
	SoundController.playUi("Open")
	TweenUtil.play(dim, Theme.Motion.Normal, { BackgroundTransparency = 0.45 })
	TweenUtil.play(panel, Theme.Motion.Normal, { GroupTransparency = 0 })
	TweenUtil.play(panelScale, Theme.Motion.Pop, { Scale = UIController.getScale() })
	popMenu = InputController.pushMenu(StoreController.close)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = cards[M.Order[1]].button
	end
end

function StoreController.toggle()
	if isOpen then
		StoreController.close()
	else
		StoreController.open()
	end
end

local function makeCard(key: string, index: number)
	local pass = M.Passes[key]
	local frame: Frame = make("Frame", {
		Name = key,
		BackgroundColor3 = Colors.InkSoft,
		Size = UDim2.new(1, -40, 0, CARD_H),
		Position = UDim2.fromOffset(20, HEADER_H + (index - 1) * (CARD_H + CARD_GAP)),
		Parent = panel,
	}, { Components.corner(Theme.Radius.Medium) })
	local image = IconConfig.hud(pass.Icon)
	if image then
		make("ImageLabel", {
			Name = "Icon",
			BackgroundTransparency = 1,
			Image = image,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(56, 56),
			Position = UDim2.new(0, 18, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			Parent = frame,
		})
	end
	Components.label({
		name = "Title",
		text = pass.Name,
		size = UDim2.new(1, -(92 + BUTTON_W + 28), 0, 28),
		position = UDim2.fromOffset(92, 9),
		font = Theme.Fonts.Heavy,
		textSize = Theme.TextSize.Label,
	}).Parent = frame
	local description = Components.label({
		name = "Description",
		text = pass.Description,
		size = UDim2.new(1, -(92 + BUTTON_W + 28), 0, 40),
		position = UDim2.fromOffset(92, 37),
		textSize = Theme.TextSize.Small,
		color = Colors.TextDim,
	})
	description.TextWrapped = true
	description.TextYAlignment = Enum.TextYAlignment.Top
	description.Parent = frame
	local button = Components.button({
		name = "Buy",
		text = "",
		size = UDim2.fromOffset(BUTTON_W, Theme.TouchTarget),
		position = UDim2.new(1, -14, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		style = "Primary",
		onActivated = function()
			buy(key)
		end,
	})
	button.Parent = frame
	cards[key] = { button = button, price = nil, forSale = true }
	refreshCard(key)
	player:GetAttributeChangedSignal(Passes.attribute(key)):Connect(function()
		refreshCard(key)
	end)
end

function StoreController.init()
	screen = UIController.newScreen("PCFlipStore", 50, true)
	screen.Enabled = false
	dim = make("TextButton", {
		Name = "Dim",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Selectable = false,
		Parent = screen,
	})
	dim.Activated:Connect(StoreController.close)
	panel = make("CanvasGroup", {
		Name = "Panel",
		BackgroundColor3 = Colors.Ink,
		Size = UDim2.fromOffset(WIDTH, HEADER_H + #M.Order * (CARD_H + CARD_GAP) + FOOTER_H),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Active = true, -- stops clicks on the panel falling through to the dim layer
		Parent = screen,
	}, { Components.corner(Theme.Radius.Large), Components.stroke() })
	panelScale = UIController.scaled(panel)
	Components.label({
		text = "Store",
		size = UDim2.new(1, -100, 0, 40),
		position = UDim2.fromOffset(24, 14),
		font = Theme.Fonts.Heavy,
		textSize = Theme.TextSize.Title,
	}).Parent = panel
	local close = Components.button({
		name = "Close",
		text = "X",
		size = UDim2.fromOffset(Theme.TouchTarget, Theme.TouchTarget),
		position = UDim2.new(1, -14, 0, 6),
		anchor = Vector2.new(1, 0),
		style = "Ghost",
		textSize = Theme.TextSize.Label,
		onActivated = StoreController.close,
	})
	local closeIcon = IconConfig.hud("Close")
	if closeIcon then
		close.Text = ""
		close.BackgroundTransparency = 1
		make("ImageLabel", {
			Name = "Icon",
			BackgroundTransparency = 1,
			Image = closeIcon,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(0.8, 0.8),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Parent = close,
		})
	end
	close.Parent = panel
	for i, key in M.Order do
		makeCard(key, i)
	end
	Components.label({
		text = "Yours for good, in every server.",
		size = UDim2.new(1, -48, 0, 22),
		position = UDim2.new(0, 24, 1, -27),
		textSize = Theme.TextSize.Small,
		color = Colors.TextDim,
	}).Parent = panel

	-- The button waits until the tutorial is over, and until there's something
	-- to buy (Studio always shows it).
	local button = HudController.addMenuButton("Store", "Store", "$", 50, StoreController.toggle)
	local function refreshButton()
		local done = player:GetAttribute("TutorialStep") == Config.Tutorial.Done
		button.Visible = done and (Passes.anyForSale() or RunService:IsStudio())
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(refreshButton)
	refreshButton()
end

return StoreController

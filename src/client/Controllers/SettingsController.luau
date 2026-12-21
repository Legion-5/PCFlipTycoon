--!strict
-- Settings panel: music volume, sound-effects volume and UI scale.
-- Opens from the HUD gear; closes with the X, a tap outside, or Back
-- (Backspace / gamepad B). Changes apply instantly and save automatically.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local IconConfig = require(Shared.IconConfig)
local Format = require(Shared.Util.Format)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.UI.Components)
local UIController = require(script.Parent.UIController)
local InputController = require(script.Parent.InputController)
local SoundController = require(script.Parent.SoundController)
local ClientState = require(script.Parent.ClientState)

local SettingsController = {}

local screen: ScreenGui
local dim: TextButton
local panel: CanvasGroup
local panelScale: UIScale
local sliders: { Components.Slider } = {}
local isOpen = false
local popMenu: (() -> ())? = nil

local PANEL_SIZE = Vector2.new(500, 440)

local function updateSetting(field: string, value: number)
	local s = table.clone(ClientState.settings) :: any
	s[field] = value
	ClientState.setSettings(s)
end

function SettingsController.close()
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

function SettingsController.open()
	if isOpen then
		return
	end
	isOpen = true
	local s = ClientState.settings
	sliders[1].setValue(s.musicVolume, true)
	sliders[2].setValue(s.sfxVolume, true)
	sliders[3].setValue(s.uiScale, true)

	screen.Enabled = true
	dim.BackgroundTransparency = 1
	panel.GroupTransparency = 1
	panelScale.Scale = UIController.getScale() * 0.92
	SoundController.playUi("Open")
	TweenUtil.play(dim, Theme.Motion.Normal, { BackgroundTransparency = 0.45 })
	TweenUtil.play(panel, Theme.Motion.Normal, { GroupTransparency = 0 })
	TweenUtil.play(panelScale, Theme.Motion.Pop, { Scale = UIController.getScale() })

	popMenu = InputController.pushMenu(SettingsController.close)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = sliders[1].minusButton
	end
end

function SettingsController.toggle()
	if isOpen then
		SettingsController.close()
	else
		SettingsController.open()
	end
end

function SettingsController.init()
	screen = UIController.newScreen("PCFlipSettings", 50, true)
	screen.Enabled = false

	dim = Components.make("TextButton", {
		Name = "Dim",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Selectable = false,
		Parent = screen,
	})
	dim.Activated:Connect(SettingsController.close)

	panel = Components.make("CanvasGroup", {
		Name = "Panel",
		BackgroundColor3 = Theme.Colors.Ink,
		Size = UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Active = true, -- stops clicks on the panel falling through to the dim layer
		Parent = screen,
	}, { Components.corner(Theme.Radius.Large), Components.stroke() })
	panelScale = UIController.scaled(panel)

	Components.label({
		text = "Settings",
		size = UDim2.new(1, -100, 0, 40),
		position = UDim2.fromOffset(24, 18),
		font = Theme.Fonts.Heavy,
		textSize = Theme.TextSize.Title,
	}).Parent = panel
	local close = Components.button({
		name = "Close",
		text = "X", -- Builder Sans has no ✕ glyph
		size = UDim2.fromOffset(Theme.TouchTarget, Theme.TouchTarget),
		position = UDim2.new(1, -14, 0, 12),
		anchor = Vector2.new(1, 0),
		style = "Ghost",
		textSize = Theme.TextSize.Label,
		onActivated = SettingsController.close,
	})
	local closeIcon = IconConfig.hud("Close")
	if closeIcon then
		close.Text = ""
		close.BackgroundTransparency = 1
		Components.make("ImageLabel", {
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

	local body: Frame = Components.make("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -48, 1, -110),
		Position = UDim2.fromOffset(24, 78),
		Parent = panel,
	}, { Components.list(Enum.FillDirection.Vertical, Theme.Spacing.L, nil, Enum.VerticalAlignment.Top) })

	local percent = function(v: number): string
		return Format.percent(v)
	end
	local step = Config.UI.SliderStep
	local defaults = ClientState.settings

	local music = Components.slider({
		label = "Music",
		min = 0,
		max = 1,
		step = step,
		value = defaults.musicVolume,
		format = percent,
		layoutOrder = 1,
		onChanged = function(v: number)
			updateSetting("musicVolume", v)
		end,
	})
	local sfx = Components.slider({
		label = "Sound effects",
		min = 0,
		max = 1,
		step = step,
		value = defaults.sfxVolume,
		format = percent,
		layoutOrder = 2,
		onChanged = function(v: number)
			updateSetting("sfxVolume", v)
			SoundController.playUi("Click")
		end,
	})
	local uiScale = Components.slider({
		label = "UI scale",
		min = Config.UI.UserScaleMin,
		max = Config.UI.UserScaleMax,
		step = step,
		value = defaults.uiScale,
		format = percent,
		layoutOrder = 3,
		onChanged = function(v: number)
			updateSetting("uiScale", v)
		end,
	})
	sliders = { music, sfx, uiScale }
	for _, slider in sliders do
		slider.frame.Parent = body
	end

	Components.label({
		text = "Changes save automatically.",
		size = UDim2.new(1, -48, 0, 22),
		position = UDim2.new(0, 24, 1, -36),
		textSize = Theme.TextSize.Small,
		color = Theme.Colors.TextDim,
	}).Parent = panel
end

return SettingsController

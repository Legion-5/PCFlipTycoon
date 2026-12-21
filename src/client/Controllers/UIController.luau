--!strict
-- Owns the HUD ScreenGui and UI scaling. Each anchored HUD group gets its own
-- UIScale through UIController.scaled(), so corner-anchored groups stay in
-- their corners when scaled.
--
-- scale = clamp(min(viewport / DesignResolution), MinScale, MaxScale) * user setting
-- On touch the result never drops below TouchMinScale, so buttons stay >= 44 px.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Signal = require(Shared.Util.Signal)

local UIController = {}

UIController.ScaleChanged = Signal.new() :: Signal.Signal<number>

local player = Players.LocalPlayer
local hud: ScreenGui
local scales: { UIScale } = {}
local userScale = Config.UI.DefaultUiScale
local currentScale = 1
local viewportConnection: RBXScriptConnection? = nil

local function computeScale(): number
	local camera = Workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Config.UI.DesignResolution
	local design = Config.UI.DesignResolution
	local base = math.clamp(math.min(viewport.X / design.X, viewport.Y / design.Y), Config.UI.MinScale, Config.UI.MaxScale)
	local scale = base * userScale
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		scale = math.max(scale, Config.UI.TouchMinScale)
	end
	return scale
end

local function apply()
	local scale = computeScale()
	if math.abs(scale - currentScale) < 1e-3 then
		return
	end
	currentScale = scale
	for i = #scales, 1, -1 do
		local uiScale = scales[i]
		if uiScale.Parent then
			uiScale.Scale = scale
		else
			table.remove(scales, i)
		end
	end
	UIController.ScaleChanged:Fire(scale)
end

local function watchCamera()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end
	local camera = Workspace.CurrentCamera
	if camera then
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(apply)
	end
	apply()
end

-- Creates a ScreenGui in PlayerGui that survives respawns.
function UIController.newScreen(name: string, displayOrder: number, ignoreInset: boolean?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = displayOrder
	gui.IgnoreGuiInset = ignoreInset == true
	gui.ScreenInsets = if ignoreInset then Enum.ScreenInsets.None else Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

function UIController.init()
	hud = UIController.newScreen("PCFlipHUD", 10)
	currentScale = computeScale()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(apply)
	watchCamera()
end

function UIController.getHud(): ScreenGui
	return hud
end

function UIController.getScale(): number
	return currentScale
end

-- Adds a UIScale to `gui` that follows the global UI scale.
function UIController.scaled(gui: GuiObject): UIScale
	local uiScale = Instance.new("UIScale")
	uiScale.Scale = currentScale
	uiScale.Parent = gui
	table.insert(scales, uiScale)
	-- Forget it with its panel, so short-lived cards don't pile up here.
	uiScale.Destroying:Once(function()
		local index = table.find(scales, uiScale)
		if index then
			table.remove(scales, index)
		end
	end)
	return uiScale
end

function UIController.setUserScale(scale: number)
	userScale = math.clamp(scale, Config.UI.UserScaleMin, Config.UI.UserScaleMax)
	apply()
end

return UIController

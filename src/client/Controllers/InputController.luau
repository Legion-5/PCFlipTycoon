--!strict
-- Builds the game's InputContexts / InputActions / InputBindings from
-- Config.Input at runtime (Input Action System), and keeps a stack of open
-- menus so the Back action closes the top one.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local InputController = {}

local contexts: { [string]: InputContext } = {}
local actions: { [string]: InputAction } = {}

type MenuEntry = { close: () -> () }
local menuStack: { MenuEntry } = {}

local function addBinding(action: InputAction, name: string, keyCode: Enum.KeyCode)
	local binding = Instance.new("InputBinding")
	binding.Name = name
	binding.KeyCode = keyCode
	binding.Parent = action
end

local function refreshMenuContext()
	local menu = contexts.Menu
	if menu then
		menu.Enabled = #menuStack > 0
	end
end

function InputController.init()
	local folder = Instance.new("Folder")
	folder.Name = "PCFlipInputs"

	for contextName, def in Config.Input.Contexts do
		local context = Instance.new("InputContext")
		context.Name = contextName
		context.Priority = def.Priority
		context.Sink = def.Sink
		context.Enabled = def.EnabledByDefault
		for actionName, binding in def.Actions do
			local action = Instance.new("InputAction")
			action.Name = actionName
			if binding.Keyboard then
				addBinding(action, "Keyboard", binding.Keyboard)
			end
			if binding.Gamepad then
				addBinding(action, "Gamepad", binding.Gamepad)
			end
			action.Parent = context
			actions[contextName .. "." .. actionName] = action
		end
		context.Parent = folder
		contexts[contextName] = context
	end

	folder.Parent = Players.LocalPlayer:WaitForChild("PlayerScripts")

	local back = actions["Menu.Back"]
	if back then
		back.Pressed:Connect(function()
			local top = menuStack[#menuStack]
			if top then
				top.close()
			end
		end)
	end
end

-- Adds the touch binding for an action whose Config entry has Touch = true:
-- pressing `button` drives the action like a key would.
function InputController.bindUiButton(contextName: string, actionName: string, button: GuiButton)
	local action = actions[contextName .. "." .. actionName]
	assert(action, `unknown input action {contextName}.{actionName}`)
	local binding = Instance.new("InputBinding")
	binding.Name = "Touch"
	binding.UIButton = button
	binding.Parent = action
end

function InputController.getAction(contextName: string, actionName: string): InputAction?
	return actions[contextName .. "." .. actionName]
end

function InputController.setContextEnabled(contextName: string, enabled: boolean)
	local context = contexts[contextName]
	if context then
		context.Enabled = enabled
	end
end

-- Register an open menu. Back (Backspace / gamepad B) calls `close` while it is
-- on top. Call the returned function when the menu closes by any route.
function InputController.pushMenu(close: () -> ()): () -> ()
	local entry: MenuEntry = { close = close }
	table.insert(menuStack, entry)
	refreshMenuContext()
	return function()
		local index = table.find(menuStack, entry)
		if index then
			table.remove(menuStack, index)
			refreshMenuContext()
		end
	end
end

return InputController

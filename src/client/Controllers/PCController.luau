--!strict
-- "Use PC" at the bedroom desk (GDD 5.2, 8). The prompt only shows on the
-- player's own plot. Using it: sprint is blocked, movement stops, the camera
-- tweens to the monitor and the desktop opens. Leaving (Shut down, Back /
-- gamepad B, walking away, dying) reverses it all.
--
-- The server doesn't need to know the PC is open: every PC action (buying)
-- checks on the server that the player is standing at their own desk.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local InputController = require(script.Parent.InputController)
local MovementController = require(script.Parent.MovementController)
local SoundController = require(script.Parent.SoundController)
local HudController = require(script.Parent.HudController)
local DesktopController = require(script.Parent.DesktopController)

local PCController = {}

local PROMPT_NAME = "UsePC"
local CAMERA_POINT = "CameraPoint"

local player = Players.LocalPlayer
local isOpen = false
local busy = false -- true while the camera is moving in or out
local openTrove = Trove.new()
local savedCameraCFrame: CFrame? = nil
local savedFieldOfView = 70
local unfreeze: (() -> ())? = nil

-- Prompt visibility ---------------------------------------------------------------

local function plotOf(instance: Instance): Model?
	local plots = Workspace:FindFirstChild(Config.Plots.FolderName)
	local current: Instance? = instance
	while current and current.Parent ~= plots do
		current = current.Parent
	end
	return if current and current:IsA("Model") then current else nil
end

local function isOwnPrompt(prompt: ProximityPrompt): boolean
	local plot = plotOf(prompt)
	return plot ~= nil and plot:GetAttribute("OwnerUserId") == player.UserId
end

local function refreshPrompt(prompt: ProximityPrompt)
	prompt.Enabled = isOwnPrompt(prompt) and not isOpen
end

local function refreshAllPrompts()
	local plots = Workspace:FindFirstChild(Config.Plots.FolderName)
	if not plots then
		return
	end
	for _, descendant in plots:GetDescendants() do
		if descendant:IsA("ProximityPrompt") and descendant.Name == PROMPT_NAME then
			refreshPrompt(descendant)
		end
	end
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Open / close ----------------------------------------------------------------------

function PCController.isOpen(): boolean
	return isOpen
end

function PCController.close()
	if not isOpen or busy then
		return
	end
	busy = true
	isOpen = false
	openTrove:Clean() -- Back binding and auto-close watchers (movement comes back below)
	SoundController.play("PC", "PowerButton")
	DesktopController.close(function()
		local camera = Workspace.CurrentCamera
		local function finish()
			if camera then
				camera.CameraType = Enum.CameraType.Custom
				camera.FieldOfView = savedFieldOfView
			end
			if unfreeze then
				unfreeze()
				unfreeze = nil
			end
			GuiService.TouchControlsEnabled = true
			ProximityPromptService.Enabled = true
			HudController.setWorldHudVisible(true)
			busy = false
			refreshAllPrompts()
		end
		local back = savedCameraCFrame
		if camera and back then
			local tween = TweenUtil.play(camera, TweenInfo.new(Config.PC.CameraTweenSeconds, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), { CFrame = back })
			tween.Completed:Once(finish)
		else
			finish()
		end
	end)
end

function PCController.open(prompt: ProximityPrompt)
	if isOpen or busy or not isOwnPrompt(prompt) then
		return
	end
	local camera = Workspace.CurrentCamera
	local anchor = prompt.Parent
	local desk = anchor and anchor.Parent
	local cameraPoint = desk and desk:FindFirstChild(CAMERA_POINT)
	if not camera or not cameraPoint or not cameraPoint:IsA("BasePart") or not rootPart() then
		return
	end
	isOpen = true
	busy = true

	-- Freeze (which blocks sprint) first, so the sprint FOV tween back starts
	-- before ours (MovementController note). Released after the camera is back.
	unfreeze = MovementController.freeze("PC")
	GuiService.TouchControlsEnabled = false
	ProximityPromptService.Enabled = false
	HudController.setWorldHudVisible(false)
	refreshAllPrompts()
	SoundController.play("PC", "PowerButton")

	savedCameraCFrame = camera.CFrame
	savedFieldOfView = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	local tween = TweenUtil.play(camera, TweenInfo.new(Config.PC.CameraTweenSeconds, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {
		CFrame = cameraPoint.CFrame,
		FieldOfView = Config.Movement.BaseFieldOfView,
	})
	tween.Completed:Once(function()
		busy = false
		if not isOpen then
			return
		end
		DesktopController.open(PCController.close)
	end)

	-- Back (Backspace / gamepad B) on an empty desktop closes the PC.
	openTrove:Add(InputController.pushMenu(PCController.close))

	-- Close if the character dies, respawns or is moved away from the desk.
	local root = rootPart()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		openTrove:Connect(humanoid.Died, PCController.close)
	end
	openTrove:Connect(player.CharacterRemoving, PCController.close)
	openTrove:Add(task.spawn(function()
		while true do
			task.wait(0.5)
			local currentRoot = rootPart()
			if not currentRoot or currentRoot ~= root or not anchor or not anchor:IsA("BasePart") or (currentRoot.Position - anchor.Position).Magnitude > Config.PC.AutoCloseDistance then
				task.defer(PCController.close)
				return
			end
		end
	end))
end

function PCController.init()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who == player and prompt.Name == PROMPT_NAME then
			PCController.open(prompt)
		end
	end)

	local function watchPlots(plots: Instance)
		plots.DescendantAdded:Connect(function(descendant: Instance)
			if descendant:IsA("ProximityPrompt") and descendant.Name == PROMPT_NAME then
				refreshPrompt(descendant)
			end
		end)
		for _, plot in plots:GetChildren() do
			plot:GetAttributeChangedSignal("OwnerUserId"):Connect(refreshAllPrompts)
		end
		refreshAllPrompts()
	end
	task.spawn(function()
		local plots = Workspace:WaitForChild(Config.Plots.FolderName, 30)
		if plots then
			watchPlots(plots)
		end
	end)
end

return PCController

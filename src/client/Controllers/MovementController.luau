--!strict
-- Sprinting (unlimited, no stamina).
--   Keyboard: hold Left Shift.        (Gameplay.SprintHold)
--   Gamepad:  click the left stick.   (Gameplay.SprintToggle; ends when you stand still)
--   Touch:    tap the Sprint button.  (Gameplay.SprintToggle via a UIButton binding)
-- Speed and camera FOV tween between walk and sprint.
--
-- "Can sprint" flag: other systems turn sprinting off while they're active.
--   Client: local unblock = MovementController.blockSprint("PC") ... unblock()
--   Server: player:SetAttribute(Config.Movement.ServerBlockAttribute, true)
-- Call blockSprint before taking over the camera, so the FOV tween back to
-- normal starts first and your own camera tween overrides it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.UI.Components)
local InputController = require(script.Parent.InputController)
local UIController = require(script.Parent.UIController)
local SoundController = require(script.Parent.SoundController)

local MovementController = {}

MovementController.SprintChanged = Signal.new() :: Signal.Signal<boolean>

local Movement = Config.Movement
local TouchCfg = Movement.TouchButton
local player = Players.LocalPlayer

local holdAction: InputAction
local toggleAction: InputAction
local humanoid: Humanoid? = nil
local characterTrove = Trove.new()
local blockers: { [string]: number } = {}
local toggleOn = false
local sprinting = false
local idleToken = 0

local touchGui: ScreenGui
local touchButton: TextButton
local touchStroke: UIStroke
local jumpTrove = Trove.new()

local function speedInfo(): TweenInfo
	return TweenInfo.new(Movement.SpeedTweenSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

local function fovInfo(): TweenInfo
	return TweenInfo.new(Movement.FieldOfViewTweenSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
end

function MovementController.canSprint(): boolean
	if next(blockers) ~= nil then
		return false
	end
	if player:GetAttribute(Movement.ServerBlockAttribute) == true then
		return false
	end
	local h = humanoid
	return h ~= nil and h.Health > 0
end

function MovementController.isSprinting(): boolean
	return sprinting
end

local function renderTouchButton()
	if not touchButton then
		return
	end
	local allowed = MovementController.canSprint()
	touchButton.Interactable = allowed
	local fill = if sprinting then Theme.Colors.Accent else Theme.Colors.Ink
	TweenUtil.play(touchButton, Theme.Motion.Fast, {
		BackgroundColor3 = fill,
		BackgroundTransparency = if allowed then Theme.PanelTransparency else 0.5,
		TextColor3 = if sprinting then Theme.Colors.AccentText else Theme.Colors.Text,
		TextTransparency = if allowed then 0 else 0.5,
	})
	touchStroke.Color = if sprinting then Theme.Colors.Accent else Theme.Colors.Line
end

-- Works out whether we should be sprinting now and tweens to it.
local function apply()
	local allowed = MovementController.canSprint()
	if not allowed then
		toggleOn = false
	end
	local want = allowed and (holdAction:GetState() == true or toggleOn)
	if want ~= sprinting then
		sprinting = want
		local h = humanoid
		if h then
			TweenUtil.play(h, speedInfo(), { WalkSpeed = if want then Movement.SprintSpeed else Movement.WalkSpeed })
		end
		local camera = Workspace.CurrentCamera
		if camera and (want or camera.FieldOfView ~= Movement.BaseFieldOfView) then
			local target = Movement.BaseFieldOfView + (if want then Movement.SprintFieldOfViewBoost else 0)
			TweenUtil.play(camera, fovInfo(), { FieldOfView = target })
		end
		MovementController.SprintChanged:Fire(want)
	end
	renderTouchButton()
end

-- Turns sprinting off and keeps it off until the returned function is called.
-- Several systems can block at once; sprint comes back when all have unblocked.
function MovementController.blockSprint(reason: string): () -> ()
	blockers[reason] = (blockers[reason] or 0) + 1
	apply()
	local released = false
	return function()
		if released then
			return
		end
		released = true
		local count = (blockers[reason] or 1) - 1
		blockers[reason] = if count > 0 then count else nil
		apply()
	end
end

local function onToggle()
	if not MovementController.canSprint() then
		return
	end
	toggleOn = not toggleOn
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		SoundController.playUi("Click")
	end
	apply()
end

-- Gamepad toggle ends after the player stands still for a moment.
local function onMoveDirectionChanged()
	local h = humanoid
	if not h or not toggleOn or UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
		return
	end
	if h.MoveDirection.Magnitude > 0 then
		idleToken += 1
		return
	end
	idleToken += 1
	local token = idleToken
	task.delay(Movement.GamepadIdleStopSeconds, function()
		local current = humanoid
		if token == idleToken and toggleOn and current and current.MoveDirection.Magnitude == 0 then
			toggleOn = false
			apply()
		end
	end)
end

local function onCharacterAdded(character: Model)
	characterTrove:Clean()
	sprinting = false
	toggleOn = false
	local h = character:WaitForChild("Humanoid", 10)
	if not h or not h:IsA("Humanoid") or character.Parent == nil then
		return
	end
	humanoid = h
	h.WalkSpeed = Movement.WalkSpeed
	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = Movement.BaseFieldOfView
	end
	characterTrove:Connect(h.Died, function()
		toggleOn = false
		apply()
	end)
	characterTrove:Connect(h:GetPropertyChangedSignal("MoveDirection"), onMoveDirectionChanged)
	characterTrove:Add(function()
		if humanoid == h then
			humanoid = nil
		end
	end)
	apply()
end

-- Touch button ---------------------------------------------------------------

local function findJumpButton(): GuiObject?
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local gui = playerGui and playerGui:FindFirstChild("TouchGui")
	local frame = gui and gui:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	return if jump and jump:IsA("GuiObject") then jump else nil
end

-- Puts our button centred just above Roblox's jump button (or where Roblox
-- would put it, if it isn't there).
local function layoutTouchButton()
	if not touchButton then
		return
	end
	local origin = touchGui.AbsolutePosition
	local jumpPos: Vector2
	local jumpSize: number
	local jump = findJumpButton()
	if jump and jump.Visible and jump.AbsoluteSize.X > 0 then
		jumpPos = jump.AbsolutePosition - origin
		jumpSize = jump.AbsoluteSize.X
	else
		local screen = touchGui.AbsoluteSize
		local small = math.min(screen.X, screen.Y) <= TouchCfg.SmallScreenMaxAxis
		jumpSize = if small then TouchCfg.SmallJumpSize else TouchCfg.LargeJumpSize
		local offset = if small then TouchCfg.SmallJumpOffset else TouchCfg.LargeJumpOffset
		jumpPos = Vector2.new(screen.X + offset.X, screen.Y + offset.Y)
	end
	local size = math.max(TouchCfg.MinSize, math.floor(jumpSize * TouchCfg.SizeRatio + 0.5))
	touchButton.Size = UDim2.fromOffset(size, size)
	touchButton.Position = UDim2.fromOffset(
		math.floor(jumpPos.X + jumpSize / 2 + 0.5),
		math.floor(jumpPos.Y - TouchCfg.Gap + 0.5)
	)
end

local function watchJumpButton()
	jumpTrove:Clean()
	local jump = findJumpButton()
	if jump then
		jumpTrove:Connect(jump:GetPropertyChangedSignal("AbsolutePosition"), layoutTouchButton)
		jumpTrove:Connect(jump:GetPropertyChangedSignal("AbsoluteSize"), layoutTouchButton)
		jumpTrove:Connect(jump:GetPropertyChangedSignal("Visible"), layoutTouchButton)
	end
	layoutTouchButton()
end

local function refreshTouchVisibility()
	local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	touchGui.Enabled = isTouch
	if isTouch then
		watchJumpButton()
	end
end

local function buildTouchButton()
	touchGui = UIController.newScreen("PCFlipTouch", 5)
	touchGui.ScreenInsets = Enum.ScreenInsets.None

	touchButton = Components.make("TextButton", {
		Name = "Sprint",
		AnchorPoint = Vector2.new(0.5, 1),
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Colors.Ink,
		BackgroundTransparency = Theme.PanelTransparency,
		Text = "SPRINT",
		FontFace = Theme.Fonts.Heavy,
		TextScaled = true,
		TextColor3 = Theme.Colors.Text,
		Selectable = false,
		Parent = touchGui,
	}, {
		Components.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Components.make("UIPadding", {
			PaddingLeft = UDim.new(0.14, 0),
			PaddingRight = UDim.new(0.14, 0),
			PaddingTop = UDim.new(0.3, 0),
			PaddingBottom = UDim.new(0.3, 0),
		}),
		Components.make("UITextSizeConstraint", { MaxTextSize = 18 }),
	})
	touchStroke = Components.stroke(Theme.Colors.Line, 2)
	touchStroke.Parent = touchButton
	local pressScale: UIScale = Components.make("UIScale", { Parent = touchButton })
	touchButton.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			TweenUtil.play(pressScale, Theme.Motion.Fast, { Scale = 0.9 })
		end
	end)
	touchButton.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			TweenUtil.play(pressScale, Theme.Motion.Pop, { Scale = 1 })
		end
	end)

	InputController.bindUiButton("Gameplay", "SprintToggle", touchButton)

	local playerGui = player:WaitForChild("PlayerGui")
	playerGui.DescendantAdded:Connect(function(descendant: Instance)
		if descendant.Name == "JumpButton" and touchGui.Enabled then
			task.defer(watchJumpButton)
		end
	end)
	touchGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutTouchButton)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshTouchVisibility)
	refreshTouchVisibility()
end

function MovementController.init()
	local hold = InputController.getAction("Gameplay", "SprintHold")
	local toggle = InputController.getAction("Gameplay", "SprintToggle")
	assert(hold and toggle, "Gameplay sprint actions missing from Config.Input")
	holdAction = hold
	toggleAction = toggle
	buildTouchButton()
end

function MovementController.start()
	holdAction.StateChanged:Connect(apply)
	toggleAction.Pressed:Connect(onToggle)
	player:GetAttributeChangedSignal(Movement.ServerBlockAttribute):Connect(apply)
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

return MovementController

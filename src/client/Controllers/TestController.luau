--!strict
-- The test monitor (GDD 5.5, 8: screen 19). BuildController opens it when the
-- player presses Power On. The server replies with a plan of what the PC does
-- (never why) and says when the test is over; this plays the boot log, beeps,
-- benchmark counter and any artifacts in between.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local PartCatalog = require(Shared.PartCatalog)
local PostTest = require(Shared.PostTest)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local UI = script.Parent.Parent.UI
local Components = require(UI.Components)
local Retro = require(UI.Retro)
local UIController = require(script.Parent.UIController)
local InputController = require(script.Parent.InputController)
local AnimationController = require(script.Parent.AnimationController)
local SoundController = require(script.Parent.SoundController)
local EffectsController = require(script.Parent.EffectsController)

local TestController = {}

local T = Config.Testing
local R = Theme.Retro
local Colors = Theme.Colors
local make = Components.make

local MONITOR = Vector2.new(560, 424)
local FOOTER_H = 120
local BUTTON_H = 56

local screen: ScreenGui
local monitor: Frame
local log: TextLabel
local desktop: Frame
local scoreText: TextLabel
local scoreLabel: TextLabel
local bar: Frame
local glitches: Frame
local status: TextLabel
local offButton: TextButton
local againButton: TextButton
local backButton: TextButton

local open = false
local epoch = 0 -- goes up whenever the running sequence must stop
local sequence = Trove.new()
local catalogParts: { Types.PartDef } = {}
local onClosed: () -> () = function() end
local popBack: (() -> ())? = nil
local barTween: Tween? = nil
local caseAt: Vector3? = nil -- the PC in the world, for effects

local REST = UDim2.new(1, -16, 0.5, 0) -- where the monitor sits
local HIDDEN = UDim2.new(1, MONITOR.X + 40, 0.5, 0)

-- Display ------------------------------------------------------------------------

local function setStatus(text: string, color: Color3?)
	status.Text = text
	status.TextColor3 = color or Colors.Text
end

local function clearDisplay()
	log.Text = ""
	log.Visible = true
	desktop.Visible = false
	glitches.Visible = false
end

local function showButtons(running: boolean)
	offButton.Visible = running
	againButton.Visible = not running
	backButton.Visible = not running
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = if running then offButton else backButton
	end
end

local function showScore(value: number)
	scoreText.Text = tostring(math.floor(value + 0.5))
end

local function firstOf(category: string): Types.PartDef?
	for _, def in catalogParts do
		if def.category == category then
			return def
		end
	end
	return nil
end

-- The boot log names the real parts in the case.
local function biosLines(): { string }
	local function name(category: string, fallback: string): string
		local def = firstOf(category)
		return if def then PartCatalog.displayName(def) else fallback
	end
	local memory = 0
	for _, def in catalogParts do
		if def.category == "RAM" then
			memory += def.capacityGb or 0
		end
	end
	return {
		"KERB BIOS v2.1  (c) Kerb Systems",
		"Board .... " .. name("Motherboard", "?"),
		"CPU ...... " .. name("CPU", "?"),
		`Memory ... {memory} GB`,
		"Video .... " .. name("GPU", "Built-in graphics"),
		"Drive .... " .. name("Storage", "?"),
	}
end

local function moveGlitches()
	for _, block in glitches:GetChildren() do
		if block:IsA("Frame") then
			block.Position = UDim2.fromScale(math.random(), math.random())
			block.Size = UDim2.fromOffset(math.random(3, 16) * 8, math.random(1, 4) * 8)
			block.BackgroundColor3 = Color3.fromHSV(math.random(), 0.8, 0.9)
			block.BackgroundTransparency = math.random() * 0.4
		end
	end
end

-- Sequence -----------------------------------------------------------------------

local function beeps(plan: Types.TestPlan)
	if plan.beep == "OK" then
		SoundController.play("PC", "PostBeep")
	elseif plan.beep == "Double" then
		SoundController.play("PC", "PostBeep")
		task.wait(T.DoubleBeepGap)
		SoundController.play("PC", "PostBeep")
	end
end

-- Schedules the whole test from the button press. The trove cancels them on power off.
local function play(plan: Types.TestPlan)
	local start = os.clock()
	local function at(seconds: number, fn: () -> ())
		sequence:Add(task.delay(math.max(0, seconds - (os.clock() - start)), fn))
	end

	if plan.beep == "None" then
		return -- a dark screen; the fans tell the story
	elseif plan.beep == "Long" then
		for i = 0, T.LongBeepCount - 1 do
			at(T.LongBeepsAt + i * T.LongBeepGap, function()
				SoundController.play("PC", "PostBeepLong")
			end)
		end
		return
	end

	for i, line in biosLines() do
		at(T.BiosAt + (i - 1) * T.BiosLineSeconds, function()
			log.Text ..= (if i > 1 then "\n" else "") .. line
		end)
	end
	at(T.BeepAt, function()
		log.Text ..= "\n\nPOST complete. Starting KerbOS ..."
		beeps(plan)
	end)
	at(T.DesktopAt, function()
		log.Visible = false
		desktop.Visible = true
		showScore(0)
		scoreLabel.Text = "Ready"
		bar.Size = UDim2.fromScale(0, 1)
		SoundController.play("PC", "Startup")
	end)
	at(T.BenchmarkAt, function()
		setStatus("Running the benchmark ...")
		scoreLabel.Text = "Testing ..."
		local token = epoch
		local info = TweenInfo.new(T.TestSeconds - T.BenchmarkAt, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		barTween = TweenUtil.play(bar, info, { Size = UDim2.fromScale(1, 1) })
		-- The tween still reports its last value when it's stopped, so check the token.
		sequence:Add(TweenUtil.number(0, plan.score, info, function(value: number)
			if token == epoch then
				showScore(value)
			end
		end))
		if plan.artifacts then
			glitches.Visible = true
			while true do
				moveGlitches()
				task.wait(T.ArtifactSeconds)
			end
		end
	end)
end

local function stopSequence()
	epoch += 1
	sequence:Clean()
	if barTween then
		barTween:Cancel()
		barTween = nil
	end
end

local function effect(name: string)
	local camera = Workspace.CurrentCamera
	if caseAt and camera then
		-- In front of the glass, on the side the player looks from.
		local toCamera = (camera.CFrame.Position - caseAt).Unit
		EffectsController.burst(name, caseAt + toCamera * Config.Effects.CaseFront)
	end
end

local function popScore()
	local scale = scoreText:FindFirstChildOfClass("UIScale") or make("UIScale", { Parent = scoreText })
	scale.Scale = Config.Effects.ScorePopScale
	TweenUtil.play(scale, Theme.Motion.Pop, { Scale = 1 })
end

local function shake()
	local E = Config.Effects
	local info = TweenInfo.new(E.ShakeSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, E.ShakeSwings - 1, true)
	local tween = TweenUtil.play(monitor, info, { Position = REST - UDim2.fromOffset(E.ShakePixels, 0) })
	tween.Completed:Once(function(state: Enum.PlaybackState)
		if state == Enum.PlaybackState.Completed and open then
			monitor.Position = REST
		end
	end)
end

local function onFinished(outcome: unknown, score: unknown, fault: unknown)
	if not open or type(outcome) ~= "string" or type(score) ~= "number" then
		return
	end
	local keepGlitches = glitches.Visible and outcome == "Artifacts"
	stopSequence()
	showButtons(false)
	if outcome == "Pass" or outcome == "Artifacts" then
		log.Visible = false
		desktop.Visible = true
		bar.Size = UDim2.fromScale(1, 1)
		showScore(score)
		scoreLabel.Text = PostTest.scoreLabel(score)
	else
		clearDisplay()
		SoundController.play("PC", if outcome == "Shutdown" then "ShortCircuit" else "PowerButton")
	end
	if outcome == "Pass" then
		SoundController.playUi("Success")
		setStatus(`Test passed! Score {score}. This PC works.`, Colors.Success)
		popScore()
		effect("Pass")
		return
	end
	if keepGlitches then
		glitches.Visible = true
		sequence:Add(task.spawn(function()
			while true do
				task.wait(T.ArtifactSeconds)
				moveGlitches()
			end
		end))
	end
	SoundController.playUi("Error")
	shake()
	if outcome == "Shutdown" then
		effect("Short")
		effect("Smoke")
	end
	local symptom = PostTest.symptom(outcome :: Types.TestOutcome)
	if symptom then
		local blamed = if type(fault) == "table" then fault :: any else nil
		local def = if blamed and type(blamed.partId) == "string" then PartCatalog.get(blamed.partId) else nil
		if def then
			setStatus(`{symptom.title}: the {PartCatalog.displayName(def)} is faulty{if blamed.again then " too" else ""}. Swap it for another one.`, Colors.Warning)
		else
			setStatus(`{symptom.title}. {symptom.tip}`, Colors.Warning)
		end
	end
end

local function powerOn()
	stopSequence()
	clearDisplay()
	showButtons(true)
	setStatus("Powering on ...")
	AnimationController.shot("PowerOn")
	SoundController.play("PC", "PowerButton")
	SoundController.play("PC", "HardDrive")
	local token = epoch
	local ok, result = pcall(function(): any
		return Net.func("PowerAction"):InvokeServer("on")
	end)
	if token ~= epoch or not open then
		return
	end
	if not ok or type(result) ~= "table" or not result.ok or type(result.plan) ~= "table" then
		showButtons(false)
		SoundController.playUi("Error")
		local message = if ok and type(result) == "table" and type(result.message) == "string" then result.message else "It didn't turn on. Try again."
		setStatus(message, Colors.Warning)
		return
	end
	play(result.plan)
end

local function powerOff()
	task.spawn(function()
		pcall(function()
			Net.func("PowerAction"):InvokeServer("off")
		end)
	end)
end

-- Open / close -------------------------------------------------------------------

function TestController.isOpen(): boolean
	return open
end

-- Hides the monitor without calling onClosed (build mode is closing).
function TestController.stop()
	if not open then
		return
	end
	open = false
	stopSequence()
	if popBack then
		popBack()
		popBack = nil
	end
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(screen) then
		GuiService.SelectedObject = nil
	end
	TweenUtil.play(monitor, Theme.Motion.Normal, { Position = HIDDEN })
	task.delay(Theme.Motion.Normal.Time, function()
		if not open then
			screen.Enabled = false
		end
	end)
end

-- Switches the PC off and goes back to the bench.
local function leave()
	if not open then
		return
	end
	SoundController.play("PC", "PowerButton")
	powerOff()
	TestController.stop()
	onClosed()
end

-- Powers the PC on and shows the monitor. `closed` runs when the player
-- switches it off. `at` is where the PC stands, for sparks and confetti.
function TestController.start(parts: { Types.PartView }, closed: () -> (), at: Vector3?)
	if open then
		return
	end
	open = true
	onClosed = closed
	caseAt = at
	catalogParts = {}
	for _, view in parts do
		local def = PartCatalog.get(view.partId)
		if def then
			table.insert(catalogParts, def)
		end
	end
	popBack = InputController.pushMenu(leave)
	screen.Enabled = true
	monitor.Position = HIDDEN
	TweenUtil.play(monitor, Theme.Motion.Slow, { Position = REST })
	powerOn()
end

-- UI construction ------------------------------------------------------------------

function TestController.init()
	screen = UIController.newScreen("PCFlipTest", 9)
	screen.Enabled = false

	monitor = Components.panel({
		Name = "Monitor",
		Size = UDim2.fromOffset(MONITOR.X, MONITOR.Y),
		AnchorPoint = Vector2.new(1, 0.5),
		Parent = screen,
	})
	UIController.scaled(monitor)

	local display: Frame = make("Frame", {
		Name = "Display",
		BackgroundColor3 = R.BootBackground,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.new(1, -24, 1, -(FOOTER_H + 20)),
		Parent = monitor,
	})
	log = Retro.label({
		name = "Log",
		text = "",
		size = UDim2.new(1, -28, 1, -24),
		position = UDim2.fromOffset(14, 12),
		color = R.BootText,
		alignY = Enum.TextYAlignment.Top,
		wrap = true,
	})
	log.Parent = display

	-- KerbOS with the benchmark window
	desktop = make("Frame", {
		Name = "Desktop",
		BackgroundColor3 = R.Desktop,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = display,
	})
	local window: Frame = make("Frame", {
		Name = "Benchmark",
		BackgroundColor3 = R.WindowFace,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(380, 220),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = desktop,
	})
	Retro.bevel(window, true)
	local title: Frame = make("Frame", {
		Name = "TitleBar",
		BackgroundColor3 = R.TitleBar,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -8, 0, 32),
		Position = UDim2.fromOffset(4, 4),
		Parent = window,
	})
	Retro.label({ text = "KerbMark", size = UDim2.new(1, -16, 1, 0), position = UDim2.fromOffset(8, 0), bold = true, color = R.TitleText }).Parent = title
	scoreText = Retro.label({
		name = "Score",
		text = "0",
		size = UDim2.new(1, 0, 0, 72),
		position = UDim2.fromOffset(0, 48),
		bold = true,
		textSize = 68,
		alignX = Enum.TextXAlignment.Center,
	})
	scoreText.Parent = window
	scoreLabel = Retro.label({
		name = "Label",
		text = "",
		size = UDim2.new(1, 0, 0, 28),
		position = UDim2.fromOffset(0, 124),
		color = R.TextDim,
		alignX = Enum.TextXAlignment.Center,
	})
	scoreLabel.Parent = window
	local track = Retro.field({ Name = "Track", Size = UDim2.new(1, -40, 0, 26), Position = UDim2.fromOffset(20, 170), Parent = window })
	local inner: Frame = make("Frame", {
		Name = "Inner",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -6, 1, -6),
		Position = UDim2.fromOffset(3, 3),
		Parent = track,
	})
	bar = make("Frame", { Name = "Bar", BackgroundColor3 = R.Selection, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), Parent = inner })

	glitches = make("Frame", { Name = "Glitches", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 5, Parent = display })
	for _ = 1, T.ArtifactBlocks do
		make("Frame", { Name = "Block", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 5, Parent = glitches })
	end

	-- Footer: what's happening, and the buttons
	status = Components.label({
		name = "Status",
		text = "",
		size = UDim2.new(1, -32, 0, 48),
		position = UDim2.new(0, 16, 1, -(FOOTER_H + 2)),
		font = Theme.Fonts.Medium,
		textSize = 18,
	})
	status.TextWrapped = true
	status.Parent = monitor
	offButton = Components.button({
		name = "PowerOff",
		text = "Power off",
		size = UDim2.new(1, -24, 0, BUTTON_H),
		position = UDim2.new(0, 12, 1, -(BUTTON_H + 12)),
		style = "Danger",
		onActivated = leave,
	})
	offButton.Parent = monitor
	againButton = Components.button({
		name = "TestAgain",
		text = "Test again",
		size = UDim2.new(0.5, -18, 0, BUTTON_H),
		position = UDim2.new(0, 12, 1, -(BUTTON_H + 12)),
		style = "Secondary",
		onActivated = powerOn,
	})
	againButton.Parent = monitor
	backButton = Components.button({
		name = "BackToBench",
		text = "Back to bench",
		size = UDim2.new(0.5, -18, 0, BUTTON_H),
		position = UDim2.new(0.5, 6, 1, -(BUTTON_H + 12)),
		style = "Primary",
		onActivated = leave,
	})
	backButton.Parent = monitor
	againButton.NextSelectionRight = backButton
	backButton.NextSelectionLeft = againButton

	Net.event("TestFinished").OnClientEvent:Connect(onFinished)
end

return TestController

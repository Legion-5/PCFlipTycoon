--!strict
-- Build mode at the workbench (GDD 5.4, 8: screens 20–22). The server seats
-- the player on the bench stool and sends "Enter"; this controller then:
--   - freezes movement and moves the camera to look into the case,
--   - shows the step checklist (left), the parts tray (bottom) and a message
--     strip with the Install / Close panel button,
--   - lights up the slot for the selected part in 3D: green if it fits (tap
--     the slot or Install), red with the reason if it doesn't,
--   - animates parts snapping in, and lets installed parts be removed.
-- Every action goes to the server (BuildAction); the client only uses the
-- shared rules to light things up. A closed PC can be powered on: the test
-- monitor (TestController) then takes over until it's switched off. Done / Back (Backspace, gamepad B) leaves.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local PartCatalog = require(Shared.PartCatalog)
local IconConfig = require(Shared.IconConfig)
local Compatibility = require(Shared.Compatibility)
local BuildSteps = require(Shared.BuildSteps)
local Assembly = require(Shared.Assembly)
local PartVisuals = require(Shared.PartVisuals)
local BuildLayout = require(Shared.BuildLayout)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.UI.Components)
local UIController = require(script.Parent.UIController)
local InputController = require(script.Parent.InputController)
local AnimationController = require(script.Parent.AnimationController)
local SoundController = require(script.Parent.SoundController)
local EffectsController = require(script.Parent.EffectsController)
local MovementController = require(script.Parent.MovementController)
local HudController = require(script.Parent.HudController)
local InventoryController = require(script.Parent.InventoryController)
local TestController = require(script.Parent.TestController)

type PartView = Types.PartView

local BuildController = {}

local B = Config.Build
local Colors = Theme.Colors
local make = Components.make
local player = Players.LocalPlayer

local STEPS_W = 320
local ROW_H = 44
local TRAY_H = 158
local CARD_W = 128
local CARD_H = 128
local STRIP_H = 60
local MARGIN = 16 -- design units from the screen edges
local GAP = 12
-- Below this height (in design units) the bench switches to two columns:
-- steps on the left, the strip and tray on the right (phones in landscape).
local COLUMNS_BELOW_HEIGHT = 600

-- State
local active = false
local parts: { PartView } = {}
local panelClosed = false
local shownPanelClosed = false -- what the 3D panel last showed
local cableManaged = false
local lastOutcome: string? = nil -- last Power On test of this exact PC
local lastScore = 0
local faultPartId: string? = nil -- the part the last failed test named
local testing = false
local bonus = math.round(Config.Valuation.BuildBonus.CableManaged * 100)
local current: Types.AssemblyPrompt? = nil
local targetUid: string? = nil
local epoch = 0
local assemblyPanel: Frame
local advance: TextButton
local progress: Frame
local instruction: TextLabel
local stepsPanel: Frame
local trayPanel: Frame
local selectedUid: string? = nil
local busy = false
local sessionTrove = Trove.new()
local savedCamera: CFrame? = nil
local savedFov = 70
local unfreeze: (() -> ())? = nil
local popBack: (() -> ())? = nil
local doneAt: { [string]: number } = {} -- when a checklist step was finished (0 = before)

-- UI
local screen: ScreenGui
local header: Frame
local cashText: TextLabel
local stepsList: ScrollingFrame
local tray: ScrollingFrame
local trayEmpty: TextLabel
local strip: Frame
local stripText: TextLabel
local stripButton: TextButton
local stripAction: (() -> ())? = nil

-- 3D slot highlight (local only)
local preview: Model? = nil
local ghost: Part? = nil
local ghostButton: TextButton? = nil
local hotspotTrove = Trove.new()

-- Helpers ---------------------------------------------------------------------

local function installed(): { BuildSteps.Installed }
	local out = {}
	for _, view in parts do
		table.insert(out, { uid = view.uid, partId = view.partId })
	end
	return out
end

local function buildView(): Compatibility.BuildView
	return BuildSteps.view(installed(), panelClosed)
end

local function bench(): Model?
	local plotIndex = player:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild(Config.Plots.FolderName)
	local plot = plots and plots:FindFirstChild(Config.Plots.ModelPrefix .. tostring(plotIndex))
	local bedroom = plot and plot:FindFirstChild(Config.Plots.BedroomName)
	local found = bedroom and bedroom:FindFirstChild("Bench")
	return if found and found:IsA("Model") then found else nil
end

local function mountCFrame(): CFrame?
	local b = bench()
	local top = b and b:FindFirstChild("Top")
	local mount = top and top:FindFirstChild("CaseMount")
	return if mount and mount:IsA("Attachment") then mount.WorldCFrame else nil
end

local function cleanSnapshot(raw: any): ({ PartView }, boolean)
	cableManaged = type(raw) == "table" and raw.cableManaged == true
	lastOutcome = if type(raw) == "table" and type(raw.lastTestOutcome) == "string" then raw.lastTestOutcome else nil
	faultPartId = if type(raw) == "table" and type(raw.faultPartId) == "string" then raw.faultPartId else nil
	lastScore = if type(raw) == "table" and type(raw.lastTestScore) == "number" then raw.lastTestScore else 0
	local out: { PartView } = {}
	if type(raw) == "table" and type(raw.parts) == "table" then
		for _, p in raw.parts do
			if type(p) == "table" and type(p.uid) == "string" and type(p.partId) == "string" and PartCatalog.get(p.partId) then
				table.insert(out, { uid = p.uid, partId = p.partId, condition = p.condition, revealed = p.revealed == true, status = if p.status == "Faulty" or p.status == "Tested" then p.status else nil })
			end
		end
	end
	return out, type(raw) == "table" and raw.panelClosed == true
end

-- The middle of the case in the world, for effects.
local function caseCentre(): Vector3?
	local mount = mountCFrame()
	return if mount then BuildLayout.caseFrame(mount).Position else nil
end

-- Message strip ----------------------------------------------------------------

type Tone = "Info" | "Good" | "Bad"

local function setStrip(text: string, tone: Tone, buttonText: string?, action: (() -> ())?)
	stripText.Text = text
	local color = if tone == "Good" then Colors.Success elseif tone == "Bad" then Colors.Danger else Colors.InkSoft
	TweenUtil.play(strip, Theme.Motion.Fast, { BackgroundColor3 = color })
	stripAction = action
	stripButton.Visible = buttonText ~= nil
	if buttonText then
		stripButton.Text = buttonText
	end
	stripText.Size = if buttonText then UDim2.new(1, -200, 1, 0) else UDim2.new(1, -24, 1, 0)
end

local startTest: () -> ()
local closePanel: () -> ()

-- What the strip says when nothing is selected.
local function idleStrip()
	if not panelClosed and Compatibility.canClosePanel(buildView()) then
		-- Also at the end of the parts list, but that can be scrolled out of view.
		setStrip("Everything fits. Close the side panel.", "Good", "Close panel", closePanel)
	elseif not panelClosed then
		setStrip("Pick a part from the tray. Green slots fit.", "Info")
	elseif lastOutcome == nil then
		setStrip("The PC is built. Power it on to test it.", "Good", "Power on", startTest)
	elseif lastOutcome == "Pass" then
		setStrip(`Tested and working. Score {lastScore}.`, "Good", "Test again", startTest)
	else
		local def = if faultPartId then PartCatalog.get(faultPartId) else nil
		setStrip(if def then `The {def.name} is faulty. Open the panel and swap it.` else "Something is faulty. Test again to find the part.", "Bad", "Test again", startTest)
	end
end

-- Panel motion -----------------------------------------------------------------------

local layout: () -> ()
local justOpened = false -- the first render: nothing was "just finished"

type Slide = { gui: GuiObject, x: number, y: number } -- the side it comes from, -1 to 1

local function offsetOf(slide: Slide): UDim2
	local pixels = Config.Effects.PanelSlide * UIController.getScale()
	return UDim2.fromOffset(slide.x * pixels, slide.y * pixels)
end

-- Panels glide in from just off their place. layout() always knows that place;
-- it also resets the others, so slide everything in one call.
local function slideIn(slides: { Slide })
	layout()
	for _, slide in slides do
		local rest = slide.gui.Position
		slide.gui.Position = rest + offsetOf(slide)
		TweenUtil.play(slide.gui, Theme.Motion.Normal, { Position = rest })
	end
end

local function setPanelsVisible(visible: boolean, withHeader: boolean?)
	local appearing = visible and not stepsPanel.Visible
	stepsPanel.Visible = visible
	trayPanel.Visible = visible
	strip.Visible = visible
	if appearing then
		local slides: { Slide } = {
			{ gui = stepsPanel, x = -1, y = 0 },
			{ gui = trayPanel, x = 0, y = 1 },
			{ gui = strip, x = 0, y = 1 },
		}
		if withHeader then
			table.insert(slides, { gui = header, x = 0, y = -1 })
		end
		slideIn(slides)
	end
end

-- Everything leaves the screen, then it's switched off.
local function slideOut()
	layout()
	for _, slide in {
		{ gui = header, x = 0, y = -1.5 },
		{ gui = stepsPanel, x = -4, y = 0 },
		{ gui = trayPanel, x = 0, y = 3 },
		{ gui = strip, x = 0, y = 3 },
		{ gui = assemblyPanel, x = 0, y = 2 },
	} :: { Slide } do
		TweenUtil.play(slide.gui, Theme.Motion.Normal, { Position = slide.gui.Position + offsetOf(slide) })
	end
	task.delay(Theme.Motion.Normal.Time, function()
		if not active then
			screen.Enabled = false
		end
	end)
end

-- 3D slot highlight ----------------------------------------------------------------

local function clearGhost()
	hotspotTrove:Clean()
	if preview then
		preview:Destroy()
		preview = nil
	end
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	if ghostButton then
		ghostButton:Destroy()
		ghostButton = nil
	end
end

local GHOST_SIZE: { [string]: Vector3 } = {
	Motherboard = Vector3.new(0.1, 2.4, 2.2),
	CPU = Vector3.new(0.15, 0.5, 0.5),
	Cooler = Vector3.new(0.5, 0.9, 0.7),
	RAM = Vector3.new(0.15, 1.0, 0.12),
	GPU = Vector3.new(0.4, 0.6, 2.4),
	Storage = Vector3.new(0.6, 0.2, 0.9),
	PSU = Vector3.new(0.9, 0.6, 0.95),
}

-- Project onto the same screen as the controls so the target receives taps
-- even when the slot is behind an installed part. No idle render loop.
local function placeTarget(part: Part, button: TextButton)
	local camera = Workspace.CurrentCamera
	if not camera then
		button:Destroy()
		return
	end
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Parent = screen
	ghostButton = button
	local function position()
		-- Screen point, not viewport point: this ScreenGui starts below the top bar.
		local pixel, visible = camera:WorldToScreenPoint(part.Position)
		local origin = screen.AbsolutePosition
		button.Position = UDim2.fromOffset(pixel.X - origin.X, pixel.Y - origin.Y)
		button.Visible = visible
	end
	position()
	hotspotTrove:Connect(camera:GetPropertyChangedSignal("ViewportSize"), position)
	hotspotTrove:Connect(camera:GetPropertyChangedSignal("CFrame"), position)
	hotspotTrove:Connect(camera:GetPropertyChangedSignal("FieldOfView"), position)
end

local function showGhost(def: Types.PartDef, fits: boolean, onTap: () -> ())
	clearGhost()
	local mount = mountCFrame()
	if not mount then
		return
	end
	local view = buildView()
	local index = 1
	for _, view2 in parts do
		local d = PartCatalog.get(view2.partId)
		if d and d.category == def.category then
			index += 1
		end
	end
	local size = if def.category == "Case"
		then BuildLayout.caseSize(def)
		elseif def.category == "Motherboard" then Vector3.new(0.1, BuildLayout.boardSize(def).X, BuildLayout.boardSize(def).Y)
		elseif def.category == "GPU" then Vector3.new(0.4, 0.6, (def.lengthMm or 200) / 100)
		else GHOST_SIZE[def.category] or Vector3.new(0.5, 0.5, 0.5)
	local part = Instance.new("Part")
	part.Name = "BuildSlotGhost"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = if fits then Colors.Success else Colors.Danger
	part.Transparency = 0.55
	part.Size = size
	part.CFrame = BuildLayout.caseFrame(mount) * BuildLayout.slotCFrame(def.category, index, view.case or (if def.category == "Case" then def else nil), view.motherboard or (if def.category == "Motherboard" then def else nil), def)
	part.Parent = Workspace
	ghost = part
	TweenUtil.play(part, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.8 })

	if fits then
		placeTarget(part, Components.button({
			name = "InstallHere",
			text = "Install here",
			size = UDim2.fromOffset(150, 52),
			style = "Primary",
			onActivated = onTap,
		}))
	end
end

-- The power button on a finished PC's front, as a tappable hotspot.
local function showPowerButton()
	local mount = mountCFrame()
	if not mount then
		return
	end
	local size = BuildLayout.caseSize(buildView().case)
	local part = Instance.new("Part")
	part.Name = "PowerButton"
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = Colors.Accent
	part.Size = Vector3.one * 0.14
	part.CFrame = BuildLayout.caseFrame(mount) * CFrame.new(-size.X / 2, size.Y - 0.35, -size.Z / 2)
	part.Parent = Workspace
	ghost = part
	placeTarget(part, Components.button({
		name = "PowerOn",
		text = "Power on",
		size = UDim2.fromOffset(120, 52),
		style = "Primary",
		textSize = Theme.TextSize.Body,
		onActivated = function()
			startTest()
		end,
	}))
end

-- Server calls ------------------------------------------------------------------

local render: () -> ()

local function showStep(step: Types.AssemblyPrompt)
	clearGhost()
	local opening = not assemblyPanel.Visible
	assemblyPanel.Visible = true
	stepsPanel.Visible = false
	trayPanel.Visible = false
	strip.Visible = false
	if opening then
		slideIn({ { gui = assemblyPanel, x = 0, y = 1 } })
	end
	instruction.Text = `{step.key}   ·   {step.index} / {step.total}`
	advance.Text = step.label
	progress.Size = UDim2.fromScale((step.index - 1) / step.total, 1)
	TweenUtil.play(progress, Theme.Motion.Fast, { Size = UDim2.fromScale(step.index / step.total, 1) })
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = advance
	end

	local mount = mountCFrame()
	if not mount then
		return
	end
	local view = buildView()
	local key = step.key
	local index = 1
	local def: Types.PartDef? = nil
	local uid = targetUid
	if uid then
		local item = InventoryController.get(uid)
		if item then
			def = PartCatalog.get(item.partId)
			if key == "RAM" then
				index = #view.ram + 1
			elseif key == "Storage" then
				index = #view.storage + 1
			end
		else
			local _, slot = BuildSteps.slotOf(installed(), uid)
			index = slot
			for _, part in parts do
				if part.uid == uid then
					def = PartCatalog.get(part.partId)
				end
			end
		end
	end
	local case = view.case or (if key == "Case" then def else nil)
	local board = view.motherboard or (if key == "Motherboard" then def else nil)
	local at = BuildLayout.slotCFrame(key, index, case, board, def)
	local size = BuildLayout.caseSize(case)
	local reverse = step.action == "remove" or step.action == "openPanel"
	local phase = if reverse then step.total + 1 - step.index else step.index
	local slot = BuildLayout.caseFrame(mount) * at
	if step.action == "install" and def then
		local model = PartVisuals.preview(def)
		local seatAt = if key == "CPU" or key == "GPU" or key == "RAM" or key == "Cooler" then 2 else 1
		local seated = phase > seatAt
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				item.Transparency = math.max(item.Transparency, if seated then 0.12 else 0.6)
			elseif item:IsA("SurfaceGui") then
				item.Enabled = seated
			end
		end
		local offset = if seated then 0 else -0.32
		model:PivotTo(slot * CFrame.new(offset, 0, 0))
		model.Parent = Workspace
		preview = model
		if phase == seatAt + 1 then
			TweenUtil.number(-0.32, 0, Theme.Motion.Pop, function(x: number)
				if model.Parent then
					model:PivotTo(slot * CFrame.new(x, 0, 0))
				end
			end)
		end
	end
	if key == "Panel" then
		at = CFrame.new(-size.X / 2, size.Y / 2, size.Z * 0.4)
	elseif key == "Cables" then
		at = CFrame.new(0, 0.65, 0)
	elseif key == "PSU" and phase == 4 then
		at = BuildLayout.slotCFrame("GPU", 1, case, board, view.gpu)
	elseif key == "PSU" and phase >= 2 then
		at = BuildLayout.slotCFrame("Motherboard", 1, case, board, board)
			* CFrame.new(-0.1, 0.6, if phase == 2 then -0.8 else 0.8)
	end
	if key == "Motherboard" and phase == 2 then
		at *= CFrame.new(-0.05, BuildLayout.boardSize(board).X * 0.4, 0.7)
	elseif key == "CPU" and (phase == 1 or phase == 3) then
		at *= CFrame.new(-0.12, 0, 0.24)
	elseif key == "RAM" and phase == 1 then
		at *= CFrame.new(0, 0.44, 0)
	elseif key == "Storage" and phase >= 3 then
		at *= CFrame.new(if phase == 3 then 0.12 else -0.12, 0, 0.38)
	elseif key == "GPU" and (phase == 1 or phase == 3) and def then
		at *= CFrame.new(0, 0, (def.lengthMm or 200) / 200)
	end
	local point = Instance.new("Part")
	point.Name = "AssemblyTarget"
	point.Shape = Enum.PartType.Ball
	point.Anchored = true
	point.CanCollide = false
	point.CanTouch = false
	point.CanQuery = false
	point.CastShadow = false
	point.Material = Enum.Material.Neon
	point.Color = Colors.Accent
	point.Size = Vector3.one * 0.28
	point.CFrame = BuildLayout.caseFrame(mount) * at
	point.Parent = Workspace
	ghost = point
	TweenUtil.play(point, Theme.Motion.Pop, { Size = Vector3.one * 0.12 })
	local hit = Components.button({
		name = "AssemblyHotspot", text = tostring(step.index), size = UDim2.fromOffset(52, 52),
		style = "Primary", onActivated = function()
			if current == step and stripAction then
				stripAction()
			end
		end,
	})
	hit.Selectable = false
	placeTarget(point, hit)
end

local function call(action: string, uid: string?)
	if busy then
		return
	end
	busy = true
	local requestEpoch = epoch
	local finishing = if action == "step" and current then current.label else nil
	local finishingAt = if finishing and ghost and ghost:IsA("BasePart") then ghost.Position else nil
	if action ~= "step" and action ~= "cancel" then
		targetUid = uid
	end
	local ok, res = pcall(function(): any
		return Net.func("BuildAction"):InvokeServer(action, uid)
	end)
	if requestEpoch ~= epoch then
		return
	end
	busy = false
	if not active then
		return
	end
	if finishing and ok and type(res) == "table" and res.ok then
		SoundController.play("Build", Assembly.sound(finishing))
		if finishingAt then
			EffectsController.burst("Tick", finishingAt)
		end
	end
	if ok and type(res) == "table" and res.prompt then
		local step: Types.AssemblyPrompt = res.prompt
		current = step
		stripAction = function()
			call("step", step.token)
		end
		showStep(step)
		return
	end
	current = nil
	selectedUid = nil
	assemblyPanel.Visible = false
	setPanelsVisible(true)
	if not ok or type(res) ~= "table" then
		render()
		setStrip("Couldn't reach the server. Try again.", "Bad")
		SoundController.playUi("Error")
		return
	end
	if res.snapshot then
		parts, panelClosed = cleanSnapshot(res.snapshot)
	end
	local message = if type(res.message) == "string" then res.message else ""
	if res.ok then
		render()
		if panelClosed or Compatibility.canClosePanel(buildView()) then
			idleStrip()
		else
			setStrip(message, "Good")
		end
		if panelClosed and action == "step" then
			SoundController.playUi("Success")
		end
	else
		SoundController.playUi("Error")
		render()
		setStrip(message, "Bad")
	end
end

closePanel = function()
	call("closePanel")
end

-- Steps panel -------------------------------------------------------------------

local STATE_MARK: { [string]: string } = { done = "✓", next = "›", locked = "•", optional = "+", skipped = "✓" }

local function stepRow(step: BuildSteps.Step, order: number): Frame
	local row: Frame = make("Frame", {
		Name = step.key,
		BackgroundColor3 = if step.state == "next" then Colors.InkHover else Colors.InkSoft,
		BackgroundTransparency = if step.state == "locked" then 0.5 else 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order,
	}, {
		Components.corner(Theme.Radius.Medium),
		Components.padding(Theme.Spacing.S),
		Components.list(Enum.FillDirection.Vertical, 2, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top),
	})
	local done = step.state == "done" or step.state == "skipped"
	local title = Components.label({
		text = `{STATE_MARK[step.state] or ""}  {step.label}`,
		size = UDim2.new(1, 0, 0, 26),
		font = Theme.Fonts.Bold,
		textSize = Theme.TextSize.Body,
		color = if done then Colors.Success elseif step.state == "locked" then Colors.TextDim else Colors.Text,
		layoutOrder = 0,
	})
	title.Parent = row
	-- Flash green when the step has just been finished. Rows are rebuilt often,
	-- so pick the flash up where it was.
	if step.state == "done" then
		local since = os.clock() - (doneAt[step.key] or 0)
		local left = 1 - since / Config.Effects.StepFlashSeconds
		if left > 0 then
			local rest = row.BackgroundColor3
			row.BackgroundColor3 = rest:Lerp(Colors.Success, left)
			title.TextColor3 = Colors.Success:Lerp(Colors.Text, left)
			local info = TweenInfo.new(left * Config.Effects.StepFlashSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenUtil.play(row, info, { BackgroundColor3 = rest })
			TweenUtil.play(title, info, { TextColor3 = Colors.Success })
		end
	end
	if step.hint then
		Components.label({ text = step.hint, size = UDim2.new(1, 0, 0, 20), textSize = Theme.TextSize.Small, color = Colors.TextDim, layoutOrder = 1 }).Parent = row
	end
	local list = installed()
	for i, uid in step.uids do
		local view: PartView? = nil
		for _, p in parts do
			if p.uid == uid then
				view = p
			end
		end
		local def = view and PartCatalog.get(view.partId)
		local line: Frame = make("Frame", {
			Name = "Part",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, ROW_H),
			LayoutOrder = 1 + i,
			Parent = row,
		})
		Components.label({
			text = if def and view then `{PartCatalog.displayName(def)} · {if view.status == "Faulty" then "FAULTY" else view.condition}` else "?",
			size = UDim2.new(1, -(ROW_H + 8), 1, 0),
			textSize = Theme.TextSize.Small,
			color = if view and view.status == "Faulty" then Colors.Danger else Colors.Text,
		}).Parent = line
		local canRemove = BuildSteps.canRemove(list, panelClosed, uid)
		local remove = Components.button({
			name = "Remove",
			text = "X",
			size = UDim2.fromOffset(ROW_H, ROW_H),
			position = UDim2.new(1, 0, 0.5, 0),
			anchor = Vector2.new(1, 0.5),
			style = if canRemove then "Danger" else "Ghost",
			textSize = Theme.TextSize.Body,
			onActivated = function()
				local ok, reason = BuildSteps.canRemove(installed(), panelClosed, uid)
				if ok then
					call("remove", uid)
				else
					SoundController.playUi("Error")
					setStrip(reason or "That can't come out yet.", "Bad")
				end
			end,
		})
		remove.Parent = line
	end
	return row
end

local function renderSteps()
	for _, child in stepsList:GetChildren() do
		if child:IsA("Frame") or child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local steps = BuildSteps.steps(installed(), panelClosed)
	for _, step in steps do
		if step.state ~= "done" then
			doneAt[step.key] = nil
		elseif not doneAt[step.key] then
			doneAt[step.key] = if justOpened then 0 else os.clock()
		end
	end
	for i, step in steps do
		if step.key ~= "Panel" then
			stepRow(step, i).Parent = stepsList
		end
	end
	-- Panel button at the end of the list.
	local view = buildView()
	local canClose = Compatibility.canClosePanel(view)
	if canClose or cableManaged then
		local tidy = Components.button({
			name = "Tidy",
			text = if cableManaged then `✓ Cables tied  +{bonus}%` else `Tidy cables  +{bonus}% (optional)`,
			size = UDim2.new(1, 0, 0, Theme.TouchTarget),
			style = "Secondary",
			textSize = Theme.TextSize.Body,
			layoutOrder = 99,
			onActivated = function()
				if not cableManaged then
					call("tidy")
				end
			end,
		})
		tidy.Interactable = not cableManaged
		tidy.Parent = stepsList
	end
	if panelClosed then
		Components.button({
			name = "Power",
			text = if lastOutcome == "Pass" then `✓ Tested: {lastScore}` else "Power on",
			size = UDim2.new(1, 0, 0, Theme.TouchTarget),
			style = "Primary",
			textSize = Theme.TextSize.Body,
			layoutOrder = 98,
			onActivated = function()
				startTest()
			end,
		}).Parent = stepsList
	end
	local panelButton = Components.button({
		name = "Panel",
		text = if panelClosed then "Open side panel" else "Close side panel",
		size = UDim2.new(1, 0, 0, Theme.TouchTarget),
		style = if panelClosed then "Secondary" elseif canClose then "Primary" else "Ghost",
		textSize = Theme.TextSize.Body,
		layoutOrder = 100,
		onActivated = function()
			if panelClosed then
				call("openPanel")
			else
				local ok, reason = Compatibility.canClosePanel(buildView())
				if ok then
					call("closePanel")
				else
					SoundController.playUi("Error")
					setStrip(reason or "Not finished yet.", "Bad")
				end
			end
		end,
	})
	panelButton.Parent = stepsList
end

-- Tray --------------------------------------------------------------------------------

local selectPart: (uid: string) -> ()

local function trayCard(view: PartView, order: number): TextButton
	local def = PartCatalog.get(view.partId) :: Types.PartDef
	local selected = view.uid == selectedUid
	local fits = Compatibility.canInstall(buildView(), def)
	local card: TextButton = make("TextButton", {
		Name = view.uid,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = if selected then Colors.InkHover else Colors.InkSoft,
		Size = UDim2.fromOffset(CARD_W, CARD_H),
		LayoutOrder = order,
		Selectable = true,
	}, { Components.corner(Theme.Radius.Medium) })
	local stroke = Components.stroke(if selected then Colors.Accent elseif fits then Colors.Success else Colors.Line, if selected then 3 else 1.5)
	stroke.Parent = card
	local tile: Frame = make("Frame", {
		Name = "Icon",
		BackgroundColor3 = Theme.Retro.Category[def.category] or Colors.InkHover,
		Size = UDim2.new(1, -16, 0, 50),
		Position = UDim2.fromOffset(8, 8),
		Parent = card,
	}, { Components.corner(Theme.Radius.Small) })
	local image = IconConfig.forCategory(def.category)
	if image then
		tile.BackgroundTransparency = 1
		make("ImageLabel", {
			Name = "Image",
			BackgroundTransparency = 1,
			Image = image,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1, 1),
			Parent = tile,
		}, { Components.corner(Theme.Radius.Small) })
	else
		Components.label({
			text = Theme.Retro.CategoryCode[def.category] or "?",
			size = UDim2.fromScale(1, 1),
			font = Theme.Fonts.Heavy,
			textSize = Theme.TextSize.Label,
			alignX = Enum.TextXAlignment.Center,
		}).Parent = tile
	end
	local name = Components.label({
		text = PartCatalog.displayName(def),
		size = UDim2.new(1, -12, 0, 38),
		position = UDim2.fromOffset(6, 60),
		textSize = 15,
		font = Theme.Fonts.Medium,
	})
	name.TextWrapped = true
	name.TextYAlignment = Enum.TextYAlignment.Top
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.Parent = card
	Components.label({
		text = if view.status == "Faulty" then "FAULTY" elseif view.status == "Tested" then `{view.condition} · works` else view.condition,
		size = UDim2.new(1, -12, 0, 20),
		position = UDim2.new(0, 6, 1, -24),
		textSize = Theme.TextSize.Small,
		color = if view.status == "Faulty" then Colors.Danger else Theme.Retro.Condition[view.condition] or Colors.TextDim,
		font = Theme.Fonts.Bold,
	}).Parent = card
	card.Activated:Connect(function()
		SoundController.playUi("Click")
		selectPart(view.uid)
	end)
	return card
end

local function renderTray()
	for _, child in tray:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	local list = InventoryController.list()
	trayEmpty.Visible = #list == 0
	for i, view in list do
		trayCard(view, i).Parent = tray
	end
	if selectedUid and not InventoryController.get(selectedUid) then
		selectedUid = nil
	end
end

selectPart = function(uid: string)
	selectedUid = uid
	local view = InventoryController.get(uid)
	local def = view and PartCatalog.get(view.partId)
	renderTray()
	if not def then
		clearGhost()
		return
	end
	local ok, reason = Compatibility.canInstall(buildView(), def)
	local function doInstall()
		call("install", uid)
	end
	showGhost(def, ok, doInstall)
	if ok and view and view.status == "Faulty" then
		setStrip(`This {def.name} is faulty. Pick another one.`, "Bad", "Use anyway", doInstall)
	elseif ok then
		setStrip(`{PartCatalog.displayName(def)} fits. Tap the glowing slot or Install.`, "Good", "Install", doInstall)
	else
		setStrip(reason or "That part doesn't fit.", "Bad")
	end
end

render = function()
	if not active or current or testing then
		return
	end
	clearGhost()
	renderSteps()
	renderTray()
	if selectedUid then
		selectPart(selectedUid)
	elseif panelClosed then
		showPowerButton()
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		local first = tray:FindFirstChildWhichIsA("GuiButton")
		GuiService.SelectedObject = if selectedUid then tray:FindFirstChild(selectedUid) :: GuiObject? else first or stepsList:FindFirstChild("Panel") :: GuiObject?
	end
end

-- Shows a copy of `source` gliding in from `from` (world offset) while the real
-- one stays hidden. The replicated part itself never moves, so an interrupted
-- animation leaves the bench exactly as the server built it.
local function glideIn(source: PVInstance, from: Vector3, seconds: number)
	local target = source:GetPivot()
	local copy = source:Clone()
	local hidden: { BasePart } = {}
	local function hide(item: Instance)
		if item:IsA("BasePart") then
			item.LocalTransparencyModifier = 1
			table.insert(hidden, item)
		end
	end
	hide(source)
	for _, item in source:GetDescendants() do
		hide(item)
	end
	copy:PivotTo(target + from)
	copy.Parent = source.Parent
	TweenUtil.number(0, 1, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), function(alpha: number)
		if copy.Parent then
			copy:PivotTo(target + from * (1 - alpha))
		end
	end)
	task.delay(seconds, function()
		copy:Destroy()
		for _, part in hidden do
			part.LocalTransparencyModifier = 0
		end
	end)
end

-- The PC on the bench and one of its parts, once they have replicated.
local function installedModel(uid: string): Model?
	local b = bench()
	local holder = b and b:WaitForChild("BuildModel", 2)
	local model = holder and holder:WaitForChild(uid, 2)
	return if model and model:IsA("Model") then model else nil
end

-- Snap animation for a part the server just placed.
local function animateInstalled(uid: string)
	task.spawn(function()
		local model = installedModel(uid)
		if not model then
			return
		end
		glideIn(model, (mountCFrame() or model:GetPivot()).UpVector * B.SnapLift, B.SnapSeconds)
		task.delay(B.SnapSeconds, function()
			local body = model.PrimaryPart
			if body then
				SoundController.playAt("Build", "PartSnap", body)
				EffectsController.burst("Snap", body.Position)
			end
		end)
	end)
end

-- The glass side panel slides on, or off and away.
local function animatePanel(closed: boolean)
	task.spawn(function()
		local caseUid: string? = nil
		for _, view in parts do
			local def = PartCatalog.get(view.partId)
			if def and def.category == "Case" then
				caseUid = view.uid
			end
		end
		local model = caseUid and installedModel(caseUid)
		local panel = model and model:FindFirstChild("SidePanel")
		if not model or not panel or not panel:IsA("BasePart") then
			return
		end
		local away = panel.CFrame.LookVector * -B.PanelSlide
		if closed then
			glideIn(panel, away, B.PanelSlideSeconds)
			return
		end
		local copy = panel:Clone()
		copy.Transparency = PartVisuals.GlassTransparency
		copy.Parent = model
		local tween = TweenUtil.play(copy, TweenInfo.new(B.PanelSlideSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = panel.CFrame + away, Transparency = 1 })
		tween.Completed:Once(function()
			copy:Destroy()
		end)
	end)
end

-- Testing -------------------------------------------------------------------------

startTest = function()
	if not active or busy or current or testing or not panelClosed then
		return
	end
	testing = true
	selectedUid = nil
	clearGhost()
	setPanelsVisible(false)
	TestController.start(parts, function()
		testing = false
		setPanelsVisible(true)
		render()
		idleStrip()
	end, caseCentre())
end

-- Enter / exit --------------------------------------------------------------------

local function close()
	if not active then
		return
	end
	active = false
	epoch += 1
	current = nil
	busy = false
	testing = false
	TestController.stop()
	sessionTrove:Clean()
	clearGhost()
	if popBack then
		popBack()
		popBack = nil
	end
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(screen) then
		GuiService.SelectedObject = nil
	end
	slideOut()
	SoundController.playUi("Close")
	ProximityPromptService.Enabled = true
	HudController.setWorldHudVisible(true)
	local camera = Workspace.CurrentCamera
	local back = savedCamera
	local function finish()
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = savedFov
		end
		if unfreeze then
			unfreeze()
			unfreeze = nil
		end
	end
	if camera and back then
		local tween = TweenUtil.play(camera, TweenInfo.new(B.CameraTweenSeconds, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), { CFrame = back })
		tween.Completed:Once(finish)
	else
		finish()
	end
end

local function requestExit()
	Net.event("ExitBuild"):FireServer()
	close()
end

local function open(snapshot: any)
	if active then
		return
	end
	active = true
	parts, panelClosed = cleanSnapshot(snapshot)
	shownPanelClosed = panelClosed
	selectedUid = nil

	unfreeze = MovementController.freeze("Build")
	ProximityPromptService.Enabled = false
	HudController.setWorldHudVisible(false)
	popBack = InputController.pushMenu(requestExit)

	local camera = Workspace.CurrentCamera
	local mount = mountCFrame()
	if camera and mount then
		savedCamera = camera.CFrame
		savedFov = camera.FieldOfView
		camera.CameraType = Enum.CameraType.Scriptable
		local position = (mount * CFrame.new(B.CameraOffset)).Position
		local look = (mount * CFrame.new(B.CameraLookOffset)).Position
		TweenUtil.play(camera, TweenInfo.new(B.CameraTweenSeconds, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {
			CFrame = CFrame.lookAt(position, look),
			FieldOfView = Config.Movement.BaseFieldOfView,
		})
	end

	local function refreshCash()
		local cash = player:GetAttribute("Cash")
		cashText.Text = Format.money(if type(cash) == "number" then cash else 0)
	end
	refreshCash()
	sessionTrove:Connect(player:GetAttributeChangedSignal("Cash"), refreshCash)
	sessionTrove:Add(InventoryController.Changed:Connect(function()
		if active then
			render()
		end
	end))

	screen.Enabled = true
	assemblyPanel.Visible = false
	table.clear(doneAt)
	justOpened = true
	render()
	justOpened = false
	idleStrip()
	stepsPanel.Visible = false -- so that they slide in
	setPanelsVisible(true, true)
	SoundController.playUi("Open")
end

local function onState(kind: unknown, snapshot: unknown, info: unknown)
	if kind == "Enter" then
		open(snapshot)
	elseif kind == "Exit" then
		close()
	elseif kind == "Changed" then
		if active then
			parts, panelClosed = cleanSnapshot(snapshot)
			render()
			if panelClosed ~= shownPanelClosed then
				shownPanelClosed = panelClosed
				animatePanel(panelClosed)
			end
		end
		local details: { [string]: any } = if type(info) == "table" then info :: any else {}
		if type(details.installed) == "string" then
			AnimationController.shot("Install")
			animateInstalled(details.installed)
		elseif type(details.removed) == "string" and details.removed ~= "" then
			AnimationController.shot("Remove")
			local b = bench()
			local top = b and b:FindFirstChild("Top")
			if top and top:IsA("BasePart") then
				SoundController.playAt("Build", "PartRemove", top)
			end
		end
	end
end

-- UI construction ---------------------------------------------------------------------

-- Minimal style (GDD 12): lighter panels without borders.
local function soften(panel: Frame)
	panel.BackgroundTransparency = Theme.HudTransparency
	local stroke = panel:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke:Destroy()
	end
end

-- Fits the bench screen to the viewport. Sizes are design units (each panel
-- has its own UIScale); positions are pixels.
layout = function()
	if not screen then
		return
	end
	local scale = UIController.getScale()
	local view = screen.AbsoluteSize / scale
	local headerBottom = 12 + Theme.TouchTarget
	header.Position = UDim2.fromOffset(MARGIN * scale, 12 * scale)
	stepsPanel.Position = UDim2.fromOffset(MARGIN * scale, (headerBottom + GAP) * scale)
	if view.Y < COLUMNS_BELOW_HEIGHT then
		-- Two columns: steps down the left, strip and tray on the right.
		local columnX = MARGIN + STEPS_W + MARGIN
		local columnW = math.max(view.X - columnX - MARGIN, 240)
		stepsPanel.Size = UDim2.fromOffset(STEPS_W, math.max(view.Y - headerBottom - GAP - 12, 120))
		trayPanel.AnchorPoint = Vector2.new(0, 1)
		trayPanel.Size = UDim2.fromOffset(columnW, TRAY_H)
		trayPanel.Position = UDim2.new(0, columnX * scale, 1, -12 * scale)
		strip.AnchorPoint = Vector2.new(0, 1)
		strip.Size = UDim2.fromOffset(columnW, STRIP_H)
		strip.Position = UDim2.new(0, columnX * scale, 1, -(12 + TRAY_H + 10) * scale)
		assemblyPanel.Position = UDim2.new(0, (columnX + columnW / 2) * scale, 1, -12)
	else
		local width = view.X - 2 * MARGIN
		stepsPanel.Size = UDim2.new(0, STEPS_W, 0, math.max(view.Y - headerBottom - GAP - (12 + TRAY_H + 24), 120))
		trayPanel.AnchorPoint = Vector2.new(0.5, 1)
		trayPanel.Size = UDim2.fromOffset(math.min(900, width), TRAY_H)
		trayPanel.Position = UDim2.new(0.5, 0, 1, -12 * scale)
		strip.AnchorPoint = Vector2.new(0.5, 1)
		strip.Size = UDim2.fromOffset(math.min(720, width), STRIP_H)
		strip.Position = UDim2.new(0.5, 0, 1, -(12 + TRAY_H + 10) * scale)
		assemblyPanel.Position = UDim2.new(0.5, 0, 1, -12)
	end
end

-- Where the tutorial hint may sit while building: right of the header and
-- steps, so it never covers Done. Design units; nil when not building.
function BuildController.hintWidth(): number?
	if not BuildController.isActive() or not screen then
		return nil
	end
	local view = screen.AbsoluteSize / UIController.getScale()
	return math.max(view.X - (MARGIN + STEPS_W + MARGIN) - MARGIN, 200)
end

function BuildController.init()
	-- Under the HUD (10) so toasts show on top; the HUD stats are hidden in build mode.
	screen = UIController.newScreen("PCFlipBuild", 9)
	screen.Enabled = false

	-- Header: title, cash, Done
	header = make("Frame", {
		Name = "Header",
		BackgroundColor3 = Colors.Ink,
		BackgroundTransparency = Theme.HudTransparency,
		Size = UDim2.fromOffset(STEPS_W, Theme.TouchTarget),
		Position = UDim2.fromOffset(16, 12),
		Parent = screen,
	}, { Components.corner(Theme.Radius.Pill) })
	UIController.scaled(header)
	Components.label({
		text = "Workbench",
		size = UDim2.new(0, 130, 1, 0),
		position = UDim2.fromOffset(18, 0),
		font = Theme.Fonts.Heavy,
		textSize = Theme.TextSize.Label,
	}).Parent = header
	cashText = Components.label({
		name = "Cash",
		text = "$0",
		size = UDim2.new(0, 80, 1, 0),
		position = UDim2.fromOffset(140, 0),
		font = Theme.Fonts.Bold,
		color = Colors.Accent,
	})
	cashText.Parent = header
	Components.button({
		name = "Done",
		text = "Done",
		size = UDim2.fromOffset(90, Theme.TouchTarget - 10),
		position = UDim2.new(1, -5, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		style = "Primary",
		onActivated = requestExit,
	}).Parent = header

	-- Steps panel (left)
	stepsPanel = Components.panel({
		Name = "Steps",
		Size = UDim2.new(0, STEPS_W, 1, -(12 + Theme.TouchTarget + 12 + TRAY_H + 24)),
		Position = UDim2.fromOffset(16, 12 + Theme.TouchTarget + 12),
		Parent = screen,
	})
	UIController.scaled(stepsPanel)
	stepsList = make("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -16, 1, -16),
		Position = UDim2.fromOffset(8, 8),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Colors.Line,
		Selectable = false,
		Parent = stepsPanel,
	}, { Components.list(Enum.FillDirection.Vertical, Theme.Spacing.S, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top) })

	-- Tray (bottom)
	trayPanel = Components.panel({
		Name = "Tray",
		Size = UDim2.new(0, 900, 0, TRAY_H),
		Position = UDim2.new(0.5, 0, 1, -12),
		AnchorPoint = Vector2.new(0.5, 1),
		Parent = screen,
	})
	UIController.scaled(trayPanel)
	tray = make("ScrollingFrame", {
		Name = "Cards",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -20, 1, -16),
		Position = UDim2.fromOffset(10, 8),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Colors.Line,
		Selectable = false,
		Parent = trayPanel,
	}, { Components.list(Enum.FillDirection.Horizontal, Theme.Spacing.S, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top) })
	trayEmpty = Components.label({
		text = "No loose parts. Buy some on KerbSide, then open the boxes here.",
		size = UDim2.new(1, -40, 1, 0),
		position = UDim2.fromOffset(20, 0),
		color = Colors.TextDim,
		alignX = Enum.TextXAlignment.Center,
	})
	trayEmpty.Parent = trayPanel

	-- Message strip (above the tray)
	strip = make("Frame", {
		Name = "Strip",
		BackgroundColor3 = Colors.Ink,
		BackgroundTransparency = 0.15,
		Size = UDim2.fromOffset(720, STRIP_H),
		Position = UDim2.new(0.5, 0, 1, -(12 + TRAY_H + 10)),
		AnchorPoint = Vector2.new(0.5, 1),
		Parent = screen,
	}, { Components.corner(Theme.Radius.Pill) })
	UIController.scaled(strip)
	stripText = Components.label({
		name = "Text",
		text = "",
		size = UDim2.new(1, -24, 1, 0),
		position = UDim2.fromOffset(22, 0),
		font = Theme.Fonts.Bold,
		textSize = Theme.TextSize.Body,
	})
	stripText.Parent = strip
	stripButton = Components.button({
		name = "Action",
		text = "Install",
		size = UDim2.fromOffset(160, STRIP_H - 8),
		position = UDim2.new(1, -4, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		style = "Primary",
		onActivated = function()
			if stripAction then
				stripAction()
			end
		end,
	})
	stripButton.Visible = false
	stripButton.Parent = strip

	assemblyPanel = Components.panel({
		Name = "Assembly", Size = UDim2.new(1, -24, 0, 110),
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12),
		Visible = false, Parent = screen,
	})
	make("UISizeConstraint", { MaxSize = Vector2.new(460, 110), Parent = assemblyPanel })
	instruction = Components.label({
		text = "", size = UDim2.new(1, -24, 0, 36), position = UDim2.fromOffset(12, 0),
		font = Theme.Fonts.Bold, textSize = Theme.TextSize.Body,
	})
	instruction.Parent = assemblyPanel
	local track = make("Frame", {
		BackgroundColor3 = Colors.Line, BorderSizePixel = 0, Parent = assemblyPanel,
		Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -24, 0, 4),
	})
	progress = make("Frame", { BackgroundColor3 = Colors.Accent, BorderSizePixel = 0, Parent = track })
	local cancel = Components.button({
		name = "Cancel", text = "Cancel", size = UDim2.fromOffset(84, 48),
		position = UDim2.fromOffset(12, 50), style = "Secondary", textSize = Theme.TextSize.Body,
		onActivated = function()
			local step = current
			if step then
				call("cancel", step.token)
			end
		end,
	})
	cancel.Parent = assemblyPanel
	advance = Components.button({
		name = "Advance", text = "", size = UDim2.new(1, -116, 0, 48),
		position = UDim2.fromOffset(104, 50), style = "Primary", textSize = Theme.TextSize.Body,
		onActivated = function()
			if current and stripAction then
				stripAction()
			end
		end,
	})
	advance.TextWrapped = true
	advance.Parent = assemblyPanel
	advance.NextSelectionLeft = cancel
	cancel.NextSelectionRight = advance
	soften(stepsPanel)
	soften(trayPanel)
	soften(assemblyPanel)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	UIController.ScaleChanged:Connect(function()
		layout()
	end)
	layout()
	Net.event("BuildState").OnClientEvent:Connect(onState)
end

-- What's on the bench and picked right now (the tutorial points at it).
function BuildController.getState(): { partIds: { string }, panelClosed: boolean, selectedUid: string? }
	local partIds = {}
	for _, view in parts do
		table.insert(partIds, view.partId)
	end
	return { partIds = partIds, panelClosed = panelClosed, selectedUid = selectedUid }
end

-- True while build mode is open (other controllers can check this).
function BuildController.isActive(): boolean
	return active
end

return BuildController

--!strict
-- Shows a new player what to do next (GDD 5.10): one line of text, and a
-- pointer to the exact thing to use, in the room (beam, arrow, outline) or on
-- the screen (a pulsing frame). The server decides which step the player is on
-- (attribute TutorialStep); this works out the next click from what's open.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local IconConfig = require(Shared.IconConfig)
local Net = require(Shared.Net)
local PartCatalog = require(Shared.PartCatalog)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.UI.Components)
local UIController = require(script.Parent.UIController)
local SoundController = require(script.Parent.SoundController)
local MovementController = require(script.Parent.MovementController)
local DesktopController = require(script.Parent.DesktopController)
local BuildController = require(script.Parent.BuildController)
local TestController = require(script.Parent.TestController)
local InventoryController = require(script.Parent.InventoryController)
local SellingController = require(script.Parent.SellingController)
local ToastController = require(script.Parent.ToastController)

local TutorialController = {}

local T = Config.Tutorial
local Colors = Theme.Colors
local make = Components.make
local player = Players.LocalPlayer

local CARD_HEIGHT = Theme.TouchTarget -- one slim line, tall enough for the skip button
local CARD_WIDTH_ROOM = 560 -- design units, at most half the screen (between the thumb controls)
local CARD_WIDTH_FULL = 620 -- over the desk PC, bench and test monitor
local ROOM_MAX_SCREEN = 0.5
local CARD_BOTTOM = 18 -- design units above the bottom edge in the room
local DESKTOP_BAR_CLEAR = 70 -- design units kept free at each end of a title bar (its X)
local DESKTOP_ICONS_W = 360 -- design units of desktop icons on the left
local RING_PAD = 6
local ARROW_SIZE = 46
local ARROW_UP = 3 -- studs above the target
local DOOR_TO_WALL = 3 -- studs from the delivery point to the front wall

-- What to say and what to point at. No target: just read (or wait).
type Hint = { text: string, gui: GuiObject?, world: BasePart?, outline: Instance? }

local screen: ScreenGui
local card: CanvasGroup
local cardText: TextLabel
local countText: TextLabel
local ring: Frame
local arrow: GuiObject
local running = Trove.new() -- lives while the tutorial runs
local worldTrove = Trove.new() -- the beam, arrow and outline
local worldTarget: BasePart? = nil
local isRunning = false

-- Finding things -------------------------------------------------------------------

local function step(): number
	local value = player:GetAttribute("TutorialStep")
	return if type(value) == "number" then value else T.Done
end

local function plot(): Instance?
	local plots = Workspace:FindFirstChild(Config.Plots.FolderName)
	return plots and plots:FindFirstChild(Config.Plots.ModelPrefix .. tostring(player:GetAttribute("PlotIndex")))
end

local function room(...: string): Instance?
	local current = plot()
	current = current and current:FindFirstChild(Config.Plots.BedroomName)
	for _, name in { ... } do
		current = current and current:FindFirstChild(name)
	end
	return current
end

local function part(instance: Instance?): BasePart?
	return if instance and instance:IsA("BasePart") then instance else nil
end

-- A visible GuiObject with this name somewhere under `root`.
local function find(root: Instance?, name: string): GuiObject?
	if not root then
		return nil
	end
	for _, descendant in root:GetDescendants() do
		if descendant.Name == name and descendant:IsA("GuiObject") and descendant.Visible and descendant.AbsoluteSize.X > 1 then
			local shown = true
			local parent = descendant.Parent
			while parent and parent ~= root do
				if parent:IsA("GuiObject") and not parent.Visible then
					shown = false
					break
				end
				parent = parent.Parent
			end
			if shown then
				return descendant
			end
		end
	end
	return nil
end

-- The player's own parcel that still has to be opened.
local function parcel(): Model?
	local boxes = plot()
	boxes = boxes and boxes:FindFirstChild(Config.Delivery.BoxFolderName)
	if boxes then
		for _, box in boxes:GetChildren() do
			if box:IsA("Model") and box:GetAttribute("OwnerUserId") == player.UserId and box:GetAttribute("State") ~= "Empty" then
				return box
			end
		end
	end
	return nil
end

-- Hints ------------------------------------------------------------------------------

local function atDesk(text: string): Hint
	if TestController.isOpen() then
		return { text = "Go back to the bench.", gui = find(player.PlayerGui, "BackToBench") }
	elseif BuildController.isActive() then
		return { text = "Leave the workbench.", gui = find(player.PlayerGui:FindFirstChild("PCFlipBuild"), "Done") }
	end
	return { text = text, world = part(room("Desk", "PromptAnchor")), outline = room("Desk", "Monitor") }
end

local function app(id: string, text: string): (Instance?, Hint?)
	local window = DesktopController.window(id)
	if window then
		return window, nil
	end
	return nil, { text = text, gui = DesktopController.icon(id) }
end

local hints: { [string]: () -> Hint } = {}

function hints.UsePc(): Hint
	return atDesk("This is your room. Walk to the desk and use your PC.")
end

function hints.Buy(): Hint
	if not DesktopController.isOpen() then
		return atDesk("Use your PC to find something to fix up.")
	end
	local window, open = app("Marketplace", "Open KerbSide. People sell their old PC parts there.")
	if open then
		return open
	end
	local ok = find(window, "Ok")
	if ok then
		return { text = "Confirm it.", gui = ok }
	end
	local id = player:GetAttribute("TutorialListing")
	local row = if type(id) == "string" then find(window, id) else nil
	if type(id) == "string" and DesktopController.selectedListing() == id then
		return { text = "It only needs its RAM put back in. Buy it!", gui = find(window, "Buy") }
	elseif row then
		return { text = "This old PC is a bargain. Take a look.", gui = row }
	end
	return { text = "Look through all listings.", gui = find(window, "All") }
end

function hints.Unpack(): Hint
	local box = parcel()
	if DesktopController.isOpen() then
		return { text = "Your PC is on its way! Shut down and listen for the doorbell.", gui = DesktopController.exitButton() }
	elseif not box then
		return { text = "Any moment now ...", world = part(room("Door", "DeliveryPoint")) }
	end
	local body = box.PrimaryPart
	local state = box:GetAttribute("State")
	if state == "Carried" then
		return { text = "Carry it to the workbench and put it down.", world = part(room("Bench", "BoxDropAnchor")), outline = room("Bench", "Top") }
	elseif state == "Bench" then
		return { text = "Open the box!", world = body, outline = box }
	end
	return { text = "Ding dong! Pick up your parcel at the door.", world = body, outline = box }
end

function hints.Install(): Hint
	if DesktopController.isOpen() then
		return { text = "Shut down the PC. There's work to do.", gui = DesktopController.exitButton() }
	elseif not BuildController.isActive() then
		return { text = "Sit down at the workbench to build.", world = part(room("Bench", "BuildAnchor")), outline = room("Bench", "Stool") }
	end
	local gui = player.PlayerGui:FindFirstChild("PCFlipBuild")
	local advance = find(gui, "Advance")
	if advance then
		return { text = "Follow the steps, one click at a time.", gui = advance }
	end
	local bench = BuildController.getState()
	local hasRam = false
	for _, partId in bench.partIds do
		local def = PartCatalog.get(partId)
		hasRam = hasRam or (def ~= nil and def.category == "RAM")
	end
	if not hasRam then
		if bench.selectedUid then
			local view = InventoryController.get(bench.selectedUid)
			local def = view and PartCatalog.get(view.partId)
			if def and def.category == "RAM" then
				return { text = "Green means it fits. Install it.", gui = find(gui, "Action") }
			end
		end
		for _, view in InventoryController.list() do
			local def = PartCatalog.get(view.partId)
			if def and def.category == "RAM" then
				return { text = "Here's the loose RAM. Pick it.", gui = find(gui, view.uid) }
			end
		end
		return { text = "This PC still needs RAM. Buy a stick on KerbSide." }
	end
	return { text = "Looks complete! Close the side panel.", gui = find(gui, "Action") }
end

function hints.Test(): Hint
	if TestController.isOpen() then
		return { text = "One beep is good. Let the test finish." }
	elseif DesktopController.isOpen() then
		return { text = "Shut down the PC. Your build is waiting.", gui = DesktopController.exitButton() }
	elseif not BuildController.isActive() then
		return { text = "Sit down at the workbench and test your PC.", world = part(room("Bench", "BuildAnchor")), outline = room("Bench", "Stool") }
	elseif not BuildController.getState().panelClosed then
		return hints.Install()
	end
	return { text = "Does it work? Power it on!", gui = find(player.PlayerGui:FindFirstChild("PCFlipBuild"), "Action") }
end

function hints.List(): Hint
	if not DesktopController.isOpen() then
		return atDesk("It works! Now sell it. Go back to your desk PC.")
	end
	local window, open = app("MyListings", "Open My Listings.")
	if open then
		return open
	end
	local sell = find(window, "Put it up for sale")
	if sell then
		return { text = "The green line is the market price. That's a fair price to ask.", gui = sell }
	end
	local bench = find(window, "bench")
	if bench then
		return { text = "Pick the PC on your workbench.", gui = bench }
	end
	return { text = "Press Sell something.", gui = find(window, "Mode") }
end

function hints.Sell(): Hint
	local onTheWay = false
	local stored: string? = nil
	local listed = false
	for _, listing in SellingController.listings() do
		onTheWay = onTheWay or listing.state == "Sold"
		if listing.category == "JunkPC" then
			if listing.state == "Stored" then
				stored = listing.uid
			elseif listing.state == "Listed" then
				listed = true
			end
		end
	end
	if onTheWay then
		if DesktopController.isOpen() then
			return { text = "Sold! Shut down and watch the buyer pick it up.", gui = DesktopController.exitButton() }
		end
		return { text = "Here comes your buyer!", world = part(room("SaleMat")) }
	end
	if not listed then
		if not stored then
			return hints.List()
		elseif not DesktopController.isOpen() then
			return atDesk("Your PC is stored. Put it back up for sale.")
		end
		local window, open = app("MyListings", "Open My Listings to sell your stored PC.")
		if open then
			return open
		end
		local relist = find(window, "Sell again")
		return {
			text = if relist then "Sell your PC again." else "Select your stored PC in My Listings.",
			gui = relist or find(window, stored) or find(window, "Mode"),
		}
	end
	local waiting = nil
	for _, offer in SellingController.offers() do
		if offer.open then
			waiting = offer
		end
	end
	if not DesktopController.isOpen() then
		return atDesk(if waiting then "You have an offer! Answer it on your PC." else "Buyers write to you on your PC. Go and look.")
	elseif not waiting then
		return { text = "Now wait for a buyer. It won't take long." }
	end
	local window, open = app("Messages", "Someone wants your PC! Open Messages.")
	if open then
		return open
	end
	local accept = find(window, "Accept")
	if accept then
		return { text = "Take the money, or ask for more. It's up to you!", gui = accept }
	end
	return { text = "Read the offer.", gui = find(window, waiting.id) }
end

-- Pointers -----------------------------------------------------------------------------

local function clearWorld()
	worldTarget = nil
	worldTrove:Clean()
end

-- From outside, the way to anything in the room goes through the door.
local function wayTo(root: BasePart, target: BasePart): BasePart
	local bedroom = room()
	local door = part(room("Door", "DeliveryPoint"))
	if not bedroom or not bedroom:IsA("Model") or not door then
		return target
	end
	local pivot = bedroom:GetPivot()
	local wall = pivot:PointToObjectSpace(door.Position).Z - DOOR_TO_WALL
	local outside = pivot:PointToObjectSpace(root.Position).Z < wall
	return if outside and pivot:PointToObjectSpace(target.Position).Z > wall then door else target
end

-- Keeps the arrow above the target, or at the screen's edge on its side when
-- the target is out of view.
local function moveArrow()
	local camera = Workspace.CurrentCamera
	if not worldTarget or not camera then
		return
	end
	local above = worldTarget.Position + Vector3.new(0, ARROW_UP, 0)
	local point = camera:WorldToScreenPoint(above)
	local size = screen.AbsoluteSize
	local x, y = point.X, point.Y
	local half = ARROW_SIZE
	local rotation = 0
	if point.Z < 0 or x < half or x > size.X - half or y > size.Y - half then
		local onRight = camera.CFrame:PointToObjectSpace(above).X > 0
		-- On the left, stay clear of the menu rail (settings button).
		local rail = (16 + Theme.TouchTarget + 8) * UIController.getScale()
		x = if onRight then size.X - half else rail + half
		y = size.Y * 0.5
		rotation = if onRight then -90 else 90
	end
	-- Keep the arrow off the hint: below it when it's at the top, above it at the bottom.
	local cardTop = card.AbsolutePosition.Y - screen.AbsolutePosition.Y
	if card.AnchorPoint.Y > 0.5 then
		y = math.min(y, cardTop - half)
	else
		y = math.max(y, cardTop + card.AbsoluteSize.Y + half)
	end
	local bob = if rotation == 0 then math.sin(os.clock() * 5) * 6 else 0
	arrow.Position = UDim2.fromOffset(x, y + bob)
	arrow.Rotation = rotation
end

local function pointAt(target: BasePart, outline: Instance?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		clearWorld()
		return
	end
	local way = wayTo(root, target)
	if worldTarget == way and root:FindFirstChild("TutorialFrom") then
		return
	end
	clearWorld()
	worldTarget = way
	local from = worldTrove:Add(make("Attachment", { Name = "TutorialFrom", Position = Vector3.new(0, -2.4, 0), Parent = root }))
	local to = worldTrove:Add(make("Attachment", { Name = "TutorialTo", Parent = way }))
	worldTrove:Add(make("Beam", {
		Name = "TutorialBeam",
		Attachment0 = from,
		Attachment1 = to,
		Color = ColorSequence.new(Colors.Accent),
		LightEmission = 0.4,
		LightInfluence = 0,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 0.15) }),
		Width0 = 0.35,
		Width1 = 0.7,
		FaceCamera = true,
		Segments = 1,
		Parent = way,
	}))
	arrow.Visible = true
	worldTrove:Connect(RunService.RenderStepped, moveArrow)
	worldTrove:Add(function()
		arrow.Visible = false
	end)
	if outline then
		worldTrove:Add(make("Highlight", {
			Name = "TutorialOutline",
			Adornee = outline,
			FillTransparency = 1,
			OutlineColor = Colors.Accent,
			Parent = player.PlayerGui,
		}))
	end
end

local function frameGui(target: GuiObject?)
	if not target then
		ring.Visible = false
		return
	end
	local origin = screen.AbsolutePosition
	local position = target.AbsolutePosition - origin - Vector2.one * RING_PAD
	local size = target.AbsoluteSize + Vector2.one * RING_PAD * 2
	ring.Position = UDim2.fromOffset(position.X, position.Y)
	ring.Size = UDim2.fromOffset(size.X, size.Y)
	ring.Visible = true
end

local function setText(text: string)
	if cardText.Text ~= text then
		cardText.Text = text
		card.GroupTransparency = 0.6
		TweenUtil.play(card, Theme.Motion.Normal, { GroupTransparency = 0 })
	end
end

local function refresh()
	local name = T.Steps[step()]
	local hint = hints[name]()
	countText.Text = `{step()}/{#T.Steps}`
	setText(hint.text)
	-- A slim hint at the bottom centre in the room (between the thumb
	-- controls on phones); over the title bar on the desk PC, bench and monitor.
	local fullScreen = DesktopController.isOpen() or TestController.isOpen() or BuildController.isActive()
	local scale = UIController.getScale()
	local benchWidth = BuildController.hintWidth()
	if benchWidth and not TestController.isOpen() then
		-- At the bench: top-right, clear of the header, Done and the steps.
		card.AnchorPoint = Vector2.new(1, 0)
		card.Size = UDim2.fromOffset(math.min(CARD_WIDTH_FULL, benchWidth), CARD_HEIGHT)
		card.Position = UDim2.new(1, -16 * scale, 0, 12 * scale)
		ToastController.setBottomInset(0)
	elseif DesktopController.isOpen() and not TestController.isOpen() then
		-- On the desk PC: over the front window's title bar (clear of its X),
		-- or top-right of an empty desktop, clear of the app icons. The desktop
		-- ignores the screen insets, so place by absolute positions.
		local bar = DesktopController.topTitleBar()
		local origin = screen.AbsolutePosition
		if bar then
			local width = math.min(CARD_WIDTH_FULL, bar.AbsoluteSize.X / scale - 2 * DESKTOP_BAR_CLEAR)
			card.AnchorPoint = Vector2.new(0.5, 0.5)
			card.Size = UDim2.fromOffset(width, CARD_HEIGHT)
			local center = bar.AbsolutePosition + bar.AbsoluteSize / 2 - origin
			card.Position = UDim2.fromOffset(center.X, center.Y)
		else
			local view = screen.AbsoluteSize / scale
			card.AnchorPoint = Vector2.new(1, 0)
			card.Size = UDim2.fromOffset(math.min(CARD_WIDTH_FULL, view.X - DESKTOP_ICONS_W), CARD_HEIGHT)
			card.Position = UDim2.new(1, -16 * scale, 0, 12 * scale)
		end
		ToastController.setBottomInset(0)
	elseif fullScreen then
		card.AnchorPoint = Vector2.new(0.5, 0)
		card.Size = UDim2.fromOffset(CARD_WIDTH_FULL, CARD_HEIGHT)
		card.Position = UDim2.new(0.5, 0, 0, 6)
		ToastController.setBottomInset(0)
	else
		local width = math.min(CARD_WIDTH_ROOM, screen.AbsoluteSize.X * ROOM_MAX_SCREEN / scale)
		card.AnchorPoint = Vector2.new(0.5, 1)
		card.Size = UDim2.fromOffset(width, CARD_HEIGHT)
		card.Position = UDim2.new(0.5, 0, 1, -CARD_BOTTOM * scale)
		ToastController.setBottomInset((CARD_HEIGHT + CARD_BOTTOM) * scale)
	end
	frameGui(hint.gui)
	if hint.world then
		pointAt(hint.world, hint.outline)
	else
		clearWorld()
	end
end

-- Running ---------------------------------------------------------------------------------

local function stop()
	if not isRunning then
		return
	end
	isRunning = false
	ToastController.setBottomInset(0)
	running:Clean()
	clearWorld()
	ring.Visible = false
	local out = TweenUtil.play(card, Theme.Motion.Normal, { GroupTransparency = 1 })
	out.Completed:Once(function()
		if not isRunning then
			screen.Enabled = false
		end
	end)
end

local function run()
	if isRunning or T.Steps[step()] == nil then
		return
	end
	isRunning = true
	screen.Enabled = true
	card.GroupTransparency = 1
	TweenUtil.play(card, Theme.Motion.Normal, { GroupTransparency = 0 })
	running:Add(DesktopController.Opened:Connect(function()
		Net.event("TutorialAction"):FireServer("pcOpened")
	end))
	running:Add(task.spawn(function()
		while true do
			if T.Steps[step()] then
				local ok, err = pcall(refresh)
				if not ok then
					warn("[Tutorial] " .. tostring(err))
				end
			end
			task.wait(T.RefreshSeconds)
		end
	end))
end

-- The view from behind the player, towards their house (they spawn facing it).
local function behindPlayer(): CFrame?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	return CFrame.lookAt(root.Position - root.CFrame.LookVector * 11 + Vector3.new(0, 5.5, 0), root.Position + Vector3.new(0, 1.5, 0))
end

-- Before the loading screen fades on a very first join: look at the house from
-- outside. Returns a function that flies in to the player.
function TutorialController.intro(): () -> ()
	local camera = Workspace.CurrentCamera
	local bedroom = room()
	if step() ~= 1 or not camera or not bedroom or not bedroom:IsA("Model") then
		local view = behindPlayer()
		if camera and view then
			camera.CFrame = view -- the camera script keeps this direction
		end
		return function() end
	end
	local pivot = bedroom:GetPivot()
	local release = MovementController.freeze("Intro")
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt((pivot * CFrame.new(T.IntroOffset)).Position, (pivot * CFrame.new(T.IntroLookOffset)).Position)
	return function()
		local target = behindPlayer() or camera.CFrame
		local tween = TweenUtil.play(camera, TweenInfo.new(T.IntroSeconds, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), { CFrame = target })
		tween.Completed:Wait()
		camera.CameraType = Enum.CameraType.Custom
		release()
	end
end

function TutorialController.start()
	player:GetAttributeChangedSignal("TutorialStep"):Connect(function()
		if T.Steps[step()] then
			if isRunning and step() > 1 then
				SoundController.playUi("Success")
			end
			run()
		else
			stop()
		end
	end)
	run()
end

function TutorialController.init()
	screen = UIController.newScreen("PCFlipTutorial", 20)
	screen.Enabled = false

	card = make("CanvasGroup", {
		Name = "Card",
		BackgroundColor3 = Colors.Ink,
		BackgroundTransparency = 0.06, -- solid enough that a window title never shows through
		Size = UDim2.fromOffset(CARD_WIDTH_ROOM, CARD_HEIGHT),
		Position = UDim2.new(0.5, 0, 1, -CARD_BOTTOM),
		AnchorPoint = Vector2.new(0.5, 1),
		Parent = screen,
	}, { Components.corner(Theme.Radius.Pill) })
	UIController.scaled(card)
	countText = Components.label({
		name = "Count",
		text = "",
		size = UDim2.fromOffset(40, CARD_HEIGHT),
		position = UDim2.fromOffset(18, 0),
		font = Theme.Fonts.Heavy,
		textSize = Theme.TextSize.Small,
		color = Colors.Accent,
	})
	countText.Parent = card
	cardText = Components.label({
		name = "Text",
		text = "",
		size = UDim2.new(1, -(58 + CARD_HEIGHT + 6), 1, 0),
		position = UDim2.fromOffset(58, 0),
		font = Theme.Fonts.Medium,
		textSize = Theme.TextSize.Small,
	})
	cardText.TextWrapped = true
	cardText.TextTruncate = Enum.TextTruncate.None
	cardText.Parent = card

	-- Skipping takes two taps, so it doesn't happen by accident: a quiet ✕,
	-- then "Sure?".
	local sure = false
	local skip: TextButton
	local skipIcon: ImageLabel? = nil
	local closeImage = IconConfig.hud("Close")
	skip = Components.button({
		name = "Skip",
		text = if closeImage then "" else "Skip",
		size = UDim2.fromOffset(CARD_HEIGHT, CARD_HEIGHT),
		position = UDim2.new(1, 0, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		style = "Ghost",
		textSize = 14,
		onActivated = function()
			if sure then
				Net.event("TutorialAction"):FireServer("skip")
				return
			end
			sure = true
			skip.Text = "Sure?"
			if skipIcon then
				skipIcon.Visible = false
			end
			task.delay(T.SkipConfirmSeconds, function()
				sure = false
				skip.Text = if skipIcon then "" else "Skip"
				if skipIcon then
					skipIcon.Visible = true
				end
			end)
		end,
	})
	skip.BackgroundTransparency = 1
	if closeImage then
		skipIcon = make("ImageLabel", {
			Name = "Icon",
			BackgroundTransparency = 1,
			Image = closeImage,
			ImageTransparency = 0.2,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(0.6, 0.6),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Parent = skip,
		})
	end
	skip.Parent = card

	local pointer = IconConfig.hud("Pointer")
	arrow = if pointer
		then make("ImageLabel", {
			Name = "Arrow",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(ARROW_SIZE, ARROW_SIZE),
			Image = pointer,
			ScaleType = Enum.ScaleType.Fit,
			Visible = false,
			ZIndex = 0,
			Parent = screen,
		})
		else make("TextLabel", {
		Name = "Arrow",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(ARROW_SIZE, ARROW_SIZE),
		Text = "▼",
		FontFace = Theme.Retro.SymbolFont,
		TextScaled = true,
		TextColor3 = Colors.Accent,
		Visible = false,
		ZIndex = 0,
		Parent = screen,
	}, { make("UIStroke", { Color = Colors.Ink, Thickness = 2.5 }) })

	ring = make("Frame", {
		Name = "Ring",
		BackgroundColor3 = Colors.Accent,
		BackgroundTransparency = 0.85,
		Visible = false,
		Active = false,
		Parent = screen,
	}, { Components.corner(Theme.Radius.Small) })
	local stroke = Components.stroke(Colors.Accent, 3)
	stroke.Parent = ring
	TweenUtil.play(stroke, TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 6, Transparency = 0.4 })
end

return TutorialController

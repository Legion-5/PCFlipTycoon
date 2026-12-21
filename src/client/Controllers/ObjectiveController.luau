--!strict
-- The objective tracker (GDD 5.10): one goal at a time in the top-left corner,
-- worked out by Shared.Objectives from what the client knows. Takes over when
-- the tutorial is finished or skipped.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Net = require(Shared.Net)
local Objectives = require(Shared.Objectives)
local Progression = require(Shared.Progression)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.UI.Components)
local HudController = require(script.Parent.HudController)
local InventoryController = require(script.Parent.InventoryController)
local SellingController = require(script.Parent.SellingController)

local ObjectiveController = {}

local Colors = Theme.Colors
local player = Players.LocalPlayer

local WIDTH = 300
local HEIGHT = 74

local card: CanvasGroup
local titleText: TextLabel
local hintText: TextLabel
local unlockText: TextLabel
local bench: any = nil -- the last BuildSnapshot
local shownKey = ""
local queued = false

local function level(): number
	local xp = player:GetAttribute("XP")
	return Progression.levelForXp(if type(xp) == "number" then xp else 0)
end

local function boxesFolder(): Instance?
	local plots = Workspace:FindFirstChild(Config.Plots.FolderName)
	local plot = plots and plots:FindFirstChild(Config.Plots.ModelPrefix .. tostring(player:GetAttribute("PlotIndex")))
	return plot and plot:FindFirstChild(Config.Delivery.BoxFolderName)
end

local function gather(): Objectives.State
	local offers = 0
	for _, offer in SellingController.offers() do
		offers += if offer.open then 1 else 0
	end
	local boxes = 0
	local folder = boxesFolder()
	for _, box in if folder then folder:GetChildren() else {} do
		if box:GetAttribute("OwnerUserId") == player.UserId and box:GetAttribute("State") ~= "Empty" then
			boxes += 1
		end
	end
	local onTheWay: { string } = {}
	local raw = player:GetAttribute("OnTheWay")
	if type(raw) == "string" and raw ~= "" then
		onTheWay = string.split(raw, ",")
	end
	local inventory: { string } = {}
	for _, view in InventoryController.list() do
		if view.status ~= "Faulty" then
			table.insert(inventory, view.partId)
		end
	end
	local installed: { string } = {}
	if type(bench) == "table" and type(bench.parts) == "table" then
		for _, part in bench.parts do
			table.insert(installed, part.partId)
		end
	end
	return {
		level = level(),
		offers = offers,
		boxes = boxes,
		onTheWay = onTheWay,
		benchParts = installed,
		panelClosed = type(bench) == "table" and bench.panelClosed == true,
		testOutcome = if type(bench) == "table" then bench.lastTestOutcome else nil,
		faultPartId = if type(bench) == "table" then bench.faultPartId else nil,
		inventory = inventory,
	}
end

local function refresh()
	queued = false
	local done = player:GetAttribute("TutorialStep") == Config.Tutorial.Done
	card.Visible = done
	if not done then
		return
	end
	local objective = Objectives.next(gather())
	titleText.Text = objective.title
	hintText.Text = objective.hint
	unlockText.Text = "Next: " .. Objectives.nextUnlock(level())
	if objective.key ~= shownKey then
		shownKey = objective.key
		card.GroupTransparency = 0.7
		TweenUtil.play(card, Theme.Motion.Slow, { GroupTransparency = 0 })
	end
end

-- Many things change at once; one refresh per moment is enough.
local function queue()
	if not queued then
		queued = true
		task.delay(0.15, refresh)
	end
end

function ObjectiveController.init()
	card = Components.make("CanvasGroup", {
		Name = "Objective",
		BackgroundColor3 = Colors.Ink,
		BackgroundTransparency = Theme.HudTransparency,
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Visible = false,
	}, { Components.corner(Theme.Radius.Large) })
	Components.make("Frame", { Name = "Bar", BackgroundColor3 = Colors.Accent, BorderSizePixel = 0, Size = UDim2.new(0, 3, 1, -24), Position = UDim2.fromOffset(12, 12), Parent = card }, { Components.corner(Theme.Radius.Pill) })
	titleText = Components.label({ name = "Title", text = "", size = UDim2.new(1, -40, 0, 24), position = UDim2.fromOffset(26, 8), font = Theme.Fonts.Heavy, textSize = Theme.TextSize.Body })
	titleText.Parent = card
	hintText = Components.label({ name = "Hint", text = "", size = UDim2.new(1, -40, 0, 20), position = UDim2.fromOffset(26, 31), textSize = 15, font = Theme.Fonts.Medium })
	hintText.Parent = card
	unlockText = Components.label({ name = "Unlock", text = "", size = UDim2.new(1, -40, 0, 18), position = UDim2.fromOffset(26, 51), textSize = 13, color = Colors.TextDim })
	unlockText.Parent = card
	HudController.addBelowStats(card)

	Net.event("BuildState").OnClientEvent:Connect(function(_: unknown, snapshot: unknown)
		if type(snapshot) == "table" then
			bench = snapshot
			queue()
		end
	end)
	Net.event("Delivery").OnClientEvent:Connect(queue)
	InventoryController.Changed:Connect(queue)
	SellingController.Changed:Connect(function()
		-- Listing a PC empties the bench without a build event.
		task.spawn(function()
			ObjectiveController.fetchBench()
		end)
	end)
	for _, name in { "OnTheWay", "XP", "TutorialStep" } do
		player:GetAttributeChangedSignal(name):Connect(queue)
	end
end

function ObjectiveController.fetchBench()
	local ok, snapshot = pcall(function(): any
		return Net.func("GetBuild"):InvokeServer()
	end)
	if ok and type(snapshot) == "table" then
		bench = snapshot
	end
	queue()
end

return ObjectiveController

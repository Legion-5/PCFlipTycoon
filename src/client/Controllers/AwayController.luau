--!strict
-- "While you were away" (GDD 5.11): offers and parcels that came in since the
-- last visit. Shown once after joining, and only if something happened.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Net = require(Shared.Net)
local Format = require(Shared.Util.Format)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.UI.Components)
local UIController = require(script.Parent.UIController)
local InputController = require(script.Parent.InputController)
local SoundController = require(script.Parent.SoundController)

local AwayController = {}

local Colors = Theme.Colors
local WIDTH = 520
local ROW_H = 58
local MAX_ROWS = 4

local function duration(seconds: number): string
	if seconds < 3600 then
		return `{math.max(1, seconds // 60)} min`
	elseif seconds < 86400 then
		return `{seconds // 3600} h`
	end
	return `{seconds // 86400} days`
end

local function show(seconds: number, rows: { { title: string, detail: string } })
	local screen = UIController.newScreen("PCFlipAway", 40, true)
	local dim: TextButton = Components.make("TextButton", { Name = "Dim", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Selectable = false, Parent = screen })
	local count = math.min(#rows, MAX_ROWS)
	local panel: CanvasGroup = Components.make("CanvasGroup", {
		Name = "Panel",
		BackgroundColor3 = Colors.Ink,
		GroupTransparency = 1,
		Size = UDim2.fromOffset(WIDTH, 96 + count * (ROW_H + 8) + 84),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Active = true,
		Parent = screen,
	}, { Components.corner(Theme.Radius.Large), Components.stroke() })
	UIController.scaled(panel)
	Components.label({ text = "While you were away", size = UDim2.new(1, -48, 0, 36), position = UDim2.fromOffset(24, 18), font = Theme.Fonts.Heavy, textSize = Theme.TextSize.Title }).Parent = panel
	Components.label({ text = `You were gone for {duration(seconds)}.`, size = UDim2.new(1, -48, 0, 24), position = UDim2.fromOffset(24, 54), color = Colors.TextDim, textSize = Theme.TextSize.Small }).Parent = panel
	for i = 1, count do
		local row: Frame = Components.make("Frame", {
			Name = "Row",
			BackgroundColor3 = Colors.InkSoft,
			Size = UDim2.new(1, -48, 0, ROW_H),
			Position = UDim2.fromOffset(24, 92 + (i - 1) * (ROW_H + 8)),
			Parent = panel,
		}, { Components.corner(Theme.Radius.Medium) })
		Components.label({ text = rows[i].title, size = UDim2.new(1, -28, 0, 26), position = UDim2.fromOffset(14, 5), font = Theme.Fonts.Bold }).Parent = row
		Components.label({ text = rows[i].detail, size = UDim2.new(1, -28, 0, 22), position = UDim2.fromOffset(14, 30), textSize = Theme.TextSize.Small, color = Colors.Accent }).Parent = row
	end

	local closed = false
	local popBack: () -> () = function() end
	local function close()
		if closed then
			return
		end
		closed = true
		popBack()
		SoundController.playUi("Close")
		TweenUtil.play(dim, Theme.Motion.Normal, { BackgroundTransparency = 1 })
		local out = TweenUtil.play(panel, Theme.Motion.Normal, { GroupTransparency = 1 })
		out.Completed:Once(function()
			screen:Destroy()
		end)
	end
	dim.Activated:Connect(close)
	local ok = Components.button({ name = "Ok", text = "Let's go", size = UDim2.new(1, -48, 0, Theme.TouchTarget), position = UDim2.new(0.5, 0, 1, -18), anchor = Vector2.new(0.5, 1), style = "Primary", onActivated = close })
	ok.Parent = panel
	popBack = InputController.pushMenu(close)
	SoundController.playUi("Open")
	TweenUtil.play(dim, Theme.Motion.Normal, { BackgroundTransparency = 0.45 })
	TweenUtil.play(panel, Theme.Motion.Normal, { GroupTransparency = 0 })
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = ok
	end
end

-- Call once, after the loading screen.
function AwayController.start()
	local ok, summary = pcall(function(): any
		return Net.func("GetAway"):InvokeServer()
	end)
	if not ok or type(summary) ~= "table" or type(summary.offers) ~= "table" then
		return
	end
	local rows = {}
	for _, item in summary.offers do
		local offers = if item.count == 1 then "1 offer" else `{item.count} offers`
		table.insert(rows, { title = item.title, detail = `{offers}, best {Format.money(item.best)}. Answer in Messages.` })
	end
	if type(summary.parcels) == "number" and summary.parcels > 0 then
		table.insert(rows, { title = if summary.parcels == 1 then "1 parcel arrived" else `{summary.parcels} parcels arrived`, detail = "Waiting at the door." })
	end
	if #rows > 0 then
		show(if type(summary.seconds) == "number" then summary.seconds else 0, rows)
	end
end

return AwayController

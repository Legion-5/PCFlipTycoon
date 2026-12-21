--!strict
-- A list on the left and details on the right, for KerbOS apps (My Listings,
-- Messages). In a narrow window only one of the two shows at a time.

local Components = require(script.Parent.Components)
local Retro = require(script.Parent.Retro)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local R = require(ReplicatedStorage:WaitForChild("Shared").Theme).Retro
local make = Components.make

local ListDetail = {}

local GAP = 8

export type ListDetail = {
	list: ScrollingFrame, -- rows go here (it has a UIListLayout)
	body: Frame, -- the details
	setEmpty: (text: string?) -> (), -- text over an empty list
	clearList: () -> (),
	clearBody: () -> (),
	setStacked: (stacked: boolean) -> (),
	showDetail: (show: boolean) -> (), -- which one a narrow window shows
	isStacked: () -> boolean,
}

export type RowOptions = {
	name: string,
	category: string,
	title: string,
	sub: string,
	right: string,
	subColor: Color3?,
	marked: boolean?, -- something new
	selected: boolean,
	order: number,
	onActivated: () -> (),
}

function ListDetail.create(parent: Frame, top: number, detailWidth: number): ListDetail
	local stacked = false
	local detailShown = false
	local field = Retro.field({ Name = "List", Position = UDim2.fromOffset(0, top), Parent = parent })
	local list = Retro.scrollList(2)
	list.Size = UDim2.new(1, -8, 1, -8)
	list.Position = UDim2.fromOffset(4, 4)
	list.Parent = field
	local empty = Retro.label({
		name = "Empty",
		text = "",
		size = UDim2.new(1, -40, 0, 90),
		position = UDim2.new(0.5, 0, 0, 40),
		anchor = Vector2.new(0.5, 0),
		wrap = true,
		alignX = Enum.TextXAlignment.Center,
		alignY = Enum.TextYAlignment.Top,
		color = R.TextDim,
	})
	empty.Parent = field
	local detail: Frame = make("Frame", { Name = "Detail", BackgroundColor3 = R.WindowFace, BorderSizePixel = 0, Parent = parent })
	Retro.bevel(detail, false)
	local body: Frame = make("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -24, 1, -24),
		Position = UDim2.fromOffset(12, 12),
		Parent = detail,
	})

	local function layout()
		field.Visible = not stacked or not detailShown
		detail.Visible = not stacked or detailShown
		if stacked then
			field.Size = UDim2.new(1, 0, 1, -top)
			detail.Size = UDim2.new(1, 0, 1, -top)
			detail.Position = UDim2.fromOffset(0, top)
		else
			field.Size = UDim2.new(1, -(detailWidth + GAP), 1, -top)
			detail.Size = UDim2.new(0, detailWidth, 1, -top)
			detail.Position = UDim2.new(1, -detailWidth, 0, top)
		end
	end
	layout()

	return {
		list = list,
		body = body,
		setEmpty = function(text: string?)
			empty.Text = text or ""
			empty.Visible = text ~= nil
		end,
		clearList = function()
			for _, child in list:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
		end,
		clearBody = function()
			for _, child in body:GetChildren() do
				child:Destroy()
			end
		end,
		setStacked = function(value: boolean)
			stacked = value
			layout()
		end,
		showDetail = function(show: boolean)
			detailShown = show
			layout()
		end,
		isStacked = function(): boolean
			return stacked
		end,
	}
end

local ROW_H = 76
local ICON = 56

-- One row: icon, title, a line below it and something on the right.
function ListDetail.row(options: RowOptions): TextButton
	local color = if options.selected then R.SelectionText else R.Text
	local row: TextButton = make("TextButton", {
		Name = options.name,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = if options.selected then R.Selection elseif options.order % 2 == 0 then R.WindowHighlight else R.Field,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, ROW_H),
		LayoutOrder = options.order,
		Selectable = true,
	})
	local tile = Retro.categoryTile(options.category, ICON)
	tile.Position = UDim2.fromOffset(8, (ROW_H - ICON) / 2)
	tile.Parent = row
	local left = ICON + 18
	Retro.label({ name = "Title", text = options.title, size = UDim2.new(1, -(left + 100), 0, 26), position = UDim2.fromOffset(left, 10), bold = true, color = color }).Parent = row
	Retro.label({
		name = "Sub",
		text = options.sub,
		size = UDim2.new(1, -(left + 100), 0, 24),
		position = UDim2.fromOffset(left, 40),
		textSize = Retro.SmallText,
		color = if options.selected then R.SelectionText else options.subColor or R.TextDim,
	}).Parent = row
	Retro.label({
		name = "Right",
		text = options.right,
		size = UDim2.fromOffset(92, ROW_H),
		position = UDim2.new(1, -10, 0, 0),
		anchor = Vector2.new(1, 0),
		alignX = Enum.TextXAlignment.Right,
		bold = true,
		textSize = 24,
		color = color,
	}).Parent = row
	if options.marked then
		make("Frame", { Name = "New", BackgroundColor3 = R.Bad, BorderSizePixel = 0, Size = UDim2.new(0, 5, 1, 0), ZIndex = 3, Parent = row })
	end
	row.Activated:Connect(options.onActivated)
	return row
end

return ListDetail

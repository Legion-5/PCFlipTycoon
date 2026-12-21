--!strict
-- KerbSide (GDD 5.2, 8: screen 13): category tabs, sort, the listing feed,
-- a detail panel and Buy with a confirm step. Wide windows show the list and
-- the details side by side; narrow ones (phones) show one at a time.
-- Everything shown comes from ListingViews; the server decides every purchase.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local PartCatalog = require(Shared.PartCatalog)
local BoardFit = require(Shared.BoardFit)
local Passes = require(Shared.Passes)
local Inventory = require(script.Parent.Parent.Parent.Controllers.InventoryController)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.Components)
local Retro = require(script.Parent.Parent.Retro)
local AppTypes = require(script.Parent.AppTypes)
local MarketController = require(script.Parent.Parent.Parent.Controllers.MarketController)

type ListingView = Types.ListingView

local R = Theme.Retro
local make = Components.make
local player = Players.LocalPlayer

local HEADER_H = 52
local TABS_H = 56
local ROW_H = 60
local ROW_ICON = 46
local DETAIL_W = 350
local FOOTER_H = 134
local STACK_BELOW = 760 -- content narrower than this shows list and details one at a time
local GAP = 8

type Tab = { id: string, label: string }
local TABS: { Tab } = {
	{ id = "All", label = "All" },
	{ id = "CPU", label = "CPUs" },
	{ id = "Motherboard", label = "Boards" },
	{ id = "RAM", label = "RAM" },
	{ id = "GPU", label = "GPUs" },
	{ id = "Storage", label = "Storage" },
	{ id = "PSU", label = "PSUs" },
	{ id = "Case", label = "Cases" },
	{ id = "Cooler", label = "Coolers" },
	{ id = "JunkPC", label = "Junk PCs" },
}

type SortMode = "Newest" | "PriceLow" | "PriceHigh"
local SORTS: { SortMode } = { "Newest", "PriceLow", "PriceHigh" }
local SORT_LABEL: { [SortMode]: string } = {
	Newest = "Sort: Newest",
	PriceLow = "Sort: Price low",
	PriceHigh = "Sort: Price high",
}

local function cash(): number
	local value = player:GetAttribute("Cash")
	return if type(value) == "number" then value else 0
end

local function ago(seconds: number): string
	if seconds < 60 then
		return "just now"
	elseif seconds < 3600 then
		return `{seconds // 60}m ago`
	end
	return `{seconds // 3600}h ago`
end

local function categoryName(category: string): string
	if category == "JunkPC" then
		return "Junk PC"
	elseif category == "Motherboard" then
		return "Motherboard"
	end
	return category
end

-- "mid-range 2014 gaming card" -> "Mid-range 2014 gaming card"
local function tagLine(def: Types.PartDef): string
	return string.upper(string.sub(def.tag, 1, 1)) .. string.sub(def.tag, 2)
end

-- Tag and key specs of one part, for the detail panel.
local function specLines(def: Types.PartDef): { string }
	local lines = { tagLine(def) }
	local c = def.category
	if c == "CPU" then
		table.insert(lines, `Socket {def.socket}`)
		table.insert(lines, `Speed {def.perf}/100 · {def.wattage} W`)
		table.insert(lines, if def.includesCooler then "Stock cooler included" else "Needs a cooler")
		table.insert(lines, if def.builtInGraphics then "Built-in graphics" else "Needs a graphics card")
	elseif c == "Motherboard" then
		table.insert(lines, `Socket {def.socket} · {def.formFactor}`)
		table.insert(lines, `{def.ramSlots} x {def.ramType} slots · {def.sataPorts} SATA`)
	elseif c == "RAM" then
		table.insert(lines, `{def.capacityGb} GB {def.ramType} stick`)
	elseif c == "GPU" then
		table.insert(lines, `Speed {def.perf}/100 · {def.wattage} W`)
		table.insert(lines, `Length {def.lengthMm} mm`)
	elseif c == "Storage" then
		table.insert(lines, `{def.capacityGb} GB`)
	elseif c == "PSU" then
		table.insert(lines, `{def.outputWatts} W output`)
	elseif c == "Case" then
		table.insert(lines, `Fits up to {def.formFactor} boards`)
		table.insert(lines, `GPUs up to {def.maxGpuLengthMm} mm`)
	elseif c == "Cooler" then
		table.insert(lines, `Fits {table.concat(def.coolerSockets or {}, ", ")}`)
	end
	return lines
end

-- "20-45", or "10-23" with Express Delivery.
local function deliveryRange(): string
	local express = Passes.owns(player, "ExpressDelivery")
	local market = Config.Market
	return `{Passes.deliverySeconds(market.DeliveryMinSeconds, express)}-{Passes.deliverySeconds(market.DeliveryMaxSeconds, express)}`
end

local def: AppTypes.AppDef = {
	id = "Marketplace",
	title = "KerbSide - used tech near you",
	iconLabel = "KerbSide",
	iconCode = "KS",
	size = Vector2.new(1040, 680),
	create = function(ctx: AppTypes.AppContext): AppTypes.App
		local trove = Trove.new()
		local alive = true
		local activeTab = "All"
		local sortMode: SortMode = "Newest"
		local selectedId: string? = nil
		local stacked = false
		local buying = false
		local benchBoard: Types.PartDef? = nil
		local ownedBoards: { Types.PartDef } = {} -- loose, or still in a parcel
		local function updateBoards()
			local function boardOf(id: unknown): Types.PartDef?
				local board = if type(id) == "string" then PartCatalog.get(id) else nil
				return if board and board.category == "Motherboard" then board else nil
			end
			local function add(id: string)
				local board = boardOf(id)
				if board then
					table.insert(ownedBoards, board)
				end
			end
			benchBoard = boardOf(player:GetAttribute("BenchBoard"))
			table.clear(ownedBoards)
			for _, item in Inventory.list() do
				if item.status ~= "Faulty" then
					add(item.partId)
				end
			end
			local onTheWay = player:GetAttribute("OnTheWay")
			for _, id in string.split(if type(onTheWay) == "string" then onTheWay else "", ",") do
				add(id)
			end
		end
		local function fit(view: ListingView): BoardFit.Hint?
			local item = if view.kind == "Part" then PartCatalog.get(view.partIds[1] or "") else nil
			return if item then BoardFit.check(item, benchBoard, ownedBoards) else nil
		end
		local shownIds: { [string]: boolean } = {}
		local ageLabels: { [string]: TextLabel } = {}
		local tabButtons: { [string]: TextButton } = {}

		local root: Frame = make("Frame", {
			Name = "Marketplace",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Parent = ctx.content,
		})
		trove:Add(root)

		-- Header ------------------------------------------------------------
		local header: Frame = make("Frame", {
			Name = "Header",
			BackgroundColor3 = R.TitleBar,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, HEADER_H),
			Parent = root,
		})
		Retro.label({
			text = "KerbSide",
			size = UDim2.fromOffset(150, HEADER_H),
			position = UDim2.fromOffset(12, 0),
			bold = true,
			textSize = 30,
			color = Theme.Colors.Accent,
		}).Parent = header
		Retro.label({
			text = "used tech, local sellers",
			size = UDim2.new(1, -520, 1, 0),
			position = UDim2.fromOffset(170, 2),
			textSize = Retro.SmallText,
			color = R.TitleText,
		}).Parent = header
		local countdown = Retro.label({
			name = "Countdown",
			text = "",
			size = UDim2.fromOffset(170, HEADER_H),
			position = UDim2.new(1, -192, 0, 0),
			anchor = Vector2.new(1, 0),
			alignX = Enum.TextXAlignment.Right,
			textSize = Retro.SmallText,
			color = R.TitleText,
		})
		countdown.Parent = header

		local renderAll: () -> ()

		local sortButton = Retro.button({
			name = "Sort",
			text = SORT_LABEL[sortMode],
			size = UDim2.fromOffset(176, HEADER_H - 8),
			position = UDim2.new(1, -6, 0.5, 0),
			anchor = Vector2.new(1, 0.5),
			textSize = Retro.SmallText,
			onActivated = function()
				local index = table.find(SORTS, sortMode) or 1
				sortMode = SORTS[index % #SORTS + 1]
				renderAll()
			end,
		})
		sortButton.Parent = header

		-- Tabs --------------------------------------------------------------
		local tabs: ScrollingFrame = make("ScrollingFrame", {
			Name = "Tabs",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, TABS_H),
			Position = UDim2.fromOffset(0, HEADER_H + 4),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.X,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 4,
			ScrollBarImageColor3 = R.WindowShadow,
			Selectable = false,
			Parent = root,
		}, { Components.list(Enum.FillDirection.Horizontal, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top) })

		for i, tab in TABS do
			local button = Retro.button({
				name = tab.id,
				text = tab.label,
				size = UDim2.fromOffset(if tab.id == "JunkPC" then 112 else 88, TABS_H - 6),
				textSize = Retro.SmallText,
				layoutOrder = i,
				onActivated = function()
					activeTab = tab.id
					selectedId = nil
					renderAll()
				end,
			})
			button.Parent = tabs
			tabButtons[tab.id] = button
		end

		-- Body: list + detail ------------------------------------------------
		local bodyTop = HEADER_H + TABS_H + 8
		local listField = Retro.field({
			Name = "Feed",
			Position = UDim2.fromOffset(0, bodyTop),
			Parent = root,
		})
		local list = Retro.scrollList(2)
		list.Size = UDim2.new(1, -8, 1, -8)
		list.Position = UDim2.fromOffset(4, 4)
		list.Parent = listField
		local emptyLabel = Retro.label({
			name = "Empty",
			text = "",
			size = UDim2.new(1, -40, 0, 60),
			position = UDim2.new(0.5, 0, 0, 40),
			anchor = Vector2.new(0.5, 0),
			wrap = true,
			alignX = Enum.TextXAlignment.Center,
			color = R.TextDim,
		})
		emptyLabel.Parent = listField

		local detail: Frame = make("Frame", {
			Name = "Detail",
			BackgroundColor3 = R.WindowFace,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, bodyTop),
			Parent = root,
		})
		Retro.bevel(detail, false)
		local detailBody: Frame = make("Frame", {
			Name = "Body",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -24, 1, -24),
			Position = UDim2.fromOffset(12, 12),
			Parent = detail,
		})

		-- Detail panel --------------------------------------------------------
		local function clearDetail()
			for _, child in detailBody:GetChildren() do
				child:Destroy()
			end
		end

		local function backToList()
			selectedId = nil
			renderAll()
		end

		local doBuy: (view: ListingView) -> ()

		local function renderDetail()
			clearDetail()
			local view = if selectedId then MarketController.get(selectedId) else nil
			if not view then
				Retro.label({
					text = "Pick a listing to see the details.",
					size = UDim2.new(1, 0, 0, 60),
					position = UDim2.fromScale(0, 0.4),
					wrap = true,
					alignX = Enum.TextXAlignment.Center,
					color = R.TextDim,
				}).Parent = detailBody
				return
			end

			-- Everything above the price/buy footer scrolls (junk PCs list many parts).
			local upper: ScrollingFrame = make("ScrollingFrame", {
				Name = "Upper",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 1, -(FOOTER_H + 8)),
				CanvasSize = UDim2.new(),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ScrollBarThickness = 8,
				ScrollBarImageColor3 = R.WindowShadow,
				Selectable = false,
				Parent = detailBody,
			})
			local y = 0
			if stacked then
				Retro.button({
					name = "Back",
					text = "< Back to listings",
					size = UDim2.new(1, 0, 0, Retro.TouchTarget),
					onActivated = backToList,
				}).Parent = upper
				y += Retro.TouchTarget + 10
			end

			local tile = Retro.categoryTile(view.category, 72)
			tile.Position = UDim2.fromOffset(0, y)
			tile.Parent = upper
			local title = Retro.label({
				name = "Title",
				text = view.title,
				size = UDim2.new(1, -84, 0, 50),
				position = UDim2.fromOffset(84, y),
				bold = true,
				textSize = 22,
				wrap = true,
				alignY = Enum.TextYAlignment.Top,
			})
			title.Parent = upper
			Retro.label({
				text = categoryName(view.category),
				size = UDim2.new(1, -84, 0, 22),
				position = UDim2.fromOffset(84, y + 50),
				color = R.TextDim,
				textSize = Retro.SmallText,
			}).Parent = upper
			y += 82

			-- Condition badge + seller
			local badge: Frame = make("Frame", {
				Name = "Condition",
				BackgroundColor3 = Retro.conditionColor(view.condition),
				BorderSizePixel = 0,
				Size = UDim2.fromOffset(96, 28),
				Position = UDim2.fromOffset(0, y),
				Parent = upper,
			})
			Retro.label({ text = view.condition, size = UDim2.fromScale(1, 1), bold = true, color = R.TitleText, alignX = Enum.TextXAlignment.Center, textSize = Retro.SmallText }).Parent = badge
			local seller: Frame = make("Frame", {
				Name = "Seller",
				BackgroundTransparency = 1,
				Size = UDim2.new(1, -106, 0, 28),
				Position = UDim2.fromOffset(106, y),
				Parent = upper,
			}, { Components.list(Enum.FillDirection.Horizontal, 6) })
			local sellerName = Retro.label({ text = view.sellerName, size = UDim2.fromOffset(0, 28), textSize = Retro.SmallText, layoutOrder = 1 })
			sellerName.AutomaticSize = Enum.AutomaticSize.X
			sellerName.TextTruncate = Enum.TextTruncate.None
			sellerName.Parent = seller
			local stars = Retro.rating(view.sellerRating)
			stars.LayoutOrder = 2
			stars.Parent = seller
			y += 36

			Retro.label({
				text = `Posted {ago(MarketController.now() - view.postedAt)}`,
				size = UDim2.new(1, 0, 0, 22),
				position = UDim2.fromOffset(0, y),
				color = R.TextDim,
				textSize = Retro.SmallText,
			}).Parent = upper
			y += 26
			local blurb = Retro.label({
				name = "Blurb",
				text = `"{view.blurb}"`,
				size = UDim2.new(1, 0, 0, 44),
				position = UDim2.fromOffset(0, y),
				wrap = true,
				alignY = Enum.TextYAlignment.Top,
				textSize = Retro.SmallText,
			})
			blurb.Parent = upper
			y += 48

			-- Specs or contents
			local infoLines: { string } = {}
			if view.kind == "JunkPC" then
				for _, partId in view.partIds do
					local partDef = PartCatalog.get(partId)
					if partDef then
						table.insert(infoLines, `{partDef.category}: {partDef.name}`)
					end
				end
			else
				local partDef = PartCatalog.get(view.partIds[1] or "")
				if partDef then
					infoLines = specLines(partDef)
					if #view.partIds > 1 then
						table.insert(infoLines, 1, `Pack of {#view.partIds} · price for all`)
					end
				end
			end
			-- Specs / contents and the "Missing" line stack in a list, so the
			-- missing line always sits under however many lines there are.
			local infoStack: Frame = make("Frame", {
				Name = "Info",
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Position = UDim2.fromOffset(0, y),
				Parent = upper,
			}, { Components.list(Enum.FillDirection.Vertical, 2, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top) })
			-- A junk PC's missing part comes first: it's what the buyer most needs to know.
			if view.missing then
				Retro.label({
					name = "Missing",
					text = `Missing: {if view.missing == "PSU" then "power supply" else view.missing}`,
					size = UDim2.new(1, 0, 0, Retro.SmallText + 6),
					bold = true,
					color = R.Bad,
					textSize = Retro.SmallText,
					layoutOrder = 0,
				}).Parent = infoStack
			end
			for i, line in infoLines do
				Retro.label({ text = line, size = UDim2.new(1, 0, 0, Retro.SmallText + 4), textSize = Retro.SmallText, layoutOrder = i }).Parent = infoStack
			end

			-- Price + buy (pinned to the bottom)
			local footer: Frame = make("Frame", {
				Name = "Footer",
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, FOOTER_H),
				Position = UDim2.fromScale(0, 1),
				AnchorPoint = Vector2.new(0, 1),
				Parent = detailBody,
			})
			Retro.label({
				text = `Market est. {Format.money(view.marketValue)}`,
				size = UDim2.new(0.55, 0, 0, 22),
				color = R.TextDim,
				textSize = Retro.SmallText,
			}).Parent = footer
			Retro.label({
				name = "Price",
				text = Format.money(view.price),
				size = UDim2.new(0.45, 0, 0, 34),
				position = UDim2.new(1, 0, 0, -4),
				anchor = Vector2.new(1, 0),
				alignX = Enum.TextXAlignment.Right,
				bold = true,
				textSize = 32,
			}).Parent = footer
			local hint = fit(view)
			local deliveryText = if view.pinned then `Arrives in {Config.Tutorial.DeliverySeconds} s` else `Arrives in {deliveryRange()} s`
			Retro.label({
				name = "BoardFit",
				text = if hint then hint.detail else deliveryText,
				size = UDim2.new(1, 0, 0, 40),
				position = UDim2.fromOffset(0, 27),
				bold = hint ~= nil,
				wrap = true,
				color = if hint and hint.match == false then R.Bad elseif hint and hint.match then R.Good else R.Text,
				textSize = 15,
			}).Parent = footer
			local affordable = cash() >= view.price
			local buyButton = Retro.button({
				name = "Buy",
				text = if buying then "Buying..." elseif affordable and hint and hint.match == false then "Mismatch - review" elseif affordable then `Buy for {Format.money(view.price)}` else "Not enough cash",
				style = if affordable then "Primary" else "Normal",
				size = UDim2.new(1, 0, 0, Retro.TouchTarget + 8),
				position = UDim2.fromScale(0, 1),
				anchor = Vector2.new(0, 1),
				onActivated = function()
					if buying then
						return
					end
					if cash() < view.price then
						ctx.playSound("UI", "Error")
						ctx.toast(`You need {Format.money(view.price - cash())} more.`, "Warning")
						return
					end
					doBuy(view)
				end,
			})
			buyButton.Parent = footer
		end

		doBuy = function(view: ListingView)
			local hint = fit(view)
			local mismatch = hint ~= nil and hint.match == false
			local timing = if view.pinned then tostring(Config.Tutorial.DeliverySeconds) else deliveryRange()
			local note = if hint then hint.detail else `Delivery in {timing} s.`
			ctx.confirm(
				if mismatch then "Incompatible with your board" else "Confirm purchase",
				`{note}\n{view.title} ({view.condition}) · {Format.money(view.price)} total`,
				if mismatch then "Buy anyway" else "Buy",
				function(yes: boolean)
					if not yes or not alive then
						return
					end
					buying = true
					renderDetail()
					local result = MarketController.buy(view.id)
					buying = false
					if not alive then
						return
					end
					if result.ok then
						ctx.playSound("UI", "Success")
						ctx.toast(result.message, "Success")
						if selectedId == view.id then
							selectedId = nil
						end
						renderAll()
					else
						ctx.playSound("UI", "Error")
						ctx.toast(result.message, "Error")
						renderDetail()
					end
				end
			)
		end

		-- Feed list -------------------------------------------------------------
		local function sorted(): { ListingView }
			local out = {}
			for _, view in MarketController.list() do
				if activeTab == "All" or view.category == activeTab then
					table.insert(out, view)
				end
			end
			table.sort(out, function(a: ListingView, b: ListingView): boolean
				if a.pinned ~= b.pinned then
					return a.pinned == true -- the tutorial's PC is always on top
				end
				if sortMode == "PriceLow" and a.price ~= b.price then
					return a.price < b.price
				elseif sortMode == "PriceHigh" and a.price ~= b.price then
					return a.price > b.price
				elseif a.postedAt ~= b.postedAt then
					return a.postedAt > b.postedAt
				end
				return a.id < b.id
			end)
			return out
		end

		local function buildRow(view: ListingView, order: number, isNew: boolean): TextButton
			local selected = view.id == selectedId
			local textColor = if selected then R.SelectionText else R.Text
			local dimColor = if selected then R.SelectionText else R.TextDim
			local row: TextButton = make("TextButton", {
				Name = view.id,
				Text = "",
				AutoButtonColor = false,
				BackgroundColor3 = if selected then R.Selection elseif order % 2 == 0 then R.WindowHighlight else R.Field,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, ROW_H),
				LayoutOrder = order,
				Selectable = true,
			})
			local tile = Retro.categoryTile(view.category, ROW_ICON)
			tile.Position = UDim2.fromOffset(8, (ROW_H - ROW_ICON) / 2)
			tile.Parent = row
			local hint = fit(view)
			local textLeft = ROW_ICON + 18
			Retro.label({
				name = "Title",
				text = view.title,
				size = UDim2.new(1, -(textLeft + 110), 0, 26),
				position = UDim2.fromOffset(textLeft, 3),
				bold = true,
				color = textColor,
			}).Parent = row
			local sub: Frame = make("Frame", {
				Name = "Sub",
				BackgroundTransparency = 1,
				Size = UDim2.new(1, -(textLeft + 110), 0, 24),
				Position = UDim2.fromOffset(textLeft, 30),
				ClipsDescendants = true, -- the tag gives way on narrow screens
				Parent = row,
			}, { Components.list(Enum.FillDirection.Horizontal, 10) })
			if hint then
				local badge = Retro.label({
					name = "Fit",
					text = hint.label,
					bold = true,
					size = UDim2.fromOffset(0, 24),
					color = if selected then R.SelectionText elseif hint.match == false then R.Bad elseif hint.match then R.Good else R.Text,
					textSize = Retro.SmallText,
					layoutOrder = -1,
				})
				badge.AutomaticSize = Enum.AutomaticSize.X
				badge.Parent = sub
			end
			local condition = Retro.label({
				text = view.condition,
				size = UDim2.fromOffset(0, 24),
				bold = true,
				textSize = Retro.SmallText,
				color = if selected then R.SelectionText else Retro.conditionColor(view.condition),
				layoutOrder = 1,
			})
			condition.AutomaticSize = Enum.AutomaticSize.X
			condition.Parent = sub
			local stars = Retro.rating(view.sellerRating)
			stars.LayoutOrder = 2
			if selected then
				stars.TextColor3 = R.SelectionText
			end
			stars.Parent = sub
			local age = Retro.label({
				name = "Age",
				text = ago(MarketController.now() - view.postedAt),
				size = UDim2.fromOffset(0, 24),
				textSize = Retro.SmallText,
				color = dimColor,
				layoutOrder = 3,
			})
			age.AutomaticSize = Enum.AutomaticSize.X
			age.Parent = sub
			ageLabels[view.id] = age
			local partDef = if view.kind == "Part" then PartCatalog.get(view.partIds[1] or "") else nil
			if partDef then
				local tag = Retro.label({
					name = "Tag",
					text = tagLine(partDef),
					size = UDim2.fromOffset(0, 24),
					textSize = Retro.SmallText,
					color = dimColor,
					layoutOrder = 4,
				})
				tag.AutomaticSize = Enum.AutomaticSize.X
				tag.Parent = sub
			end
			Retro.label({
				name = "Price",
				text = Format.money(view.price),
				size = UDim2.fromOffset(100, ROW_H),
				position = UDim2.new(1, -12, 0, 0),
				anchor = Vector2.new(1, 0),
				alignX = Enum.TextXAlignment.Right,
				bold = true,
				textSize = 26,
				color = textColor,
			}).Parent = row

			row.MouseEnter:Connect(function()
				if view.id ~= selectedId then
					TweenUtil.play(row, Theme.Motion.Fast, { BackgroundColor3 = R.WindowFace })
				end
			end)
			row.MouseLeave:Connect(function()
				if view.id ~= selectedId then
					TweenUtil.play(row, Theme.Motion.Fast, { BackgroundColor3 = if order % 2 == 0 then R.WindowHighlight else R.Field })
				end
			end)
			row.Activated:Connect(function()
				ctx.playSound("UI", "Click")
				selectedId = view.id
				renderAll()
			end)

			if isNew then
				local pop: UIScale = make("UIScale", { Scale = 0.9, Parent = row })
				TweenUtil.play(pop, Theme.Motion.Pop, { Scale = 1 })
				local flash = Theme.Colors.AccentHover
				local base = row.BackgroundColor3
				row.BackgroundColor3 = flash
				TweenUtil.play(row, Theme.Motion.Slow, { BackgroundColor3 = base })
			end
			return row
		end

		local function renderList()
			for _, child in list:GetChildren() do
				if child:IsA("GuiButton") then
					child:Destroy()
				end
			end
			table.clear(ageLabels)
			local items = sorted()
			if #items == 0 then
				emptyLabel.Text = `Nothing here right now. New listings every {Config.Market.RefreshSeconds} s.`
				emptyLabel.Visible = true
			else
				emptyLabel.Visible = false
			end
			local first = next(shownIds) == nil
			local nowShown: { [string]: boolean } = {}
			for i, view in items do
				local row = buildRow(view, i, not first and not shownIds[view.id])
				row.Parent = list
				nowShown[view.id] = true
			end
			-- Remember everything in the feed (not just this tab), so switching
			-- tabs doesn't flash rows as "new".
			for _, view in MarketController.list() do
				nowShown[view.id] = true
			end
			shownIds = nowShown
		end

		local function renderTabs()
			for id, button in tabButtons do
				local label = button:FindFirstChild("Text") :: TextLabel?
				if label then
					label.TextColor3 = if id == activeTab then R.SelectionText else R.Text
				end
				button.BackgroundColor3 = if id == activeTab then R.Selection else R.WindowFace
			end
		end

		local function layout()
			local showDetail = selectedId ~= nil
			if stacked then
				listField.Visible = not showDetail
				detail.Visible = showDetail
				listField.Size = UDim2.new(1, 0, 1, -bodyTop)
				detail.Size = UDim2.new(1, 0, 1, -bodyTop)
				detail.Position = UDim2.fromOffset(0, bodyTop)
			else
				listField.Visible = true
				detail.Visible = true
				listField.Size = UDim2.new(1, -(DETAIL_W + GAP), 1, -bodyTop)
				detail.Size = UDim2.new(0, DETAIL_W, 1, -bodyTop)
				detail.Position = UDim2.new(1, -DETAIL_W, 0, bodyTop)
			end
		end

		renderAll = function()
			if not alive then
				return
			end
			updateBoards()
			Retro.setButtonText(sortButton, SORT_LABEL[sortMode])
			renderTabs()
			layout()
			renderList()
			renderDetail()
			root:SetAttribute("Selected", selectedId) -- the tutorial looks at this
		end

		local function tick()
			countdown.Text = `New listings in {Format.duration(MarketController.secondsToRefresh())}`
			local now = MarketController.now()
			for id, label in ageLabels do
				local view = MarketController.get(id)
				if view then
					label.Text = ago(now - view.postedAt)
				end
			end
		end

		trove:Connect(player:GetAttributeChangedSignal("Cash"), function()
			if not buying then
				renderDetail()
			end
		end)
		trove:Connect(player:GetAttributeChangedSignal("XP"), renderAll)
		trove:Connect(player:GetAttributeChangedSignal("BenchBoard"), renderAll)
		trove:Connect(player:GetAttributeChangedSignal("OnTheWay"), renderAll)
		trove:Add(Inventory.Changed:Connect(renderAll))
		trove:Add(MarketController.Changed:Connect(function(removed: { Types.RemovedListing })
			for _, entry in removed do
				if entry.id == selectedId then
					selectedId = nil
					if entry.reason == "Taken" then
						ctx.playSound("UI", "Error")
						ctx.toast("Gone: someone else bought that.", "Warning")
					elseif entry.reason == "Expired" then
						ctx.toast("That listing expired.", "Info")
					end
				end
			end
			renderAll()
		end))
		trove:Add(task.spawn(function()
			while true do
				tick()
				task.wait(Config.PC.MarketTickSeconds)
			end
		end))

		emptyLabel.Text = "Loading listings..."
		task.spawn(function()
			local ok = MarketController.fetch()
			if not alive then
				return
			end
			if not ok then
				emptyLabel.Text = "Couldn't reach KerbSide. Close the window and try again."
				emptyLabel.Visible = true
				return
			end
			renderAll()
		end)
		renderTabs()
		layout()
		renderDetail()

		return {
			onResize = function(size: Vector2)
				stacked = size.X < STACK_BELOW
				renderAll()
			end,
			destroy = function()
				alive = false
				trove:Clean()
			end,
			firstSelection = function(): GuiObject?
				return tabButtons.All
			end,
		}
	end,
}

return def

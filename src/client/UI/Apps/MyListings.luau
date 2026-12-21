--!strict
-- My Listings (GDD 5.6, 8: screen 14): what's for sale, and "Sell something",
-- which lists the finished PC on the bench or a loose part. The price slider
-- marks the market estimate. The server checks every price.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local PostTest = require(Shared.PostTest)
local Selling = require(Shared.Selling)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)

local Components = require(script.Parent.Parent.Components)
local Retro = require(script.Parent.Parent.Retro)
local ListDetail = require(script.Parent.Parent.ListDetail)
local AppTypes = require(script.Parent.AppTypes)
local Controllers = script.Parent.Parent.Parent.Controllers
local SellingController = require(Controllers.SellingController)
local InventoryController = require(Controllers.InventoryController)

local R = Theme.Retro
local make = Components.make
local O = Config.Offers

local HEADER_H = 60
local DETAIL_W = 400
local STACK_BELOW = 760
local COMPACT_BELOW = 400 -- low screens: a two-line heading, so the price slider fits
local BUTTON_H = Retro.TouchTarget + 6

local TESTED_TEXT: { [Types.TestedLabel]: string } = { Passed = "Tested", Untested = "Untested", Faulty = "Faulty" }
local TESTED_COLOR: { [Types.TestedLabel]: Color3 } = { Passed = R.Good, Untested = Theme.Colors.AccentPressed, Faulty = R.Bad }

local def: AppTypes.AppDef = {
	id = "MyListings",
	title = "My Listings",
	iconLabel = "My Listings",
	iconCode = "SELL",
	size = Vector2.new(980, 640),
	create = function(ctx: AppTypes.AppContext): AppTypes.App
		local trove = Trove.new()
		local alive = true
		local selling = false -- false: what's for sale; true: pick something to sell
		local selected: string? = nil
		local sellables: { Types.SellableView } = {}
		local loading = false
		local prices: { [string]: number } = {} -- where the player left each slider
		local declared: { [string]: boolean } = {}
		local busy = false
		local compact = false
		local shownKey = "" -- what the detail panel shows, so timers don't rebuild it

		local root: Frame = make("Frame", { Name = "MyListings", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = ctx.content })
		trove:Add(root)
		local header: Frame = make("Frame", { Name = "Header", BackgroundColor3 = R.TitleBar, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, HEADER_H - 6), Parent = root })
		local slotText = Retro.label({ name = "Slots", text = "", size = UDim2.new(1, -250, 1, 0), position = UDim2.fromOffset(14, 0), bold = true, color = R.TitleText })
		slotText.Parent = header
		local renderAll: () -> ()
		local loadSellables: () -> ()
		local modeButton = Retro.button({
			name = "Mode",
			text = "",
			style = "Primary",
			size = UDim2.fromOffset(220, HEADER_H - 12),
			position = UDim2.new(1, -4, 0.5, 0),
			anchor = Vector2.new(1, 0.5),
			onActivated = function()
				selling = not selling
				selected = nil
				if selling then
					loadSellables()
				end
				renderAll()
			end,
		})
		modeButton.Parent = header
		local panes = ListDetail.create(root, HEADER_H, DETAIL_W)
		local timeLabels: { [string]: TextLabel } = {}

		local function finish(result: Types.SellingResult): boolean
			busy = false
			if not alive then
				return false
			end
			ctx.playSound("UI", if result.ok then "Success" else "Error")
			ctx.toast(result.message, if result.ok then "Success" else "Warning")
			shownKey = ""
			return result.ok
		end

		local function sub(view: Types.PlayerListingView): string
			if view.state == "Sold" then
				return "Sold. The buyer is on the way."
			elseif view.state == "Stored" then
				return "Stored, not for sale"
			end
			local offers = if view.offers == 0 then "no offers yet" elseif view.offers == 1 then "1 offer" else `{view.offers} offers`
			return `{offers} · {Format.duration(SellingController.timeLeft(view))} left`
		end

		-- Details ------------------------------------------------------------------
		-- Everything above the buttons scrolls, so it also works on low screens.
		local upper: ScrollingFrame
		local function newDetail(hasButtons: boolean)
			upper = make("ScrollingFrame", {
				Name = "Upper",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 1, if hasButtons then -(BUTTON_H + 10) else 0),
				CanvasSize = UDim2.new(),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ScrollBarThickness = 8,
				ScrollBarImageColor3 = R.WindowShadow,
				VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
				Selectable = false,
				Parent = panes.body,
			})
		end

		local function heading(category: string, title: string, tested: Types.TestedLabel, info: { string }): number
			local y = 0
			if panes.isStacked() then
				Retro.button({ name = "Back", text = "< Back", size = UDim2.new(1, 0, 0, Retro.TouchTarget), onActivated = function()
					selected = nil
					renderAll()
				end }).Parent = upper
				y = Retro.TouchTarget + 10
			end
			if compact then
				Retro.label({ name = "Title", text = title, size = UDim2.new(1, 0, 0, 26), position = UDim2.fromOffset(0, y), bold = true }).Parent = upper
				Retro.label({ name = "Tested", text = `{TESTED_TEXT[tested]} · {info[1]}`, size = UDim2.new(1, 0, 0, 22), position = UDim2.fromOffset(0, y + 26), textSize = Retro.SmallText, color = TESTED_COLOR[tested] }).Parent = upper
				return y + 50
			end
			local tile = Retro.categoryTile(category, 64)
			tile.Position = UDim2.fromOffset(0, y)
			tile.Parent = upper
			Retro.label({ name = "Title", text = title, size = UDim2.new(1, -76, 0, 50), position = UDim2.fromOffset(76, y - 2), bold = true, textSize = 22, wrap = true, alignY = Enum.TextYAlignment.Top }).Parent = upper
			local badge = Retro.label({ name = "Tested", text = TESTED_TEXT[tested], size = UDim2.fromOffset(96, 26), position = UDim2.fromOffset(76, y + 48), bold = true, textSize = Retro.SmallText, color = R.TitleText, alignX = Enum.TextXAlignment.Center })
			badge.BackgroundTransparency = 0
			badge.BackgroundColor3 = TESTED_COLOR[tested]
			badge.BorderSizePixel = 0
			badge.Parent = upper
			y += 86
			for _, line in info do
				local label = Retro.label({ text = line, size = UDim2.new(1, 0, 0, 40), position = UDim2.fromOffset(0, y), textSize = Retro.SmallText, wrap = true, alignY = Enum.TextYAlignment.Top, color = R.TextDim })
				label.Parent = upper
				y += if #line > 44 then 42 else 24
			end
			return y + 6
		end

		-- Price line + slider. Returns the y below it.
		local function priceControl(key: string, estimate: number, start: number, y: number): number
			local low, high = Selling.askRange(estimate)
			local price = math.clamp(prices[key] or start, low, high)
			prices[key] = price
			local text = Retro.label({ name = "Price", text = "", size = UDim2.new(1, 0, 0, 36), position = UDim2.fromOffset(0, y), bold = true, textSize = 32 })
			text.Parent = upper
			local note = Retro.label({ name = "Note", text = "", size = UDim2.new(1, 0, 0, 22), position = UDim2.fromOffset(0, y + 36 + Retro.SliderHeight + 4), textSize = Retro.SmallText, color = R.TextDim })
			note.Parent = upper
			local function show(value: number)
				text.Text = `Ask {Format.money(value)}`
				local ratio = value / math.max(1, estimate)
				if ratio > O.FewBuyersAbove then
					note.Text = "Few buyers at this price."
					note.TextColor3 = R.Bad
				elseif ratio < 0.9 then
					note.Text = "Cheap: sells fast."
					note.TextColor3 = R.Good
				else
					note.Text = "A fair price."
					note.TextColor3 = R.TextDim
				end
			end
			show(price)
			Retro.slider({
				min = low,
				max = high,
				value = price,
				marker = estimate,
				markerText = `Market {Format.money(estimate)}`,
				position = UDim2.fromOffset(0, y + 40),
				onChanged = function(value: number)
					prices[key] = value
					show(value)
				end,
			}).Parent = upper
			return y + 36 + Retro.SliderHeight + 32
		end

		-- Button `index` of `count`, side by side at the bottom.
		local function footer(index: number, count: number, text: string, style: Retro.ButtonStyle, onActivated: () -> ())
			Retro.button({
				name = text,
				text = text,
				style = style,
				size = UDim2.new(1 / count, if count > 1 then -4 else 0, 0, BUTTON_H),
				position = UDim2.fromScale(if count == 1 then 0 else index - 1, 1),
				anchor = Vector2.new(if count == 1 then 0 else index - 1, 1),
				onActivated = function()
					if not busy then
						busy = true
						onActivated()
					end
				end,
			}).Parent = panes.body
		end

		local function hint(text: string)
			Retro.label({ text = text, size = UDim2.new(1, 0, 0, 90), position = UDim2.fromScale(0, 0.35), wrap = true, alignX = Enum.TextXAlignment.Center, color = R.TextDim }).Parent = panes.body
		end

		local function detailMine(view: Types.PlayerListingView)
			newDetail(view.state ~= "Sold")
			local info = { `Market estimate {Format.money(view.estimate)}` }
			if view.score then
				table.insert(info, `Score {view.score} · {PostTest.scoreLabel(view.score)}`)
			end
			if view.state == "Sold" then
				table.insert(info, "Sold! The buyer is coming to pick it up.")
				heading(view.category, view.title, view.tested, info)
				return
			end
			local y = heading(view.category, view.title, view.tested, info)
			priceControl(view.uid, view.estimate, view.askPrice, y)
			if view.state == "Listed" then
				footer(2, 2, "Take it down", "Normal", function()
					finish(SellingController.act("unlist", view.uid))
					renderAll()
				end)
				footer(1, 2, "Change price", "Primary", function()
					finish(SellingController.act("relist", view.uid, prices[view.uid]))
					renderAll()
				end)
			else
				footer(2, 2, "To workbench", "Normal", function()
					finish(SellingController.act("bench", view.uid))
					renderAll()
				end)
				footer(1, 2, "Sell again", "Primary", function()
					finish(SellingController.act("relist", view.uid, prices[view.uid]))
					renderAll()
				end)
			end
		end

		local function detailSell(view: Types.SellableView)
			newDetail(true)
			local faulty = view.tested == "Faulty" or declared[view.uid] == true
			local estimate = if faulty then view.estimateFaulty else view.estimate
			local info: { string } = {}
			if view.condition then
				table.insert(info, `Condition: {view.condition}`)
			end
			if view.score then
				table.insert(info, `Score {view.score} · {PostTest.scoreLabel(view.score)}`)
			end
			if faulty then
				table.insert(info, "Sold as faulty: worth less, but honest. Good for your rating.")
			elseif view.tested == "Untested" then
				table.insert(info, if view.uid == "bench" then "Not tested. Power it on first: tested PCs sell for more, and a hidden fault costs you rating." else "Not tested. If it turns out faulty, your rating drops.")
			else
				table.insert(info, "It passed a test, so buyers know it works.")
			end
			local y = heading(view.category, view.title, if faulty then "Faulty" else view.tested, info)
			if view.tested == "Untested" then
				Retro.button({
					name = "Declare",
					text = if faulty then "[x] Sell as faulty" else "[ ] Sell as faulty",
					size = UDim2.new(1, 0, 0, Retro.TouchTarget),
					position = UDim2.fromOffset(0, y),
					onActivated = function()
						declared[view.uid] = not faulty
						prices[view.uid] = nil
						shownKey = ""
						renderAll()
					end,
				}).Parent = upper
				y += Retro.TouchTarget + 10
			end
			priceControl(view.uid, estimate, estimate, y)
			footer(1, 1, "Put it up for sale", "Primary", function()
				local ok = finish(SellingController.create(view.uid, prices[view.uid], faulty))
				if ok then
					selling = false
					selected = nil
				end
				renderAll()
			end)
		end

		-- Lists ----------------------------------------------------------------------
		local function select(uid: string)
			ctx.playSound("UI", "Click")
			selected = uid
			renderAll()
		end

		local function renderMine()
			local views = SellingController.listings()
			panes.setEmpty(if #views == 0 then "Nothing for sale. Build and test a PC, then press Sell something. You can sell loose parts too." else nil)
			for i, view in views do
				local row = ListDetail.row({
					name = view.uid,
					category = view.category,
					title = view.title,
					sub = sub(view),
					subColor = if view.offers > 0 then R.Good else nil,
					right = if view.state == "Stored" then "" else Format.money(view.askPrice),
					selected = view.uid == selected,
					order = i,
					onActivated = function()
						select(view.uid)
					end,
				})
				row.Parent = panes.list
				timeLabels[view.uid] = row:FindFirstChild("Sub") :: TextLabel
			end
		end

		local function renderSell()
			panes.setEmpty(if loading then "Looking around ..." elseif #sellables == 0 then "Nothing to sell yet. Finish a PC on your workbench and close its panel, or buy some parts." else nil)
			for i, view in sellables do
				ListDetail.row({
					name = view.uid,
					category = view.category,
					title = view.title,
					sub = if view.uid == "bench" then `On your workbench · {TESTED_TEXT[view.tested]}` else `{view.condition} · {TESTED_TEXT[view.tested]}`,
					right = Format.money(view.estimate),
					selected = view.uid == selected,
					order = i,
					onActivated = function()
						select(view.uid)
					end,
				}).Parent = panes.list
			end
		end

		renderAll = function()
			if not alive then
				return
			end
			local used, total = SellingController.slots()
			slotText.Text = if selling then "What do you want to sell?" else `For sale: {used} of {total}`
			Retro.setButtonText(modeButton, if selling then "< My listings" else "Sell something")
			table.clear(timeLabels)
			panes.clearList()
			if selling then
				renderSell()
			else
				renderMine()
			end

			local mine = if selected and not selling then SellingController.listing(selected) else nil
			local item: Types.SellableView? = nil
			if selling then
				for _, view in sellables do
					if view.uid == selected then
						item = view
					end
				end
			end
			panes.showDetail(mine ~= nil or item ~= nil)
			-- Rebuild the details only when they'd look different, so a new offer
			-- doesn't pull the slider out of the player's hand.
			local key = if mine then `{mine.uid} {mine.state} {mine.askPrice} {compact} {panes.isStacked()}` elseif item then `{item.uid} {declared[item.uid]} {item.estimate} {compact} {panes.isStacked()}` else "none"
			if key ~= shownKey then
				shownKey = key
				panes.clearBody()
				if mine then
					detailMine(mine)
				elseif item then
					detailSell(item)
				else
					hint(if selling then "Pick something from the list." else "Pick a listing to change its price or take it down.")
				end
			end
		end

		loadSellables = function()
			loading = true
			task.spawn(function()
				local found = SellingController.sellables()
				loading = false
				if alive then
					sellables = found or {}
					renderAll()
				end
			end)
		end

		trove:Add(SellingController.Changed:Connect(renderAll))
		trove:Add(InventoryController.Changed:Connect(function()
			if selling and not busy then
				loadSellables()
			end
		end))
		trove:Add(task.spawn(function()
			while true do
				task.wait(1)
				for uid, label in timeLabels do
					local view = SellingController.listing(uid)
					if view then
						label.Text = sub(view)
					end
				end
			end
		end))
		renderAll()

		return {
			onResize = function(size: Vector2)
				panes.setStacked(size.X < STACK_BELOW)
				compact = size.Y < COMPACT_BELOW
				renderAll()
			end,
			destroy = function()
				alive = false
				trove:Clean()
			end,
			firstSelection = function(): GuiObject?
				return modeButton
			end,
		}
	end,
}

return def

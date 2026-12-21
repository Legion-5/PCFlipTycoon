--!strict
-- Messages (GDD 5.7, 8: screen 15): chats with buyers. Accept, decline or ask
-- for more. What a buyer would really pay, and how patient they are, stays on
-- the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)

local Components = require(script.Parent.Parent.Components)
local Retro = require(script.Parent.Parent.Retro)
local ListDetail = require(script.Parent.Parent.ListDetail)
local AppTypes = require(script.Parent.AppTypes)
local SellingController = require(script.Parent.Parent.Parent.Controllers.SellingController)

local R = Theme.Retro
local make = Components.make

local DETAIL_W = 520
local STACK_BELOW = 760
local BUTTON_H = Retro.TouchTarget + 6
local FOOTER_H = 170
local COMPACT_BELOW = 400 -- on low screens the buttons share one row
local FOOTER_COMPACT_H = BUTTON_H + 28

local def: AppTypes.AppDef = {
	id = "Messages",
	title = "Messages",
	iconLabel = "Messages",
	iconCode = "MSG",
	size = Vector2.new(1000, 640),
	create = function(ctx: AppTypes.AppContext): AppTypes.App
		local trove = Trove.new()
		local alive = true
		local selected: string? = nil
		local countering = false
		local amount = 0
		local busy = false
		local shownKey = ""
		local timeLabels: { [string]: TextLabel } = {}
		local timer: TextLabel? = nil
		local compact = false

		local root: Frame = make("Frame", { Name = "Messages", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = ctx.content })
		trove:Add(root)
		local panes = ListDetail.create(root, 0, DETAIL_W)
		local renderAll: () -> ()

		local function left(offer: Types.OfferView): number
			return math.max(0, offer.expiresAt - SellingController.now())
		end

		local function sub(offer: Types.OfferView): string
			return if offer.open then `{Format.duration(left(offer))} · {offer.title}` else `Closed · {offer.title}`
		end

		local function quickLeft(offer: Types.OfferView): number
			return if offer.quickUntil then offer.quickUntil - SellingController.now() else 0
		end

		local function timerText(offer: Types.OfferView): string
			if quickLeft(offer) > 0 then
				return `Accept within {quickLeft(offer)} s for a bonus!`
			end
			return `Waits {Format.duration(left(offer))} more · you ask {Format.money(offer.askPrice)}`
		end

		local function send(action: string, offer: Types.OfferView, value: number?)
			if busy then
				return
			end
			busy = true
			task.spawn(function()
				local result = SellingController.respond(action, offer.id, value)
				busy = false
				if not alive then
					return
				end
				countering = false
				shownKey = ""
				if not result.ok then
					ctx.playSound("UI", "Error")
					ctx.toast(result.message, "Warning")
				elseif action ~= "counter" then
					ctx.playSound("UI", if action == "accept" then "Success" else "Close")
					ctx.toast(result.message, if action == "accept" then "Success" else "Info")
				else
					ctx.playSound("PC", "Typing")
				end
				renderAll()
			end)
		end

		local function bubble(line: Types.ChatLine, order: number): Frame
			local mine = line.from == "You"
			local info = line.from == "Info"
			local holder: Frame = make("Frame", { Name = "Line", BackgroundTransparency = 1, Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order })
			local text: TextLabel = Retro.label({
				text = line.text,
				size = UDim2.fromScale(0.82, 0),
				position = UDim2.fromScale(if info then 0.5 elseif mine then 1 else 0, 0),
				anchor = Vector2.new(if info then 0.5 elseif mine then 1 else 0, 0),
				wrap = true,
				autoY = true,
				alignX = if info then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left,
				color = if info then R.TextDim elseif mine then R.SelectionText else R.Text,
				textSize = if info then Retro.SmallText else Retro.TextSize,
			})
			if not info then
				text.BackgroundTransparency = 0
				text.BackgroundColor3 = if mine then R.Selection else R.WindowHighlight
				text.BorderSizePixel = 0
				Components.padding(10).Parent = text
			end
			text.Parent = holder
			return holder
		end

		local function renderDetail(offer: Types.OfferView?)
			panes.clearBody()
			timer = nil
			if not offer then
				Retro.label({ text = "Pick a chat.", size = UDim2.new(1, 0, 0, 60), position = UDim2.fromScale(0, 0.4), alignX = Enum.TextXAlignment.Center, color = R.TextDim }).Parent = panes.body
				return
			end
			local y = 0
			if panes.isStacked() then
				Retro.button({ name = "Back", text = "< All messages", size = UDim2.new(1, 0, 0, Retro.TouchTarget), onActivated = function()
					selected = nil
					countering = false
					renderAll()
				end }).Parent = panes.body
				y = Retro.TouchTarget + 8
			end
			Retro.label({ name = "Name", text = if compact then `{offer.buyerName} · {offer.title}` else offer.buyerName, size = UDim2.new(1, 0, 0, 30), position = UDim2.fromOffset(0, y), bold = true, textSize = if compact then Retro.TextSize else Retro.TitleText }).Parent = panes.body
			y += 34
			if not compact then
				Retro.label({ name = "Item", text = offer.title, size = UDim2.new(1, 0, 0, 24), position = UDim2.fromOffset(0, y - 4), color = R.TextDim, textSize = Retro.SmallText }).Parent = panes.body
				y += 26
			end
			local footerH = if compact and not countering then FOOTER_COMPACT_H else FOOTER_H
			local footer = if offer.open then footerH else 0
			local field = Retro.field({ Name = "Chat", Size = UDim2.new(1, 0, 1, -(y + footer + 8)), Position = UDim2.fromOffset(0, y), Parent = panes.body })
			local chat = Retro.scrollList(8)
			chat.Size = UDim2.new(1, -16, 1, -16)
			chat.Position = UDim2.fromOffset(8, 8)
			chat.Parent = field
			for i, line in offer.lines do
				bubble(line, i).Parent = chat
			end
			task.defer(function()
				chat.CanvasPosition = Vector2.new(0, chat.AbsoluteCanvasSize.Y) -- newest line
			end)
			if not offer.open then
				return
			end

			local bottom: Frame = make("Frame", { Name = "Footer", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, footerH), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), Parent = panes.body })
			if countering then
				local text = Retro.label({ name = "Amount", text = `Ask {Format.money(amount)}`, size = UDim2.new(1, 0, 0, 28), bold = true, textSize = Retro.TitleText })
				text.Parent = bottom
				Retro.slider({
					min = offer.price + 1,
					max = offer.askPrice,
					value = amount,
					marker = offer.estimate,
					markerText = `Market {Format.money(offer.estimate)}`,
					position = UDim2.fromOffset(0, 30),
					onChanged = function(value: number)
						amount = value
						text.Text = `Ask {Format.money(value)}`
					end,
				}).Parent = bottom
				Retro.button({ name = "Send", text = "Send", style = "Primary", size = UDim2.new(0.6, -4, 0, BUTTON_H), position = UDim2.fromScale(0, 1), anchor = Vector2.new(0, 1), onActivated = function()
					send("counter", offer, amount)
				end }).Parent = bottom
				Retro.button({ name = "Cancel", text = "Cancel", size = UDim2.new(0.4, -4, 0, BUTTON_H), position = UDim2.fromScale(1, 1), anchor = Vector2.new(1, 1), onActivated = function()
					countering = false
					renderAll()
				end }).Parent = bottom
				return
			end
			local waits = Retro.label({ name = "Timer", text = timerText(offer), size = UDim2.new(1, 0, 0, 26), textSize = Retro.SmallText, color = R.TextDim })
			waits.Parent = bottom
			timer = waits
			local canCounter = offer.price < offer.askPrice
			-- One row of three on low screens, otherwise Accept above the other two.
			local function place(index: number): (UDim2, UDim2, Vector2)
				if compact then
					local count = if canCounter then 3 else 2
					local slot = if canCounter then index else math.min(index, 2)
					return UDim2.new(1 / count, -4, 0, BUTTON_H), UDim2.fromScale((slot - 0.5) / count, 1), Vector2.new(0.5, 1)
				elseif index == 1 then
					return UDim2.new(1, 0, 0, BUTTON_H), UDim2.fromOffset(0, 34), Vector2.zero
				elseif not canCounter then
					return UDim2.new(1, 0, 0, BUTTON_H), UDim2.fromScale(0, 1), Vector2.new(0, 1)
				end
				return UDim2.new(0.5, -4, 0, BUTTON_H), UDim2.fromScale(if index == 2 then 0 else 1, 1), Vector2.new(if index == 2 then 0 else 1, 1)
			end
			local size, position, anchor = place(1)
			Retro.button({ name = "Accept", text = `Accept {Format.money(offer.price)}`, style = "Primary", size = size, position = position, anchor = anchor, onActivated = function()
				send("accept", offer)
			end }).Parent = bottom
			if canCounter then
				size, position, anchor = place(2)
				Retro.button({ name = "Counter", text = "Ask for more", size = size, position = position, anchor = anchor, onActivated = function()
					countering = true
					amount = math.floor((offer.price + offer.askPrice) / 2 + 0.5)
					amount = math.clamp(amount, offer.price + 1, offer.askPrice)
					renderAll()
				end }).Parent = bottom
			end
			size, position, anchor = place(3)
			Retro.button({ name = "Decline", text = "Decline", size = size, position = position, anchor = anchor, onActivated = function()
				send("decline", offer)
			end }).Parent = bottom
		end

		renderAll = function()
			if not alive then
				return
			end
			local offers = SellingController.offers()
			local offer = if selected then SellingController.offer(selected) else nil
			if offer then
				SellingController.markRead(offer)
			else
				countering = false
			end
			table.clear(timeLabels)
			panes.clearList()
			panes.setEmpty(if #offers == 0 then "No messages. When something is for sale, buyers write to you here." else nil)
			for i, view in offers do
				local row = ListDetail.row({
					name = view.id,
					category = "JunkPC",
					title = view.buyerName,
					sub = sub(view),
					right = Format.money(view.price),
					marked = SellingController.isUnread(view),
					selected = view.id == selected,
					order = i,
					onActivated = function()
						ctx.playSound("UI", "Click")
						selected = view.id
						countering = false
						renderAll()
					end,
				})
				local tile = row:FindFirstChild("Icon")
				local code = tile and tile:FindFirstChild("Label")
				if tile and tile:IsA("Frame") and code and code:IsA("TextLabel") then
					tile.BackgroundColor3 = if view.open then R.AppColors.Messages else R.WindowShadow
					code.Text = string.upper(string.sub(view.buyerName, 1, 1))
				end
				row.Parent = panes.list
				timeLabels[view.id] = row:FindFirstChild("Sub") :: TextLabel
			end
			panes.showDetail(offer ~= nil)
			local key = if offer then `{offer.id} {#offer.lines} {offer.open} {offer.askPrice} {countering} {compact} {panes.isStacked()}` else "none"
			if key ~= shownKey then
				shownKey = key
				renderDetail(offer)
			end
		end

		-- New chats show up right here, so they don't need a toast as well.
		SellingController.setChatOpen(true)
		trove:Add(function()
			SellingController.setChatOpen(false)
		end)
		trove:Add(SellingController.Changed:Connect(renderAll))
		trove:Add(task.spawn(function()
			while true do
				task.wait(1)
				for id, label in timeLabels do
					local offer = SellingController.offer(id)
					if offer then
						label.Text = sub(offer)
					end
				end
				local current = if selected then SellingController.offer(selected) else nil
				if timer and current then
					timer.Text = timerText(current)
				end
			end
		end))
		-- Open on the newest chat that wants an answer.
		for _, offer in SellingController.offers() do
			if offer.open then
				selected = offer.id
				break
			end
		end
		renderAll()

		return {
			onResize = function(size: Vector2)
				local stacked = size.X < STACK_BELOW
				if stacked and not panes.isStacked() then
					selected = nil
				end
				panes.setStacked(stacked)
				compact = size.Y < COMPACT_BELOW
				renderAll()
			end,
			destroy = function()
				alive = false
				trove:Clean()
			end,
		}
	end,
}

return def

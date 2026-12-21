--!strict
-- Bank (GDD 8, screen 16): balance, a small balance graph, and the
-- transaction history from the server's ledger. Read-only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local TweenUtil = require(Shared.Util.TweenUtil)

local Components = require(script.Parent.Parent.Components)
local Retro = require(script.Parent.Parent.Retro)
local AppTypes = require(script.Parent.AppTypes)

local R = Theme.Retro
local make = Components.make
local player = Players.LocalPlayer

local HEADER_H = 74
local GRAPH_H = 120
local ROW_H = 36
local REFETCH_DEBOUNCE = 0.6 -- seconds; cash changes come in bursts

local function fetch(): Types.BankSnapshot?
	local ok, result = pcall(function(): any
		return Net.func("GetLedger"):InvokeServer()
	end)
	if not ok or type(result) ~= "table" or type(result.ledger) ~= "table" or type(result.cash) ~= "number" then
		return nil
	end
	local rows: { Types.Transaction } = {}
	for _, raw in result.ledger do
		if type(raw) == "table" and type(raw.t) == "number" and type(raw.amount) == "number" then
			table.insert(rows, {
				t = raw.t,
				kind = if type(raw.kind) == "string" then raw.kind else "",
				amount = raw.amount,
				note = if type(raw.note) == "string" then raw.note else "",
			})
		end
	end
	return {
		cash = result.cash,
		lifetimeEarned = if type(result.lifetimeEarned) == "number" then result.lifetimeEarned else 0,
		ledger = rows,
		serverNow = if type(result.serverNow) == "number" then result.serverNow else os.time(),
	}
end

-- Balance after each transaction (oldest first), ending at the current cash.
local function balanceHistory(snapshot: Types.BankSnapshot, points: number): { number }
	local balances = { snapshot.cash }
	local running = snapshot.cash
	for i = #snapshot.ledger, 1, -1 do
		running -= snapshot.ledger[i].amount
		table.insert(balances, 1, running)
	end
	while #balances > points do
		table.remove(balances, 1)
	end
	return balances
end

local def: AppTypes.AppDef = {
	id = "Bank",
	title = "Bank of Kerb - Online",
	iconLabel = "Bank",
	iconCode = "BANK",
	size = Vector2.new(600, 560),
	create = function(ctx: AppTypes.AppContext): AppTypes.App
		local trove = Trove.new()
		local root: Frame = make("Frame", {
			Name = "Bank",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Parent = ctx.content,
		})
		trove:Add(root)

		-- Header: balance and lifetime earnings
		local header = Retro.field({ Size = UDim2.new(1, 0, 0, HEADER_H), Parent = root })
		Retro.label({ text = "Balance", size = UDim2.new(0.5, 0, 0, 22), position = UDim2.fromOffset(14, 8), color = R.TextDim }).Parent = header
		local balance = Retro.label({
			name = "Balance",
			text = Format.money(0),
			size = UDim2.new(0.5, 0, 0, 36),
			position = UDim2.fromOffset(14, 30),
			bold = true,
			textSize = 34,
			color = R.Good,
		})
		balance.Parent = header
		Retro.label({
			text = "Lifetime earned",
			size = UDim2.new(0.45, 0, 0, 22),
			position = UDim2.new(1, -14, 0, 8),
			anchor = Vector2.new(1, 0),
			alignX = Enum.TextXAlignment.Right,
			color = R.TextDim,
		}).Parent = header
		local earned = Retro.label({
			name = "Earned",
			text = Format.money(0),
			size = UDim2.new(0.45, 0, 0, 30),
			position = UDim2.new(1, -14, 0, 32),
			anchor = Vector2.new(1, 0),
			alignX = Enum.TextXAlignment.Right,
			bold = true,
			textSize = 26,
		})
		earned.Parent = header

		-- Graph
		Retro.label({ text = "Balance, last transactions", size = UDim2.new(1, 0, 0, 24), position = UDim2.fromOffset(2, HEADER_H + 6), color = R.TextDim, textSize = Retro.SmallText }).Parent = root
		local graph = Retro.field({
			Name = "Graph",
			Size = UDim2.new(1, 0, 0, GRAPH_H),
			Position = UDim2.fromOffset(0, HEADER_H + 32),
			Parent = root,
		})
		local bars: Frame = make("Frame", {
			Name = "Bars",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -16, 1, -16),
			Position = UDim2.fromOffset(8, 8),
			Parent = graph,
		}, {
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 3),
				SortOrder = Enum.SortOrder.LayoutOrder,
				VerticalAlignment = Enum.VerticalAlignment.Bottom,
				HorizontalAlignment = Enum.HorizontalAlignment.Right, -- newest on the right
			}),
		})

		-- History
		local listTop = HEADER_H + 32 + GRAPH_H + 10
		Retro.label({ text = "History", size = UDim2.new(1, 0, 0, 24), position = UDim2.fromOffset(2, listTop), color = R.TextDim, textSize = Retro.SmallText }).Parent = root
		local listField = Retro.field({
			Name = "History",
			Size = UDim2.new(1, 0, 1, -(listTop + 28)),
			Position = UDim2.fromOffset(0, listTop + 28),
			Parent = root,
		})
		local list = Retro.scrollList(0)
		list.Size = UDim2.new(1, -8, 1, -8)
		list.Position = UDim2.fromOffset(4, 4)
		list.Parent = listField
		local empty = Retro.label({
			text = "No transactions yet.",
			size = UDim2.new(1, 0, 0, 30),
			position = UDim2.fromOffset(0, 20),
			alignX = Enum.TextXAlignment.Center,
			color = R.TextDim,
		})
		empty.Parent = listField

		local function render(snapshot: Types.BankSnapshot)
			balance.Text = Format.money(snapshot.cash)
			earned.Text = Format.money(snapshot.lifetimeEarned)

			for _, child in bars:GetChildren() do
				if child:IsA("Frame") then
					child:Destroy()
				end
			end
			local history = balanceHistory(snapshot, Config.PC.BankGraphPoints)
			local maxValue = 1
			for _, v in history do
				maxValue = math.max(maxValue, v)
			end
			for i, v in history do
				-- One fixed-width slot per graph point, so a short history stays narrow.
				local width = UDim.new(1 / Config.PC.BankGraphPoints, -3)
				local bar: Frame = make("Frame", {
					Name = "Bar",
					BackgroundColor3 = if i == #history then Theme.Colors.Accent else R.Good,
					BorderSizePixel = 0,
					Size = UDim2.new(width, UDim.new(0, 0)),
					LayoutOrder = i,
					Parent = bars,
				})
				TweenUtil.play(bar, Theme.Motion.Slow, { Size = UDim2.new(width, UDim.new(math.max(0.02, v / maxValue), 0)) })
			end

			for _, child in list:GetChildren() do
				if child:IsA("Frame") then
					child:Destroy()
				end
			end
			empty.Visible = #snapshot.ledger == 0
			local order = 0
			for i = #snapshot.ledger, 1, -1 do -- newest first
				local row = snapshot.ledger[i]
				order += 1
				local line: Frame = make("Frame", {
					Name = "Row",
					BackgroundColor3 = if order % 2 == 0 then R.WindowHighlight else R.Field,
					BorderSizePixel = 0,
					Size = UDim2.new(1, 0, 0, ROW_H),
					LayoutOrder = order,
					Parent = list,
				})
				Retro.label({
					text = os.date("%d %b %H:%M", row.t) :: string,
					size = UDim2.new(0, 120, 1, 0),
					position = UDim2.fromOffset(8, 0),
					color = R.TextDim,
					textSize = Retro.SmallText,
				}).Parent = line
				Retro.label({
					text = row.note,
					size = UDim2.new(1, -250, 1, 0),
					position = UDim2.fromOffset(132, 0),
					textSize = Retro.SmallText,
				}).Parent = line
				Retro.label({
					text = Format.signedMoney(row.amount),
					size = UDim2.new(0, 100, 1, 0),
					position = UDim2.new(1, -8, 0, 0),
					anchor = Vector2.new(1, 0),
					alignX = Enum.TextXAlignment.Right,
					bold = true,
					textSize = Retro.SmallText,
					color = if row.amount >= 0 then R.Good else R.Bad,
				}).Parent = line
			end
		end

		local alive = true
		local pending = false
		local function refresh()
			if pending then
				return
			end
			pending = true
			task.delay(REFETCH_DEBOUNCE, function()
				pending = false
				if not alive then
					return
				end
				local snapshot = fetch()
				if alive and snapshot then
					render(snapshot)
				end
			end)
		end

		task.spawn(function()
			local snapshot = fetch()
			if alive and snapshot then
				render(snapshot)
			elseif alive then
				empty.Text = "Couldn't reach the bank. Try again."
			end
		end)
		trove:Connect(player:GetAttributeChangedSignal("Cash"), refresh)

		return {
			destroy = function()
				alive = false
				trove:Clean()
			end,
		}
	end,
}

return def

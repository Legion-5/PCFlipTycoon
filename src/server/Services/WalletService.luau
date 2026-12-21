--!strict
-- The only code allowed to change a player's cash. Every change is written to
-- the ledger (for the Bank app) and mirrored to the "Cash" player attribute,
-- which replicates to that player's client for the HUD.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local Passes = require(Shared.Passes)
local Signal = require(Shared.Util.Signal)

local NetServer = require(script.Parent.Parent.Util.NetServer)
local DataService = require(script.Parent.DataService)
local GamePassService = require(script.Parent.GamePassService)

local WalletService = {}

-- (player, newCash, delta)
WalletService.CashChanged = Signal.new() :: Signal.Signal<Player, number, number>

-- Kinds of income that don't count towards lifetimeEarned (progress gates).
local NOT_EARNINGS: { [string]: boolean } = {
	Refund = true,
	Debug = true,
}

local function isWholeAmount(amount: number): boolean
	return amount == amount and amount > 0 and amount == math.floor(amount) and amount <= Config.Economy.MaxCash
end

local function record(data: Types.ProfileData, amount: number, kind: string, note: string)
	table.insert(data.ledger, { t = os.time(), kind = kind, amount = amount, note = note })
	while #data.ledger > Config.Economy.LedgerMax do
		table.remove(data.ledger, 1) -- drop the oldest
	end
end

local function publish(player: Player, data: Types.ProfileData, delta: number)
	player:SetAttribute("Cash", data.cash)
	WalletService.CashChanged:Fire(player, data.cash, delta)
end

function WalletService.init()
	DataService.ProfileLoaded:Connect(function(player: Player, data: Types.ProfileData)
		player:SetAttribute("Cash", data.cash)
	end)

	-- Bank app: balance and the most recent ledger entries (oldest first).
	NetServer.onInvoke("GetLedger", NetServer.noArgs, function(player: Player): Types.BankSnapshot?
		local data = DataService.getData(player)
		if not data then
			return nil
		end
		local rows = {}
		local first = math.max(1, #data.ledger - Config.PC.BankLedgerRows + 1)
		for i = first, #data.ledger do
			table.insert(rows, table.clone(data.ledger[i]))
		end
		return { cash = data.cash, lifetimeEarned = data.lifetimeEarned, ledger = rows, serverNow = os.time() }
	end)
end

function WalletService.getCash(player: Player): number
	local data = DataService.getData(player)
	return if data then data.cash else 0
end

function WalletService.canAfford(player: Player, amount: number): boolean
	return WalletService.getCash(player) >= amount
end

-- Adds money. `amount` must be a positive whole number. Returns false if the
-- player has no data (left or still loading).
function WalletService.add(player: Player, amount: number, kind: string, note: string): boolean
	assert(isWholeAmount(amount), `[WalletService] bad amount {amount}`)
	local data = DataService.getData(player)
	if not data then
		return false
	end
	local before = data.cash
	data.cash = math.min(Config.Economy.MaxCash, data.cash + amount)
	local delta = data.cash - before
	if not NOT_EARNINGS[kind] then
		data.lifetimeEarned += delta
	end
	record(data, delta, kind, note)
	publish(player, data, delta)
	return true
end

-- Pays for something sold, doubled by the 2x Cash pass. Returns what was paid.
function WalletService.addSale(player: Player, price: number, title: string): number
	local double = GamePassService.has(player, "DoubleCash")
	local amount = Passes.saleAmount(price, double)
	WalletService.add(player, amount, "Sale", if double then `Sold: {title} (2x Cash)` else `Sold: {title}`)
	return amount
end

-- Spends money if the player can afford it. Returns false (and changes
-- nothing) if they can't or have no data.
function WalletService.spend(player: Player, amount: number, kind: string, note: string): boolean
	assert(isWholeAmount(amount), `[WalletService] bad amount {amount}`)
	local data = DataService.getData(player)
	if not data or data.cash < amount then
		return false
	end
	data.cash -= amount
	record(data, -amount, kind, note)
	publish(player, data, -amount)
	DataService.requestSave(player)
	return true
end

return WalletService

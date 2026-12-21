--!strict
-- The player's loose parts (GDD 6.6): create, remove, reveal. Server only.
-- Cash is not handled here (WalletService). Hidden information (true condition
-- of unrevealed parts, faults) never leaves the server: the client gets
-- PartViews through GetInventory and the InventoryDelta event.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local PartCatalog = require(Shared.PartCatalog)
local Signal = require(Shared.Util.Signal)

local NetServer = require(script.Parent.Parent.Util.NetServer)
local DataService = require(script.Parent.DataService)

type PartInstance = Types.PartInstance
type PartView = Types.PartView

local InventoryService = {}

-- (player, added, removedUids) after any change.
InventoryService.Changed = Signal.new() :: Signal.Signal<Player, { PartInstance }, { string }>

export type NewPartOptions = {
	trueCondition: Types.Condition?, -- defaults to the displayed condition
	faults: { Types.Fault }?,
	revealed: boolean?,
	sourceListingId: string?,
}

local CONDITIONS: { [string]: boolean } = { Broken = true, Poor = true, Fair = true, Good = true, Mint = true }

-- What the client may see of a part.
function InventoryService.toView(part: PartInstance): PartView
	return {
		uid = part.uid,
		partId = part.partId,
		condition = if part.revealed then part.trueCondition else part.condition,
		revealed = part.revealed,
		-- Only what a test has already shown the player.
		status = if part.knownFaulty then "Faulty" elseif part.testedOk then "Tested" else nil,
	}
end

local function views(parts: { PartInstance }): { PartView }
	local out: { PartView } = {}
	for _, part in parts do
		table.insert(out, InventoryService.toView(part))
	end
	return out
end

local function notify(player: Player, added: { PartInstance }, removed: { string })
	InventoryService.Changed:Fire(player, added, removed)
	NetServer.fire("InventoryDelta", player, views(added), removed)
	DataService.requestSave(player)
end

function InventoryService.count(player: Player): number
	local data = DataService.getData(player)
	if not data then
		return 0
	end
	local n = 0
	for _ in data.inventory do
		n += 1
	end
	return n
end

-- Creates a new part instance in the player's inventory. Returns nil if the
-- player has no data or the inventory is full.
function InventoryService.add(player: Player, partId: string, condition: Types.Condition, options: NewPartOptions?): PartInstance?
	assert(PartCatalog.get(partId), `[InventoryService] unknown part {partId}`)
	assert(CONDITIONS[condition], `[InventoryService] bad condition {condition}`)
	local data = DataService.getData(player)
	if not data or InventoryService.count(player) >= Config.Inventory.MaxItems then
		return nil
	end
	local opts: NewPartOptions = options or {}
	local part: PartInstance = {
		uid = HttpService:GenerateGUID(false),
		partId = partId,
		condition = condition,
		trueCondition = opts.trueCondition or condition,
		revealed = opts.revealed == true,
		faults = if opts.faults then table.clone(opts.faults) else {},
		cleanliness = Config.Inventory.DefaultCleanliness,
		pasteFresh = false,
		cableManaged = false,
		sourceListingId = opts.sourceListingId,
		acquiredAt = os.time(),
	}
	data.inventory[part.uid] = part
	notify(player, { part }, {})
	return part
end

-- Puts an existing part instance back (e.g. taken out of a build), keeping
-- its uid, condition and hidden faults. Returns false if the inventory is full.
function InventoryService.restore(player: Player, part: PartInstance): boolean
	local data = DataService.getData(player)
	if not data or data.inventory[part.uid] or InventoryService.count(player) >= Config.Inventory.MaxItems then
		return false
	end
	data.inventory[part.uid] = part
	notify(player, { part }, {})
	return true
end

-- Takes a part out of the inventory (sold, installed, trashed). Returns it, or
-- nil if the player doesn't own it.
function InventoryService.remove(player: Player, uid: string): PartInstance?
	local data = DataService.getData(player)
	local part = data and data.inventory[uid]
	if not data or not part then
		return nil
	end
	data.inventory[uid] = nil
	notify(player, {}, { uid })
	return part
end

-- The player's part with this uid, or nil (also the ownership check).
function InventoryService.get(player: Player, uid: string): PartInstance?
	local data = DataService.getData(player)
	return data and data.inventory[uid]
end

function InventoryService.list(player: Player): { PartInstance }
	local data = DataService.getData(player)
	local out = {}
	if data then
		for _, part in data.inventory do
			table.insert(out, part)
		end
	end
	return out
end

-- Shows the player the part's true condition (box opened / part tested).
function InventoryService.reveal(player: Player, uid: string): PartView?
	local part = InventoryService.get(player, uid)
	if not part then
		return nil
	end
	if not part.revealed then
		part.revealed = true
		notify(player, { part }, {})
	end
	return InventoryService.toView(part)
end

-- Drops saved parts whose catalog entry no longer exists, so a removed part
-- can't break later code.
local function sanitize(player: Player, data: Types.ProfileData)
	for uid, part in data.inventory do
		if type(part) ~= "table" or not PartCatalog.get(part.partId) then
			warn(`[InventoryService] {player.Name}: dropping unknown saved part {uid}`)
			data.inventory[uid] = nil
		elseif part.revealed == nil then
			part.revealed = false
		end
	end
end

function InventoryService.init()
	DataService.ProfileLoaded:Connect(sanitize)
	NetServer.onInvoke("GetInventory", NetServer.noArgs, function(player: Player): { PartView }?
		if not DataService.getData(player) then
			return nil
		end
		return views(InventoryService.list(player))
	end)
end

return InventoryService

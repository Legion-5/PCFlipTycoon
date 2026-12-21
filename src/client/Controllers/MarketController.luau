--!strict
-- The client's copy of its KerbSide feed (ListingViews only: no hidden data).
-- Fetched when the PC opens, then kept current by MarketDelta. Buying sends
-- only the listing id; the server decides everything else.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local PartCatalog = require(Shared.PartCatalog)
local Signal = require(Shared.Util.Signal)

type ListingView = Types.ListingView

local MarketController = {}

-- (removed: { RemovedListing }) after any change.
MarketController.Changed = Signal.new() :: Signal.Signal<{ Types.RemovedListing }>

local listings: { [string]: ListingView } = {}
local nextRefreshAt = 0
local serverOffset = 0 -- server os.time() minus client os.time()

local CONDITIONS: { [string]: boolean } = { Broken = true, Poor = true, Fair = true, Good = true, Mint = true }
local CATEGORIES: { [string]: boolean } = { JunkPC = true }
for _, category in PartCatalog.Categories do
	CATEGORIES[category] = true
end
local REASONS: { [string]: boolean } = { Taken = true, Expired = true, Bought = true }

local function num(value: any): boolean
	return type(value) == "number" and value == value
end

local function clean(raw: any): ListingView?
	if type(raw) ~= "table" or type(raw.id) ~= "string" or type(raw.title) ~= "string" then
		return nil
	end
	if not CATEGORIES[raw.category] or not CONDITIONS[raw.condition] or (raw.kind ~= "Part" and raw.kind ~= "JunkPC") then
		return nil
	end
	if not num(raw.price) or not num(raw.marketValue) or not num(raw.sellerRating) or not num(raw.postedAt) then
		return nil
	end
	local partIds = {}
	if type(raw.partIds) == "table" then
		for _, id in raw.partIds do
			if type(id) == "string" and PartCatalog.get(id) then
				table.insert(partIds, id)
			end
		end
	end
	return {
		id = raw.id,
		kind = raw.kind,
		category = raw.category,
		title = raw.title,
		partIds = partIds,
		missing = if type(raw.missing) == "string" then raw.missing else nil,
		condition = raw.condition,
		price = raw.price,
		marketValue = raw.marketValue,
		sellerName = if type(raw.sellerName) == "string" then raw.sellerName else "seller",
		sellerRating = raw.sellerRating,
		blurb = if type(raw.blurb) == "string" then raw.blurb else "",
		postedAt = raw.postedAt,
		pinned = raw.pinned == true,
	}
end

local function applyDelta(added: unknown, removed: unknown, refreshAt: unknown)
	local removedList: { Types.RemovedListing } = {}
	if type(removed) == "table" then
		for _, entry in removed :: { any } do
			if type(entry) == "table" and type(entry.id) == "string" and REASONS[entry.reason] then
				listings[entry.id] = nil
				table.insert(removedList, { id = entry.id, reason = entry.reason })
			end
		end
	end
	if type(added) == "table" then
		for _, raw in added :: { any } do
			local view = clean(raw)
			if view then
				listings[view.id] = view
			end
		end
	end
	if num(refreshAt) then
		nextRefreshAt = refreshAt :: number
	end
	MarketController.Changed:Fire(removedList)
end

function MarketController.init()
	Net.event("MarketDelta").OnClientEvent:Connect(applyDelta)
end

-- Fetches the whole feed. Returns false if the server didn't answer.
function MarketController.fetch(): boolean
	local ok, result = pcall(function(): any
		return Net.func("GetMarket"):InvokeServer()
	end)
	if not ok or type(result) ~= "table" or type(result.listings) ~= "table" then
		return false
	end
	if num(result.serverNow) then
		serverOffset = result.serverNow - os.time()
	end
	table.clear(listings)
	applyDelta(result.listings, nil, result.nextRefreshAt)
	return true
end

-- Server time (whole seconds), for "posted 3m ago" and countdowns.
function MarketController.now(): number
	return os.time() + serverOffset
end

function MarketController.secondsToRefresh(): number
	return math.max(0, nextRefreshAt - MarketController.now())
end

function MarketController.get(id: string): ListingView?
	return listings[id]
end

function MarketController.list(): { ListingView }
	local out = {}
	for _, view in listings do
		table.insert(out, view)
	end
	return out
end

-- Asks the server to buy. Yields; returns the server's answer.
function MarketController.buy(id: string): Types.BuyResult
	local ok, result = pcall(function(): any
		return Net.func("BuyListing"):InvokeServer(id)
	end)
	if not ok or type(result) ~= "table" or type(result.ok) ~= "boolean" then
		return { ok = false, message = "Couldn't reach KerbSide. Try again." }
	end
	return {
		ok = result.ok,
		message = if type(result.message) == "string" then result.message else "",
		arriveIn = if num(result.arriveIn) then result.arriveIn else nil,
	}
end

return MarketController

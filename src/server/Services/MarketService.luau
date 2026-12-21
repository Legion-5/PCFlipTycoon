--!strict
-- KerbSide marketplace (GDD 5.2). Each player has their own feed of
-- Config.Market.FeedSize listings, rolled for their level. Every RefreshSeconds
-- the oldest few listings expire and new ones arrive; good deals are taken by
-- simulated "other buyers" after a short time.
--
-- Buying: the client sends only a listing id. The server checks the player is
-- at their own PC, the listing is still in their feed, they can afford it and
-- have room, then takes the cash and creates an Order (M4 delivers it).
-- Hidden data (true condition, faults, good-deal timer) never leaves the server.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local Guard = require(Shared.Util.Guard)
local Progression = require(Shared.Progression)
local Signal = require(Shared.Util.Signal)

local ServerRoot = script.Parent.Parent
local NetServer = require(ServerRoot.Util.NetServer)
local ListingGenerator = require(ServerRoot.Market.ListingGenerator)
local DataService = require(script.Parent.DataService)
local WalletService = require(script.Parent.WalletService)
local InventoryService = require(script.Parent.InventoryService)
local PlotService = require(script.Parent.PlotService)

type MarketListing = Types.MarketListing
type ListingView = Types.ListingView
type RemovedListing = Types.RemovedListing

local Market = Config.Market

local MarketService = {}

-- (player, order) after a successful purchase.
MarketService.OrderPlaced = Signal.new() :: Signal.Signal<Player, Types.Order>

type Feed = {
	listings: { [string]: MarketListing },
	nextRefreshAt: number,
	rng: Random,
}

local feeds: { [Player]: Feed } = {}

local function newId(): string
	return (string.gsub(HttpService:GenerateGUID(false), "-", ""))
end

local function levelOf(player: Player): number
	local data = DataService.getData(player)
	return if data then Progression.levelForXp(data.xp) else 1
end

local function count(feed: Feed): number
	local n = 0
	for _ in feed.listings do
		n += 1
	end
	return n
end

local function views(listings: { MarketListing }): { ListingView }
	local out = {}
	for _, listing in listings do
		table.insert(out, ListingGenerator.toView(listing))
	end
	return out
end

local function sendDelta(player: Player, feed: Feed, added: { MarketListing }, removed: { RemovedListing })
	if #added == 0 and #removed == 0 then
		return
	end
	NetServer.fire("MarketDelta", player, views(added), removed, feed.nextRefreshAt)
end

local function generateOne(player: Player, feed: Feed, now: number, postedAt: number?): MarketListing?
	return ListingGenerator.generate(feed.rng, {
		now = now,
		level = levelOf(player),
		newId = newId,
		postedAt = postedAt,
	})
end

local function cheapCount(feed: Feed): number
	local n = 0
	for _, listing in feed.listings do
		if listing.price <= Market.CheapPrice then
			n += 1
		end
	end
	return n
end

-- Tops the feed up to FeedSize and makes sure enough cheap listings exist.
-- Returns the listings it added.
local function fill(player: Player, feed: Feed, now: number, initial: boolean): { MarketListing }
	local added: { MarketListing } = {}
	local function insert(listing: MarketListing?)
		if listing then
			feed.listings[listing.id] = listing
			table.insert(added, listing)
		end
	end
	local function postedAt(): number
		return if initial then now - feed.rng:NextInteger(0, Market.InitialMaxAgeSeconds) else now
	end
	local missingCheap = math.max(0, Market.MinCheapListings - cheapCount(feed))
	for _ = 1, math.min(missingCheap, Market.FeedSize - count(feed)) do
		insert(ListingGenerator.generateCheap(feed.rng, { now = now, level = levelOf(player), newId = newId, postedAt = postedAt() }))
	end
	local guard = 0
	while count(feed) < Market.FeedSize and guard < Market.FeedSize * 2 do
		guard += 1
		insert(generateOne(player, feed, now, postedAt()))
	end
	return added
end

local function oldestFirst(feed: Feed): { MarketListing }
	local list = {}
	for _, listing in feed.listings do
		table.insert(list, listing)
	end
	table.sort(list, function(a: MarketListing, b: MarketListing): boolean
		if a.postedAt ~= b.postedAt then
			return a.postedAt < b.postedAt
		end
		return a.id < b.id
	end)
	return list
end

-- One refresh batch: the oldest few listings expire, new ones arrive.
local function refresh(player: Player, feed: Feed, now: number)
	local removed: { RemovedListing } = {}
	local toRemove = feed.rng:NextInteger(Market.RefreshMinCount, Market.RefreshMaxCount)
	for _, listing in oldestFirst(feed) do
		if #removed >= toRemove then
			break
		end
		feed.listings[listing.id] = nil
		table.insert(removed, { id = listing.id, reason = "Expired" })
	end
	feed.nextRefreshAt = now + Market.RefreshSeconds
	local added = fill(player, feed, now, false)
	sendDelta(player, feed, added, removed)
end

local function tick()
	local now = os.time()
	for player, feed in feeds do
		local removed: { RemovedListing } = {}
		for id, listing in feed.listings do
			if listing.takeAt and now >= listing.takeAt then
				feed.listings[id] = nil
				table.insert(removed, { id = id, reason = "Taken" })
			end
		end
		if now >= feed.nextRefreshAt then
			-- refresh() sends its own delta; send the takeovers first.
			if #removed > 0 then
				sendDelta(player, feed, {}, removed)
			end
			refresh(player, feed, now)
		elseif #removed > 0 then
			local added = fill(player, feed, now, false)
			sendDelta(player, feed, added, removed)
		end
	end
end

local function createFeed(player: Player)
	local now = os.time()
	local feed: Feed = {
		listings = {},
		nextRefreshAt = now + Market.RefreshSeconds,
		rng = Random.new(),
	}
	feeds[player] = feed
	fill(player, feed, now, true)
end

-- Buying ------------------------------------------------------------------------

local function nearOwnPc(player: Player): boolean
	local anchor = PlotService.getPcAnchor(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not anchor or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - anchor.Position).Magnitude <= Config.PC.MaxUseDistance
end

local function pendingItemCount(data: Types.ProfileData): number
	local n = 0
	for _, order in data.orders do
		if order.status ~= "Opened" then -- on the way or still boxed
			n += #order.items
		end
	end
	return n
end

local function pendingOrderCount(data: Types.ProfileData): number
	local n = 0
	for _, order in data.orders do
		if order.status ~= "Opened" then -- parcels on the way or at the door
			n += 1
		end
	end
	return n
end

local function boxTypeFor(listing: MarketListing): string
	if listing.kind == "JunkPC" then
		return "Large"
	elseif listing.category == "Case" then
		return "Medium"
	end
	return "Small"
end

local function fail(message: string): Types.BuyResult
	return { ok = false, message = message }
end

local function buy(player: Player, listingId: string): Types.BuyResult
	local data = DataService.getData(player)
	local feed = feeds[player]
	if not data or not feed then
		return fail("Still loading. Try again in a moment.")
	end
	local listing = feed.listings[listingId]
	if not listing then
		return fail("That listing is gone.")
	end
	if not nearOwnPc(player) then
		return fail("Use the PC in your own bedroom to buy.")
	end
	if pendingOrderCount(data) >= Market.MaxPendingOrders then
		return fail("Too many parcels. Open the ones you have first.")
	end
	if InventoryService.count(player) + pendingItemCount(data) + #listing.items > Config.Inventory.MaxItems then
		return fail("You have no room for more parts.")
	end
	if not WalletService.spend(player, listing.price, "Purchase", `KerbSide: {listing.title}`) then
		return fail("Not enough cash.")
	end

	feed.listings[listingId] = nil
	local now = os.time()
	local delay = feed.rng:NextInteger(Market.DeliveryMinSeconds, Market.DeliveryMaxSeconds)
	local items = {}
	for _, item in listing.items do
		table.insert(items, { partId = item.partId, condition = item.condition, trueCondition = item.trueCondition, faults = table.clone(item.faults) })
	end
	local order: Types.Order = {
		id = newId(),
		listingId = listing.id,
		title = listing.title,
		items = items,
		price = listing.price,
		orderedAt = now,
		arriveAt = now + delay,
		status = "Pending",
		boxType = boxTypeFor(listing),
	}
	table.insert(data.orders, order)
	DataService.requestSave(player)

	local added = fill(player, feed, now, false)
	sendDelta(player, feed, added, { { id = listingId, reason = "Bought" } })
	MarketService.OrderPlaced:Fire(player, order)
	return { ok = true, message = `Bought {listing.title}. It arrives in about {delay} s.`, arriveIn = delay }
end

-- Lifecycle ---------------------------------------------------------------------

function MarketService.init()
	DataService.ProfileLoaded:Connect(function(player: Player)
		if player.Parent == Players then
			createFeed(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		feeds[player] = nil
	end)

	NetServer.onInvoke("GetMarket", NetServer.noArgs, function(player: Player): Types.MarketSnapshot?
		local feed = feeds[player]
		if not feed then
			return nil
		end
		local list = {}
		for _, listing in feed.listings do
			table.insert(list, listing)
		end
		return { listings = views(list), nextRefreshAt = feed.nextRefreshAt, serverNow = os.time() }
	end)

	NetServer.onInvoke("BuyListing", function(_: Player, ...: unknown): boolean
		return select("#", ...) == 1 and Guard.id((...))
	end, buy)
end

function MarketService.start()
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(tick)
			if not ok then
				warn("[MarketService] tick failed: " .. tostring(err))
			end
		end
	end)
end

-- Debug / tests --------------------------------------------------------------------

-- Full server-side listings (including hidden fields).
function MarketService.debugFeed(player: Player): { MarketListing }
	local feed = feeds[player]
	return if feed then oldestFirst(feed) else {}
end

function MarketService.debugRefreshNow(player: Player): boolean
	local feed = feeds[player]
	if not feed then
		return false
	end
	refresh(player, feed, os.time())
	return true
end

-- Rebuilds the whole feed (e.g. after a debug level change).
function MarketService.debugRebuild(player: Player): boolean
	local feed = feeds[player]
	if not feed then
		return false
	end
	local removed: { RemovedListing } = {}
	for id in feed.listings do
		table.insert(removed, { id = id, reason = "Expired" })
	end
	table.clear(feed.listings)
	local added = fill(player, feed, os.time(), true)
	sendDelta(player, feed, added, removed)
	return true
end

-- Puts a listing in the feed as-is (tests).
function MarketService.debugInsert(player: Player, listing: MarketListing): boolean
	local feed = feeds[player]
	if not feed then
		return false
	end
	feed.listings[listing.id] = listing
	sendDelta(player, feed, { listing }, {})
	return true
end

function MarketService.debugBuy(player: Player, listingId: string): Types.BuyResult
	return buy(player, listingId)
end

return MarketService

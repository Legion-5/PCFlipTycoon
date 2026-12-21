--!strict
-- The client's copy of what's for sale and the buyer chats (no hidden data).
-- My Listings and Messages read from here; every action asks the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local Format = require(Shared.Util.Format)
local Signal = require(Shared.Util.Signal)

local SoundController = require(script.Parent.SoundController)
local ToastController = require(script.Parent.ToastController)

local SellingController = {}

SellingController.Changed = Signal.new() :: Signal.Signal<>
-- (number of chats with something new)
SellingController.UnreadChanged = Signal.new() :: Signal.Signal<number>

local listings: { Types.PlayerListingView } = {}
local offers: { Types.OfferView } = {}
local slots = 0
local benchFree = true
local receivedAt = 0 -- os.clock() of the last snapshot
local serverOffset = 0
local seenLines: { [string]: number } = {} -- offer id -> chat lines the player has seen
local known: { [string]: boolean } = {}
local loaded = false
local lastUnread = 0
local chatOpen = false -- the Messages app is on screen

local function unreadCount(): number
	local n = 0
	for _, offer in offers do
		if offer.open and #offer.lines > (seenLines[offer.id] or 0) then
			n += 1
		end
	end
	return n
end

local function publishUnread()
	local n = unreadCount()
	if n ~= lastUnread then
		lastUnread = n
		SellingController.UnreadChanged:Fire(n)
	end
end

local function apply(raw: any)
	if type(raw) ~= "table" or type(raw.listings) ~= "table" or type(raw.offers) ~= "table" or type(raw.serverNow) ~= "number" then
		return
	end
	listings = raw.listings
	offers = raw.offers
	slots = if type(raw.slots) == "number" then raw.slots else 0
	benchFree = raw.benchFree == true
	serverOffset = raw.serverNow - os.time()
	receivedAt = os.clock()
	for _, offer in offers do
		if not known[offer.id] then
			known[offer.id] = true
			-- Offers that were already there when we joined have their own toast.
			if loaded and offer.open then
				if chatOpen then
					SoundController.playUi("Toast")
					continue
				end
				ToastController.show(`{offer.buyerName} offers {Format.money(offer.price)} for your {offer.title}. Answer in Messages.`, "Money")
			end
		end
	end
	loaded = true
	SellingController.Changed:Fire()
	publishUnread()
end

function SellingController.init()
	Net.event("SellingState").OnClientEvent:Connect(apply)
end

function SellingController.load()
	local ok, state = pcall(function(): any
		return Net.func("GetSelling"):InvokeServer()
	end)
	if ok then
		apply(state)
	end
end

function SellingController.setChatOpen(open: boolean)
	chatOpen = open
end

function SellingController.listings(): { Types.PlayerListingView }
	return listings
end

function SellingController.offers(): { Types.OfferView }
	return offers
end

function SellingController.listing(uid: string): Types.PlayerListingView?
	for _, listing in listings do
		if listing.uid == uid then
			return listing
		end
	end
	return nil
end

function SellingController.offer(id: string): Types.OfferView?
	for _, offer in offers do
		if offer.id == id then
			return offer
		end
	end
	return nil
end

function SellingController.slots(): (number, number)
	local used = 0
	for _, listing in listings do
		if listing.state == "Listed" then
			used += 1
		end
	end
	return used, slots
end

function SellingController.isBenchFree(): boolean
	return benchFree
end

-- Server time in whole seconds.
function SellingController.now(): number
	return os.time() + serverOffset
end

-- Seconds left on a listing, counted down since the last snapshot.
function SellingController.timeLeft(listing: Types.PlayerListingView): number
	return math.max(0, listing.secondsLeft - math.floor(os.clock() - receivedAt))
end

function SellingController.unread(): number
	return unreadCount()
end

function SellingController.isUnread(offer: Types.OfferView): boolean
	return offer.open and #offer.lines > (seenLines[offer.id] or 0)
end

function SellingController.markRead(offer: Types.OfferView)
	seenLines[offer.id] = #offer.lines
	publishUnread()
end

-- Requests (they yield) ------------------------------------------------------------

local function ask(name: string, ...: any): Types.SellingResult
	local args = table.pack(...)
	local ok, result = pcall(function(): any
		return Net.func(name):InvokeServer(table.unpack(args, 1, args.n))
	end)
	if not ok or type(result) ~= "table" or type(result.ok) ~= "boolean" then
		return { ok = false, message = "Couldn't reach the server. Try again." }
	end
	return { ok = result.ok, message = if type(result.message) == "string" then result.message else "" }
end

function SellingController.sellables(): { Types.SellableView }?
	local ok, result = pcall(function(): any
		return Net.func("GetSellables"):InvokeServer()
	end)
	return if ok and type(result) == "table" then result else nil
end

function SellingController.create(uid: string, price: number, declaredFaulty: boolean): Types.SellingResult
	return ask("CreateListing", uid, price, declaredFaulty)
end

function SellingController.act(action: string, uid: string, price: number?): Types.SellingResult
	return ask("ListingAction", action, uid, price)
end

function SellingController.respond(action: string, offerId: string, amount: number?): Types.SellingResult
	return ask("OfferAction", action, offerId, amount)
end

return SellingController

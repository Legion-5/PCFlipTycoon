--!strict
-- NPC buyers (GDD 5.7, 5.8, 5.11): they write offers on what's for sale,
-- haggle, and come to pick it up. Everything that matters is decided here; the
-- client sees chats without the buyer's type, limit or patience.
--
-- A sale is settled the moment the buyer has the item in their hands. If the
-- player leaves (or the server stops) while a buyer is on the way, it's settled
-- at once, so nobody loses a PC or the money for it.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local Guard = require(Shared.Util.Guard)
local Signal = require(Shared.Util.Signal)
local Format = require(Shared.Util.Format)
local Selling = require(Shared.Selling)
local Passes = require(Shared.Passes)

local NetServer = require(script.Parent.Parent.Util.NetServer)
local DataService = require(script.Parent.DataService)
local GamePassService = require(script.Parent.GamePassService)
local PlotService = require(script.Parent.PlotService)
local WalletService = require(script.Parent.WalletService)
local PlayerStateService = require(script.Parent.PlayerStateService)
local ListingService = require(script.Parent.ListingService)
local AwayService = require(script.Parent.AwayService)

type Offer = Types.Offer
type PlayerListing = Types.PlayerListing

local O = Config.Offers
local Lines = Config.Buyers

local BuyerService = {}

-- (player, title, price, isPc) after a paid sale. isPc is false for loose parts.
BuyerService.Sold = Signal.new() :: Signal.Signal<Player, string, number, boolean>

local rng = Random.new()

-- Text --------------------------------------------------------------------------

local function pick(list: { string }): string
	return list[rng:NextInteger(1, #list)]
end

local function fill(text: string, values: { [string]: string }): string
	return (string.gsub(text, "{(%w+)}", values))
end

local function say(offer: Offer, from: "Buyer" | "You" | "Info", text: string)
	table.insert(offer.lines, { from = from, text = text })
end

-- Offers --------------------------------------------------------------------------

local function findOffer(data: Types.ProfileData, id: string): Offer?
	for _, offer in data.offers do
		if offer.id == id then
			return offer
		end
	end
	return nil
end

local function openCount(data: Types.ProfileData, listingUid: string?): number
	local n = 0
	for _, offer in data.offers do
		if offer.state == "Open" and (listingUid == nil or offer.listingUid == listingUid) then
			n += 1
		end
	end
	return n
end

-- Finished chats stay readable for a while; the oldest go first.
local function prune(data: Types.ProfileData)
	local closed = 0
	for i = #data.offers, 1, -1 do
		if data.offers[i].state ~= "Open" then
			closed += 1
			if closed > O.ClosedOffersKept then
				table.remove(data.offers, i)
			end
		end
	end
end

local function writeOffer(player: Player, data: Types.ProfileData, listing: PlayerListing, forced: string?, seconds: number?): Offer
	local goods = ListingService.goods(listing)
	local buyerType = forced or Selling.rollBuyer(rng, goods.score, data.lifetimeSales >= O.ScamMinSales)
	local buyer = O.BuyerTypes[buyerType]
	local value = Passes.offerValue(Selling.value(goods), GamePassService.has(player, "VipSeller"))
	local deal = Selling.open(rng, buyerType, value, listing.estimate, listing.askPrice)
	local now = os.time()
	local offer: Offer = {
		id = (string.gsub(HttpService:GenerateGUID(false), "-", "")),
		listingUid = listing.uid,
		title = listing.title,
		buyerType = buyerType,
		buyerName = pick(Lines.Names),
		price = deal.price,
		limit = deal.limit,
		patience = deal.patience,
		state = "Open",
		sentAt = now,
		expiresAt = now + (seconds or buyer.Seconds or O.OfferSeconds),
		-- An offer waiting since before the player joined has no rush bonus.
		quickUntil = if buyer.QuickBonus and not seconds then now + O.QuickSeconds else nil,
		lines = {},
	}
	local atAsk = deal.price == listing.askPrice and not buyer.Scam
	say(offer, "Buyer", fill(if atAsk then Lines.AskMet else pick(Lines.Open[buyerType]), { price = Format.money(deal.price), item = listing.title }))
	table.insert(data.offers, offer)
	prune(data)
	DataService.requestSave(player)
	return offer
end

-- Pickup ---------------------------------------------------------------------------

-- Pays (or doesn't) and hands the item over. Safe to call twice.
local function settle(player: Player, uid: string)
	local data = DataService.getData(player)
	local listing = ListingService.find(player, uid)
	local sale = listing and listing.sale
	if not data or not listing or listing.state ~= "Sold" or not sale then
		return
	end
	local goods = ListingService.goods(listing)
	local spot = listing.spot
	ListingService.remove(player, uid)
	if sale.scam then
		PlayerStateService.addRating(player, O.RatingScammed)
		NetServer.fire("SaleDone", player, { amount = 0, title = listing.title, scam = true, spot = spot })
		NetServer.toast(player, `Scammed! {sale.buyerName} took the {listing.title} and never paid. Decline anyone who wants it shipped first.`, "Error")
		return
	end
	local paid = WalletService.addSale(player, sale.price, listing.title)
	data.lifetimeSales += 1
	local change = Selling.ratingChange(goods, sale.buyerType)
	if change ~= 0 then
		PlayerStateService.addRating(player, change)
	end
	NetServer.fire("SaleDone", player, { amount = paid, title = listing.title, scam = false, spot = spot })
	if change < 0 then
		NetServer.toast(player, `{sale.buyerName}: "{pick(Lines.AngryReview)}" Your rating dropped.`, "Warning")
	elseif change > 0 then
		NetServer.toast(player, `{sale.buyerName}: "{pick(Lines.HappyReview)}"`, "Success")
	end
	DataService.requestSave(player)
	-- The plain price: passes make money, not XP.
	BuyerService.Sold:Fire(player, listing.title, sale.price, listing.build ~= nil)
end

local function settleAll(player: Player)
	local data = DataService.getData(player)
	if data then
		for _, listing in table.clone(data.playerListings) do
			settle(player, listing.uid)
		end
	end
end

local function startPickup(player: Player, listing: PlayerListing, offer: Offer, price: number)
	listing.state = "Sold"
	listing.sale = { price = price, scam = O.BuyerTypes[offer.buyerType].Scam == true, buyerType = offer.buyerType, buyerName = offer.buyerName }
	offer.state = "Closed"
	ListingService.closeOffers(player, listing.uid, `Sold to {offer.buyerName}.`)
	DataService.requestSave(player)
	ListingService.push(player)
	local item = ListingService.getDisplay(player, listing.uid)
	local plotIndex = player:GetAttribute("PlotIndex")
	if item and type(plotIndex) == "number" then
		NetServer.fireAll("BuyerPickup", item, plotIndex, listing.spot, rng:NextInteger(1, O.BuyerVariants))
	end
	task.delay(Selling.pickupSeconds(listing.spot), settle, player, listing.uid)
end

-- Requests ---------------------------------------------------------------------------

local function result(ok: boolean, message: string): Types.SellingResult
	return { ok = ok, message = message }
end

local function respond(player: Player, action: string, id: string, amount: number?): Types.SellingResult
	local data = DataService.getData(player)
	local offer = data and findOffer(data, id)
	if not data or not offer or offer.state ~= "Open" then
		return result(false, "That offer is gone.")
	elseif not PlotService.isAtPc(player) then
		return result(false, "Use the PC in your own bedroom to answer.")
	end
	local listing = ListingService.find(player, offer.listingUid)
	if not listing or listing.state ~= "Listed" then
		return result(false, "It isn't for sale any more.")
	end
	local now = os.time()
	if now >= offer.expiresAt then
		return result(false, "Too late. That offer expired.")
	end
	local buyer = O.BuyerTypes[offer.buyerType]

	if action == "decline" then
		offer.state = "Closed"
		say(offer, "You", "No thanks.")
		say(offer, "Buyer", pick(Lines.Declined))
		DataService.requestSave(player)
		ListingService.push(player)
		if buyer.Scam then
			return result(true, "Good call. Scammers ask you to ship first.")
		end
		return result(true, `You declined {offer.buyerName}'s offer.`)
	elseif action == "accept" then
		local price = offer.price
		local quickUntil = offer.quickUntil
		if quickUntil and now <= quickUntil then
			price += math.max(1, math.floor(price * (buyer.QuickBonus or 0) + 0.5))
		end
		say(offer, "You", `Deal. {Format.money(price)}.`)
		say(offer, "Buyer", pick(Lines.Agreed))
		startPickup(player, listing, offer, price)
		return result(true, `Sold for {Format.money(price)}. {offer.buyerName} is on the way.`)
	end

	-- Counter: more than they offered, at most the asking price.
	if not amount or amount <= offer.price or amount > listing.askPrice then
		return result(false, "Ask for more than the offer, up to your asking price.")
	end
	say(offer, "You", `How about {Format.money(amount)}?`)
	local answer = Selling.counter(rng, { price = offer.price, limit = offer.limit, patience = offer.patience, scam = buyer.Scam == true }, amount)
	offer.price = answer.price
	offer.patience = answer.patience
	offer.quickUntil = nil
	offer.expiresAt = math.max(offer.expiresAt, now + O.CounterMinSeconds)
	local values = { price = Format.money(answer.price), counter = Format.money(amount), item = offer.title }
	if answer.kind == "Accepted" then
		say(offer, "Buyer", fill(pick(Lines.Accepted), values))
		startPickup(player, listing, offer, amount)
		return result(true, `{offer.buyerName} agreed to {Format.money(amount)} and is on the way.`)
	elseif answer.kind == "WalkedAway" then
		offer.state = "Closed"
		say(offer, "Buyer", pick(Lines.WalkedAway))
	else
		say(offer, "Buyer", fill(pick(
			if answer.kind == "ScamYes" then Lines.ScamCounter elseif answer.kind == "Final" then Lines.Final else Lines.CounterBack
		), values))
	end
	DataService.requestSave(player)
	ListingService.push(player)
	if answer.kind == "WalkedAway" then
		return result(true, `{offer.buyerName} lost patience and left.`)
	end
	return result(true, `{offer.buyerName} answered.`)
end

-- Time ----------------------------------------------------------------------------------

local function tickPlayer(player: Player, data: Types.ProfileData)
	local now = os.time()
	local changed = false
	for _, offer in data.offers do
		if offer.state == "Open" and now >= offer.expiresAt then
			offer.state = "Closed"
			say(offer, "Info", `{offer.buyerName} stopped waiting.`)
			changed = true
		end
	end
	for _, listing in table.clone(data.playerListings) do
		if listing.state ~= "Listed" then
			continue
		end
		listing.secondsLeft -= 1
		if listing.secondsLeft <= 0 then
			NetServer.toast(player, `Your listing for {listing.title} ended. Relist it for free in My Listings.`, "Info")
			ListingService.takeDown(player, listing, "The listing ended.")
			continue
		end
		listing.nextOfferIn -= 1
		if listing.nextOfferIn <= 0 then
			ListingService.scheduleOffer(player, listing)
			if openCount(data, listing.uid) < O.MaxOpenOffers then
				writeOffer(player, data, listing, listing.onlyBuyer)
				changed = true
			end
		end
	end
	if changed then
		ListingService.push(player)
	end
end

-- Offers that would have come in while the player was away (GDD 5.11).
local function catchUp(player: Player)
	local data = DataService.getData(player)
	local session = DataService.getSession(player)
	if not data or not session then
		return
	end
	-- Chats don't survive a rejoin; their buyers have moved on.
	table.clear(data.offers)
	settleAll(player) -- a pickup the last server never finished
	local away = if session.previousLastSeen > 0 then math.clamp(os.time() - session.previousLastSeen, 0, O.OfflineMaxSeconds) else 0
	local total = 0
	for _, listing in data.playerListings do
		if listing.state == "Listed" then
			local left = away
			local count, best = 0, 0
			for _ = 1, O.OfflineMaxPerListing do
				left -= Selling.offerInterval(rng, listing.askPrice, listing.estimate, data.rating)
				if left < 0 or total >= O.OfflineMaxTotal then
					break
				end
				local offer = writeOffer(player, data, listing, listing.onlyBuyer, O.OfflineOfferSeconds)
				total += 1
				count += 1
				best = math.max(best, offer.price)
			end
			if count > 0 then
				AwayService.addOffers(player, listing.title, count, best)
			end
		end
	end
end

-- Different-looking buyers for the clients to animate. Plain coloured avatars
-- until the art pass.
local LOOKS = {
	{ skin = "C68E6B", shirt = "3F87B8", pants = "2A3242" },
	{ skin = "8D5A3B", shirt = "E0972F", pants = "4E6B72" },
	{ skin = "F0C9A4", shirt = "6A9F35", pants = "5B4636" },
	{ skin = "5C3A28", shirt = "B23A3A", pants = "1E2430" },
	{ skin = "D9A67E", shirt = "7650A8", pants = "6E6B64" },
}

local function makeBuyers()
	local folder = Instance.new("Folder")
	folder.Name = "BuyerRigs"
	for i = 1, O.BuyerVariants do
		local look = LOOKS[(i - 1) % #LOOKS + 1]
		local description = Instance.new("HumanoidDescription")
		local skin, shirt, pants = Color3.fromHex(look.skin), Color3.fromHex(look.shirt), Color3.fromHex(look.pants)
		description.HeadColor = skin
		description.LeftArmColor = shirt
		description.RightArmColor = shirt
		description.TorsoColor = shirt
		description.LeftLegColor = pants
		description.RightLegColor = pants
		local ok, rig = pcall(function(): Model
			return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
		end)
		if ok then
			rig.Name = tostring(i)
			rig.Parent = folder
		else
			warn("[BuyerService] couldn't make a buyer: " .. tostring(rig))
		end
	end
	folder.Parent = ReplicatedStorage
end

function BuyerService.init()
	ListingService.Restored:Connect(catchUp)
	DataService.ProfileReleasing:Connect(settleAll)

	local ACTIONS: { [string]: boolean } = { accept = true, decline = true, counter = true }
	NetServer.onInvoke("OfferAction", function(_: Player, ...: unknown): boolean
		local action, id, amount = ...
		local count = select("#", ...)
		return (count == 2 or count == 3) and Guard.oneOf(action, ACTIONS) and Guard.id(id)
			and (amount == nil or Guard.integer(amount, 1, Config.Economy.MaxCash))
	end, respond)
end

function BuyerService.start()
	task.spawn(makeBuyers)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = DataService.getData(player)
				if data and PlotService.getPlot(player) then
					local ok, err = pcall(tickPlayer, player, data)
					if not ok then
						warn("[BuyerService] tick failed: " .. tostring(err))
					end
				end
			end
		end
	end)
end

-- Debug ------------------------------------------------------------------------------------

-- An offer right now on the first thing for sale, from this type of buyer.
function BuyerService.debugOffer(player: Player, buyerType: string?): string?
	local data = DataService.getData(player)
	if data then
		for _, listing in data.playerListings do
			if listing.state == "Listed" then
				local offer = writeOffer(player, data, listing, buyerType)
				ListingService.push(player)
				return offer.id
			end
		end
	end
	return nil
end

-- Full offers, with the hidden numbers.
function BuyerService.debugOffers(player: Player): { any }
	local data = DataService.getData(player)
	return if data then data.offers else {}
end

return BuyerService

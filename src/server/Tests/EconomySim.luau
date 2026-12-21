--!strict
-- Plays the bedroom economy as a typical new player and records the timeline.
-- It uses the real feed, catalog, building rules, Power On rules and values.
-- Selling (M7), XP and the tutorial (M8) aren't built yet, so those follow the
-- GDD (5.6–5.10, Config.Offers). PLAYER holds the assumptions about how fast a
-- person plays; everything else comes from Config.
--
-- One seed is one player. Print a summary (during Play, Server command bar):
--   require(game.ServerScriptService.Server.Tests.EconomySim).report()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local PartCatalog = require(Shared.PartCatalog)
local Compatibility = require(Shared.Compatibility)
local PostTest = require(Shared.PostTest)
local Progression = require(Shared.Progression)
local Valuation = require(Shared.Valuation)

local Market = script.Parent.Parent.Market
local ListingGenerator = require(Market.ListingGenerator)
local FeedFiller = require(Market.FeedFiller)

type MarketListing = Types.MarketListing
type PartDef = Types.PartDef
type Owned = { def: PartDef, condition: Types.Condition, faults: { Types.Fault } }

local EconomySim = {}

-- Seconds a typical player needs, and how they behave.
local PLAYER = {
	Join = 10, -- loading screen, looking around
	WalkToPc = 12,
	PickListing = 9, -- read, click, confirm
	HandleBox = 15, -- door → bench, open
	InstallPart = 11, -- pick it, two to four assembly steps
	ClosePanel = 6,
	ReadResult = 6,
	SwapPart = 30, -- open up, swap one suspect, close
	ListPc = 15,
	AnswerOffer = 6,
	MinOffer = 0.85, -- accepts offers from this share of market value
	CashReserve = 0.1, -- keeps this share of their cash back
	RepairWaits = 8, -- looks this many times for a spare that fits, then gives up
	RepairWaitSeconds = 30,
	ScrapShare = 0.5, -- of the parts' value, when giving up on a PC
	NeighbourPay = 55, -- side job when stuck (GDD 5.12)
	NeighbourSeconds = 120,
	-- XP (GDD 5.9)
	XpTutorial = 70,
	XpBuild = 15,
	XpPass = 10,
	XpList = 5,
	XpPerSaleDollar = 0.1,
}

export type Sale = { t: number, price: number, cost: number }

export type Result = {
	firstPurchase: number,
	firstSale: number,
	sales: { Sale },
	levelAt: { [number]: number }, -- level -> seconds
	jobs: number, -- times the player needed the side job
	cash: number, -- at the end
	partsReplaced: number,
	givenUp: number, -- PCs stripped because no spare turned up
}

local function tagged(def: PartDef, item: Types.ListedPart): Owned
	return { def = def, condition = item.trueCondition, faults = item.faults }
end

-- True when exactly these parts make a complete PC (every rule, in build order).
local function works(defs: { PartDef }): boolean
	local view = Compatibility.emptyBuild()
	for _, category in PartCatalog.Categories do
		for _, def in defs do
			if def.category == category then
				if not Compatibility.canInstall(view, def) then
					return false
				end
				Compatibility.place(view, def)
			end
		end
	end
	return (Compatibility.canClosePanel(view))
end

local function shownValue(listing: MarketListing): number
	return Valuation.partValue(PartCatalog.get(listing.items[1].partId) :: PartDef, listing.condition)
end

type Plan = {
	listings: { MarketListing },
	cost: number,
	profit: number,
	installs: number, -- parts the player has to fit
}

-- Rough hands-on time, to weigh a quick junk PC against a build from parts.
local function handsOn(plan: Plan): number
	return #plan.listings * (PLAYER.PickListing + PLAYER.HandleBox) + plan.installs * PLAYER.InstallPart + PLAYER.ClosePanel + PLAYER.ListPc
end

-- The best junk PC plus the part it's missing, by what the listings show.
local function chooseJunk(feed: FeedFiller.Listings, budget: number): Plan?
	local best: Plan? = nil
	for _, junk in feed do
		if junk.kind ~= "JunkPC" or junk.condition == "Broken" then
			continue
		end
		local view = Compatibility.emptyBuild()
		local priced: { Valuation.PricedPart } = {}
		for _, item in junk.items do
			local def = PartCatalog.get(item.partId) :: PartDef
			Compatibility.place(view, def)
			table.insert(priced, { def = def, condition = junk.condition })
		end
		for _, listing in feed do
			local def = PartCatalog.get(listing.items[1].partId) :: PartDef
			if listing.kind == "Part" and listing.category == junk.missing and listing.condition ~= "Broken"
				and junk.price + listing.price <= budget and Compatibility.canInstall(view, def) then
				local all = table.clone(priced)
				table.insert(all, { def = def, condition = listing.condition })
				local cost = junk.price + listing.price
				local profit = Valuation.pcValue(all, { finished = true }) - cost
				if not best or profit > best.profit then
					best = { listings = { junk, listing }, cost = cost, profit = profit, installs = 1 }
				end
			end
		end
	end
	return best
end

-- The PC to build from parts: the best estimated profit they can afford.
local function chooseParts(feed: FeedFiller.Listings, budget: number): Plan?
	local byCategory: { [string]: { MarketListing } } = {}
	for _, category in PartCatalog.Categories do
		byCategory[category] = {}
	end
	for _, listing in feed do
		if listing.kind == "Part" and listing.condition ~= "Broken" then
			table.insert(byCategory[listing.category], listing)
		end
	end
	for _, list in byCategory do
		table.sort(list, function(a: MarketListing, b: MarketListing): boolean
			local da, db = shownValue(a) - a.price, shownValue(b) - b.price
			return if da ~= db then da > db else a.id < b.id
		end)
	end
	local best: Plan? = nil
	for _, case in byCategory.Case do
		for _, board in byCategory.Motherboard do
			for _, cpu in byCategory.CPU do
				local view = Compatibility.emptyBuild()
				local priced: { Valuation.PricedPart } = {}
				local plan: Plan = { listings = {}, cost = 0, profit = 0, installs = 0 }
				local function install(listing: MarketListing): boolean
					local def = PartCatalog.get(listing.items[1].partId) :: PartDef
					if plan.cost + listing.price > budget or not Compatibility.canInstall(view, def) then
						return false
					end
					Compatibility.place(view, def)
					table.insert(priced, { def = def, condition = listing.condition })
					table.insert(plan.listings, listing)
					plan.cost += listing.price
					plan.installs += 1
					return true
				end
				local function installBest(category: string, onlyIfProfit: boolean?): boolean
					for _, listing in byCategory[category] do
						if onlyIfProfit and shownValue(listing) < listing.price then
							return false
						end
						if install(listing) then
							return true
						end
					end
					return false
				end
				local ok = install(case) and install(board) and install(cpu)
					and (Compatibility.coolingSatisfied(view) or installBest("Cooler"))
					and installBest("RAM")
				if ok then
					local hasCard = installBest("GPU", Compatibility.hasGraphics(view))
					ok = (hasCard or Compatibility.hasGraphics(view)) and installBest("Storage") and installBest("PSU")
				end
				if ok and Compatibility.canClosePanel(view) then
					plan.profit = Valuation.pcValue(priced, { finished = true }) - plan.cost
					if not best or plan.profit > best.profit then
						best = plan
					end
				end
			end
		end
	end
	return best
end

-- Goes for whichever earns more for the time it takes.
local function choosePc(feed: FeedFiller.Listings, budget: number): Plan?
	local junk, parts = chooseJunk(feed, budget), chooseParts(feed, budget)
	if junk and parts then
		return if junk.profit / handsOn(junk) > parts.profit / handsOn(parts) then junk else parts
	end
	return junk or parts
end

function EconomySim.run(seed: number, seconds: number, startCash: number?): Result
	local rng = Random.new(seed)
	local idCounter = 0
	local function newId(): string
		idCounter += 1
		return "E" .. idCounter
	end
	local t = PLAYER.Join
	local cash = startCash or Config.Economy.StartCash
	local xp = 0
	local feed: FeedFiller.Listings = {}
	local nextRefresh = Config.Market.RefreshSeconds
	local result: Result = { firstPurchase = 0, firstSale = 0, sales = {}, levelAt = {}, jobs = 0, cash = 0, partsReplaced = 0, givenUp = 0 }
	local pending: { Sale } = {}

	local function fill(initial: boolean)
		FeedFiller.fill(rng, feed, { now = 0, level = Progression.levelForXp(xp), newId = newId, initial = initial })
	end
	local function gainXp(amount: number)
		local before = Progression.levelForXp(xp)
		xp += amount
		for level = before + 1, Progression.levelForXp(xp) do
			result.levelAt[level] = t
		end
	end
	-- Moves time on: the feed refreshes and finished sales pay out.
	local function pass(dt: number)
		t += dt
		while nextRefresh <= t do
			nextRefresh += Config.Market.RefreshSeconds
			local ids = {}
			for id in feed do
				table.insert(ids, id)
			end
			table.sort(ids)
			for _ = 1, math.min(#ids, rng:NextInteger(Config.Market.RefreshMinCount, Config.Market.RefreshMaxCount)) do
				feed[table.remove(ids, rng:NextInteger(1, #ids)) :: string] = nil
			end
			fill(false)
		end
		for i = #pending, 1, -1 do
			local sale = pending[i]
			if sale.t <= t then
				table.remove(pending, i)
				cash += sale.price
				table.insert(result.sales, sale)
				if result.firstSale == 0 then
					result.firstSale = sale.t
				end
				gainXp(math.floor(sale.price * PLAYER.XpPerSaleDollar + 0.5))
			end
		end
	end
	local function nextSaleAt(): number
		local soonest = math.huge
		for _, sale in pending do
			soonest = math.min(soonest, sale.t)
		end
		return soonest
	end
	local function buy(listing: MarketListing)
		cash -= listing.price
		feed[listing.id] = nil
		if result.firstPurchase == 0 then
			result.firstPurchase = t
		end
		fill(false)
	end
	local function delivery(): number
		return rng:NextInteger(Config.Market.DeliveryMinSeconds, Config.Market.DeliveryMaxSeconds)
	end
	-- Waits for a sale, or does the side job when nothing is on its way.
	local function earnMore()
		local at = nextSaleAt()
		if at < math.huge then
			pass(math.max(1, at - t))
		else
			result.jobs += 1
			cash += PLAYER.NeighbourPay
			pass(PLAYER.NeighbourSeconds)
		end
	end

	-- Powers on, swaps faulty parts until it passes, then lists the PC.
	local function finishPc(parts: { Owned }, spent: number)
		pass(PLAYER.ClosePanel)
		gainXp(PLAYER.XpBuild)
		local waits = 0
		while true do
			local tested: { PostTest.TestedPart } = {}
			for _, part in parts do
				table.insert(tested, { def = part.def, faults = part.faults })
			end
			local plan = PostTest.plan(tested, rng:NextNumber())
			pass(plan.seconds + PLAYER.ReadResult)
			if plan.outcome == "Pass" then
				break
			end
			-- Diagnostics names one or two suspects; on average half are swapped
			-- before the right one, so charge a swap per suspect.
			local symptom = PostTest.symptom(plan.outcome) :: PostTest.Symptom
			for i, part in parts do
				if #part.faults > 0 and table.find(symptom.suspects, part.def.category) then
					local defs: { PartDef } = {}
					for j, other in parts do
						defs[j] = other.def
					end
					local replacement: MarketListing? = nil
					for _, listing in feed do
						local def = PartCatalog.get(listing.items[1].partId) :: PartDef
						defs[i] = def
						if listing.kind == "Part" and listing.category == part.def.category and listing.condition ~= "Broken"
							and works(defs)
							and (not replacement or listing.price < replacement.price or (listing.price == replacement.price and listing.id < replacement.id)) then
							replacement = listing
						end
					end
					if not replacement then
						waits += 1
						if waits > PLAYER.RepairWaits then
							local value = 0
							for _, spare in parts do
								value += Valuation.partValue(spare.def, spare.condition)
							end
							cash += math.floor(value * PLAYER.ScrapShare)
							result.givenUp += 1
							return
						end
						pass(PLAYER.RepairWaitSeconds)
						break
					end
					local bought = replacement :: MarketListing
					if bought.price > cash then
						earnMore()
						break
					end
					buy(bought)
					spent += bought.price
					result.partsReplaced += 1
					pass(PLAYER.WalkToPc + PLAYER.PickListing + delivery() + PLAYER.HandleBox + PLAYER.SwapPart * #symptom.suspects)
					parts[i] = tagged(PartCatalog.get(bought.items[1].partId) :: PartDef, bought.items[1])
					break
				end
			end
		end
		gainXp(PLAYER.XpPass)

		while #pending >= Config.Offers.ListingSlots do
			pass(math.max(1, nextSaleAt() - t))
		end
		pass(PLAYER.ListPc)
		gainXp(PLAYER.XpList)
		local priced: { Valuation.PricedPart } = {}
		local cpu: PartDef?, gpu: PartDef? = nil, nil
		local ram: { PartDef } = {}
		for _, part in parts do
			table.insert(priced, { def = part.def, condition = part.condition })
			if part.def.category == "CPU" then
				cpu = part.def
			elseif part.def.category == "GPU" then
				gpu = part.def
			elseif part.def.category == "RAM" then
				table.insert(ram, part.def)
			end
		end
		local score = Valuation.benchmarkScore(cpu, gpu, ram)
		local value = Valuation.pcValue(priced, { finished = true })
		-- Offers come in until one is good enough.
		local at = t
		while true do
			at += rng:NextInteger(Config.Offers.IntervalMin, Config.Offers.IntervalMax)
			local total, names = 0, {}
			for name, buyer in Config.Offers.BuyerTypes do
				if score >= (buyer.MinScore or 0) then
					total += buyer.Weight
					table.insert(names, name)
				end
			end
			table.sort(names)
			local roll = rng:NextNumber() * total
			local pick = names[#names]
			for _, name in names do
				roll -= Config.Offers.BuyerTypes[name].Weight
				if roll <= 0 then
					pick = name
					break
				end
			end
			local buyer = Config.Offers.BuyerTypes[pick]
			local share = buyer.OfferMin + rng:NextNumber() * (buyer.OfferMax - buyer.OfferMin)
			if not buyer.Scam and share >= PLAYER.MinOffer then
				at += PLAYER.AnswerOffer + rng:NextInteger(Config.Offers.PickupMin, Config.Offers.PickupMax)
				table.insert(pending, { t = at, price = math.floor(value * share + 0.5), cost = spent })
				return
			end
		end
	end

	fill(true)
	pass(PLAYER.WalkToPc)

	-- Tutorial (GDD 5.10, 6.4): a working junk PC whose RAM is loose in the box.
	do
		local junk: MarketListing
		repeat
			junk = ListingGenerator.generate(rng, { now = 0, level = 1, newId = newId, forceKind = "JunkPC" }) :: MarketListing
		until junk.kind == "JunkPC" and junk.missing == "RAM" and junk.price <= cash
		pass(PLAYER.PickListing)
		buy(junk)
		local parts: { Owned } = {}
		local board: PartDef? = nil
		for _, item in junk.items do
			local def = PartCatalog.get(item.partId) :: PartDef
			table.insert(parts, { def = def, condition = item.trueCondition, faults = {} })
			if def.category == "Motherboard" then
				board = def
			end
		end
		for _, def in PartCatalog.byCategory("RAM") do
			if def.tier == 1 and def.ramType == (board :: PartDef).ramType then
				table.insert(parts, { def = def, condition = "Fair", faults = {} })
				break
			end
		end
		pass(delivery() + PLAYER.HandleBox + PLAYER.InstallPart)
		gainXp(PLAYER.XpTutorial)
		finishPc(parts, junk.price)
	end

	while t < seconds do
		pass(PLAYER.WalkToPc)
		local plan = choosePc(feed, math.floor(cash * (1 - PLAYER.CashReserve)))
		if not plan then
			earnMore()
			continue
		end
		local parts: { Owned } = {}
		for _, listing in plan.listings do
			pass(PLAYER.PickListing)
			buy(listing)
			for _, item in listing.items do
				table.insert(parts, tagged(PartCatalog.get(item.partId) :: PartDef, item))
			end
		end
		pass(delivery())
		pass(#plan.listings * PLAYER.HandleBox + plan.installs * PLAYER.InstallPart)
		finishPc(parts, plan.cost)
	end
	result.cash = cash
	return result
end

local function median(values: { number }): number
	table.sort(values)
	return if #values == 0 then 0 else values[math.ceil(#values / 2)]
end

export type Summary = {
	firstPurchase: number,
	firstSale: number, -- median seconds
	firstSaleWithin5: number, -- share of players
	profitPerSale: number,
	salePrice: number,
	level3: number,
	level5: number,
	level6: number,
	sixSales: number,
	endCash: number,
	jobsPerPlayer: number,
	sales: number,
}

-- Medians over many players.
function EconomySim.summary(players: number, seconds: number, startCash: number?): Summary
	local purchases, firsts, profits, prices, l3, l5, l6, six, cash, counts = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
	local quick, jobs = 0, 0
	for seed = 1, players do
		local r = EconomySim.run(seed, seconds, startCash)
		table.insert(purchases, r.firstPurchase)
		table.insert(firsts, r.firstSale)
		quick += if r.firstSale <= 300 then 1 else 0
		jobs += r.jobs
		for i, sale in r.sales do
			table.insert(profits, sale.price - sale.cost)
			table.insert(prices, sale.price)
			if i == 6 then
				table.insert(six, sale.t)
			end
		end
		table.insert(l3, r.levelAt[3] or math.huge)
		table.insert(l5, r.levelAt[5] or math.huge)
		table.insert(l6, r.levelAt[6] or math.huge)
		table.insert(cash, r.cash)
		table.insert(counts, #r.sales)
		if seed % 10 == 0 then
			task.wait() -- long runs mustn't freeze the server
		end
	end
	return {
		firstPurchase = median(purchases),
		firstSale = median(firsts),
		firstSaleWithin5 = quick / players,
		profitPerSale = median(profits),
		salePrice = median(prices),
		level3 = median(l3),
		level5 = median(l5),
		level6 = median(l6),
		sixSales = median(six),
		endCash = median(cash),
		jobsPerPlayer = jobs / players,
		sales = median(counts),
	}
end

function EconomySim.report(players: number?, minutes: number?, startCash: number?): string
	local m = minutes or 40
	local s = EconomySim.summary(players or 60, m * 60, startCash)
	local function at(seconds: number): string
		return if seconds == math.huge then "not reached" else string.format("%d:%02d", seconds // 60, seconds % 60)
	end
	local text = table.concat({
		`start cash ${startCash or Config.Economy.StartCash}, {m} minutes`,
		`first purchase {at(s.firstPurchase)}`,
		`first sale {at(s.firstSale)} ({math.floor(s.firstSaleWithin5 * 100 + 0.5)}% within 5:00)`,
		`sale price ${s.salePrice}, profit ${s.profitPerSale}`,
		`level 3 {at(s.level3)}, level 5 {at(s.level5)}, level 6 {at(s.level6)}, sixth sale {at(s.sixSales)}`,
		`{s.sales} sales, cash ${s.endCash}, side jobs per player {string.format("%.2f", s.jobsPerPlayer)}`,
	}, "\n")
	print(text)
	return text
end

return EconomySim

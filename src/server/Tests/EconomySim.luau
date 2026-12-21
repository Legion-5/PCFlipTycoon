--!strict
-- Plays the bedroom economy as a typical new player and records the timeline.
-- It uses the real feed, catalog, building, Power On, selling and XP rules. PLAYER holds the assumptions about how fast a
-- person plays; everything else comes from Config.
--
-- One seed is one player. Print a summary (during Play, Server command bar):
--   require(game.ServerScriptService.Server.Tests.EconomySim).report()
--   require(game.ServerScriptService.Server.Tests.EconomySim).compare() -- styles and passes

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local PartCatalog = require(Shared.PartCatalog)
local Compatibility = require(Shared.Compatibility)
local PostTest = require(Shared.PostTest)
local Progression = require(Shared.Progression)
local Selling = require(Shared.Selling)
local Valuation = require(Shared.Valuation)

local Market = script.Parent.Parent.Market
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
	CashReserve = 0.1, -- keeps this share of their cash back
	RepairWaits = 8, -- looks this many times for a spare that fits, then gives up
	RepairWaitSeconds = 30,
	ScrapShare = 0.5, -- of the parts' value, when giving up on a PC
	NeighbourSeconds = 60, -- side job when stuck
	TidyCables = 12,
	CounterOffer = 8, -- type a counter, read the answer
}

-- How different people play. Typical is the one the targets are for.
export type Style = {
	pace: number, -- all hands-on time × this
	minOffer: number, -- accepts offers from this share of the estimate
	haggles: boolean, -- asks for the full price first
	tidies: boolean, -- ties the cables for the bonus
	random: boolean, -- buys any PC that fits together, not the best deal
	scamFall: number, -- chance to believe a scammer
}

EconomySim.Styles = table.freeze({
	Typical = { pace = 1, minOffer = 0.85, haggles = false, tidies = false, random = false, scamFall = 0 },
	Careful = { pace = 1.1, minOffer = 0.95, haggles = true, tidies = true, random = false, scamFall = 0 },
	Careless = { pace = 1.5, minOffer = 0.6, haggles = false, tidies = false, random = true, scamFall = 0.5 },
} :: { [string]: Style })

-- What the game passes do (Config.Monetisation), as factors. `slots` stands for
-- the Extra Listing Slot product planned with the garage (docs/UPDATES.md, U2).
export type Passes = { cash: number, delivery: number, offers: number, slots: number }

local M = Config.Monetisation
EconomySim.NoPasses = { cash = 1, delivery = 1, offers = 1, slots = 0 } :: Passes
EconomySim.AllPasses = { cash = M.SaleMultiplier, delivery = M.DeliveryFactor, offers = 1 + M.OfferBonus, slots = 0 } :: Passes
EconomySim.Passes = table.freeze({
	["2x Cash"] = { cash = M.SaleMultiplier, delivery = 1, offers = 1, slots = 0 },
	["Express Delivery"] = { cash = 1, delivery = M.DeliveryFactor, offers = 1, slots = 0 },
	["VIP Seller"] = { cash = 1, delivery = 1, offers = 1 + M.OfferBonus, slots = 0 },
	["+2 slots"] = { cash = 1, delivery = 1, offers = 1, slots = 2 },
} :: { [string]: Passes })

export type Options = { startCash: number?, style: string?, passes: Passes? }

local Rewards = Config.Progression.Rewards

export type Sale = { t: number, price: number, cost: number, tier: number, change: number, scam: boolean? }

export type Result = {
	firstPurchase: number,
	firstSale: number,
	sales: { Sale },
	levelAt: { [number]: number }, -- level -> seconds
	jobs: number, -- times the player needed the side job
	cash: number, -- at the end
	partsReplaced: number,
	givenUp: number, -- PCs stripped because no spare turned up
	scams: number,
	rating: number,
	longestDry: number, -- longest time between two sales, seconds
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
local function chooseJunk(feed: FeedFiller.Listings, budget: number, score: (Plan) -> number): Plan?
	local best: Plan? = nil
	local bestScore = -math.huge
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
			if listing.kind == "Part" and #listing.items == 1 and listing.category == junk.missing and listing.condition ~= "Broken"
				and junk.price + listing.price <= budget and Compatibility.canInstall(view, def) then
				local all = table.clone(priced)
				table.insert(all, { def = def, condition = listing.condition })
				local cost = junk.price + listing.price
				local profit = Valuation.pcValue(all, { finished = true }) - cost
				local plan: Plan = { listings = { junk, listing }, cost = cost, profit = profit, installs = 1 }
				local points = score(plan)
				if points > bestScore then
					best, bestScore = plan, points
				end
			end
		end
	end
	return best
end

-- The PC to build from parts: the best estimated profit they can afford.
local function chooseParts(feed: FeedFiller.Listings, budget: number, score: (Plan) -> number): Plan?
	local byCategory: { [string]: { MarketListing } } = {}
	for _, category in PartCatalog.Categories do
		byCategory[category] = {}
	end
	for _, listing in feed do
		if listing.kind == "Part" and #listing.items == 1 and listing.condition ~= "Broken" then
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
	local bestScore = -math.huge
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
					local points = score(plan)
					if points > bestScore then
						best, bestScore = plan, points
					end
				end
			end
		end
	end
	return best
end

-- Goes for whichever earns more for the time it takes.
local function choosePc(feed: FeedFiller.Listings, budget: number, score: (Plan) -> number): Plan?
	local junk, parts = chooseJunk(feed, budget, score), chooseParts(feed, budget, score)
	if junk and parts then
		return if junk.profit / handsOn(junk) > parts.profit / handsOn(parts) then junk else parts
	end
	return junk or parts
end

function EconomySim.run(seed: number, seconds: number, options: Options?): Result
	local setup: Options = options or {}
	local style = EconomySim.Styles[setup.style or "Typical"]
	local passes = setup.passes or EconomySim.NoPasses
	local slots = Config.Offers.ListingSlots + passes.slots
	local rng = Random.new(seed)
	local taste = Random.new(seed + 77777) -- separate, so a style doesn't change the feed's dice
	local function score(plan: Plan): number
		return if style.random then taste:NextNumber() else plan.profit
	end
	local rating = Config.Economy.StartRating
	local idCounter = 0
	local function newId(): string
		idCounter += 1
		return "E" .. idCounter
	end
	local t = PLAYER.Join
	local cash = setup.startCash or Config.Economy.StartCash
	local xp = 0
	local feed: FeedFiller.Listings = {}
	local nextRefresh = Config.Market.RefreshSeconds
	local result: Result = { firstPurchase = 0, firstSale = 0, sales = {}, levelAt = {}, jobs = 0, cash = 0, partsReplaced = 0, givenUp = 0, scams = 0, rating = 0, longestDry = 0 }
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
	-- Hands-on time, at this player's pace.
	local pass: (number) -> ()
	local function act(dt: number)
		pass(dt * style.pace)
	end
	-- Moves time on: the feed refreshes and finished sales pay out.
	pass = function(dt: number)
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
				rating = math.clamp(rating + sale.change, Config.Economy.RatingMin, Config.Economy.RatingMax)
				if sale.scam then
					result.scams += 1
					continue
				end
				cash += sale.price * passes.cash
				local last = result.sales[#result.sales]
				result.longestDry = math.max(result.longestDry, sale.t - (if last then last.t else 0))
				table.insert(result.sales, sale)
				if result.firstSale == 0 then
					result.firstSale = sale.t
				end
				gainXp(math.floor(sale.price * Rewards.SalePerDollar + 0.5))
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
		return rng:NextInteger(Config.Market.DeliveryMinSeconds, Config.Market.DeliveryMaxSeconds) * passes.delivery
	end
	-- Waits for a sale, or does the side job when nothing is on its way.
	local function earnMore()
		local at = nextSaleAt()
		if at < math.huge then
			pass(math.max(1, at - t))
		else
			result.jobs += 1
			cash += Config.Jobs.Pay
			gainXp(Rewards.SideJob)
			pass(math.max(PLAYER.NeighbourSeconds * style.pace, if result.jobs > 1 then Config.Jobs.CooldownSeconds else 0))
		end
	end

	-- Powers on, swaps faulty parts until it passes, then lists the PC.
	local function finishPc(parts: { Owned }, spent: number)
		if style.tidies then
			act(PLAYER.TidyCables)
		end
		act(PLAYER.ClosePanel)
		gainXp(Rewards.Build)
		local waits = 0
		while true do
			local tested: { PostTest.TestedPart } = {}
			for _, part in parts do
				table.insert(tested, { uid = tostring(#tested + 1), def = part.def, faults = part.faults })
			end
			local plan, blame = PostTest.plan(tested, rng:NextNumber())
			pass(plan.seconds)
			act(PLAYER.ReadResult)
			if plan.outcome == "Pass" then
				break
			end
			-- The test names the faulty part; swap that one.
			for i, part in parts do
				if tostring(i) == blame then
					local defs: { PartDef } = {}
					for j, other in parts do
						defs[j] = other.def
					end
					local replacement: MarketListing? = nil
					for _, listing in feed do
						local def = PartCatalog.get(listing.items[1].partId) :: PartDef
						defs[i] = def
						if listing.kind == "Part" and #listing.items == 1 and listing.category == part.def.category and listing.condition ~= "Broken"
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
					act(PLAYER.WalkToPc + PLAYER.PickListing)
					pass(delivery())
					act(PLAYER.HandleBox + PLAYER.SwapPart)
					parts[i] = tagged(PartCatalog.get(bought.items[1].partId) :: PartDef, bought.items[1])
					break
				end
			end
		end
		gainXp(Rewards.TestPass)

		while #pending >= slots do
			pass(math.max(1, nextSaleAt() - t))
		end
		act(PLAYER.ListPc)
		gainXp(Rewards.ListPc)
		local priced: { Valuation.PricedPart } = {}
		local cpu: PartDef?, gpu: PartDef? = nil, nil
		local ram: { PartDef } = {}
		local tier = 1
		for _, part in parts do
			table.insert(priced, { def = part.def, condition = part.condition })
			tier = math.max(tier, part.def.tier)
			if part.def.category == "CPU" then
				cpu = part.def
			elseif part.def.category == "GPU" then
				gpu = part.def
			elseif part.def.category == "RAM" then
				table.insert(ram, part.def)
			end
		end
		local goods: Selling.Goods = {
			id = newId(),
			parts = priced,
			isPc = true,
			quality = if style.tidies then { cableManaged = true } else nil,
			passed = true,
			declaredFaulty = false,
			hasFault = false,
			score = Valuation.benchmarkScore(cpu, gpu, ram),
		}
		-- Listed at market price. Offers come in until one is good enough.
		local estimate = Selling.estimate(goods)
		local at = t
		while true do
			-- The first sale is the tutorial's: one quick, fair buyer.
			local tutorial = #result.sales == 0 and #pending == 0
			at += if tutorial and at == t then Config.Tutorial.FirstOfferSeconds else Selling.offerInterval(rng, estimate, estimate, rating)
			local buyerType = if tutorial then Config.Tutorial.Buyer else Selling.rollBuyer(rng, goods.score, #result.sales >= Config.Offers.ScamMinSales)
			local deal = Selling.open(rng, buyerType, Selling.value(goods) * passes.offers, estimate, estimate)
			local answered = at + PLAYER.AnswerOffer * style.pace
			local handover = Selling.pickupSeconds(1)
			if deal.scam then
				if taste:NextNumber() < style.scamFall then
					table.insert(pending, { t = answered + handover, price = 0, cost = spent, tier = tier, change = Config.Offers.RatingScammed, scam = true })
					return
				end
				continue
			end
			local price = deal.price
			-- Ask for the full price until they agree, hold firm or leave.
			local left = false
			if style.haggles and not tutorial and price < estimate then
				for _ = 1, 4 do
					local answer = Selling.counter(rng, deal, estimate)
					answered += PLAYER.CounterOffer * style.pace
					deal.patience, deal.price = answer.patience, answer.price
					price = answer.price
					if answer.kind == "WalkedAway" then
						left = true
						break
					elseif answer.kind ~= "CounterBack" then
						break
					end
				end
			end
			if not left and price >= estimate * style.minOffer then
				table.insert(pending, { t = answered + handover, price = price, cost = spent, tier = tier, change = Selling.ratingChange(goods, buyerType) })
				return
			end
		end
	end

	fill(true)
	act(PLAYER.WalkToPc)

	-- The tutorial (Config.Tutorial): a working junk PC with its RAM in the box.
	do
		local T = Config.Tutorial
		act(PLAYER.PickListing)
		cash -= T.Price
		result.firstPurchase = t
		local parts: { Owned } = {}
		local ids = table.clone(T.Parts) :: { string }
		table.insert(ids, T.LoosePart)
		for _, id in ids do
			table.insert(parts, { def = PartCatalog.get(id) :: PartDef, condition = T.Condition :: Types.Condition, faults = {} })
		end
		pass(T.DeliverySeconds)
		act(PLAYER.HandleBox + PLAYER.InstallPart)
		gainXp(#T.Steps * Rewards.TutorialStep)
		finishPc(parts, T.Price)
	end

	while t < seconds do
		act(PLAYER.WalkToPc)
		local plan = choosePc(feed, math.floor(cash * (1 - PLAYER.CashReserve)), score)
		if not plan then
			earnMore()
			continue
		end
		local parts: { Owned } = {}
		for _, listing in plan.listings do
			act(PLAYER.PickListing)
			buy(listing)
			for _, item in listing.items do
				table.insert(parts, tagged(PartCatalog.get(item.partId) :: PartDef, item))
			end
		end
		pass(delivery())
		act(#plan.listings * PLAYER.HandleBox + plan.installs * PLAYER.InstallPart)
		finishPc(parts, plan.cost)
	end
	result.cash = cash
	result.rating = rating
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
	levels: { number }, -- median seconds to reach each level, 1..12
	sevenSales: number, -- the garage needs level 6 and seven sales (GDD 10)
	endCash: number,
	jobsPerPlayer: number,
	mostJobs: number, -- the unluckiest player
	sales: number,
	scams: number, -- per player
	rating: number,
	longestDry: number, -- median of each player's longest wait for a sale
	-- Per quarter of an hour: median takings, sale price and best part tier.
	revenue: { number },
	prices: { number },
	tiers: { number },
}

local QUARTER = 900
local LEVELS = 12

-- Medians over many players.
function EconomySim.summary(players: number, seconds: number, options: Options?): Summary
	local values: { [string]: { number } } = {}
	local function note(key: string, value: number)
		values[key] = values[key] or {}
		table.insert(values[key], value)
	end
	local quick, jobs, mostJobs, scams = 0, 0, 0, 0
	local quarters = math.ceil(seconds / QUARTER)
	for seed = 1, players do
		local r = EconomySim.run(seed, seconds, options)
		note("purchase", r.firstPurchase)
		note("first", r.firstSale)
		quick += if r.firstSale <= 300 then 1 else 0
		jobs += r.jobs
		mostJobs = math.max(mostJobs, r.jobs)
		scams += r.scams
		local revenue: { number } = table.create(quarters, 0)
		for i, sale in r.sales do
			note("profit", sale.price - sale.cost)
			note("price", sale.price)
			if i == 7 then
				note("seven", sale.t)
			end
			local q = math.floor(sale.t / QUARTER) + 1
			if q <= quarters then
				revenue[q] += sale.price
				note("price" .. q, sale.price)
				note("tier" .. q, sale.tier)
			end
		end
		for q, amount in revenue do
			note("revenue" .. q, amount)
		end
		for level = 2, LEVELS do
			note("level" .. level, r.levelAt[level] or math.huge)
		end
		note("cash", r.cash)
		note("count", #r.sales)
		note("rating", r.rating)
		note("dry", r.longestDry)
		if seed % 5 == 0 then
			task.wait() -- long runs mustn't freeze the server
		end
	end
	local function of(key: string): number
		return median(values[key] or {})
	end
	local levels, revenue, prices, tiers = { 0 }, {}, {}, {}
	for level = 2, LEVELS do
		levels[level] = of("level" .. level)
	end
	for q = 1, quarters do
		revenue[q], prices[q], tiers[q] = of("revenue" .. q), of("price" .. q), of("tier" .. q)
	end
	return {
		firstPurchase = of("purchase"),
		firstSale = of("first"),
		firstSaleWithin5 = quick / players,
		profitPerSale = of("profit"),
		salePrice = of("price"),
		levels = levels,
		sevenSales = of("seven"),
		endCash = of("cash"),
		jobsPerPlayer = jobs / players,
		mostJobs = mostJobs,
		sales = of("count"),
		scams = scams / players,
		rating = of("rating"),
		longestDry = of("dry"),
		revenue = revenue,
		prices = prices,
		tiers = tiers,
	}
end

local function clock(seconds: number): string
	return if seconds == math.huge then "-" else string.format("%d:%02d", seconds // 60, seconds % 60)
end

function EconomySim.report(players: number?, minutes: number?, options: Options?): string
	local m = minutes or 40
	local s = EconomySim.summary(players or 60, m * 60, options)
	local levels = {}
	for level = 2, LEVELS do
		table.insert(levels, `L{level} {clock(s.levels[level])}`)
	end
	local quarters = {}
	for q, revenue in s.revenue do
		table.insert(quarters, `{q * 15}m: ${revenue} (${s.prices[q]} each, tier {s.tiers[q]})`)
	end
	local text = table.concat({
		`{if options and options.style then options.style else "Typical"}, {m} minutes`,
		`first purchase {clock(s.firstPurchase)}, first sale {clock(s.firstSale)} ({math.floor(s.firstSaleWithin5 * 100 + 0.5)}% within 5:00)`,
		`levels {table.concat(levels, ", ")}`,
		`seventh sale {clock(s.sevenSales)}, {s.sales} sales at ${s.salePrice}, profit ${s.profitPerSale}, longest wait for a sale {clock(s.longestDry)}`,
		`takings per 15 min: {table.concat(quarters, " · ")}`,
		`cash ${s.endCash}, rating {string.format("%.1f", s.rating)}, scammed {string.format("%.1f", s.scams)}×, side jobs {string.format("%.2f", s.jobsPerPlayer)} (most {s.mostJobs})`,
	}, "\n")
	print(text)
	return text
end

-- Every play style, then every pass, side by side.
function EconomySim.compare(players: number?, minutes: number?): string
	local out = {}
	for _, style in { "Careful", "Typical", "Careless" } do
		table.insert(out, EconomySim.report(players, minutes, { style = style }))
	end
	for name, passes in EconomySim.Passes do
		table.insert(out, `[{name}] ` .. EconomySim.report(players, minutes, { passes = passes }))
	end
	table.insert(out, "[all passes] " .. EconomySim.report(players, minutes, { passes = EconomySim.AllPasses }))
	return table.concat(out, "\n\n")
end

return EconomySim

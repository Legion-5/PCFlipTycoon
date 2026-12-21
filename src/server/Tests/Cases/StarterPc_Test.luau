--!strict
-- Softlock guard: a level 1 player with the starting cash must always be able
-- to buy and build a complete PC that boots. Uses the real feed code, catalog,
-- building rules and Power On rules, with its own search for the PC, so it
-- fails if level gates, prices, the catalog or the feed ever make it impossible.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local PartCatalog = require(Shared.PartCatalog)
local Compatibility = require(Shared.Compatibility)
local PostTest = require(Shared.PostTest)
local FeedFiller = require(script.Parent.Parent.Parent.Market.FeedFiller)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

type MarketListing = Types.MarketListing
type Plan = { listings: { MarketListing }, cost: number }

local FEEDS = 150
local CASH = Config.Economy.StartCash

local idCounter = 0
local function newId(): string
	idCounter += 1
	return "S" .. idCounter
end

local function fill(rng: Random, listings: FeedFiller.Listings, level: number, initial: boolean)
	FeedFiller.fill(rng, listings, { now = 1000, level = level, newId = newId, initial = initial })
end

local function defOf(listing: MarketListing): Types.PartDef
	return PartCatalog.get(listing.items[1].partId) :: Types.PartDef
end

-- The cheapest PC that can be built from these single-part listings and that
-- passes Power On. `owned` parts cost nothing. nil if there isn't one.
local function cheapestPc(listings: FeedFiller.Listings, owned: { [string]: boolean }?): Plan?
	local byCategory: { [string]: { MarketListing } } = {}
	for _, category in PartCatalog.Categories do
		byCategory[category] = {}
	end
	local function price(listing: MarketListing): number
		return if owned and owned[listing.id] then 0 else listing.price
	end
	for _, listing in listings do
		if listing.kind == "Part" and #listing.items == 1 and #listing.items[1].faults == 0 then
			table.insert(byCategory[listing.category], listing)
		end
	end
	for _, list in byCategory do
		table.sort(list, function(a: MarketListing, b: MarketListing): boolean
			return price(a) < price(b)
		end)
	end

	local best: Plan? = nil
	for _, case in byCategory.Case do
		for _, board in byCategory.Motherboard do
			for _, cpu in byCategory.CPU do
				local view = Compatibility.emptyBuild()
				local plan: Plan = { listings = {}, cost = 0 }
				local parts: { PostTest.TestedPart } = {}
				local function install(listing: MarketListing): boolean
					local def = defOf(listing)
					if not Compatibility.canInstall(view, def) then
						return false
					end
					Compatibility.place(view, def)
					table.insert(plan.listings, listing)
					table.insert(parts, { uid = listing.id, def = def, faults = listing.items[1].faults })
					plan.cost += price(listing)
					return true
				end
				local function installCheapest(category: string): boolean
					for _, listing in byCategory[category] do
						if install(listing) then
							return true
						end
					end
					return false
				end
				local built = install(case) and install(board) and install(cpu)
					and (Compatibility.coolingSatisfied(view) or installCheapest("Cooler"))
					and installCheapest("RAM")
					and (Compatibility.hasGraphics(view) or installCheapest("GPU"))
					and installCheapest("Storage")
					and installCheapest("PSU")
				if built and Compatibility.canClosePanel(view) and PostTest.plan(parts, 0).outcome == "Pass"
					and (not best or plan.cost < best.cost) then
					best = plan
				end
			end
		end
	end
	return best
end

return function(t: RunUnitTest.Context)
	local expect = t.expect
	t.test("new tiers fill the shop, and there's always a junk PC", function()
		local rng = Random.new(211)
		for tier, level in { 1, 3, 6, 9 } do
			local parts, top = 0, 0
			for _ = 1, 12 do
				local market: FeedFiller.Listings = {}
				fill(rng, market, level, true)
				local junk = 0
				for _, listing in market do
					if listing.kind == "JunkPC" then
						junk += 1
					else
						parts += 1
						top += if defOf(listing).tier == tier then 1 else 0
					end
				end
				expect.truthy(junk >= 1)
			end
			if top / parts < 0.18 then
				error(`level {level}: only {math.floor(top / parts * 100)}% of the parts are tier {tier}`)
			end
		end
	end)

	t.test("single sticks and packs restock across unlocked generations", function()
		local rng = Random.new(109)
		for _, level in { 1, 9 } do
			local market: FeedFiller.Listings = {}
			for _ = 1, 3 do
				fill(rng, market, level, true)
				local seen: { [string]: boolean } = {}
				for id, listing in market do
					if listing.kind ~= "Part" then continue end
					local def = defOf(listing)
					expect.truthy(PartCatalog.isUnlocked(def, level))
					if #listing.items > 1 then
						expect.equal(#listing.items, Config.Market.BulkQuantity)
						expect.equal(listing.items[1].partId, listing.items[2].partId)
						expect.falsy(listing.items[1].faults == listing.items[2].faults)
						seen[def.category] = true
					end
					if def.ramType and def.category == "RAM" then
						seen[def.ramType .. tostring(#listing.items)] = true
						market[id] = nil
					end
				end
				expect.truthy(seen.Storage)
				expect.truthy(seen.DDR21 and seen.DDR22 and seen.DDR31 and seen.DDR32)
				expect.equal(seen.DDR41 == true, level == 9)
			end
		end
	end)


	t.test("every part category can be bought at level 1", function()
		for _, category in PartCatalog.Categories do
			local open = false
			for _, def in PartCatalog.byCategory(category) do
				open = open or PartCatalog.isUnlocked(def, 1)
			end
			if not open then
				error(`{category} is locked at level 1`)
			end
		end
	end)

	t.test("a new player can always afford a PC that boots", function()
		for seed = 1, FEEDS do
			local listings: FeedFiller.Listings = {}
			fill(Random.new(seed), listings, 1, true)
			local plan = cheapestPc(listings)
			if not plan then
				error(`feed {seed}: no complete PC for sale`)
			end
			if (plan :: Plan).cost > CASH then
				error(`feed {seed}: cheapest PC costs ${(plan :: Plan).cost}, player has ${CASH}`)
			end
			for _, listing in (plan :: Plan).listings do
				expect.truthy(PartCatalog.isUnlocked(defOf(listing), 1))
			end
		end
	end)

	-- Buys one part at a time while the feed refreshes in between.
	t.test("the PC stays affordable while the feed changes", function()
		for seed = 1, 40 do
			local rng = Random.new(seed)
			local market: FeedFiller.Listings = {}
			fill(rng, market, 1, true)
			local owned: { [string]: boolean } = {}
			local bag: FeedFiller.Listings = {}
			local cash = CASH
			local done = false
			for _ = 1, 20 do
				local all = table.clone(market)
				for id, listing in bag do
					all[id] = listing
				end
				local plan = cheapestPc(all, owned)
				if not plan or plan.cost > cash then
					error(`feed {seed}: stuck with ${cash}`)
				end
				local nextBuy: MarketListing? = nil
				for _, listing in (plan :: Plan).listings do
					if not owned[listing.id] then
						nextBuy = listing
						break
					end
				end
				if not nextBuy then
					done = true
					break
				end
				local bought = nextBuy :: MarketListing
				cash -= bought.price
				owned[bought.id] = true
				bag[bought.id] = bought
				market[bought.id] = nil
				-- A refresh: some listings go, new ones come.
				local ids = {}
				for id in market do
					table.insert(ids, id)
				end
				table.sort(ids)
				for _ = 1, Config.Market.RefreshMaxCount do
					local id = table.remove(ids, rng:NextInteger(1, #ids)) :: string
					market[id] = nil
				end
				fill(rng, market, 1, false)
			end
			expect.truthy(done)
			expect.truthy(cash >= 0)
		end
	end)

	-- A listing a new player can rely on: tier 1, works, fairly priced.
	local function dependable(listing: MarketListing): boolean
		if listing.kind ~= "Part" then
			return false
		end
		local def = defOf(listing)
		return #listing.items == 1 and def.tier == 1 and #listing.items[1].faults == 0 and listing.price <= FeedFiller.starterMaxPrice(def)
	end
	local function stock(listings: FeedFiller.Listings): { [string]: { string } }
		local out: { [string]: { string } } = {}
		for _, category in PartCatalog.Categories do
			out[category] = {}
		end
		for id, listing in listings do
			if dependable(listing) then
				table.insert(out[listing.category], id)
			end
		end
		return out
	end

	t.test("every category always has a working tier 1 listing", function()
		for _, level in { 1, 3, 6, 9 } do
			for seed = 1, 40 do
				local listings: FeedFiller.Listings = {}
				fill(Random.new(seed), listings, level, true)
				for category, ids in stock(listings) do
					if #ids == 0 then
						error(`level {level}, feed {seed}: no {category} in stock`)
					end
				end
			end
		end
	end)

	t.test("sold out categories are restocked by the next fill", function()
		for seed = 1, 20 do
			local rng = Random.new(seed)
			local listings: FeedFiller.Listings = {}
			fill(rng, listings, 1, true)
			for _, category in PartCatalog.Categories do
				for _, id in stock(listings)[category] do
					listings[id] = nil
				end
				expect.equal(#stock(listings)[category], 0)
				fill(rng, listings, 1, false)
				expect.truthy(#stock(listings)[category] > 0)
			end
		end
	end)

	t.test("a graphics card for sale fits the starter PC", function()
		for seed = 1, 40 do
			local listings: FeedFiller.Listings = {}
			fill(Random.new(seed), listings, 1, true)
			local view = Compatibility.emptyBuild()
			for _, listing in (cheapestPc(listings) :: Plan).listings do
				Compatibility.place(view, defOf(listing))
			end
			view.gpu = nil
			local fits = false
			for _, id in stock(listings).GPU do
				fits = fits or (Compatibility.canInstall(view, defOf(listings[id])))
			end
			expect.truthy(fits)
		end
	end)

	t.test("the guarantee holds at higher levels too", function()
		for _, level in { 3, 6, 9 } do
			for seed = 1, 20 do
				local listings: FeedFiller.Listings = {}
				fill(Random.new(seed), listings, level, true)
				local plan = cheapestPc(listings)
				expect.truthy(plan ~= nil and (plan :: Plan).cost <= CASH)
			end
		end
	end)

	-- Proves the search above can fail: this is the softlock that shipped.
	t.test("a feed without cases is caught", function()
		local listings: FeedFiller.Listings = {}
		fill(Random.new(1), listings, 1, true)
		for id, listing in listings do
			if listing.category == "Case" then
				listings[id] = nil
			end
		end
		expect.equal(cheapestPc(listings), nil)
	end)

	t.test("the feed stays close to its size", function()
		for seed = 1, 40 do
			local rng = Random.new(seed)
			local listings: FeedFiller.Listings = {}
			fill(rng, listings, 1, true)
			local n = FeedFiller.count(listings)
			expect.truthy(n >= Config.Market.FeedSize and n <= Config.Market.FeedSize + #PartCatalog.Categories)
			expect.equal(#FeedFiller.fill(rng, listings, { now = 1000, level = 1, newId = newId, initial = false }), 0)
		end
	end)
end

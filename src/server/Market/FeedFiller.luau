--!strict
-- Keeps a KerbSide feed stocked (GDD 5.2). Pure like ListingGenerator: it works
-- on a plain table of listings and the Random passed in, so tests run exactly
-- what MarketService runs.
--
-- Listings are random, so on luck alone a feed can lack a case or the right
-- RAM. Every fill therefore makes sure one complete, working, fairly priced
-- tier 1 PC can be bought from the feed, and that every part category has a
-- working tier 1 listing (no softlock: GDD 5.1, 5.2). MarketService fills right
-- after a purchase, a takeover or a refresh, so sold stock is back at once.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local PartCatalog = require(Shared.PartCatalog)
local Compatibility = require(Shared.Compatibility)

local ListingGenerator = require(script.Parent.ListingGenerator)

type MarketListing = Types.MarketListing
type PartDef = Types.PartDef

local Market = Config.Market

local FeedFiller = {}

export type Listings = { [string]: MarketListing }

export type Options = {
	now: number,
	level: number,
	newId: () -> string,
	initial: boolean, -- a fresh feed: listings look like they were posted a while ago
}

-- What the smallest PC needs, in build order. The starter CPU brings its own
-- cooler and graphics.
local STARTER_STEPS: { Types.Category } = { "Case", "Motherboard", "CPU", "RAM", "Storage", "PSU" }

function FeedFiller.count(listings: Listings): number
	local n = 0
	for _ in listings do
		n += 1
	end
	return n
end

local function cheapCount(listings: Listings): number
	local n = 0
	for _, listing in listings do
		if listing.price <= Market.CheapPrice then
			n += 1
		end
	end
	return n
end

-- Could this part be the next one in a starter PC?
local function suits(view: Compatibility.BuildView, def: PartDef): boolean
	if def.tier ~= 1 or not Compatibility.canInstall(view, def) then
		return false
	end
	return def.category ~= "CPU" or (def.includesCooler == true and def.builtInGraphics == true)
end

-- The most a listing may ask to count towards the starter PC.
function FeedFiller.starterMaxPrice(def: PartDef): number
	return math.max(1, math.floor(def.baseValue * Market.StarterMaxPriceFactor))
end

-- Works, and is priced fairly.
local function reliable(listing: MarketListing, def: PartDef): boolean
	local item = listing.items[1]
	return #item.faults == 0 and item.trueCondition ~= "Broken" and listing.price <= FeedFiller.starterMaxPrice(def)
end

-- The parts nobody is selling for the starter PC that's closest to complete:
-- tries every tier 1 PC in the catalog and keeps the one with the fewest gaps.
local function starterGaps(rng: Random, listings: Listings): { PartDef }
	local listed: { [string]: boolean } = {}
	for _, listing in listings do
		if listing.kind == "Part" then
			local def = PartCatalog.get(listing.items[1].partId)
			if def and reliable(listing, def) then
				listed[def.id] = true
			end
		end
	end

	local best: { PartDef }? = nil
	local function search(step: number, view: Compatibility.BuildView, gaps: { PartDef })
		if best and #gaps >= #best then
			return
		end
		local category = STARTER_STEPS[step]
		if not category then
			best = gaps
			return
		end
		local fits = {}
		for _, def in PartCatalog.byCategory(category) do
			if suits(view, def) then
				table.insert(fits, def)
			end
		end
		rng:Shuffle(fits) -- so equal choices vary
		for _, def in fits do
			local nextView = table.clone(view)
			nextView.ram = table.clone(view.ram)
			nextView.storage = table.clone(view.storage)
			Compatibility.place(nextView, def)
			local nextGaps = gaps
			if not listed[def.id] then
				nextGaps = table.clone(gaps)
				table.insert(nextGaps, def)
			end
			search(step + 1, nextView, nextGaps)
		end
	end
	search(1, Compatibility.emptyBuild(), {})
	return assert(best, "[FeedFiller] the catalog has no complete tier 1 PC")
end

-- Tops the feed up: first whatever the starter PC lacks, then any category
-- without a working tier 1 part, then enough cheap listings, then random ones up
-- to FeedSize. The guaranteed parts may push the
-- feed a little over FeedSize; it shrinks back at the next refresh. Returns
-- the listings it added.
function FeedFiller.fill(rng: Random, listings: Listings, options: Options): { MarketListing }
	local added: { MarketListing } = {}
	local function insert(listing: MarketListing?)
		if listing then
			listings[listing.id] = listing
			table.insert(added, listing)
		end
	end
	local function listingOptions(): ListingGenerator.Options
		return {
			now = options.now,
			level = options.level,
			newId = options.newId,
			postedAt = if options.initial then options.now - rng:NextInteger(0, Market.InitialMaxAgeSeconds) else options.now,
		}
	end

	for _, def in starterGaps(rng, listings) do
		insert(ListingGenerator.generateStarter(rng, def, listingOptions(), FeedFiller.starterMaxPrice(def)))
	end

	local stocked: { [string]: boolean } = {}
	for _, listing in listings do
		local def = PartCatalog.get(listing.items[1].partId)
		if listing.kind == "Part" and def and def.tier == 1 and reliable(listing, def) then
			stocked[def.category] = true
		end
	end
	for _, category in PartCatalog.Categories do
		if not stocked[category] then
			local tier1 = {}
			for _, def in PartCatalog.byCategory(category) do
				if def.tier == 1 then
					table.insert(tier1, def)
				end
			end
			local def = tier1[rng:NextInteger(1, #tier1)]
			insert(ListingGenerator.generateStarter(rng, def, listingOptions(), FeedFiller.starterMaxPrice(def)))
		end
	end

	local missingCheap = math.max(0, Market.MinCheapListings - cheapCount(listings))
	for _ = 1, math.min(missingCheap, Market.FeedSize - FeedFiller.count(listings)) do
		insert(ListingGenerator.generateCheap(rng, listingOptions()))
	end
	local guard = 0
	while FeedFiller.count(listings) < Market.FeedSize and guard < Market.FeedSize * 2 do
		guard += 1
		insert(ListingGenerator.generate(rng, listingOptions()))
	end
	return added
end

return FeedFiller

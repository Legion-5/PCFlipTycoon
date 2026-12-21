--!strict
-- Rolls KerbSide listings (GDD 5.2, 6.4). Pure: all randomness comes from the
-- Random object passed in, so tests can use a fixed seed. Every tunable is in
-- Config.Market.
--
-- A listing's shown condition may be one step better than the truth (more
-- likely from low-rated sellers), and parts can carry hidden faults. Neither
-- leaves the server: MarketService sends ListingViews only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local PartCatalog = require(Shared.PartCatalog)
local Valuation = require(Shared.Valuation)
local Compatibility = require(Shared.Compatibility)

type PartDef = Types.PartDef
type Condition = Types.Condition
type ListedPart = Types.ListedPart
type MarketListing = Types.MarketListing

local Market = Config.Market

local ListingGenerator = {}

-- Worst to best.
ListingGenerator.ConditionOrder = table.freeze({ "Broken", "Poor", "Fair", "Good", "Mint" } :: { Condition })
local conditionIndex: { [string]: number } = {}
for i, c in ListingGenerator.ConditionOrder do
	conditionIndex[c] = i
end

export type Options = {
	now: number,
	level: number,
	newId: () -> string,
	postedAt: number?, -- defaults to now
	forceKind: Types.ListingKind?,
	maxPrice: number?, -- only used by generateCheap
}

-- Weighted pick from a { [key]: weight } map. Keys are sorted first so the
-- same seed always gives the same result.
local function pickWeighted<K>(rng: Random, weights: { [K]: number }): K?
	local keys = {}
	local total = 0
	for key, weight in weights do
		if weight > 0 then
			table.insert(keys, key)
			total += weight
		end
	end
	if total <= 0 then
		return nil
	end
	table.sort(keys, function(a: any, b: any): boolean
		return tostring(a) < tostring(b)
	end)
	local roll = rng:NextNumber() * total
	for _, key in keys do
		roll -= weights[key]
		if roll <= 0 then
			return key
		end
	end
	return keys[#keys]
end

local function pickFromList<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

function ListingGenerator.stepCondition(condition: Condition, steps: number): Condition
	local i = math.clamp(conditionIndex[condition] + steps, 1, #ListingGenerator.ConditionOrder)
	return ListingGenerator.ConditionOrder[i]
end

function ListingGenerator.misleadChance(sellerRating: number): number
	return Market.MisleadFactor * (1 - sellerRating / 5)
end

function ListingGenerator.faultChance(sellerRating: number): number
	local t = math.clamp((5 - sellerRating) / 4, 0, 1)
	return Market.FaultChanceAt5Stars + (Market.FaultChanceAt1Star - Market.FaultChanceAt5Stars) * t
end

-- Apply the better of the promised and actual grades, even inside junk PCs.
function ListingGenerator.risk(rating: number, shown: Condition, actual: Condition): number
	if shown == "Mint" or actual == "Mint" then
		return 0
	elseif shown == "Good" or actual == "Good" then
		return Market.GoodFaultMin + (Market.GoodFaultMax - Market.GoodFaultMin) * math.clamp((5 - rating) / 4, 0, 1)
	end
	return ListingGenerator.faultChance(rating)
end

local function rollSellerRating(rng: Random): number
	local weights: { [number]: number } = {}
	for _, row in Market.SellerRatings do
		weights[row.Rating] = row.Weight
	end
	return pickWeighted(rng, weights) or 3
end

local function rollFaults(rng: Random, def: PartDef, trueCondition: Condition, chance: number): { Types.Fault }
	local options = Market.FaultsByCategory[def.category]
	if not options or #options == 0 then
		return {}
	end
	local faulty = rng:NextNumber() < chance or (Market.BrokenAlwaysFaulty and trueCondition == "Broken")
	if not faulty then
		return {}
	end
	return { pickFromList(rng, options) :: Types.Fault }
end

local function priceFactor(rng: Random): number
	local weights: { [number]: number } = {}
	for i, band in Market.PriceBands do
		weights[i] = band.Weight
	end
	local index = pickWeighted(rng, weights) or 2
	local band = Market.PriceBands[index]
	return band.Min + rng:NextNumber() * (band.Max - band.Min)
end

local function finishPricing(rng: Random, listing: MarketListing, now: number)
	local ratio = listing.price / math.max(1, listing.marketValue)
	if ratio < Market.GoodDealRatio and listing.sellerRating >= Market.GoodDealMinSellerRating then
		listing.takeAt = now + rng:NextInteger(Market.GoodDealTtlMin, Market.GoodDealTtlMax)
	end
end

-- Single parts ----------------------------------------------------------------

local function unlockedParts(level: number): { [string]: { PartDef } }
	local out: { [string]: { PartDef } } = {}
	for _, def in PartCatalog.all() do
		if PartCatalog.isUnlocked(def, level) then
			local list = out[def.category]
			if not list then
				list = {}
				out[def.category] = list
			end
			table.insert(list, def)
		end
	end
	return out
end

local function pickPart(rng: Random, level: number): PartDef?
	local byCategory = unlockedParts(level)
	local categoryWeights: { [string]: number } = {}
	for category, weight in Market.CategoryWeights do
		if byCategory[category] then
			categoryWeights[category] = weight
		end
	end
	local category = pickWeighted(rng, categoryWeights)
	if not category then
		return nil
	end
	-- First the tier, by how far the player is, then the part, by rarity.
	local byTier: { [number]: { PartDef } } = {}
	local best = 1
	for _, def in byCategory[category] do
		byTier[def.tier] = byTier[def.tier] or {}
		table.insert(byTier[def.tier], def)
		best = math.max(best, def.tier)
	end
	local tierWeights: { [number]: number } = {}
	for tier in byTier do
		tierWeights[tier] = Market.TierWeights[best][tier]
	end
	local tier = pickWeighted(rng, tierWeights)
	if not tier then
		return nil
	end
	local partWeights: { [number]: number } = {}
	for i, def in byTier[tier] do
		partWeights[i] = Config.Catalog.RarityWeights[def.rarity] or 1
	end
	local index = pickWeighted(rng, partWeights)
	return if index then byTier[tier][index] else nil
end

-- A listing for `forced`, or for a random unlocked part.
local function generatePart(rng: Random, options: Options, forced: PartDef?): MarketListing?
	local def = forced or pickPart(rng, options.level)
	if not def then
		return nil
	end
	local sellerRating = rollSellerRating(rng)
	local trueCondition = pickWeighted(rng, Market.ConditionWeights) :: Condition
	local shown = trueCondition
	if trueCondition ~= "Mint" and trueCondition ~= "Good" and rng:NextNumber() < ListingGenerator.misleadChance(sellerRating) then
		shown = ListingGenerator.stepCondition(trueCondition, 1)
	end
	local faults = rollFaults(rng, def, trueCondition, ListingGenerator.risk(sellerRating, shown, trueCondition))
	local marketValue = Valuation.partValue(def, shown)
	local price = math.max(1, math.floor(marketValue * priceFactor(rng) + 0.5))
	local listing: MarketListing = {
		id = options.newId(),
		kind = "Part",
		category = def.category,
		title = PartCatalog.displayName(def),
		items = { { partId = def.id, condition = shown, trueCondition = trueCondition, faults = faults } },
		missing = nil,
		condition = shown,
		price = price,
		marketValue = marketValue,
		sellerName = pickFromList(rng, Market.SellerNames),
		sellerRating = sellerRating,
		blurb = pickFromList(rng, Market.Blurbs[shown]),
		postedAt = options.postedAt or options.now,
		takeAt = nil,
	}
	finishPricing(rng, listing, options.now)
	return listing
end

-- One price and one box, with an independent fault roll per unit.
function ListingGenerator.pack(rng: Random, def: PartDef, options: Options): MarketListing
	local listing = generatePart(rng, options, def) :: MarketListing
	local first = listing.items[1]
	local chance = ListingGenerator.risk(listing.sellerRating, first.condition, first.trueCondition)
	for _ = 2, Market.BulkQuantity do
		local item = table.clone(first)
		item.faults = rollFaults(rng, def, item.trueCondition, chance)
		table.insert(listing.items, item)
	end
	listing.title = `{Market.BulkQuantity}x {listing.title}`
	listing.price = math.max(1, math.floor(listing.price * Market.BulkQuantity * Market.BulkPriceFactor + 0.5))
	listing.marketValue *= Market.BulkQuantity
	listing.takeAt = nil
	finishPricing(rng, listing, options.now)
	return listing
end

-- Junk PCs --------------------------------------------------------------------

local function junkPool(category: Types.Category, level: number): { PartDef }
	local out = {}
	for _, def in PartCatalog.byCategory(category) do
		if def.tier <= Market.JunkPcMaxTier and PartCatalog.isUnlocked(def, level) then
			table.insert(out, def)
		end
	end
	return out
end

-- Adds one random part from `category` that fits the build so far.
local function addFitting(rng: Random, view: Compatibility.BuildView, category: Types.Category, level: number): PartDef?
	local fits = {}
	for _, def in junkPool(category, level) do
		if Compatibility.canInstall(view, def) then
			table.insert(fits, def)
		end
	end
	if #fits == 0 then
		return nil
	end
	local def = pickFromList(rng, fits)
	Compatibility.place(view, def)
	return def
end

-- A complete, working parts list (every rule in Compatibility passes), in
-- build order, or nil if the roll hit a dead end.
local function rollMachine(rng: Random, level: number): { PartDef }?
	local view = Compatibility.emptyBuild()
	local parts: { PartDef } = {}
	local function add(category: Types.Category): boolean
		local def = addFitting(rng, view, category, level)
		if def then
			table.insert(parts, def)
		end
		return def ~= nil
	end
	if not (add("Case") and add("Motherboard") and add("CPU")) then
		return nil
	end
	if not Compatibility.coolingSatisfied(view) and not add("Cooler") then
		return nil
	end
	if not add("RAM") then
		return nil
	end
	local sticks = rng:NextInteger(1, Market.JunkPcMaxRamSticks)
	for _ = 2, sticks do
		add("RAM") -- the same stick type; fails quietly when slots are full
	end
	if rng:NextNumber() < Market.JunkPcGpuChance then
		add("GPU")
	end
	if not Compatibility.hasGraphics(view) and not add("GPU") then
		return nil
	end
	if not (add("Storage") and add("PSU")) then
		return nil
	end
	return parts
end

local function generateJunk(rng: Random, options: Options): MarketListing?
	local machine: { PartDef }? = nil
	for _ = 1, Market.JunkGenerateAttempts do
		machine = rollMachine(rng, options.level)
		if machine then
			break
		end
	end
	if not machine then
		return nil
	end
	local gap = pickWeighted(rng, Market.JunkPcGapWeights) :: Types.Category

	local sellerRating = rollSellerRating(rng)
	local base = pickWeighted(rng, Market.JunkPcConditionWeights) :: Condition
	local shown = base
	if base ~= "Mint" and base ~= "Good" and rng:NextNumber() < ListingGenerator.misleadChance(sellerRating) then
		shown = ListingGenerator.stepCondition(base, 1)
	end

	local items: { ListedPart } = {}
	local priced: { Valuation.PricedPart } = {}
	local caseDef: PartDef? = nil
	local cpuDef: PartDef? = nil
	for _, def in machine do
		if def.category ~= gap then
			local roll = rng:NextNumber()
			local trueCondition = base
			if roll < Market.JunkPartWorseChance then
				trueCondition = ListingGenerator.stepCondition(base, -1)
			elseif roll < Market.JunkPartWorseChance + Market.JunkPartBetterChance then
				trueCondition = ListingGenerator.stepCondition(base, 1)
			end
			table.insert(items, {
				partId = def.id,
				condition = shown,
				trueCondition = trueCondition,
				faults = rollFaults(rng, def, trueCondition, ListingGenerator.risk(sellerRating, shown, trueCondition) * Market.JunkFaultScale),
			})
			table.insert(priced, { def = def, condition = shown })
			if def.category == "Case" then
				caseDef = def
			elseif def.category == "CPU" then
				cpuDef = def
			end
		end
	end

	local marketValue = Valuation.pcValue(priced)
	local factor = Market.JunkPriceMin + rng:NextNumber() * (Market.JunkPriceMax - Market.JunkPriceMin)
	local caseName = if caseDef then caseDef.name else "Tower"
	local cpuName = if cpuDef then cpuDef.name else "?"
	local listing: MarketListing = {
		id = options.newId(),
		kind = "JunkPC",
		category = "JunkPC",
		title = `{caseName} PC ({cpuName})`,
		items = items,
		missing = gap,
		condition = shown,
		price = math.max(1, math.floor(marketValue * factor + 0.5)),
		marketValue = marketValue,
		sellerName = pickFromList(rng, Market.SellerNames),
		sellerRating = sellerRating,
		blurb = pickFromList(rng, Market.JunkBlurbs),
		postedAt = options.postedAt or options.now,
		takeAt = nil,
	}
	finishPricing(rng, listing, options.now)
	return listing
end

-- Public ------------------------------------------------------------------------

-- One new listing for a player of `options.level`, or nil if nothing is unlocked.
function ListingGenerator.generate(rng: Random, options: Options): MarketListing?
	local kind = options.forceKind
	if not kind then
		kind = if rng:NextNumber() < Market.JunkPcChance then "JunkPC" else "Part"
	end
	if kind == "JunkPC" then
		local junk = generateJunk(rng, options)
		if junk then
			return junk
		end
	end
	return generatePart(rng, options)
end

-- A single-part listing priced at most options.maxPrice (or Config.Market.CheapPrice).
function ListingGenerator.generateCheap(rng: Random, options: Options): MarketListing?
	local cap = options.maxPrice or Market.CheapPrice
	local cheapOptions = table.clone(options)
	cheapOptions.forceKind = "Part"
	for _ = 1, 40 do
		local listing = generatePart(rng, cheapOptions)
		if listing and listing.price <= cap then
			return listing
		end
	end
	return nil
end

-- A listing for exactly this part that is sure to work, asking at most
-- maxPrice (Market/FeedFiller's starter PC).
function ListingGenerator.generateStarter(rng: Random, def: PartDef, options: Options, maxPrice: number): MarketListing
	local listing: MarketListing
	repeat
		listing = generatePart(rng, options, def) :: MarketListing
	until listing.items[1].trueCondition ~= "Broken"
	table.clear(listing.items[1].faults)
	listing.price = math.min(listing.price, maxPrice)
	return listing
end

-- What the client may see.
function ListingGenerator.toView(listing: MarketListing): Types.ListingView
	local partIds = {}
	for _, item in listing.items do
		if not item.loose then
			table.insert(partIds, item.partId)
		end
	end
	return {
		id = listing.id,
		pinned = listing.pinned,
		kind = listing.kind,
		category = listing.category,
		title = listing.title,
		partIds = partIds,
		missing = listing.missing,
		condition = listing.condition,
		price = listing.price,
		marketValue = listing.marketValue,
		sellerName = listing.sellerName,
		sellerRating = listing.sellerRating,
		blurb = listing.blurb,
		postedAt = listing.postedAt,
	}
end

return ListingGenerator

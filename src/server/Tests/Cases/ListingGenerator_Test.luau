--!strict
-- Tests for Market/ListingGenerator against GDD 5.2 and 6.4: level gates,
-- misleading conditions, fault types, junk PCs that build once the missing
-- part is added, cheap listings, and that views hide the secrets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local PartCatalog = require(Shared.PartCatalog)
local Compatibility = require(Shared.Compatibility)
local Types = require(Shared.Types)
local ListingGenerator = require(script.Parent.Parent.Parent.Market.ListingGenerator)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

local SAMPLES = 400

local idCounter = 0
local function newId(): string
	idCounter += 1
	return "T" .. idCounter
end

local function many(seed: number, level: number, kind: Types.ListingKind?): { Types.MarketListing }
	local rng = Random.new(seed)
	local out = {}
	for _ = 1, SAMPLES do
		local listing = ListingGenerator.generate(rng, { now = 1000, level = level, newId = newId, forceKind = kind })
		if listing then
			table.insert(out, listing)
		end
	end
	return out
end

local CONDITION_INDEX: { [string]: number } = {}
for i, c in ListingGenerator.ConditionOrder do
	CONDITION_INDEX[c] = i
end

return function(t: RunUnitTest.Context)
	local expect = t.expect

	t.test("level 1 feeds only contain level-1 parts", function()
		for _, listing in many(1, 1) do
			expect.equal(listing.kind, "Part")
			local def = PartCatalog.get(listing.items[1].partId) :: Types.PartDef
			expect.truthy(PartCatalog.isUnlocked(def, 1))
		end
	end)

	t.test("no junk PCs before their unlock level", function()
		for _, listing in many(2, Config.Market.JunkPcLevel - 1) do
			expect.equal(listing.kind, "Part")
		end
	end)

	t.test("junk PCs appear once unlocked", function()
		local junk = 0
		for _, listing in many(3, Config.Market.JunkPcLevel) do
			if listing.kind == "JunkPC" then
				junk += 1
			end
		end
		expect.truthy(junk > 0)
	end)

	t.test("prices are whole positive dollars", function()
		for _, listing in many(4, 10) do
			expect.truthy(listing.price >= 1 and listing.price == math.floor(listing.price))
			expect.truthy(listing.marketValue >= 1)
		end
	end)

	t.test("shown condition is the truth or one step better", function()
		for _, listing in many(5, 10, "Part") do
			local item = listing.items[1]
			local diff = CONDITION_INDEX[item.condition] - CONDITION_INDEX[item.trueCondition]
			expect.truthy(diff == 0 or diff == 1)
			expect.equal(item.condition, listing.condition)
		end
	end)

	t.test("misleading chance falls with seller rating", function()
		expect.truthy(ListingGenerator.misleadChance(1) > ListingGenerator.misleadChance(4))
		expect.near(ListingGenerator.misleadChance(5), 0)
		expect.near(ListingGenerator.faultChance(5), Config.Market.FaultChanceAt5Stars)
		expect.near(ListingGenerator.faultChance(1), Config.Market.FaultChanceAt1Star)
	end)

	t.test("faults only on categories that can have them", function()
		for _, listing in many(6, 10) do
			for _, item in listing.items do
				local def = PartCatalog.get(item.partId) :: Types.PartDef
				local allowed = Config.Market.FaultsByCategory[def.category] or {}
				for _, fault in item.faults do
					expect.truthy(table.find(allowed, fault) ~= nil)
				end
			end
		end
	end)

	t.test("good deals get a take timer, others don't", function()
		for _, listing in many(7, 10, "Part") do
			local isDeal = listing.price / listing.marketValue < Config.Market.GoodDealRatio
				and listing.sellerRating >= Config.Market.GoodDealMinSellerRating
			if isDeal then
				expect.truthy(listing.takeAt ~= nil)
				local ttl = (listing.takeAt :: number) - 1000
				expect.truthy(ttl >= Config.Market.GoodDealTtlMin and ttl <= Config.Market.GoodDealTtlMax)
			else
				expect.equal(listing.takeAt, nil)
			end
		end
	end)

	t.test("junk PCs build completely once the missing part is added", function()
		local checked = 0
		for _, listing in many(8, Config.Market.JunkPcLevel, "JunkPC") do
			if listing.kind == "JunkPC" then
				checked += 1
				local missing = listing.missing :: string
				expect.truthy(missing == "RAM" or missing == "PSU")
				local byCategory: { [string]: { Types.PartDef } } = {}
				for _, item in listing.items do
					local def = PartCatalog.get(item.partId) :: Types.PartDef
					expect.truthy(def.tier <= Config.Market.JunkPcMaxTier)
					expect.truthy(def.category ~= missing)
					byCategory[def.category] = byCategory[def.category] or {}
					table.insert(byCategory[def.category], def)
				end
				-- Install everything in build order; at the gap, any fitting part.
				local view = Compatibility.emptyBuild()
				local function install(def: Types.PartDef)
					local ok, reason = Compatibility.canInstall(view, def)
					if not ok then
						error(`{listing.title}: {def.id} refused: {reason}`)
					end
					local c = def.category
					if c == "RAM" then
						table.insert(view.ram, def)
					elseif c == "Storage" then
						table.insert(view.storage, def)
					else
						(view :: any)[if c == "Motherboard" then "motherboard" else string.lower(c)] = def
					end
				end
				for _, category in PartCatalog.Categories do
					if category == missing then
						local filler: Types.PartDef? = nil
						for _, def in PartCatalog.byCategory(category) do
							if Compatibility.canInstall(view, def) then
								filler = def
								break
							end
						end
						expect.truthy(filler ~= nil)
						install(filler :: Types.PartDef)
					end
					for _, def in byCategory[category] or {} do
						install(def)
					end
				end
				expect.truthy(Compatibility.canClosePanel(view))
				expect.truthy(listing.title ~= "")
			end
		end
		expect.truthy(checked > 0)
	end)

	t.test("cheap listings respect the cap", function()
		local rng = Random.new(9)
		for _ = 1, 50 do
			local listing = ListingGenerator.generateCheap(rng, { now = 0, level = 1, newId = newId })
			expect.truthy(listing ~= nil)
			expect.truthy((listing :: Types.MarketListing).price <= Config.Market.CheapPrice)
		end
	end)

	t.test("views never carry the hidden truth", function()
		for _, listing in many(10, 10) do
			local view = ListingGenerator.toView(listing) :: any
			expect.equal(view.items, nil)
			expect.equal(view.takeAt, nil)
			expect.equal(view.trueCondition, nil)
			expect.equal(#view.partIds, #listing.items)
		end
	end)

	t.test("same seed gives the same listings", function()
		idCounter = 0
		local a = many(11, 6)
		idCounter = 0
		local b = many(11, 6)
		expect.equal(#a, #b)
		for i = 1, #a do
			expect.equal(a[i].title, b[i].title)
			expect.equal(a[i].price, b[i].price)
		end
	end)
end

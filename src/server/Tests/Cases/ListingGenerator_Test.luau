--!strict
-- Tests for Market/ListingGenerator against GDD 5.2 and 6.4: level gates,
-- misleading conditions, fault types, junk PCs that build once the missing
-- part is added, cheap listings, and that views hide the secrets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BoardFit = require(Shared.BoardFit)
local Migrations = require(script.Parent.Parent.Parent.Data.Migrations)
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
			for _, item in listing.items do -- also inside junk PCs
				local def = PartCatalog.get(item.partId) :: Types.PartDef
				expect.truthy(PartCatalog.isUnlocked(def, 1))
			end
		end
	end)

	t.test("junk PCs appear at level 1", function()
		local junk = 0
		for _, listing in many(3, 1) do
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

	t.test("Mint is guaranteed and Good stays low risk at every rating", function()
		for rating = 1, 5 do
			expect.equal(ListingGenerator.risk(rating, "Mint", "Good"), 0)
			expect.equal(ListingGenerator.risk(rating, "Good", "Mint"), 0)
			for _, actual in { "Fair", "Good" } do
				local risk = ListingGenerator.risk(rating, "Good", actual :: Types.Condition)
				expect.truthy(risk >= 0.01 and risk <= 0.02)
			end
		end
		local count = 0
		for _, listing in many(17, 10) do
			for _, item in listing.items do
				if item.condition == "Mint" then expect.equal(item.trueCondition, "Mint") end
				if item.trueCondition == "Mint" then
					expect.equal(#item.faults, 0)
					count += 1
				end
			end
		end
		expect.truthy(count > 0)
	end)

	t.test("old Mint purchases are repaired without changing non-Mint faults", function()
		local function mint(): any
			return { uid = "a", condition = "Mint", trueCondition = "Good", faults = { "NoBoot" }, knownFaulty = true }
		end
		local other = { condition = "Fair", trueCondition = "Fair", faults = { "NoBoot" } }
		local build: any = { parts = { mint(), other }, lastFaultUid = "a", lastTestOutcome = "NoBoot" }
		local data: any = { schema = 1, inventory = { a = mint() }, builds = { build }, orders = { { items = { mint() } } }, playerListings = { { part = mint() } } }
		expect.truthy(Migrations.run(data))
		for _, part in { data.inventory.a, build.parts[1], data.orders[1].items[1], data.playerListings[1].part } do
			expect.equal(#part.faults, 0)
			expect.falsy(part.knownFaulty)
			expect.equal(part.trueCondition, "Mint")
		end
		expect.equal(build.lastTestOutcome, nil)
		expect.equal(#other.faults, 1)
	end)

	t.test("shopping compares RAM generation and CPU socket to the board", function()
		local board = assert(PartCatalog.get("mb_ostrava_harbor2"))
		local function check(id: string): BoardFit.Hint
			return assert(BoardFit.check(assert(PartCatalog.get(id)), board, {}))
		end
		expect.equal(check("ram_dynamo_2g_ddr2").match, true)
		expect.equal(check("cpu_quorin_duet_d210").match, true)
		expect.equal(check("ram_kettra_2g_ddr3").match, false)
		expect.contains(check("ram_kettra_2g_ddr3").detail, "DDR2")
		expect.equal(check("cpu_halvex_bi_b120").match, false)
		expect.contains(check("cpu_halvex_bi_b120").detail, "SKT-AX1")
		expect.equal(assert(BoardFit.check(board, nil, {})).label, "SKT-AX1 · DDR2")
	end)

	t.test("a loose board counts next to the one on the bench", function()
		local bench = assert(PartCatalog.get("mb_ostrava_harbor2")) -- DDR2
		local loose = assert(PartCatalog.get("mb_brackline_base_m1")) -- DDR3
		local ddr2 = assert(PartCatalog.get("ram_dynamo_2g_ddr2"))
		local ddr3 = assert(PartCatalog.get("ram_kettra_2g_ddr3"))
		expect.equal(loose.ramType, "DDR3")
		local both = assert(BoardFit.check(ddr3, bench, { loose }))
		expect.equal(both.match, true)
		expect.contains(both.detail, "not the one on the bench")
		expect.equal(assert(BoardFit.check(ddr2, bench, { loose })).match, true)
		expect.equal(assert(BoardFit.check(ddr3, nil, { loose })).match, true)
		expect.equal(assert(BoardFit.check(ddr2, nil, { loose })).match, false)
		expect.equal(assert(BoardFit.check(ddr2, nil, {})).match, nil)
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
		local listings = many(8, 1, "JunkPC")
		table.move(many(8, 3, "JunkPC"), 1, SAMPLES, #listings + 1, listings)
		for _, listing in listings do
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

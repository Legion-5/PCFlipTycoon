--!strict
-- Tests for Shared.PartCatalog: data integrity (GDD 6.1–6.3), unlock levels
-- (GDD 5.9), fictional names (CLAUDE.md), and that every part can actually be
-- used in some valid build.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PartCatalog = require(ReplicatedStorage.Shared.PartCatalog)
local Compatibility = require(ReplicatedStorage.Shared.Compatibility)
local IconConfig = require(ReplicatedStorage.Shared.IconConfig)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

type PartDef = typeof(PartCatalog.all()[1])

return function(t: RunUnitTest.Context)
	local expect = t.expect
	local all = PartCatalog.all()

	local function byCat(category: string): { PartDef }
		return PartCatalog.byCategory(category :: any)
	end

	-- Ids are unique and look-ups return the same entry.
	t.test("ids are unique and get() finds each part", function()
		local seen: { [string]: boolean } = {}
		for _, def in all do
			expect.falsy(seen[def.id])
			seen[def.id] = true
			expect.equal(PartCatalog.get(def.id), def)
		end
	end)

	-- Unknown ids return nil rather than erroring.
	t.test("get() returns nil for an unknown id", function()
		expect.equal(PartCatalog.get("not_a_part"), nil)
	end)

	-- Roughly 60 parts across all 8 categories (PLAN M2).
	t.test("the catalog has about 60 parts in 8 categories", function()
		expect.truthy(#all >= 55)
		expect.equal(#PartCatalog.Categories, 8)
		local total = 0
		for _, category in PartCatalog.Categories do
			expect.truthy(#byCat(category) > 0)
			total += #byCat(category)
		end
		expect.equal(total, #all)
	end)

	-- Every category spans tiers 1 to 4 (Stage 3 suppliers sell tier 4).
	t.test("every category has parts in tiers 1 to 4", function()
		for _, category in PartCatalog.Categories do
			local tiers: { [number]: boolean } = {}
			for _, def in byCat(category) do
				expect.truthy(def.tier >= 1 and def.tier <= 4)
				tiers[def.tier] = true
			end
			for tier = 1, 4 do
				if not tiers[tier] then
					error(`{category} has no tier {tier} part`)
				end
			end
		end
	end)

	-- Common fields are valid on every part.
	t.test("common fields are valid", function()
		local rarities = { Common = true, Uncommon = true, Rare = true, Epic = true }
		for _, def in all do
			expect.truthy(def.baseValue > 0 and def.baseValue == math.floor(def.baseValue))
			expect.truthy(def.wattage >= 0)
			expect.truthy(def.perf >= 0 and def.perf <= 100)
			expect.truthy(rarities[def.rarity])
			expect.truthy(#def.name > 0)
			expect.truthy(def.unlockLevel >= 1)
		end
	end)

	-- Each part's brand is one of the fictional brands for its category (GDD 6.2).
	t.test("brands come from the fictional brand list", function()
		for _, def in all do
			local allowed = PartCatalog.Brands[def.category]
			if not table.find(allowed, def.brand) then
				error(`{def.id}: brand {def.brand} not allowed for {def.category}`)
			end
		end
	end)

	-- CLAUDE.md: no real hardware brands or product lines anywhere in names.
	t.test("no real brand or product names", function()
		local banned = {
			"intel", "amd", "nvidia", "geforce", "radeon", "ryzen", "pentium", "celeron", "athlon", "phenom",
			"xeon", "corsair", "kingston", "seagate", "western digital", "samsung", "asus", "msi", "gigabyte",
			"evga", "cooler master", "noctua", "nzxt", "crucial", "hynix", "sapphire", "zotac", "antec", "thermaltake",
			"gtx", "rtx", "core i", "hd 5", "hd 7", "r9 ", "r7 ", "r5 ", "80+", "80 plus", "vengeance", "hyperx",
			"ballistix", "barracuda", "hyper 212", "nvme evo", "i3-", "i5-", "i7-", "fx-", "aorus", "tomahawk",
		}
		for _, def in all do
			local text = string.lower(def.brand .. " " .. def.name .. " " .. def.tag)
			for _, word in banned do
				if string.find(text, word, 1, true) then
					error(`{def.id} contains "{word}"`)
				end
			end
		end
	end)

	-- CLAUDE.md: patterns may look familiar, but the numbers must not be real ones.
	-- These are real desktop and laptop models close to our series.
	t.test("no real model numbers", function()
		local real = {
			CPU = {
				"2100", "2105", "2120", "2125", "2130", "2300", "2310", "2320", "2380", "2390", "2400", "2405", "2450", "2500",
				"2550", "2600", "2700", "3450", "3470", "3475", "3550", "3570", "3770", "3820", "3930", "3960", "3970", "4570",
				"4590", "4670", "4690", "4770", "4771", "4790", "4820", "4930", "4960", "5775", "5820", "5930", "5960", "6600",
				"6700", "4100", "4130", "4170", "4300", "4320", "4350", "6100", "6200", "6300", "6350", "8120", "8150", "8300",
				"8320", "8350", "8370", "9370", "9590", "7300", "7400", "7500", "7600", "8400", "8500", "8600",
			},
			GPU = {
				"210", "220", "240", "250", "260", "275", "280", "285", "290", "295", "370", "380", "390", "395", "385", "255",
				"265", "270", "650", "660", "670", "675", "680", "750", "760", "765", "770", "780", "950", "960", "965", "970", "980",
			},
			Motherboard = {
				"G31", "G33", "G41", "G43", "G45", "P35", "P43", "P45", "H55", "H57", "H61", "H67", "H77", "H81", "H87", "H97",
				"B75", "B85", "B150", "B250", "P67", "Z68", "Z75", "Z77", "Z87", "Z97", "Z170", "X58", "X79", "X99", "A55", "A58",
				"A68", "A75", "A78", "A85", "A88",
			},
		}
		for category, numbers in real do
			for _, def in byCat(category) do
				for word in string.gmatch(def.name, "%w+") do
					local core = if category == "CPU" then string.match(word, "%d%d%d%d") or word else word
					if table.find(numbers, core) then
						error(`{def.id}: {def.name} uses the real model number {core}`)
					end
				end
			end
		end
	end)

	t.test("every part has its own name and a short tag", function()
		local names: { [string]: string } = {}
		for _, def in all do
			local name = PartCatalog.displayName(def)
			if names[name] then
				error(`{def.id} and {names[name]} are both called {name}`)
			end
			names[name] = def.id
			if #def.tag < 8 or #def.tag > 32 or not string.find(def.tag, "20%d%d") then
				error(`{def.id}: tag "{def.tag}" should be short and name a year`)
			end
		end
	end)

	-- Category-specific fields are present and sensible.
	t.test("category fields are set", function()
		for _, def in all do
			local c = def.category
			if c == "CPU" then
				expect.truthy(table.find(PartCatalog.Sockets, def.socket or ""))
				expect.truthy(def.perf > 0 and def.wattage > 0)
				expect.truthy(def.includesCooler ~= nil and def.builtInGraphics ~= nil)
			elseif c == "Motherboard" then
				expect.truthy(table.find(PartCatalog.Sockets, def.socket or ""))
				expect.truthy(def.ramType ~= nil and (def.ramSlots or 0) >= 1 and (def.sataPorts or 0) >= 1)
				expect.truthy(def.formFactor ~= nil)
				expect.contains(def.name, def.formFactor :: string)
			elseif c == "RAM" then
				expect.truthy(def.ramType ~= nil and def.perf > 0 and (def.capacityGb or 0) > 0)
				expect.contains(def.name, `{def.capacityGb}GB {def.ramType}`)
			elseif c == "GPU" then
				expect.truthy((def.lengthMm or 0) > 0 and def.perf > 0)
			elseif c == "Storage" then
				expect.truthy((def.capacityGb or 0) > 0)
			elseif c == "PSU" then
				expect.truthy((def.outputWatts or 0) > 0)
				expect.contains(def.name, `{def.outputWatts}W`)
				expect.equal(def.wattage, 0)
			elseif c == "Case" then
				expect.truthy(def.formFactor ~= nil and (def.maxGpuLengthMm or 0) > 0)
			elseif c == "Cooler" then
				local sockets = def.coolerSockets or {}
				expect.truthy(#sockets > 0)
				for _, socket in sockets do
					expect.truthy(table.find(PartCatalog.Sockets, socket))
				end
			end
		end
	end)

	-- GDD 6.2: AX1 is Toastwell/Rainbow Republic with DDR2 or DDR3; BR2 is Threadbare/Dragonish
	-- with DDR3 or DDR4; CR3 (tier 4) uses DDR4.
	t.test("sockets follow the brand and RAM rules", function()
		local ramBySocket = { ["SKT-AX1"] = { DDR2 = true, DDR3 = true }, ["SKT-BR2"] = { DDR3 = true, DDR4 = true }, ["SKT-CR3"] = { DDR4 = true } }
		for _, def in byCat("Motherboard") do
			expect.truthy(ramBySocket[def.socket :: string][def.ramType :: string])
			if def.socket == "SKT-AX1" then
				expect.equal(def.brand, "Rainbow Republic")
			elseif def.socket == "SKT-BR2" then
				expect.equal(def.brand, "Dragonish")
			end
		end
		for _, def in byCat("CPU") do
			if def.socket == "SKT-AX1" then
				expect.equal(def.brand, "Toastwell")
			elseif def.socket == "SKT-BR2" then
				expect.equal(def.brand, "Threadbare")
			elseif def.socket == "SKT-CR3" then
				expect.equal(def.tier, 4)
			end
		end
	end)

	-- GDD 5.9: levels gate tiers, never categories. Tier 2 at L3, tier 3 at L6, tier 4 at L9.
	t.test("unlock levels follow the progression table", function()
		local function level(id: string): number
			return (PartCatalog.get(id) :: PartDef).unlockLevel
		end
		expect.equal(level("cpu_quorin_duet_d210"), 1)
		expect.equal(level("mb_ostrava_harbor2"), 1)
		expect.equal(level("ram_dynamo_2g_ddr2"), 1)
		expect.equal(level("sto_stackr_hdd_80"), 1)
		expect.equal(level("psu_voltic_300"), 1)
		expect.equal(level("case_towerworks_beige"), 1)
		expect.equal(level("cool_frostline_breeze90"), 1)
		expect.equal(level("gpu_zephra_breeze220"), 1)
		expect.equal(level("gpu_zephra_gale540"), 3)
		expect.equal(level("cpu_quorin_corestack_c5"), 6)
		expect.equal(level("cpu_quorin_corestack_c9"), 9)
		expect.truthy(PartCatalog.isUnlocked(PartCatalog.get("cpu_quorin_duet_d210") :: PartDef, 1))
		expect.falsy(PartCatalog.isUnlocked(PartCatalog.get("gpu_zephra_gale540") :: PartDef, 2))
	end)

	-- A first PC must boot without a graphics card, on either socket.
	t.test("each tier 1 socket has a CPU with built-in graphics and a cooler", function()
		for _, socket in { "SKT-AX1", "SKT-BR2" } do
			local found = false
			for _, cpu in byCat("CPU") do
				found = found or (cpu.tier == 1 and cpu.socket == socket and cpu.builtInGraphics == true and cpu.includesCooler == true)
			end
			expect.truthy(found)
		end
	end)

	-- Every CPU has a board with its socket, and RAM that board takes.
	t.test("every CPU has a usable board and RAM", function()
		for _, cpu in byCat("CPU") do
			local found = false
			for _, board in byCat("Motherboard") do
				if board.socket == cpu.socket then
					for _, stick in byCat("RAM") do
						if stick.ramType == board.ramType then
							found = true
						end
					end
				end
			end
			if not found then
				error(`{cpu.id} has no matching board + RAM`)
			end
		end
	end)

	-- A CPU without a stock cooler has at least one cooler that fits it.
	t.test("every CPU without a stock cooler has a cooler", function()
		for _, cpu in byCat("CPU") do
			if not cpu.includesCooler then
				local found = false
				for _, cooler in byCat("Cooler") do
					if table.find(cooler.coolerSockets or {}, cpu.socket or "") then
						found = true
					end
				end
				if not found then
					error(`{cpu.id} ({cpu.socket}) has no cooler`)
				end
			end
		end
	end)

	-- Every board fits some case, and every GPU fits some case.
	t.test("every board and GPU fits some case", function()
		for _, board in byCat("Motherboard") do
			local ok = false
			for _, case in byCat("Case") do
				local view = Compatibility.emptyBuild()
				view.case = case
				if Compatibility.canInstall(view, board) then
					ok = true
				end
			end
			if not ok then
				error(`{board.id} fits no case`)
			end
		end
		for _, gpu in byCat("GPU") do
			local ok = false
			for _, case in byCat("Case") do
				if (gpu.lengthMm or 0) <= (case.maxGpuLengthMm or 0) then
					ok = true
				end
			end
			if not ok then
				error(`{gpu.id} fits no case`)
			end
		end
	end)

	-- The most power-hungry plausible build can still be powered by some PSU.
	t.test("the biggest PSU powers the hungriest build", function()
		local function maxOf(category: string, field: string): number
			local best = 0
			for _, def in byCat(category) do
				best = math.max(best, (def :: any)[field] or 0)
			end
			return best
		end
		local draw = maxOf("Motherboard", "wattage") + maxOf("CPU", "wattage") + maxOf("Cooler", "wattage")
			+ maxOf("GPU", "wattage") + 4 * maxOf("RAM", "wattage") + 6 * maxOf("Storage", "wattage")
		local view = Compatibility.emptyBuild()
		local fake = { category = "Motherboard", wattage = draw } :: any
		view.motherboard = fake
		local needed = Compatibility.requiredWatts(view)
		expect.truthy(maxOf("PSU", "outputWatts") >= needed)
	end)

	-- Every category (and junk PCs) has an icon entry; IDs are empty or asset ids.
	t.test("IconConfig covers every part category with well-formed ids", function()
		for _, category in PartCatalog.Categories do
			expect.truthy(IconConfig.Parts[category] ~= nil)
		end
		expect.truthy(IconConfig.Parts.JunkPC ~= nil)
		for _, id in IconConfig.Parts do
			expect.truthy(id == "" or string.match(id, "^rbxassetid://%d+$") ~= nil)
		end
		for _, key in { "Cash", "Star", "Level", "Settings", "Sprint", "Close", "Tap", "Pointer", "Store" } do
			local id = IconConfig.Hud[key]
			expect.truthy(id ~= nil and (id == "" or string.match(id, "^rbxassetid://%d+$") ~= nil))
		end
	end)
end

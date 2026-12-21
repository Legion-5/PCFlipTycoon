--!strict
-- Tests for Shared.Valuation against GDD 5.1: condition multipliers, part and
-- PC market value, build bonus, case premium, noise, fault penalty, benchmark.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Valuation = require(ReplicatedStorage.Shared.Valuation)
local TestParts = require(script.Parent.Parent.TestParts)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.Context)
	local expect = t.expect

	-- GDD 5.1 multipliers: Broken 0.15, Poor 0.50, Fair 0.75, Good 0.90, Mint 1.00.
	t.test("condition multipliers match the GDD table", function()
		expect.near(Valuation.conditionMultiplier("Broken"), 0.15)
		expect.near(Valuation.conditionMultiplier("Poor"), 0.50)
		expect.near(Valuation.conditionMultiplier("Fair"), 0.75)
		expect.near(Valuation.conditionMultiplier("Good"), 0.90)
		expect.near(Valuation.conditionMultiplier("Mint"), 1.00)
	end)

	-- An unknown condition is a programming error and must fail loudly.
	t.test("unknown condition throws", function()
		expect.throws(function()
			Valuation.conditionMultiplier("Shiny" :: any)
		end)
	end)

	-- baseValue is defined as the price at Good condition (GDD 6.1).
	t.test("a Good part is worth its baseValue", function()
		local part = TestParts.make("CPU", { baseValue = 48 })
		expect.equal(Valuation.partValue(part, "Good"), 48)
	end)

	-- Better condition is never worth less.
	t.test("part value rises with condition", function()
		local part = TestParts.make("GPU", { baseValue = 90 })
		local order = { "Broken", "Poor", "Fair", "Good", "Mint" }
		for i = 2, #order do
			local lower = Valuation.partValue(part, order[i - 1] :: any)
			local higher = Valuation.partValue(part, order[i] :: any)
			expect.truthy(higher > lower)
		end
	end)

	-- Money is whole dollars, and even a broken cheap part has scrap value.
	t.test("part value is a whole number of at least $1", function()
		local cheap = TestParts.make("RAM", { baseValue = 3 })
		local value = Valuation.partValue(cheap, "Broken")
		expect.equal(value, math.floor(value))
		expect.truthy(value >= 1)
	end)

	-- No bonus, no noise, tier-1 case (0 % premium): PC value = sum of part values.
	t.test("a plain PC is worth the sum of its parts", function()
		local parts = {
			{ def = TestParts.make("CPU", { baseValue = 20 }), condition = "Good" },
			{ def = TestParts.make("RAM", { baseValue = 10 }), condition = "Good" },
			{ def = TestParts.case("ATX", 240, 1), condition = "Good" },
		}
		-- the test case's baseValue defaults to 10
		expect.equal(Valuation.pcValue(parts :: any), 40)
	end)

	-- Cable management adds 5 % (GDD 5.1 build bonus).
	t.test("cable management adds 5 percent", function()
		local parts = { { def = TestParts.make("CPU", { baseValue = 200 }), condition = "Good" } }
		expect.equal(Valuation.pcValue(parts :: any, { cableManaged = true }), 210)
	end)

	-- All three build-quality bonuses together: 5 % + 4 % + 3 % = 12 %.
	t.test("all build bonuses add up to 12 percent", function()
		expect.near(Valuation.buildBonus({ cableManaged = true, cleaned = true, pasteFresh = true }), 0.12)
		expect.near(Valuation.buildBonus(nil), 0)
	end)

	-- A tier-4 case adds the top chassis premium of 8 %.
	t.test("a tier 4 case adds an 8 percent premium", function()
		local parts = {
			{ def = TestParts.make("CPU", { baseValue = 190 }), condition = "Good" },
			{ def = TestParts.case("ATX", 360, 4), condition = "Good" },
		}
		-- (190 + 10) × 1.08 = 216
		expect.equal(Valuation.pcValue(parts :: any), 216)
	end)

	-- Market noise multiplies the value.
	t.test("market noise scales the value", function()
		local parts = { { def = TestParts.make("CPU", { baseValue = 100 }), condition = "Good" } }
		expect.equal(Valuation.pcValue(parts :: any, nil, 1.1), 110)
		expect.equal(Valuation.pcValue(parts :: any, nil, 0.9), 90)
	end)

	-- A PC sold with a hidden fault is worth 30 % less (GDD 5.1).
	t.test("a hidden fault takes 30 percent off", function()
		local parts = { { def = TestParts.make("CPU", { baseValue = 100 }), condition = "Good" } }
		expect.equal(Valuation.pcValue(parts :: any, nil, nil, true), 70)
	end)

	-- No parts, no value.
	t.test("an empty PC is worth nothing", function()
		expect.equal(Valuation.pcValue({}), 0)
	end)

	-- Score = (0.55 CPU + 0.35 GPU + 0.10 RAM) × 10.
	t.test("benchmark uses the GDD weights", function()
		local cpu = TestParts.cpu("SKT-AX1", true, 0, 50)
		local gpu = TestParts.gpu(200, 0, 40)
		local ram = { TestParts.ram("DDR2", 0, 10), TestParts.ram("DDR2", 0, 10) }
		-- (27.5 + 14 + 2) × 10 = 435
		expect.equal(Valuation.benchmarkScore(cpu, gpu, ram), 435)
	end)

	-- No graphics card means integrated graphics: GPU contributes 0.
	t.test("benchmark without a GPU counts GPU as zero", function()
		local cpu = TestParts.cpu("SKT-AX1", true, 0, 40)
		expect.equal(Valuation.benchmarkScore(cpu, nil, {}), 220)
	end)

	-- RAM perf adds up across sticks but stops at 100.
	t.test("RAM performance is capped at 100", function()
		local sticks = { TestParts.ram("DDR4", 0, 60), TestParts.ram("DDR4", 0, 60) }
		expect.equal(Valuation.ramPerf(sticks), 100)
	end)

	-- The best possible parts score exactly 1000, never more.
	t.test("benchmark tops out at 1000", function()
		local cpu = TestParts.cpu("SKT-CR3", false, 0, 100)
		local gpu = TestParts.gpu(300, 0, 100)
		local ram = { TestParts.ram("DDR4", 0, 100), TestParts.ram("DDR4", 0, 100) }
		expect.equal(Valuation.benchmarkScore(cpu, gpu, ram), 1000)
	end)
end

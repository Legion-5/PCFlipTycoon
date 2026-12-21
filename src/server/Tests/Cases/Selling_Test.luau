--!strict
-- Tests for Shared.Selling: values, asking prices, offer timing, buyer types
-- and haggling (GDD 5.6–5.8).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Selling = require(Shared.Selling)
local TestParts = require(script.Parent.Parent.TestParts)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

local O = Config.Offers

local function goods(fields: { [string]: any }?): Selling.Goods
	local out: { [string]: any } = {
		id = "test-item",
		parts = { { def = TestParts.make("CPU", { baseValue = 1000 }), condition = "Good" } },
		isPc = true,
		passed = true,
		declaredFaulty = false,
		hasFault = false,
		score = 300,
	}
	for key, value in fields or {} do
		out[key] = value
	end
	return out :: any
end

return function(t: RunUnitTest.Context)
	local expect = t.expect

	t.test("market noise is stable and within bounds", function()
		for i = 1, 200 do
			local id = "item-" .. i
			local noise = Selling.noise(id)
			expect.equal(noise, Selling.noise(id))
			expect.truthy(math.abs(noise - 1) <= O.MarketNoise)
		end
	end)

	t.test("a tested PC is worth more than an untested one", function()
		local tested = Selling.estimate(goods())
		local untested = Selling.estimate(goods({ passed = false }))
		expect.near(tested / untested, 1 + Config.Valuation.FinishedPremium, 0.01)
	end)

	-- The estimate must not give a hidden fault away.
	t.test("a hidden fault lowers offers but not the estimate", function()
		local clean = goods({ passed = false })
		local faulty = goods({ passed = false, hasFault = true })
		expect.equal(Selling.estimate(faulty), Selling.estimate(clean))
		expect.near(Selling.value(faulty) / Selling.value(clean), 1 - Config.Valuation.HiddenFaultPenalty, 0.01)
	end)

	t.test("declaring a fault shows up in the estimate", function()
		local part = { isPc = false, passed = false, score = 0 }
		local honest = goods({ isPc = false, passed = false, score = 0, declaredFaulty = true, hasFault = true })
		expect.near(Selling.estimate(honest) / Selling.estimate(goods(part)), 1 - O.FaultyDiscount, 0.01)
		expect.equal(Selling.estimate(honest), Selling.value(honest))
	end)

	t.test("asking price range follows the config", function()
		local low, high = Selling.askRange(100)
		expect.equal(low, 40)
		expect.equal(high, 200)
		local a, b = Selling.askRange(1)
		expect.truthy(a >= 1 and b >= a)
	end)

	t.test("overpriced listings wait longer, cheap ones less", function()
		local function average(ask: number, rating: number): number
			local rng, total = Random.new(1), 0
			for _ = 1, 300 do
				total += Selling.offerInterval(rng, ask, 100, rating)
			end
			return total / 300
		end
		local normal = average(100, 3)
		expect.truthy(normal > O.IntervalMin and normal < O.IntervalMax)
		expect.near(average(150, 3) / normal, 1 + 0.5 * O.OverpriceSlowdown, 0.01)
		expect.truthy(average(70, 3) < normal)
		expect.truthy(average(100, 5) < normal)
	end)

	t.test("collectors only want fast PCs, scammers wait for a first sale", function()
		local rng = Random.new(2)
		for _ = 1, 500 do
			expect.falsy(Selling.rollBuyer(rng, 100, true) == "Collector")
			expect.falsy(Selling.rollBuyer(rng, 900, false) == "Scammer")
		end
	end)

	t.test("opening offers stay within each type's range", function()
		local rng = Random.new(3)
		for name, buyer in O.BuyerTypes do
			for _ = 1, 200 do
				local deal = Selling.open(rng, name, 1000, 1000, 1000)
				local cap = if buyer.OverAsk then buyer.OfferMax else math.min(1, buyer.OfferMax)
				expect.truthy(deal.price >= math.floor(1000 * math.min(buyer.OfferMin, cap)) and deal.price <= math.ceil(1000 * cap))
				expect.truthy(deal.limit >= deal.price)
				expect.equal(deal.scam, buyer.Scam == true)
			end
		end
	end)

	t.test("only collectors offer more than the asking price", function()
		local rng = Random.new(4)
		for name, buyer in O.BuyerTypes do
			for _ = 1, 100 do
				local deal = Selling.open(rng, name, 1000, 1000, 500)
				if not buyer.OverAsk then
					expect.truthy(deal.price <= 500)
				end
			end
		end
	end)

	t.test("a patient buyer accepts within their limit", function()
		local result = Selling.counter(Random.new(5), { price = 80, limit = 100, patience = 100, scam = false }, 95)
		expect.equal(result.kind, "Accepted")
		expect.equal(result.price, 95)
	end)

	t.test("nobody ever pays above their limit", function()
		local rng = Random.new(6)
		for _ = 1, 500 do
			local state: Selling.Negotiation = { price = 70, limit = 100, patience = 90, scam = false }
			for _ = 1, 10 do
				local result = Selling.counter(rng, state, 140)
				expect.truthy(result.kind ~= "Accepted")
				expect.truthy(result.price <= 100 and result.price >= state.price)
				if result.kind == "WalkedAway" then
					break
				end
				state.price, state.patience = result.price, result.patience
			end
			expect.truthy(state.patience < 90) -- and it always costs patience
		end
	end)

	t.test("haggling always ends", function()
		local rng = Random.new(7)
		for _ = 1, 200 do
			local state: Selling.Negotiation = { price = 50, limit = 100, patience = 100, scam = false }
			local rounds = 0
			while true do
				rounds += 1
				local result = Selling.counter(rng, state, 101)
				if result.kind == "WalkedAway" then
					break
				end
				state.price, state.patience = result.price, result.patience
				expect.truthy(rounds < 10)
			end
		end
	end)

	t.test("scammers agree to anything", function()
		local result = Selling.counter(Random.new(8), { price = 80, limit = 90, patience = 1, scam = true }, 5000)
		expect.equal(result.kind, "ScamYes")
	end)

	t.test("honesty raises the rating, hidden faults lower it", function()
		expect.equal(Selling.ratingChange(goods(), "Fair"), O.RatingHonest)
		expect.equal(Selling.ratingChange(goods({ passed = false }), "Fair"), 0)
		expect.equal(Selling.ratingChange(goods({ passed = false, hasFault = true }), "Collector"), O.RatingHiddenFault)
		expect.equal(Selling.ratingChange(goods({ passed = false, hasFault = true, declaredFaulty = true }), "Fair"), O.RatingHonest)
	end)

	t.test("every buyer type has something to say, and scammers give themselves away", function()
		for name, buyer in O.BuyerTypes do
			local lines = Config.Buyers.Open[name]
			expect.truthy(lines ~= nil and #lines > 0)
			for _, line in lines do
				expect.contains(line, "{price}")
				if buyer.Scam then
					local text = string.lower(line)
					expect.truthy(string.find(text, "first", 1, true) ~= nil or string.find(text, "after", 1, true) ~= nil)
				end
			end
		end
	end)

	t.test("the buyer reaches every sale spot in good time", function()
		for spot = 1, #O.SaleSpots do
			local seconds = Selling.pickupSeconds(spot)
			expect.truthy(seconds >= 3 and seconds <= 15)
		end
		expect.truthy(#O.SaleSpots >= O.MaxEntries)
	end)
end

--!strict
-- The economy targets from CLAUDE.md, checked with simulated typical players
-- (Tests/EconomySim): a price, timer or XP change that breaks the pace fails here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartCatalog = require(ReplicatedStorage.Shared.PartCatalog)
local EconomySim = require(script.Parent.Parent.EconomySim)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

local PLAYERS = 40

return function(t: RunUnitTest.Context)
	local expect = t.expect

	local function within(name: string, value: number, low: number, high: number)
		if value < low or value > high then
			error(`{name}: {value} is outside {low} to {high}`)
		end
	end

	-- Real used prices aren't neat, but moving up a tier must never get cheaper.
	t.test("each tier costs more than the one below it", function()
		for _, category in PartCatalog.Categories do
			local cheapest: { number } = {}
			for _, def in PartCatalog.byCategory(category) do
				cheapest[def.tier] = math.min(cheapest[def.tier] or math.huge, def.baseValue)
			end
			for tier = 2, 4 do
				if cheapest[tier] <= cheapest[tier - 1] then
					error(`{category}: tier {tier} from ${cheapest[tier]}, tier {tier - 1} from ${cheapest[tier - 1]}`)
				end
			end
		end
	end)

	-- One long run for the targets below; it takes a few seconds.
	local typical: EconomySim.Summary? = nil
	local function played(): EconomySim.Summary
		local summary = typical or EconomySim.summary(PLAYERS, 75 * 60)
		typical = summary
		return summary
	end

	t.test("a typical player hits the early game targets", function()
		local s = played()
		within("first purchase (s)", s.firstPurchase, 0, 60)
		within("first sale (s)", s.firstSale, 0, 300)
		within("share of players selling within 5 min", s.firstSaleWithin5, 0.8, 1)
		within("garage ready (min)", math.max(s.levels[6], s.sevenSales) / 60, 25, 35)
		within("profit per sale", s.profitPerSale, 10, 80)
		within("side jobs per player", s.jobsPerPlayer, 0, 0.1)
		expect.truthy(s.endCash > 150)
	end)

	t.test("levels keep coming, and tiers open on time", function()
		local s = played()
		within("tier 3, level 6 (min)", s.levels[6] / 60, 20, 30)
		within("tier 4, level 9 (min)", s.levels[9] / 60, 42, 62)
		for level = 3, 9 do
			within(`minutes from level {level - 1} to {level}`, (s.levels[level] - s.levels[level - 1]) / 60, 0, 12)
		end
	end)

	t.test("better parts mean better money", function()
		local s = played()
		-- Takings per quarter of an hour. Without this, new tiers are only for show.
		within("takings at 60-75 min against 15-30 min", s.revenue[5] / s.revenue[2], 1.6, 4)
		local total = 0
		for _, revenue in s.revenue do
			total += revenue
		end
		within("takings after 75 min", total, 2200, 4500) -- the supplier target: $3,000 by 60 to 90 min
	end)

	t.test("careless players never get stuck", function()
		local s = EconomySim.summary(PLAYERS, 45 * 60, { style = "Careless" })
		expect.truthy(s.scams > 0) -- they do fall for scams
		within("sales in 45 min", s.sales, 5, 30)
		within("side jobs of the unluckiest", s.mostJobs, 0, 6)
	end)

	t.test("passes help without leaving free players far behind", function()
		local free = played()
		local paid = EconomySim.summary(PLAYERS, 75 * 60, { passes = EconomySim.AllPasses })
		within("level 9 with every pass, against free", paid.levels[9] / free.levels[9], 0.7, 1)
	end)
end

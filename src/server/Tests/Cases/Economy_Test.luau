--!strict
-- The economy targets from CLAUDE.md, checked with simulated typical players
-- (Tests/EconomySim): a price, timer or XP change that breaks the pace fails here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartCatalog = require(ReplicatedStorage.Shared.PartCatalog)
local EconomySim = require(script.Parent.Parent.EconomySim)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

local PLAYERS = 40
local MINUTES = 40

return function(t: RunUnitTest.Context)
	local expect = t.expect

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

	t.test("a typical player hits the early game targets", function()
		local s = EconomySim.summary(PLAYERS, MINUTES * 60)
		local function within(name: string, value: number, low: number, high: number)
			if value < low or value > high then
				error(`{name}: {value} is outside {low} to {high}`)
			end
		end
		within("first purchase (s)", s.firstPurchase, 0, 60)
		within("first sale (s)", s.firstSale, 0, 300)
		within("share of players selling within 5 min", s.firstSaleWithin5, 0.8, 1)
		-- The garage needs level 5 and six sales (GDD 10).
		within("garage ready (min)", math.max(s.level5, s.sixSales) / 60, 25, 35)
		within("profit per sale", s.profitPerSale, 10, 60)
		within("side jobs per player", s.jobsPerPlayer, 0, 0.1)
		expect.truthy(s.endCash > 150)
	end)
end

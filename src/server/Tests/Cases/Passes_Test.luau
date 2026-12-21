--!strict
-- Game passes (M14): what they change, and that the Store's data is complete.

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local IconConfig = require(Shared.IconConfig)
local Passes = require(Shared.Passes)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

local M = Config.Monetisation

return function(t: RunUnitTest.Context)
	local expect = t.expect

	t.test("without passes nothing changes", function()
		expect.equal(Passes.saleAmount(73, false), 73)
		expect.equal(Passes.deliverySeconds(31, false), 31)
		expect.equal(Passes.offerValue(120, false), 120)
	end)

	t.test("each pass does what the Store says", function()
		expect.equal(Passes.saleAmount(73, true), 146) -- double
		expect.equal(Passes.deliverySeconds(30, true), 15) -- half the time
		expect.equal(Passes.deliverySeconds(31, true), 16) -- whole seconds
		expect.equal(Passes.deliverySeconds(1, true), 1) -- never instant
		expect.near(Passes.offerValue(120, true), 132) -- 10% more
	end)

	t.test("the Store lists every pass once, with a name, price and icon", function()
		local listed: { [string]: boolean } = {}
		for _, key in M.Order do
			expect.falsy(listed[key])
			listed[key] = true
		end
		local ids: { [number]: boolean } = {}
		for key, pass in M.Passes do
			expect.truthy(listed[key])
			expect.truthy(#pass.Name > 0 and #pass.Description > 0 and pass.Price > 0)
			expect.truthy(IconConfig.hud(pass.Icon))
			expect.truthy(pass.Id >= 0 and pass.Id == math.floor(pass.Id))
			if pass.Id ~= 0 then
				expect.falsy(ids[pass.Id]) -- the same ID twice is a paste mistake
				ids[pass.Id] = true
			end
		end
	end)
end

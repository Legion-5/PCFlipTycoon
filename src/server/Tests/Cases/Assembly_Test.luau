--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Assembly = require(Shared.Assembly)
local Compatibility = require(Shared.Compatibility)
local Catalog = require(Shared.PartCatalog)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.Context)
	local expect = t.expect
	t.test("every part has a matching removal sequence", function()
		local view = Compatibility.emptyBuild()
		for _, def in Catalog.all() do
			local forward = Assembly.steps(def.category, false, view, def)
			local back = Assembly.steps(def.category, true, view, def)
			expect.truthy(#forward > 0)
			expect.equal(#forward, #back)
			if def.category == "CPU" then
				expect.equal(#forward, if def.includesCooler then 7 else 3)
				expect.equal(forward[1], "Raise lever")
				expect.equal(back[#back], "Lower lever")
			end
		end
	end)
	t.test("connect GPU power only when both ends exist", function()
		local view = Compatibility.emptyBuild()
		expect.equal(#Assembly.steps("PSU", false, view, nil), 3)
		expect.equal(#Assembly.steps("GPU", false, view, nil), 3)
		view.gpu = Catalog.byCategory("GPU")[1]
		view.psu = Catalog.byCategory("PSU")[1]
		for _, key in { "GPU", "PSU" } do
			expect.equal(Assembly.steps(key, false, view, nil)[4], "Connect GPU power")
			expect.equal(Assembly.steps(key, true, view, nil)[1], "Unplug GPU power")
		end
	end)
	t.test("reverse drive and panel order, route before tying", function()
		local view = Compatibility.emptyBuild()
		expect.deepEqual(Assembly.steps("Storage", true, view, nil),
			{ "Unplug power lead", "Unplug SATA data", "Undo screws", "Slide out drive" })
		expect.deepEqual(Assembly.steps("Panel", true, view, nil), { "Undo thumbscrews", "Slide panel off" })
		expect.deepEqual(Assembly.steps("Cables", false, view, nil), { "Route cables", "Tie bundle" })
	end)
end

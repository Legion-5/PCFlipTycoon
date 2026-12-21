--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local PartCatalog = require(Shared.PartCatalog)
local PartVisuals = require(Shared.PartVisuals)
local BuildLayout = require(Shared.BuildLayout)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.Context)
	t.test("Catalog models have unique keys and align with the bench", function()
		local seen: { [string]: boolean } = {}
		for _, def in PartCatalog.all() do
			t.expect.falsy(seen[def.modelName])
			seen[def.modelName] = true
			local model = PartVisuals.build(def)
			local slot = BuildLayout.slotCFrame(def.category, 1, nil, nil, def)
			model:PivotTo(slot)
			local mount = model:FindFirstChild("Mount", true)
			assert(mount and mount:IsA("Attachment"), def.id)
			t.expect.truthy(mount.WorldCFrame:FuzzyEq(slot, 0.0001))
			t.expect.truthy(model:FindFirstChild("Nameplate", true))
			model:Destroy()
		end
	end)

	t.test("stock cooling follows the CPU and cable ties stay local to one clone", function()
		local cpu = PartVisuals.build(assert(PartCatalog.get("cpu_quorin_duet_d210")))
		t.expect.truthy(cpu:FindFirstChild("StockCooler"))
		cpu:Destroy()
		local def = PartCatalog.byCategory("PSU")[1]
		local psu = PartVisuals.build(def)
		PartVisuals.tieCables(psu)
		t.expect.truthy(psu:FindFirstChild("CableTie"))
		local nextPsu = PartVisuals.build(def)
		t.expect.falsy(nextPsu:FindFirstChild("CableTie"))
		psu:Destroy()
		nextPsu:Destroy()
	end)

	t.test("Closing a case leaves the next clone open", function()
		local def = PartCatalog.byCategory("Case")[1]
		local first = PartVisuals.build(def)
		PartVisuals.setPanelClosed(first, true)
		local second = PartVisuals.build(def)
		t.expect.equal((second:FindFirstChild("SidePanel") :: BasePart).Transparency, 1)
		first:Destroy()
		second:Destroy()
	end)
end

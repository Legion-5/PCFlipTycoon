--!strict
-- Tests for Shared.BuildSteps: the build-mode checklist, slot indexes and
-- removal, using the real starter parts from the catalog.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BuildSteps = require(ReplicatedStorage.Shared.BuildSteps)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

-- A cheap complete starter PC (all tier 1, AX1 / DDR2, stock cooler).
local CASE = { uid = "case", partId = "case_towerworks_beige" }
local BOARD = { uid = "board", partId = "mb_ostrava_harbor2" }
local CPU = { uid = "cpu", partId = "cpu_quorin_duet_d210" }
local RAM1 = { uid = "ram1", partId = "ram_dynamo_2g_ddr2" }
local RAM2 = { uid = "ram2", partId = "ram_dynamo_1g_ddr2" }
local HDD = { uid = "hdd", partId = "sto_stackr_hdd_80" }
local PSU = { uid = "psu", partId = "psu_voltic_300" }

local function stateOf(steps: { BuildSteps.Step }, key: string): string
	for _, step in steps do
		if step.key == key then
			return step.state
		end
	end
	return "missing"
end

return function(t: RunUnitTest.Context)
	local expect = t.expect

	t.test("an empty bench asks for a case first", function()
		local steps = BuildSteps.steps({}, false)
		expect.equal(stateOf(steps, "Case"), "next")
		expect.equal(stateOf(steps, "Motherboard"), "locked")
		expect.equal(stateOf(steps, "Panel"), "locked")
	end)

	t.test("a stock-cooled CPU skips the cooler step", function()
		local steps = BuildSteps.steps({ CASE, BOARD, CPU }, false)
		expect.equal(stateOf(steps, "Cooler"), "skipped")
		expect.equal(stateOf(steps, "RAM"), "next")
	end)

	t.test("the GPU is optional once RAM is in", function()
		local steps = BuildSteps.steps({ CASE, BOARD, CPU, RAM1 }, false)
		expect.equal(stateOf(steps, "GPU"), "optional")
		expect.equal(stateOf(steps, "Storage"), "next")
	end)

	t.test("a CPU without graphics makes the card a required step", function()
		local cpu = { uid = "cpu", partId = "cpu_quorin_duet_d240" }
		local steps = BuildSteps.steps({ CASE, BOARD, cpu, RAM1 }, false)
		expect.equal(stateOf(steps, "GPU"), "next")
		expect.equal(stateOf(steps, "Storage"), "locked")
	end)

	t.test("a complete build can close its panel", function()
		local parts = { CASE, BOARD, CPU, RAM1, HDD, PSU }
		expect.truthy(BuildSteps.isComplete(parts))
		expect.equal(stateOf(BuildSteps.steps(parts, false), "Panel"), "next")
		expect.equal(stateOf(BuildSteps.steps(parts, true), "Panel"), "done")
	end)

	t.test("RAM sticks get slot indexes in install order", function()
		local parts = { CASE, BOARD, CPU, RAM1, RAM2 }
		local category, index = BuildSteps.slotOf(parts, "ram2")
		expect.equal(category, "RAM")
		expect.equal(index, 2)
		local _, missing = BuildSteps.slotOf(parts, "nope")
		expect.equal(missing, 0)
	end)

	t.test("removal follows the build in reverse", function()
		local parts = { CASE, BOARD, CPU, RAM1 }
		expect.falsy(BuildSteps.canRemove(parts, false, "board"))
		expect.truthy(BuildSteps.canRemove(parts, false, "ram1"))
		expect.falsy(BuildSteps.canRemove(parts, true, "ram1")) -- panel closed
		expect.falsy(BuildSteps.canRemove(parts, false, "nope"))
	end)
end

--!strict
-- Tests for M8: the tutorial's PC, the objective tracker, XP and unlocks, and
-- the side job for players who are stuck.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Compatibility = require(Shared.Compatibility)
local Objectives = require(Shared.Objectives)
local PartCatalog = require(Shared.PartCatalog)
local PostTest = require(Shared.PostTest)
local Progression = require(Shared.Progression)
local Selling = require(Shared.Selling)
local Types = require(Shared.Types)
local ProgressionService = require(script.Parent.Parent.Parent.Services.ProgressionService)
local JobService = require(script.Parent.Parent.Parent.Services.JobService)
local ProfileTemplate = require(script.Parent.Parent.Parent.Data.ProfileTemplate)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

local T = Config.Tutorial

local FULL_PC = {
	"case_towerworks_beige",
	"mb_ostrava_harbor2",
	"cpu_quorin_duet_d210",
	"ram_dynamo_2g_ddr2",
	"sto_stackr_hdd_80",
	"psu_voltic_300",
}

local function state(fields: { [string]: any }?): Objectives.State
	local out: { [string]: any } = {
		level = 1,
		offers = 0,
		boxes = 0,
		onTheWay = {},
		benchParts = {},
		panelClosed = false,
		inventory = {},
	}
	for key, value in fields or {} do
		out[key] = value
	end
	return out :: any
end

return function(t: RunUnitTest.Context)
	local expect = t.expect

	t.test("the tutorial PC works once its loose RAM is in", function()
		local view = Compatibility.emptyBuild()
		local parts: { PostTest.TestedPart } = {}
		local ids = table.clone(T.Parts) :: { string }
		table.insert(ids, 4, T.LoosePart)
		for i, id in ids do
			local def = PartCatalog.get(id) :: Types.PartDef
			expect.truthy(PartCatalog.isUnlocked(def, 1))
			local ok, reason = Compatibility.canInstall(view, def)
			if not ok then
				error(`{id} refused: {reason}`)
			end
			Compatibility.place(view, def)
			table.insert(parts, { uid = tostring(i), def = def, faults = {} })
		end
		expect.truthy((Compatibility.canClosePanel(view)))
		expect.equal((PostTest.plan(parts, 0)).outcome, "Pass")
	end)

	t.test("the first sale makes a profit at any fair offer", function()
		local priced = {}
		local ids = table.clone(T.Parts) :: { string }
		table.insert(ids, T.LoosePart)
		for _, id in ids do
			table.insert(priced, { def = PartCatalog.get(id) :: Types.PartDef, condition = T.Condition :: Types.Condition })
		end
		expect.truthy(T.Price < Config.Economy.StartCash)
		for i = 1, 50 do -- whatever its market noise turns out to be
			local goods: Selling.Goods = { id = "pc" .. i, parts = priced, isPc = true, passed = true, declaredFaulty = false, hasFault = false, score = 120 }
			expect.truthy(Selling.value(goods) * Config.Offers.BuyerTypes[T.Buyer].OfferMin > T.Price)
		end
	end)

	t.test("a new builder is told to buy a case first", function()
		local goal = Objectives.next(state())
		expect.equal(goal.key, "buyCase")
		expect.equal(goal.title, "Build your next PC")
		expect.contains(goal.hint, "$")
	end)

	t.test("the goal walks through a whole build", function()
		local have: { string } = {}
		local expected = { "buyCase", "buyMotherboard", "buyCPU", "buyRAM", "buyStorage", "buyPSU" }
		for i, key in expected do
			expect.equal(Objectives.next(state({ inventory = have })).key, key)
			table.insert(have, FULL_PC[i])
		end
		expect.equal(Objectives.next(state({ inventory = have })).key, "build")
		expect.equal(Objectives.next(state({ onTheWay = have })).key, "wait")
		expect.equal(Objectives.next(state({ benchParts = have })).key, "close")
	end)

	t.test("a CPU without graphics asks for a card, a bare one for a cooler", function()
		local parts = { "case_towerworks_beige", "mb_ostrava_harbor2", "cpu_quorin_duet_d240", "ram_dynamo_2g_ddr2" }
		expect.equal(Objectives.next(state({ inventory = parts })).key, "buyGPU")
		local bare = { "case_towerworks_midi", "mb_ostrava_ridge4", "cpu_quorin_corestack_c5" }
		expect.equal(Objectives.next(state({ inventory = bare, level = 6 })).key, "buyCooler")
	end)

	t.test("parts that don't fit don't count", function()
		-- An AX1 board with a BR2 CPU: still needs a CPU.
		local parts = { "case_towerworks_beige", "mb_ostrava_harbor2", "cpu_halvex_bi_b120" }
		expect.equal(Objectives.next(state({ inventory = parts })).key, "buyCPU")
	end)

	t.test("offers come first, then a finished PC, then parcels", function()
		local finished = { benchParts = FULL_PC, panelClosed = true, boxes = 2 }
		expect.equal(Objectives.next(state(finished)).key, "test")
		finished["testOutcome"] = "Pass"
		expect.equal(Objectives.next(state(finished)).key, "list")
		finished["testOutcome"] = "Shutdown"
		finished["faultPartId"] = "cpu_quorin_duet_d210"
		local fix = Objectives.next(state(finished))
		expect.equal(fix.key, "fix")
		expect.contains(fix.hint, (PartCatalog.get("cpu_quorin_duet_d210") :: Types.PartDef).name)
		finished["offers"] = 1
		expect.equal(Objectives.next(state(finished)).key, "offers")
		expect.equal(Objectives.next(state({ boxes = 1 })).key, "boxes")
	end)

	t.test("the next unlock follows the catalog levels", function()
		expect.contains(Objectives.nextUnlock(1), "Level 3")
		expect.contains(Objectives.nextUnlock(3), "Level 6")
		expect.contains(Objectives.nextUnlock(6), "Level 9")
		expect.equal(Objectives.nextUnlock(9), "More coming soon")
	end)

	t.test("the tutorial and first sale bring a player close to level 3", function()
		local R = Config.Progression.Rewards
		local xp = #T.Steps * R.TutorialStep + R.Build + R.TestPass + R.ListPc
		expect.truthy(Progression.levelForXp(xp) >= 2)
		expect.truthy(Progression.levelForXp(xp + 70 * R.SalePerDollar) >= 3)
	end)

	t.test("the same motherboard earns each PC reward once, even after reloading", function()
		local board: Types.PartInstance = {
			uid = "board", partId = FULL_PC[2], condition = "Good", trueCondition = "Good",
			revealed = true, faults = {}, cleanliness = 60, pasteFresh = false,
			cableManaged = false, acquiredAt = 0,
		}
		expect.falsy(ProgressionService.claim({}, "Build"))
		for _, kind in { "Build", "Test", "List" } do
			expect.truthy(ProgressionService.claim({ board }, kind))
			local http = game:GetService("HttpService")
			board = http:JSONDecode(http:JSONEncode(board))
			expect.falsy(ProgressionService.claim({ board }, kind))
		end
	end)

	t.test("job cooldown follows the save and expires at the deadline", function()
		local data: Types.ProfileData = table.clone(ProfileTemplate)
		expect.equal(JobService.cooldown(data, 100), 0)
		data.jobReadyAt = 100 + Config.Jobs.CooldownSeconds
		expect.equal(JobService.cooldown(table.clone(data), 110), Config.Jobs.CooldownSeconds - 10)
		expect.equal(JobService.cooldown(data, 100 + Config.Jobs.CooldownSeconds), 0)
	end)

	t.test("the side job opens for broke players only", function()
		local data = table.clone(ProfileTemplate)
		expect.truthy(JobService.means(data) >= Config.Jobs.StuckBelow) -- a fresh start isn't stuck
		data.cash = 10
		data.inventory = {}
		expect.truthy(JobService.means(data) < Config.Jobs.StuckBelow)
		-- Parts worth selling count.
		local inventory: { [string]: Types.PartInstance } = {}
		for i = 1, 5 do
			inventory["u" .. i] = {
				uid = "u" .. i,
				partId = "mb_ostrava_harbor2",
				condition = "Good",
				trueCondition = "Good",
				revealed = true,
				faults = {},
				cleanliness = 60,
				pasteFresh = false,
				cableManaged = false,
				acquiredAt = 0,
			}
		end
		data.inventory = inventory
		expect.truthy(JobService.means(data) >= Config.Jobs.StuckBelow)
	end)

	t.test("one job is enough to get building again", function()
		-- The dearest guaranteed starter PC costs just under $100 (StarterPc_Test).
		expect.truthy(Config.Jobs.Pay * 2 >= Config.Jobs.StuckBelow)
	end)
end

--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local PostTest = require(Shared.PostTest)
local Types = require(Shared.Types)
local Valuation = require(Shared.Valuation)
local TestParts = require(script.Parent.Parent.TestParts)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

local T = Config.Testing

-- A complete PC; `faults` maps a category to the faults its part carries.
local function pc(faults: { [string]: { Types.Fault } }?): { PostTest.TestedPart }
	local out: { PostTest.TestedPart } = {}
	for _, def in {
		TestParts.board("AX1", "DDR2", 2, 2, "ATX"),
		TestParts.cpu("AX1", true, 65, 40),
		TestParts.ram("DDR2", 5, 20),
		TestParts.gpu(200, 80, 50),
		TestParts.storage(5),
		TestParts.psu(400),
	} do
		table.insert(out, { uid = "p" .. #out + 1, def = def, faults = if faults then table.clone(faults[def.category] or {}) else {} })
	end
	return out
end

return function(t: RunUnitTest.Context)
	local expect = t.expect
	local clean = Valuation.benchmarkScore(TestParts.cpu("AX1", true, 65, 40), TestParts.gpu(200, 80, 50), { TestParts.ram("DDR2", 5, 20) })

	t.test("a healthy PC passes with one beep and its benchmark score", function()
		local plan = PostTest.plan(pc(), 0.5)
		expect.equal(plan.outcome, "Pass")
		expect.equal(plan.beep, "OK")
		expect.equal(plan.score, clean)
		expect.equal(plan.seconds, T.TestSeconds)
		expect.falsy(plan.artifacts)
	end)
	t.test("a dead PSU or board is silent, bad RAM beeps", function()
		expect.equal(PostTest.plan(pc({ PSU = { "NoBoot" } }), 0).outcome, "Silent")
		expect.equal(PostTest.plan(pc({ Motherboard = { "NoBoot" } }), 0).beep, "None")
		local ram = PostTest.plan(pc({ RAM = { "NoBoot" } }), 0)
		expect.equal(ram.outcome, "LongBeeps")
		expect.equal(ram.score, 0)
	end)
	t.test("a bad GPU shows blocks and a lower score", function()
		local plan = PostTest.plan(pc({ GPU = { "Artifacting" } }), 0)
		expect.equal(plan.outcome, "Artifacts")
		expect.equal(plan.beep, "Double")
		expect.truthy(plan.artifacts)
		expect.near(plan.score, clean * T.ArtifactScoreFactor, 0.51)
	end)
	t.test("random shutdown always comes before the score", function()
		for _, category in { "CPU", "PSU" } do
			for _, roll in { 0, 0.5, 1 } do
				local plan = PostTest.plan(pc({ [category] = { "RandomShutdown" } }), roll)
				expect.equal(plan.outcome, "Shutdown")
				expect.truthy(plan.seconds >= T.ShutdownMin and plan.seconds < T.TestSeconds)
			end
		end
	end)
	t.test("the earliest symptom wins with several faults", function()
		expect.equal(PostTest.plan(pc({ PSU = { "NoBoot" }, RAM = { "NoBoot" }, GPU = { "Artifacting" } }), 0).outcome, "Silent")
		expect.equal(PostTest.plan(pc({ RAM = { "NoBoot" }, CPU = { "RandomShutdown" } }), 0).outcome, "LongBeeps")
		local both = PostTest.plan(pc({ CPU = { "RandomShutdown" }, GPU = { "Artifacting" } }), 0)
		expect.equal(both.outcome, "Shutdown")
		expect.truthy(both.artifacts)
	end)
	t.test("every marketplace fault leads to a symptom that suspects its part", function()
		for category, faults in Config.Market.FaultsByCategory do
			for _, fault in faults do
				local plan = PostTest.plan(pc({ [category] = { fault :: Types.Fault } }), 0)
				local symptom = PostTest.symptom(plan.outcome)
				assert(symptom, `no symptom for {category} {fault}`)
				expect.truthy(table.find(symptom.suspects, category :: Types.Category))
			end
		end
	end)
	t.test("the plan never names the fault or the part", function()
		local plan: { [string]: any } = PostTest.plan(pc({ PSU = { "RandomShutdown" } }), 0) :: any
		for key in plan do
			expect.truthy(key == "outcome" or key == "beep" or key == "artifacts" or key == "score" or key == "seconds")
		end
	end)
	-- Owner rule: a fault belongs to one part, the hint is never wrong, and
	-- swapping the named part for a good one fixes it.
	local function find(parts: { PostTest.TestedPart }, uid: string?): (PostTest.TestedPart, number)
		for i, part in parts do
			if part.uid == uid then
				return part, i
			end
		end
		error(`the test blamed {uid}, which isn't in the PC`)
	end
	local everyFault: { { category: string, fault: Types.Fault } } = {}
	for category, faults in Config.Market.FaultsByCategory do
		for _, fault in faults do
			table.insert(everyFault, { category = category, fault = fault :: Types.Fault })
		end
	end

	t.test("swapping the named part for a good one fixes the PC", function()
		for _, case in everyFault do
			local parts = pc({ [case.category] = { case.fault } })
			local plan, blame = PostTest.plan(parts, 0.5)
			local part, index = find(parts, blame)
			expect.equal(part.def.category, case.category)
			expect.truthy(table.find((PostTest.symptom(plan.outcome) :: PostTest.Symptom).suspects, part.def.category))
			parts[index] = { uid = "new", def = part.def, faults = {} }
			local after, stillBlamed = PostTest.plan(parts, 0.5)
			expect.equal(after.outcome, "Pass")
			expect.equal(stillBlamed, nil)
		end
	end)

	t.test("a fault stays with its part, not with the PC", function()
		for _, case in everyFault do
			local parts = pc({ [case.category] = { case.fault } })
			local _, blame = PostTest.plan(parts, 0)
			local bad, index = find(parts, blame)
			parts[index] = { uid = "good", def = bad.def, faults = {} }
			expect.equal((PostTest.plan(parts, 0)).outcome, "Pass")
			parts[index] = bad -- the old one goes back in
			local _, again = PostTest.plan(parts, 0)
			expect.equal(again, bad.uid)
		end
	end)

	t.test("a faulty replacement is blamed itself", function()
		for _, case in everyFault do
			local parts = pc({ [case.category] = { case.fault } })
			local _, blame = PostTest.plan(parts, 0)
			local bad, index = find(parts, blame)
			parts[index] = { uid = "alsobad", def = bad.def, faults = { case.fault } }
			local _, second = PostTest.plan(parts, 0)
			expect.equal(second, "alsobad")
		end
	end)

	t.test("with several faults, each swap of the named part gets closer", function()
		for _, a in everyFault do
			for _, b in everyFault do
				local parts = pc({ [a.category] = { a.fault } })
				for _, part in parts do
					if part.def.category == b.category then
						table.insert(part.faults, b.fault)
					end
				end
				local swaps = 0
				while true do
					local plan, blame = PostTest.plan(parts, 0)
					if plan.outcome == "Pass" then
						break
					end
					local bad, index = find(parts, blame)
					expect.truthy(#bad.faults > 0) -- never an innocent part
					parts[index] = { uid = "s" .. swaps, def = bad.def, faults = {} }
					swaps += 1
					expect.truthy(swaps <= 2)
				end
			end
		end
	end)

	t.test("testing never changes a part's faults", function()
		local parts = pc({ CPU = { "RandomShutdown" }, GPU = { "Artifacting" } })
		for _ = 1, 5 do
			PostTest.plan(parts, 0.3)
		end
		local total = 0
		for _, part in parts do
			total += #part.faults
		end
		expect.equal(total, 2)
	end)

	t.test("score labels cover the whole range", function()
		expect.equal(PostTest.scoreLabel(0), "Basic PC")
		expect.equal(PostTest.scoreLabel(1000), "High-end PC")
	end)
end

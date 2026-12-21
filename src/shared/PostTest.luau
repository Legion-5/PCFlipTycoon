--!strict
-- What happens when a finished PC is powered on (GDD 5.5). Pure rules: the
-- server passes in the parts with their hidden faults and gets back a plan of
-- what the player sees and hears, and the one part that causes it. A fault
-- belongs to a part, never to the PC: swap the blamed part for a good one and
-- that symptom is gone. The plan itself never names the part, because clients
-- get it while the test still runs.

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)
local Valuation = require(script.Parent.Valuation)

local T = Config.Testing

local PostTest = {}

export type TestedPart = { uid: string, def: Types.PartDef, faults: { Types.Fault } }

export type Symptom = {
	outcome: Types.TestOutcome,
	title: string,
	seen: string, -- what the player notices
	suspects: { Types.Category },
	tip: string,
}

-- In the order the Diagnostics app lists them.
PostTest.Symptoms = table.freeze({
	{
		outcome = "Silent",
		title = "No picture, no beep",
		seen = "Fans spin for a moment, then everything stops.",
		suspects = { "PSU", "Motherboard" },
		tip = "Either the PSU or the board is dead. The test names which one.",
	},
	{
		outcome = "LongBeeps",
		title = "Three long beeps",
		seen = "No picture. The PC beeps three times and gives up.",
		suspects = { "RAM" },
		tip = "One stick of RAM is bad. The test names which one.",
	},
	{
		outcome = "Artifacts",
		title = "Coloured blocks",
		seen = "Two quick beeps, blocks on the screen and a low score.",
		suspects = { "GPU" },
		tip = "Swap the graphics card, or leave it out if the CPU has graphics.",
	},
	{
		outcome = "Shutdown",
		title = "Sudden shutdown",
		seen = "It boots, then cuts out during the benchmark.",
		suspects = { "PSU", "CPU" },
		tip = "Either the PSU or the CPU cuts out. The test names which one.",
	},
} :: { Symptom })

function PostTest.symptom(outcome: Types.TestOutcome): Symptom?
	for _, symptom in PostTest.Symptoms do
		if symptom.outcome == outcome then
			return symptom
		end
	end
	return nil
end

function PostTest.scoreLabel(score: number): string
	for _, entry in T.ScoreLabels do
		if score >= entry.Min then
			return entry.Label
		end
	end
	return ""
end

-- `roll` (0..1) picks the moment a RandomShutdown fault cuts the power. Also
-- returns the uid of the part to blame, or nil when the PC passes.
function PostTest.plan(parts: { TestedPart }, roll: number): (Types.TestPlan, string?)
	local cpu: Types.PartDef? = nil
	local gpu: Types.PartDef? = nil
	local ram: { Types.PartDef } = {}
	-- The first part found with each kind of trouble.
	local silent: string?, badRam: string?, artifacts: string?, shutdown: string? = nil, nil, nil, nil
	for _, part in parts do
		local category = part.def.category
		if category == "CPU" then
			cpu = part.def
		elseif category == "GPU" then
			gpu = part.def
		elseif category == "RAM" then
			table.insert(ram, part.def)
		end
		for _, fault in part.faults do
			if fault == "NoBoot" then
				if category == "RAM" then
					badRam = badRam or part.uid
				else
					silent = silent or part.uid
				end
			elseif fault == "Artifacting" then
				artifacts = artifacts or part.uid
			elseif fault == "RandomShutdown" then
				shutdown = shutdown or part.uid
			end
		end
	end

	-- With several faults the player meets the earliest one first: no power,
	-- then bad RAM, then whatever shows up once it runs.
	if silent then
		return { outcome = "Silent", beep = "None", artifacts = false, score = 0, seconds = T.SilentSeconds }, silent
	elseif badRam then
		return { outcome = "LongBeeps", beep = "Long", artifacts = false, score = 0, seconds = T.LongBeepsSeconds }, badRam
	end

	local score = Valuation.benchmarkScore(cpu, gpu, ram)
	if artifacts then
		score = math.floor(score * T.ArtifactScoreFactor + 0.5)
	end
	return {
		outcome = if shutdown then "Shutdown" elseif artifacts then "Artifacts" else "Pass",
		beep = if artifacts then "Double" else "OK",
		artifacts = artifacts ~= nil,
		score = score,
		seconds = if shutdown then T.ShutdownMin + (T.ShutdownMax - T.ShutdownMin) * math.clamp(roll, 0, 1) else T.TestSeconds,
	}, shutdown or artifacts
end

return PostTest

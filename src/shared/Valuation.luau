--!strict
-- Pure price and benchmark formulas (GDD 5.1). No state, no randomness: callers
-- pass in any random market noise, so results are repeatable and testable.
-- All money is whole dollars.

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

type PartDef = Types.PartDef
type Condition = Types.Condition

local Valuation = {}

local V = Config.Valuation

export type PricedPart = { def: PartDef, condition: Condition }

export type BuildQuality = {
	cableManaged: boolean?,
	cleaned: boolean?,
	pasteFresh: boolean?,
	finished: boolean?, -- a complete PC that passed its test, not a pile of parts
}

local function round(x: number): number
	return math.floor(x + 0.5)
end

-- Value multiplier for a condition (Broken 0.15 … Mint 1.00).
function Valuation.conditionMultiplier(condition: Condition): number
	local mult = V.ConditionMultiplier[condition]
	assert(mult, `[Valuation] unknown condition {condition}`)
	return mult
end

-- Unrounded value of one part, relative to its Good-condition baseValue.
local function rawPartValue(def: PartDef, condition: Condition): number
	local reference = Valuation.conditionMultiplier(V.ReferenceCondition :: Condition)
	return def.baseValue * Valuation.conditionMultiplier(condition) / reference
end

-- Market value of a single loose part, in whole dollars (at least MinPartValue).
function Valuation.partValue(def: PartDef, condition: Condition): number
	return math.max(V.MinPartValue, round(rawPartValue(def, condition)))
end

-- Build-quality bonus as a fraction (0 .. 0.12).
function Valuation.buildBonus(quality: BuildQuality?): number
	if not quality then
		return 0
	end
	local bonus = 0
	if quality.cableManaged then
		bonus += V.BuildBonus.CableManaged
	end
	if quality.cleaned then
		bonus += V.BuildBonus.Cleaned
	end
	if quality.pasteFresh then
		bonus += V.BuildBonus.PasteFresh
	end
	return bonus
end

-- Chassis premium from the case in a parts list (0 if there's no case).
function Valuation.casePremium(parts: { PricedPart }): number
	for _, part in parts do
		if part.def.category == "Case" then
			return V.CasePremiumByTier[part.def.tier] or 0
		end
	end
	return 0
end

-- Market value of a whole PC, in whole dollars:
--   Σ partValue × (1 + buildBonus + casePremium + finishedPremium) × noise × (1 − fault penalty)
-- `noise` is the per-PC market variation (1 = none); `hiddenFault` applies the
-- penalty for a PC sold with an undiscovered fault.
function Valuation.pcValue(parts: { PricedPart }, quality: BuildQuality?, noise: number?, hiddenFault: boolean?): number
	local sum = 0
	for _, part in parts do
		sum += rawPartValue(part.def, part.condition)
	end
	if sum <= 0 then
		return 0
	end
	local finished = if quality and quality.finished then V.FinishedPremium else 0
	local multiplier = (1 + Valuation.buildBonus(quality) + Valuation.casePremium(parts) + finished) * (noise or 1)
	if hiddenFault then
		multiplier *= 1 - V.HiddenFaultPenalty
	end
	return math.max(V.MinPartValue, round(sum * multiplier))
end

-- Combined RAM performance: sticks add up, capped.
function Valuation.ramPerf(ram: { PartDef }): number
	local total = 0
	for _, stick in ram do
		total += stick.perf
	end
	return math.min(V.RamPerfCap, total)
end

-- Benchmark score 0..1000 (GDD 5.1). No GPU = integrated graphics = 0 GPU perf.
function Valuation.benchmarkScore(cpu: PartDef?, gpu: PartDef?, ram: { PartDef }): number
	local w = V.BenchmarkWeights
	local cpuPerf = if cpu then cpu.perf else 0
	local gpuPerf = if gpu then gpu.perf else 0
	local raw = cpuPerf * w.CPU + gpuPerf * w.GPU + Valuation.ramPerf(ram) * w.RAM
	return math.clamp(round(raw * V.BenchmarkScale), 0, 100 * V.BenchmarkScale)
end

return Valuation

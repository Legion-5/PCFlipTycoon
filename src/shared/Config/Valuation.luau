--!strict
-- Market value and benchmark formulas (GDD 5.1). Used by src/shared/Valuation.

return table.freeze({
	-- Value multiplier by true condition.
	ConditionMultiplier = table.freeze({
		Broken = 0.15,
		Poor = 0.50,
		Fair = 0.75,
		Good = 0.90,
		Mint = 1.00,
	} :: { [string]: number }),

	-- Catalog baseValue is the price at this condition, so partValue(Good) = baseValue.
	ReferenceCondition = "Good",

	-- Every part is worth at least this much, even broken (scrap value).
	MinPartValue = 1,

	-- Build-quality bonus on a whole PC's value.
	BuildBonus = table.freeze({
		CableManaged = 0.05,
		Cleaned = 0.04,
		PasteFresh = 0.03,
	}),

	-- Chassis premium on a whole PC's value, by the case's tier (1..4).
	CasePremiumByTier = table.freeze({ 0, 0.02, 0.05, 0.08 }),

	-- Buyers pay more for a complete, tested PC than for its loose parts.
	FinishedPremium = 0.3,

	-- A PC sold with a hidden fault is worth this much less (the buyer finds it).
	HiddenFaultPenalty = 0.30,

	-- Benchmark score = (CPU perf × w + GPU perf × w + RAM perf × w) × Scale, 0..1000.
	BenchmarkWeights = table.freeze({ CPU = 0.55, GPU = 0.35, RAM = 0.10 }),
	BenchmarkScale = 10,
	-- RAM perf adds up across sticks, up to this cap.
	RamPerfCap = 100,
})

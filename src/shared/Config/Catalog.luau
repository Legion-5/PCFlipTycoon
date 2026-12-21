--!strict
-- Part catalog tunables: when each part unlocks, and how rare it is.
-- The parts themselves (prices, specs) are data in src/shared/PartCatalog.luau.

return table.freeze({
	-- Player level needed for each tier (GDD 5.9): tier 1 at L1, tier 2 at L2,
	-- tier 3 at L6, tier 4 (supplier era) at L9.
	UnlockLevelByTier = table.freeze({ 1, 2, 6, 9 }),

	-- Some categories open later than their tier (GDD 5.9): coolers and cases
	-- at L2, graphics cards at L3.
	CategoryMinLevel = table.freeze({
		Cooler = 2,
		Case = 2,
		GPU = 3,
	} :: { [string]: number }),

	-- Relative odds a marketplace listing rolls each rarity (used from M3).
	RarityWeights = table.freeze({
		Common = 60,
		Uncommon = 28,
		Rare = 10,
		Epic = 2,
	} :: { [string]: number }),
})

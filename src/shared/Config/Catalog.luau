--!strict
-- Part catalog tunables: when each part unlocks, and how rare it is.
-- The parts themselves (prices, specs) are data in src/shared/PartCatalog.luau.

return table.freeze({
	-- Player level needed for each tier (GDD 5.9). Levels only ever gate tiers,
	-- never a whole category: a PC needs a part from nearly all of them, so a
	-- locked category softlocks new players. Tier 1 must stay at level 1.
	UnlockLevelByTier = table.freeze({ 1, 3, 6, 9 }),

	-- Relative odds a marketplace listing rolls each rarity (used from M3).
	RarityWeights = table.freeze({
		Common = 60,
		Uncommon = 28,
		Rare = 10,
		Epic = 2,
	} :: { [string]: number }),
})

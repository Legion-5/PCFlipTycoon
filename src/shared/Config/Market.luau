--!strict
-- KerbSide marketplace (GDD 5.2). Every player has their own feed; the
-- "other buyers" who snap up good deals are simulated.

export type Band = { Weight: number, Min: number, Max: number }

return table.freeze({
	FeedSize = 48,
	RefreshSeconds = 30, -- a batch of old listings expires and new ones arrive
	RefreshMinCount = 6,
	RefreshMaxCount = 9,
	BulkQuantity = 2,
	VarietyAttempts = 4,
	BulkPriceFactor = 0.9,
	GoodFaultMin = 0.01,
	GoodFaultMax = 0.02,
	-- Initial feed: listings look like they were posted up to this long ago.
	InitialMaxAgeSeconds = 900,

	-- Cheap listings guaranteed in every feed, so a new player can buy something
	-- within the first minute (GDD 3: first purchase < 60 s).
	CheapPrice = 30,
	MinCheapListings = 5,

	-- Seller rating (stars) and how often each appears.
	SellerRatings = table.freeze({
		{ Rating = 1.0, Weight = 3 },
		{ Rating = 1.5, Weight = 4 },
		{ Rating = 2.0, Weight = 6 },
		{ Rating = 2.5, Weight = 8 },
		{ Rating = 3.0, Weight = 12 },
		{ Rating = 3.5, Weight = 15 },
		{ Rating = 4.0, Weight = 16 },
		{ Rating = 4.5, Weight = 12 },
		{ Rating = 5.0, Weight = 6 },
	}),

	-- Every feed can supply one complete tier 1 PC that works (no softlock).
	-- Its parts ask at most baseValue × this, so it costs about $100 at worst.
	StarterMaxPriceFactor = 1.1,

	-- Category mix of single-part listings.
	CategoryWeights = table.freeze({
		CPU = 16,
		Motherboard = 14,
		RAM = 18,
		GPU = 12,
		Storage = 14,
		PSU = 12,
		Case = 7,
		Cooler = 7,
	} :: { [string]: number }),

	-- Which tiers random listings are, by the best tier the player has unlocked.
	-- New parts must be common enough to build a whole PC from them (M13);
	-- rarity then decides between the parts of one tier.
	TierWeights = table.freeze({
		{ 100 },
		{ 45, 55 },
		{ 25, 30, 45 },
		{ 15, 20, 30, 35 },
	} :: { { number } }),

	-- True condition of a single part.
	ConditionWeights = table.freeze({
		Broken = 5,
		Poor = 16,
		Fair = 32,
		Good = 33,
		Mint = 14,
	} :: { [string]: number }),

	-- Misleading listings: the shown condition is one step better than the
	-- truth with chance MisleadFactor × (1 − sellerRating / 5).
	MisleadFactor = 0.35,

	-- Hidden fault chance: FaultChanceAt5Stars at 5★ up to FaultChanceAt1Star at 1★.
	FaultChanceAt5Stars = 0.06,
	FaultChanceAt1Star = 0.22,
	-- Which faults each category can have. Categories not listed never fault.
	FaultsByCategory = table.freeze({
		RAM = { "NoBoot" },
		PSU = { "NoBoot", "RandomShutdown" },
		Motherboard = { "NoBoot" },
		GPU = { "Artifacting" },
		CPU = { "RandomShutdown" },
	} :: { [string]: { string } }),
	-- A part whose true condition is Broken always has a fault (if its category can).
	BrokenAlwaysFaulty = true,

	-- Asking price = market value (at the shown condition) × a factor from one band.
	PriceBands = table.freeze({
		{ Weight = 15, Min = 0.50, Max = 0.69 }, -- a deal
		{ Weight = 60, Min = 0.80, Max = 1.05 }, -- fair
		{ Weight = 25, Min = 1.05, Max = 1.30 }, -- overpriced
	} :: { Band }),

	-- Good deals get taken by "other buyers" (GDD 5.2).
	GoodDealRatio = 0.70, -- price below this share of market value...
	GoodDealMinSellerRating = 3.5, -- ...from a seller rated at least this
	GoodDealTtlMin = 60, -- seconds before someone else buys it
	GoodDealTtlMax = 150,

	-- Junk PCs: whole machines with one part missing (GDD 6.4).
	JunkPcChance = 0.04, -- share of new listings that are junk PCs
	JunkPcMaxTier = 2, -- best parts inside a junk PC (and never above the player's level)
	JunkPcGpuChance = 0.4,
	JunkPcMaxRamSticks = 2,
	JunkPcGapWeights = table.freeze({ RAM = 60, PSU = 40 } :: { [string]: number }),
	JunkPcConditionWeights = table.freeze({
		Broken = 10,
		Poor = 45,
		Fair = 35,
		Good = 10,
	} :: { [string]: number }),
	-- Each part inside a junk PC: chance its true condition is a step worse / better.
	JunkPartWorseChance = 0.25,
	JunkPartBetterChance = 0.15,
	JunkFaultScale = 0.5, -- per-part fault chance × this
	JunkPriceMin = 0.55, -- share of the machine's market value
	JunkPriceMax = 0.95,
	JunkGenerateAttempts = 6,

	-- Buying
	DeliveryMinSeconds = 20, -- GDD 5.3 (M4 spawns the box)
	DeliveryMaxSeconds = 45,
	MaxPendingOrders = 10,

	-- Fictional sellers.
	SellerNames = table.freeze({
		"techdad_77", "garage_gary", "Mx_Byte", "retro.rina", "pc_scrapper", "LANparty_Lou",
		"quiet_quill", "bitbucket_bo", "dusty_drives", "Ola_fixes", "cheapchips", "mom_cleaning_out",
		"ketchup_kev", "nora.n", "Vintage_Volts", "smoothbrain_sam", "ThriftyTam", "deskclearout",
		"overclock_ollie", "uni_leaver", "boxofwires", "Pixel_Priya", "the_real_ray", "junkdrawer_jo",
	}),

	-- Listing descriptions, by the condition the seller claims.
	Blurbs = table.freeze({
		Mint = { "Like new, barely used.", "Opened but never installed.", "Spare from an upgrade, spotless." },
		Good = { "Works great, upgraded my rig.", "Pulled from a working PC.", "No issues, light dust." },
		Fair = { "Works, some wear.", "Used daily for years, still going.", "Bit dusty, should be fine." },
		Poor = { "Untested, sold as is.", "Was in a closet for ages.", "Might need a clean." },
		Broken = { "For parts only. Doesn't work.", "Dead, maybe fixable?", "Spares or repair." },
	} :: { [string]: { string } }),
	JunkBlurbs = table.freeze({
		"Old family PC, clearing out.",
		"Stopped using it, missing a part.",
		"Grandpa's computer. Untested.",
		"Office clear-out, sold as seen.",
	}),
})

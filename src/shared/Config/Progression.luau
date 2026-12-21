--!strict
-- XP curve: xpForLevel(n) = round(XpBase * (n - 1) ^ XpExponent), cumulative.
-- See docs/GDD.md 5.9. What levels unlock is in Config.Catalog.

return table.freeze({
	XpBase = 35,
	XpExponent = 1.41,
	MaxLevel = 50,

	-- XP rewards. Building, testing and listing count once per PC (its
	-- motherboard remembers), so taking a PC apart and rebuilding earns nothing.
	Rewards = table.freeze({
		Build = 15, -- side panel closed
		TestPass = 10,
		ListPc = 5,
		SalePerDollar = 0.1,
		TutorialStep = 10,
		SideJob = 10,
	}),
})

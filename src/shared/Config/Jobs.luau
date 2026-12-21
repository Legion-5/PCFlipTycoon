--!strict
-- The neighbour's PC: a side job for players who are stuck (GDD 5.12). They
-- describe a symptom on the phone; the player says which part is broken.

return table.freeze({
	-- Offered when cash + everything the player could sell is below this. A
	-- starter PC costs about $100 at worst (Config.Market.StarterMaxPriceFactor).
	StuckBelow = 100,
	SellShare = 0.7, -- what a stuck player can count on getting for their stuff
	Pay = 55,
	Questions = 3, -- right answers needed
	Choices = 4,
	CooldownSeconds = 180,
	WrongPauseSeconds = 3,
	CheckSeconds = 5,
	Neighbours = table.freeze({ "Mrs. Alder", "Old Pete", "Nell next door", "The twins at 14", "Mr. Osei" }),
})

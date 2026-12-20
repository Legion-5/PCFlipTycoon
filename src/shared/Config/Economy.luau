--!strict
-- Money and reputation basics. Marketplace, offers and unlock costs are
-- added in their own Config modules as those milestones are built.

return table.freeze({
	StartCash = 150, -- dollars a brand-new player starts with
	MaxCash = 1_000_000_000, -- hard ceiling, protects against runaway bugs
	LedgerMax = 200, -- transactions kept in the save for the Bank app

	StartRating = 3.0, -- seller rating (stars) for a new player
	RatingMin = 1.0,
	RatingMax = 5.0,
})

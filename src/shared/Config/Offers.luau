--!strict
-- Selling: offers from NPC buyers (GDD 5.6–5.8). BuyerService (M7) will use
-- these; until then only the economy simulation (Tests/EconomySim) does.

export type BuyerType = { Weight: number, OfferMin: number, OfferMax: number, MinScore: number?, Scam: boolean? }

return table.freeze({
	ListingSlots = 2,
	-- Seconds between offers on a listing priced at market value or less.
	IntervalMin = 25,
	IntervalMax = 60,
	OverpriceSlowdown = 2.5, -- interval × (1 + max(0, ask/market − 1) × this)

	-- Offer as a share of market value, and how often each type shows up.
	BuyerTypes = table.freeze({
		Lowballer = { Weight = 25, OfferMin = 0.60, OfferMax = 0.75 },
		Fair = { Weight = 35, OfferMin = 0.85, OfferMax = 1.00 },
		Impatient = { Weight = 15, OfferMin = 0.80, OfferMax = 0.95 },
		Collector = { Weight = 5, OfferMin = 1.10, OfferMax = 1.30, MinScore = 600 },
		Scammer = { Weight = 20, OfferMin = 0.95, OfferMax = 1.05, Scam = true },
	} :: { [string]: BuyerType }),

	-- The buyer walks in and carries the PC away.
	PickupMin = 8,
	PickupMax = 15,
})

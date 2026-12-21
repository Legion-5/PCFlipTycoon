--!strict
-- Selling: player listings, offers from NPC buyers, haggling and pickup
-- (GDD 5.6–5.8, 5.11). The rules that use these are in src/shared/Selling.

export type BuyerType = {
	Weight: number, -- how often this type shows up
	OfferMin: number, -- opening offer, as a share of what the item is worth
	OfferMax: number,
	LimitMin: number, -- the most they'd pay, as a share of the same (hidden)
	LimitMax: number,
	PatienceMin: number, -- 0..100 (hidden); each refused counter costs some
	PatienceMax: number,
	MinScore: number?, -- only wants PCs with at least this benchmark score
	Scam: boolean?, -- asks you to ship first and never pays
	OverAsk: boolean?, -- may offer more than the asking price
	Seconds: number?, -- the offer expires after this (default OfferSeconds)
	QuickBonus: number?, -- extra share for an answer within QuickSeconds
}

return table.freeze({
	-- Listings
	ListingSlots = 2, -- for sale at the same time (Stage 2 adds more)
	MaxEntries = 4, -- for sale + stored; one spot each in the sale corner
	ListingSeconds = 480, -- play time a listing stays up before it's stored
	AskMin = 0.40, -- asking price range, as a share of the market estimate
	AskMax = 2.00,
	FewBuyersAbove = 1.10, -- the app warns above this
	MarketNoise = 0.10, -- each item's market value varies by up to this
	FaultyDiscount = 0.30, -- declared faulty: worth this much less

	-- Offers
	IntervalMin = 25, -- seconds between offers at market price
	IntervalMax = 60,
	OverpriceSlowdown = 2.5, -- interval × (1 + (ask/market − 1) × this)
	UnderpriceMinShare = 0.6, -- cheap listings: interval × ask/market, at least this
	RatingSpeedup = 0.05, -- per star above 3
	PriceAnchor = 0.25, -- asking above (below) market moves offers by this share of the difference
	PriceAnchorMax = 0.10,
	MaxOpenOffers = 3, -- per listing
	OfferSeconds = 180,
	ClosedOffersKept = 6, -- finished chats still shown in Messages

	-- Haggling
	PatienceLossMin = 15,
	PatienceLossMax = 25,
	GreedyAbove = 1.25, -- a counter this far above their limit...
	GreedyExtraLoss = 20, -- ...costs extra patience
	CounterMinSeconds = 45, -- an answered offer stays open at least this long

	QuickSeconds = 15,
	-- No scammers until the player has sold this many things.
	ScamMinSales = 1,

	BuyerTypes = table.freeze({
		Lowballer = { Weight = 25, OfferMin = 0.60, OfferMax = 0.75, LimitMin = 0.78, LimitMax = 0.90, PatienceMin = 45, PatienceMax = 75 },
		Fair = { Weight = 35, OfferMin = 0.85, OfferMax = 1.00, LimitMin = 1.00, LimitMax = 1.12, PatienceMin = 60, PatienceMax = 90 },
		Impatient = { Weight = 15, OfferMin = 0.80, OfferMax = 0.95, LimitMin = 0.95, LimitMax = 1.05, PatienceMin = 25, PatienceMax = 50, Seconds = 45, QuickBonus = 0.05 },
		Collector = { Weight = 5, OfferMin = 1.10, OfferMax = 1.30, LimitMin = 1.30, LimitMax = 1.45, PatienceMin = 70, PatienceMax = 95, MinScore = 600, OverAsk = true },
		Scammer = { Weight = 20, OfferMin = 0.95, OfferMax = 1.05, LimitMin = 9, LimitMax = 9, PatienceMin = 100, PatienceMax = 100, Scam = true },
	} :: { [string]: BuyerType }),

	-- Seller rating (stars)
	RatingHonest = 0.10, -- sold as described: tested, or declared faulty
	RatingHiddenFault = -0.25, -- sold untested and it was faulty
	RatingScammed = -0.40,
	RatingCollector = 0.10,

	-- Offers while the player is away (GDD 5.11)
	OfflineMaxSeconds = 7200,
	OfflineMaxPerListing = 3,
	OfflineMaxTotal = 8,
	OfflineOfferSeconds = 600, -- time to answer them after joining

	-- Pickup. All positions are in the bedroom's own space (door at -Z).
	SaleSpots = table.freeze({
		CFrame.new(5.3, 0.7, -9.0) * CFrame.Angles(0, math.pi, 0),
		CFrame.new(8.8, 0.7, -9.0) * CFrame.Angles(0, math.pi, 0),
		CFrame.new(12.2, 0.7, -9.0) * CFrame.Angles(0, math.pi, 0),
		CFrame.new(12.9, 0.7, -5.4) * CFrame.Angles(0, math.pi / 2, 0),
	}),
	BuyerPath = table.freeze({ -- street → past the open door → sale corner
		Vector3.new(0, 0.7, -33),
		Vector3.new(0, 0.7, -9),
		Vector3.new(0.6, 0.7, -3.6),
		Vector3.new(4.6, 0.7, -3.6),
	}),
	BuyerStandOff = 2.6, -- studs in front of the item
	BuyerWalkSpeed = 10,
	BuyerGrabSeconds = 1.2,
	BuyerVariants = 5, -- different-looking buyers
	BuyerViewDistance = 150, -- clients further away don't animate the visit
})

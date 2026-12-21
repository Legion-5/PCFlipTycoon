--!strict
-- The Store's game passes (PLAN M14). A human creates each pass in the Creator
-- Dashboard (Monetization > Passes) and puts its ID here. While an ID is 0 the
-- pass can't be bought; with every ID at 0 the Store button is hidden in live
-- servers.

export type Pass = {
	Id: number,
	Name: string,
	Description: string,
	Price: number, -- Robux, shown until Roblox reports the player's real price
	Icon: string, -- a key of IconConfig.Hud
}

local Passes: { [string]: Pass } = {
	DoubleCash = {
		Id = 2129572420,
		Name = "2x Cash",
		Description = "Buyers pay you double for every PC and part.",
		Price = 149,
		Icon = "Cash",
	},
	ExpressDelivery = {
		Id = 2129850666,
		Name = "Express Delivery",
		Description = "Your KerbSide parcels arrive in half the time.",
		Price = 49,
		Icon = "Sprint",
	},
	VipSeller = {
		Id = 2132334730,
		Name = "VIP Seller",
		Description = "Buyers offer 10% more, and your name turns gold.",
		Price = 199,
		Icon = "Star",
	},
}

return table.freeze({
	Passes = table.freeze(Passes),
	Order = table.freeze({ "DoubleCash", "VipSeller", "ExpressDelivery" }), -- top to bottom in the Store

	SaleMultiplier = 2, -- 2x Cash
	DeliveryFactor = 0.5, -- Express Delivery: share of the normal time
	OfferBonus = 0.1, -- VIP Seller: buyers value everything this much higher

	-- Ownership can end (a free trial, a refund), so it's asked again and again
	-- and never saved.
	RefreshSeconds = 60,
	RetrySeconds = table.freeze({ 1, 3, 8 }), -- after a failed first check
})

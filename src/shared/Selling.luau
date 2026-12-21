--!strict
-- Rules for selling to NPC buyers (GDD 5.6, 5.7). Pure: randomness comes from
-- the Random passed in. The server uses these for real offers; the economy
-- simulation uses the same ones.

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)
local Valuation = require(script.Parent.Valuation)

local O = Config.Offers

local Selling = {}

-- Something for sale, with the truth about it. Server only.
export type Goods = {
	id: string, -- decides its market noise
	parts: { Valuation.PricedPart }, -- a PC's parts, or one part
	isPc: boolean,
	quality: Valuation.BuildQuality?,
	passed: boolean, -- passed Power On (a PC, or a part from a PC that did)
	declaredFaulty: boolean, -- the seller says it's faulty
	hasFault: boolean, -- it really is
	score: number, -- benchmark, 0 for loose parts
}

export type Negotiation = { price: number, limit: number, patience: number, scam: boolean }

export type CounterKind = "Accepted" | "CounterBack" | "Final" | "WalkedAway" | "ScamYes"
export type CounterResult = { kind: CounterKind, price: number, patience: number }

local function round(x: number): number
	return math.floor(x + 0.5)
end

-- The same item always gets the same market noise, so quotes don't jump.
function Selling.noise(id: string): number
	local hash = 5381
	for i = 1, #id do
		hash = (hash * 33 + string.byte(id, i)) % 2147483647
	end
	return 1 + (Random.new(hash):NextNumber() * 2 - 1) * O.MarketNoise
end

local function price(goods: Goods, faulty: boolean): number
	local noise = Selling.noise(goods.id)
	if goods.isPc then
		local quality: Valuation.BuildQuality = if goods.quality then table.clone(goods.quality) else {}
		quality.finished = goods.passed and not goods.declaredFaulty
		return Valuation.pcValue(goods.parts, quality, noise, faulty)
	end
	local part = goods.parts[1]
	local value = Valuation.partValue(part.def, part.condition) * noise
	return math.max(1, round(if faulty then value * (1 - O.FaultyDiscount) else value))
end

-- What the seller is shown. Never reflects a fault they don't know about.
function Selling.estimate(goods: Goods): number
	return price(goods, goods.declaredFaulty)
end

-- What it's worth to buyers, who do notice a fault.
function Selling.value(goods: Goods): number
	return price(goods, goods.declaredFaulty or goods.hasFault)
end

-- Lowest and highest asking price for an estimate.
function Selling.askRange(estimate: number): (number, number)
	local low = math.max(1, math.ceil(estimate * O.AskMin))
	return low, math.max(low, math.floor(estimate * O.AskMax))
end

-- Seconds until the next offer on a listing.
function Selling.offerInterval(rng: Random, ask: number, estimate: number, rating: number): number
	local ratio = ask / math.max(1, estimate)
	local seconds = O.IntervalMin + rng:NextNumber() * (O.IntervalMax - O.IntervalMin)
	if ratio > 1 then
		seconds *= 1 + (ratio - 1) * O.OverpriceSlowdown
	else
		seconds *= math.max(O.UnderpriceMinShare, ratio)
	end
	return seconds / (1 + O.RatingSpeedup * math.max(0, rating - 3))
end

-- Picks who writes. Keys are sorted so a seed always gives the same buyer.
function Selling.rollBuyer(rng: Random, score: number, allowScam: boolean): string
	local names: { string } = {}
	local total = 0
	for name, buyer in O.BuyerTypes do
		if score >= (buyer.MinScore or 0) and (allowScam or not buyer.Scam) then
			table.insert(names, name)
			total += buyer.Weight
		end
	end
	table.sort(names)
	local roll = rng:NextNumber() * total
	for _, name in names do
		roll -= O.BuyerTypes[name].Weight
		if roll <= 0 then
			return name
		end
	end
	return names[#names]
end

-- A buyer's opening offer and hidden limits.
function Selling.open(rng: Random, buyerType: string, value: number, estimate: number, ask: number): Negotiation
	local buyer = O.BuyerTypes[buyerType]
	local anchor = math.clamp((ask / math.max(1, estimate) - 1) * O.PriceAnchor, -O.PriceAnchorMax, O.PriceAnchorMax)
	local share = buyer.OfferMin + rng:NextNumber() * (buyer.OfferMax - buyer.OfferMin) + anchor
	local offer = math.max(1, round(value * share))
	if not buyer.OverAsk then
		offer = math.min(offer, ask)
	end
	local limit = round(value * (buyer.LimitMin + rng:NextNumber() * (buyer.LimitMax - buyer.LimitMin) + anchor))
	return {
		price = offer,
		limit = math.max(offer, limit),
		patience = rng:NextInteger(buyer.PatienceMin, buyer.PatienceMax),
		scam = buyer.Scam == true,
	}
end

-- The seller asks for `amount` instead. Within the buyer's limit it's accepted
-- with a chance equal to their patience; otherwise they come back halfway,
-- hold at their limit, or leave once their patience is gone.
function Selling.counter(rng: Random, state: Negotiation, amount: number): CounterResult
	if state.scam then
		return { kind = "ScamYes", price = amount, patience = state.patience } -- anything goes: they won't pay
	end
	if amount <= state.limit and rng:NextNumber() * 100 < state.patience then
		return { kind = "Accepted", price = amount, patience = state.patience }
	end
	local loss = rng:NextInteger(O.PatienceLossMin, O.PatienceLossMax)
	if amount > state.limit * O.GreedyAbove then
		loss += O.GreedyExtraLoss
	end
	local patience = state.patience - loss
	if patience <= 0 then
		return { kind = "WalkedAway", price = state.price, patience = 0 }
	end
	local middle = math.min(state.limit, round((state.price + amount) / 2))
	if middle <= state.price then
		return { kind = "Final", price = state.price, patience = patience }
	end
	return { kind = if middle >= state.limit then "Final" else "CounterBack", price = middle, patience = patience }
end

-- Pickup walk ------------------------------------------------------------------

-- Points from the street to in front of a sale spot (bedroom space). Server
-- and clients both work out the timing from this.
function Selling.buyerPath(spot: number): { Vector3 }
	local points = table.clone(O.BuyerPath) :: { Vector3 }
	local frame = O.SaleSpots[spot]
	-- Items face the room, along the spot's -Z.
	local front = frame.Position + frame.LookVector * O.BuyerStandOff
	table.insert(points, Vector3.new(front.X, points[1].Y, front.Z))
	return points
end

-- Seconds from the buyer appearing until they have the item in their hands.
function Selling.pickupSeconds(spot: number): number
	local points = Selling.buyerPath(spot)
	local length = 0
	for i = 2, #points do
		length += (points[i] - points[i - 1]).Magnitude
	end
	return length / O.BuyerWalkSpeed + O.BuyerGrabSeconds
end

-- Rating change after a finished sale (GDD 5.8).
function Selling.ratingChange(goods: Goods, buyerType: string): number
	local change = 0
	if goods.hasFault and not goods.declaredFaulty then
		change = O.RatingHiddenFault
	elseif goods.passed or goods.declaredFaulty then
		change = O.RatingHonest
	end
	if buyerType == "Collector" and change >= 0 then
		change += O.RatingCollector
	end
	return change
end

export type TestedLabel = Types.TestedLabel

return Selling

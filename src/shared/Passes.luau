--!strict
-- What the game passes do, as pure rules. The server decides who owns a pass
-- (GamePassService) and publishes it as a player attribute, which the client
-- only uses to show things.

local Config = require(script.Parent.Config)

local M = Config.Monetisation

local Passes = {}

-- The player attribute that says a pass is active.
function Passes.attribute(key: string): string
	assert(M.Passes[key], `[Passes] unknown pass {key}`)
	return "Pass_" .. key
end

function Passes.owns(player: Player, key: string): boolean
	return player:GetAttribute(Passes.attribute(key)) == true
end

-- What a sale pays out.
function Passes.saleAmount(price: number, doubleCash: boolean): number
	return if doubleCash then price * M.SaleMultiplier else price
end

-- Whole seconds until a parcel arrives.
function Passes.deliverySeconds(seconds: number, express: boolean): number
	return if express then math.max(1, math.ceil(seconds * M.DeliveryFactor)) else seconds
end

-- What an item is worth to buyers.
function Passes.offerValue(value: number, vip: boolean): number
	return if vip then value * (1 + M.OfferBonus) else value
end

-- True when a player could buy at least one pass.
function Passes.anyForSale(): boolean
	for _, pass in M.Passes do
		if pass.Id ~= 0 then
			return true
		end
	end
	return false
end

return Passes

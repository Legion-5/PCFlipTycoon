--!strict
-- My Listings (GDD 8, screen 14). The selling side arrives in M7; for now the
-- window explains what will appear here.

local Placeholder = require(script.Parent.Placeholder)
local AppTypes = require(script.Parent.AppTypes)

local def: AppTypes.AppDef = {
	id = "MyListings",
	title = "My Listings",
	iconLabel = "My Listings",
	iconCode = "SELL",
	size = Vector2.new(560, 340),
	create = function(ctx: AppTypes.AppContext): AppTypes.App
		return Placeholder.create(ctx, "Nothing listed yet", "Build a PC, test it, then list it here. Buyers send offers to Messages.")
	end,
}

return def

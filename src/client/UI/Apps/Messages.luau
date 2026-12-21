--!strict
-- Messages (GDD 8, screen 15). Buyer chats and offers arrive in M7.

local Placeholder = require(script.Parent.Placeholder)
local AppTypes = require(script.Parent.AppTypes)

local def: AppTypes.AppDef = {
	id = "Messages",
	title = "Messages",
	iconLabel = "Messages",
	iconCode = "MSG",
	size = Vector2.new(560, 340),
	create = function(ctx: AppTypes.AppContext): AppTypes.App
		return Placeholder.create(ctx, "No messages", "When you list something, buyers will message you here with offers.")
	end,
}

return def

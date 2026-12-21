--!strict
-- A simple "nothing here yet" app body, used by apps whose systems arrive in
-- later milestones (My Listings and Messages in M7).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage:WaitForChild("Shared").Theme)

local Retro = require(script.Parent.Parent.Retro)
local AppTypes = require(script.Parent.AppTypes)

local Placeholder = {}

function Placeholder.create(ctx: AppTypes.AppContext, heading: string, body: string): AppTypes.App
	local field = Retro.field({
		Size = UDim2.fromScale(1, 1),
		Parent = ctx.content,
	})
	Retro.label({
		text = heading,
		size = UDim2.new(1, -40, 0, 30),
		position = UDim2.new(0.5, 0, 0.5, -40),
		anchor = Vector2.new(0.5, 0.5),
		bold = true,
		textSize = Retro.TitleText,
		alignX = Enum.TextXAlignment.Center,
	}).Parent = field
	Retro.label({
		text = body,
		size = UDim2.new(1, -60, 0, 80),
		position = UDim2.new(0.5, 0, 0.5, 20),
		anchor = Vector2.new(0.5, 0.5),
		wrap = true,
		color = Theme.Retro.TextDim,
		alignX = Enum.TextXAlignment.Center,
		alignY = Enum.TextYAlignment.Top,
	}).Parent = field
	return {
		destroy = function()
			field:Destroy()
		end,
	}
end

return Placeholder

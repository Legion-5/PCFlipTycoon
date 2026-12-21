--!strict
-- Parcels: arrival at the door, carrying, opening at the bench, trash (GDD 5.3).
-- Delivery times are in Config.Market (set when you buy).

return table.freeze({
	TickSeconds = 1, -- how often pending orders are checked

	-- Boxes at the door: these spots (studs, X and Z from Bedroom.Door.DeliveryPoint,
	-- +Z into the room). When all are taken, boxes stack on them.
	DoorSlots = table.freeze({
		Vector2.new(0, 0),
		Vector2.new(-3.6, 0),
		Vector2.new(0, 3.6),
		Vector2.new(-3.6, 3.6),
		Vector2.new(3.6, 3.6),
		Vector2.new(-7.2, 3.6),
	}),
	StackHeight = 3.2, -- studs per stacked layer

	-- Carrying (one box at a time in Stage 1; the Stage 2 cart carries 3)
	CarrySpeedMultiplier = 0.7, -- walk speed while carrying
	CarryOffset = CFrame.new(0, 0.4, -2.1), -- from the HumanoidRootPart, box centre
	PlaceRange = 10, -- studs from the bench to put a box down (server check)

	-- Prompts on boxes
	PromptDistance = 8,

	-- Opening
	TrashRefund = 2, -- dollars for an empty box (GDD 5.3)
	FlapOpenDegrees = 115,
	FlapSeconds = 0.5,
	PopHeight = 2.4, -- studs the unboxed part floats up
	PopRiseSeconds = 0.5,
	PopSeconds = 1.6, -- then it fades
	PopSpread = 1.5, -- studs between parts popping out of one box
	PopMaxSize = 1.8, -- studs; bigger parts are shown smaller

	-- Attributes on box models (read by the client)
	BoxFolderName = "Boxes", -- a folder inside each plot
})

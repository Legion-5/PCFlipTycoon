--!strict
-- Character movement: walk / sprint speeds and the sprint feel.
-- Sprinting is unlimited (no stamina): this is a calm tycoon.

return table.freeze({
	WalkSpeed = 16,
	SprintSpeed = 26,
	SpeedTweenSeconds = 0.25,

	-- Camera field of view widens a little while sprinting.
	BaseFieldOfView = 70,
	SprintFieldOfViewBoost = 8,
	FieldOfViewTweenSeconds = 0.35,

	-- Gamepad sprint is a toggle (click the left stick). It switches itself off
	-- after the player has stood still this long.
	GamepadIdleStopSeconds = 0.4,

	-- The server sets this player attribute to true to block sprinting
	-- (e.g. while carrying a box in M4).
	ServerBlockAttribute = "SprintBlocked",

	-- Mobile sprint toggle, placed just above Roblox's jump button.
	TouchButton = table.freeze({
		SizeRatio = 0.62, -- of the jump button's size
		MinSize = 56, -- px; stays above the 44 px touch target minimum
		Gap = 12, -- px between our button and the jump button
		-- Roblox's own jump-button layout, used if the jump button can't be found.
		SmallScreenMaxAxis = 500,
		SmallJumpSize = 70,
		SmallJumpOffset = Vector2.new(-95, -90),
		LargeJumpSize = 120,
		LargeJumpOffset = Vector2.new(-170, -210),
	}),
})

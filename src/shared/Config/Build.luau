--!strict
-- Building rules (GDD 5.4). Used by src/shared/Compatibility.

return table.freeze({
	-- The PSU must supply total draw × this.
	PsuHeadroom = 1.2,

	-- Build mode (M5)
	BenchId = "Bedroom", -- the Stage 1 bench
	MaxUseDistance = 10, -- studs from the bench for any build action (server check)
	-- Camera from the bench's -Z end (the case's open side), so the seated
	-- player stays in view beside the case. Offsets from the case mount, bench space.
	CameraOffset = Vector3.new(0.3, 3.8, -6.4),
	CameraLookOffset = Vector3.new(-0.4, 1.4, 0.4),
	CameraTweenSeconds = 0.6,
	SnapSeconds = 0.25, -- part snaps into its slot
	SnapLift = 0.9, -- studs the part drops from
	StandUpOffset = Vector3.new(-2.2, 0, 0), -- where you stand after leaving the stool (bench space)
})

--!strict
-- Building rules (GDD 5.4). Used by src/shared/Compatibility.

export type StepSound = { Match: string, Sound: string }

return table.freeze({
	-- The sound of each assembly step (SoundConfig.Build), by the first word
	-- found in its label (shared/Assembly). Order matters: "Release clips and
	-- lift RAM" is a clip. Anything else is Handle.
	StepSounds = table.freeze({
		{ Match = "lever", Sound = "Lever" },
		{ Match = "paste", Sound = "Paste" },
		{ Match = "clip", Sound = "Clip" },
		{ Match = "cover", Sound = "Clip" },
		{ Match = "screw", Sound = "Screw" },
		{ Match = "bracket", Sound = "Screw" },
		{ Match = "standoff", Sound = "Screw" },
		{ Match = "panel", Sound = "Panel" },
		{ Match = "plug", Sound = "Plug" },
		{ Match = "connect", Sound = "Plug" },
		{ Match = "attach", Sound = "Plug" },
		{ Match = "cable", Sound = "Plug" },
		{ Match = "tie", Sound = "Plug" },
	} :: { StepSound }),
	DefaultStepSound = "Handle",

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
	PanelSlide = 1.6, -- studs the side panel slides
	PanelSlideSeconds = 0.35,
	StandUpOffset = Vector3.new(-2.2, 0, 0), -- where you stand after leaving the stool (bench space)
})

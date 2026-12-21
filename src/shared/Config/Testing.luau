--!strict
-- Power On / POST testing at the bench (GDD 5.5). Times are seconds from the
-- moment the power button is pressed.

export type ScoreLabel = { Min: number, Label: string }

return table.freeze({
	PoweredTag = "PoweredPC", -- CollectionService tag on a running PC's model (clients spin its fans)

	-- Timeline of a PC that boots
	BiosAt = 0.6,
	BiosLineSeconds = 0.32,
	BeepAt = 2.6,
	DesktopAt = 3.2,
	BenchmarkAt = 3.6,
	TestSeconds = 6.8, -- the score is final

	-- A PC that doesn't boot stops by itself. The long beeps need a bit longer.
	SilentSeconds = 2.5,
	LongBeepsAt = 0.9,
	LongBeepGap = 0.6,
	LongBeepCount = 3,
	LongBeepsSeconds = 3.2,
	DoubleBeepGap = 0.25,

	-- RandomShutdown cuts out at a random moment in this window. It ends before
	-- TestSeconds, so a PC with this fault can never pass the test by luck.
	ShutdownMin = 4.0,
	ShutdownMax = 6.4,

	-- Artifacting GPUs score this fraction of the real benchmark.
	ArtifactScoreFactor = 0.4,

	-- Fans (client visuals)
	FanSpeed = 26, -- radians per second at full speed
	FanSpinSeconds = 1.2, -- time to reach full speed, and to stop
	FanMaxDistance = 60, -- studs; fans further from the camera don't animate
	GlowBrightness = 0.8,
	GlowRange = 5,

	-- Artifact blocks on the test monitor
	ArtifactBlocks = 16,
	ArtifactSeconds = 0.4, -- how often they move (slow on purpose: no strobing)

	-- What a benchmark score means to a buyer, highest first.
	ScoreLabels = table.freeze({
		{ Min = 700, Label = "High-end PC" },
		{ Min = 450, Label = "Gaming PC" },
		{ Min = 200, Label = "Everyday PC" },
		{ Min = 0, Label = "Basic PC" },
	} :: { ScoreLabel }),
})

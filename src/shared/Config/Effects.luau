--!strict
-- Small particle bursts and UI motion for feedback (M12 phase 3). Played by
-- EffectsController. Counts are low on purpose: phones draw these too.

local Colors = require(script.Parent.Parent.Theme).Colors

export type Burst = {
	Texture: string,
	Colors: { Color3 }, -- the burst is split evenly over these
	Count: number,
	Size: number, -- studs at the start
	EndSize: number,
	SpeedMin: number,
	SpeedMax: number,
	LifeMin: number,
	LifeMax: number,
	Gravity: number, -- studs/s² downwards (negative rises)
	Drag: number,
	Glow: number, -- 0 = matte, 1 = light
	Transparency: number, -- at the start; fades out from there
	Radius: number, -- half-size of the area it comes from, in studs
}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local CARDBOARD = Color3.fromHex("C9A27A")

local Bursts: { [string]: Burst } = {
	-- A box lands, is picked up or put down
	Dust = { Texture = SMOKE, Colors = { Colors.Pad }, Count = 12, Size = 0.7, EndSize = 1.8, SpeedMin = 1.5, SpeedMax = 4, LifeMin = 0.4, LifeMax = 0.8, Gravity = -0.5, Drag = 4, Glow = 0, Transparency = 0.6, Radius = 1.1 },
	-- Scraps when a box is torn open
	Paper = { Texture = SPARKLE, Colors = { CARDBOARD, Colors.Text }, Count = 18, Size = 0.3, EndSize = 0.12, SpeedMin = 5, SpeedMax = 10, LifeMin = 0.5, LifeMax = 0.9, Gravity = 18, Drag = 1, Glow = 0.2, Transparency = 0, Radius = 0.6 },
	-- One assembly step done (screw, clip, plug)
	Tick = { Texture = SPARKLE, Colors = { Colors.Accent }, Count = 6, Size = 0.1, EndSize = 0, SpeedMin = 1.5, SpeedMax = 3, LifeMin = 0.15, LifeMax = 0.3, Gravity = 0, Drag = 2, Glow = 1, Transparency = 0, Radius = 0 },
	-- A part seats in its slot
	Snap = { Texture = SPARKLE, Colors = { Colors.Accent }, Count = 14, Size = 0.1, EndSize = 0, SpeedMin = 3, SpeedMax = 6, LifeMin = 0.2, LifeMax = 0.4, Gravity = 0, Drag = 1, Glow = 1, Transparency = 0, Radius = 0 },
	-- The PC passed its test
	Pass = { Texture = SPARKLE, Colors = { Colors.Success, Colors.Accent, Colors.Info }, Count = 30, Size = 0.22, EndSize = 0, SpeedMin = 4, SpeedMax = 8, LifeMin = 0.6, LifeMax = 1.1, Gravity = 9, Drag = 1.5, Glow = 0.8, Transparency = 0, Radius = 0.7 },
	-- The PC cut out during its test (RandomShutdown)
	Short = { Texture = SPARKLE, Colors = { Colors.Warning, Colors.Text }, Count = 24, Size = 0.2, EndSize = 0, SpeedMin = 5, SpeedMax = 10, LifeMin = 0.15, LifeMax = 0.4, Gravity = 24, Drag = 0, Glow = 1, Transparency = 0, Radius = 0.3 },
	Smoke = { Texture = SMOKE, Colors = { Colors.TextDim }, Count = 12, Size = 0.4, EndSize = 1.6, SpeedMin = 0.6, SpeedMax = 1.4, LifeMin = 1, LifeMax = 1.8, Gravity = -2.5, Drag = 1, Glow = 0, Transparency = 0.35, Radius = 0.4 },
	-- Money from a sale
	Coins = { Texture = SPARKLE, Colors = { Colors.Accent, Colors.Star }, Count = 24, Size = 0.25, EndSize = 0, SpeedMin = 5, SpeedMax = 9, LifeMin = 0.4, LifeMax = 0.8, Gravity = 6, Drag = 1, Glow = 1, Transparency = 0, Radius = 0.2 },
	-- Around the player on a level-up
	LevelUp = { Texture = SPARKLE, Colors = { Colors.Xp, Colors.Accent, Colors.Success }, Count = 36, Size = 0.35, EndSize = 0, SpeedMin = 6, SpeedMax = 12, LifeMin = 0.6, LifeMax = 1.2, Gravity = 12, Drag = 1, Glow = 0.8, Transparency = 0, Radius = 1 },
}

return table.freeze({
	Bursts = table.freeze(Bursts),

	-- Doorbell lights up when a parcel arrives
	BellFlashes = 4,
	BellFlashSeconds = 0.3,

	-- Bench panels slide in and out (design units)
	PanelSlide = 90,
	-- A finished step in the checklist flashes green for this long
	StepFlashSeconds = 0.9,

	-- HUD numbers bump when they change
	BumpScale = 1.12,
	-- The test monitor shakes when a PC fails (pixels, number of swings)
	ShakePixels = 10,
	ShakeSwings = 3,
	ShakeSeconds = 0.06,
	CaseFront = 1.6, -- studs from the middle of the case towards the camera, for test effects
	-- The score pops when a PC passes
	ScorePopScale = 1.35,
})

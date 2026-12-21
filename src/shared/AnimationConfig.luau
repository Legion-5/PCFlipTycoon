--!strict
-- Every animation asset the game plays (docs/ASSETS.md), like SoundConfig.
-- All are owned by the group (967590139), made with Studio's animation
-- generator on 2026-12-21 (M12 phase 2). Never put these IDs in scripts.
--
-- The player's actions play through one Animation Graph (GraphId) that the
-- client drives with AnimationTrack:SetParameter (see GRAPH below). The clip
-- IDs are what the graph's Clip nodes use.

local AnimationConfig = {}

AnimationConfig.Clips = table.freeze({
	Carry = "rbxassetid://99283408120330", -- 3.2 s loop: box held in front, both arms
	Type = "rbxassetid://92080689490507", -- 1.6 s loop: seated typing
	OpenBox = "rbxassetid://82289912095562", -- 2.0 s once: rip a box open
	Install = "rbxassetid://81518571498266", -- 1.5 s once: seated reach in and push
	Remove = "rbxassetid://130933586804744", -- 1.5 s once: seated reach in and pull
	PowerOn = "rbxassetid://103096060840687", -- 1.5 s once: seated tap a button
})

-- Seconds each one-shot plays (the graph's OneShot node blends back out after).
AnimationConfig.ShotSeconds = table.freeze({
	OpenBox = 2.0,
	Install = 1.5,
	Remove = 1.5,
	PowerOn = 1.5,
})

-- PCFlipActions, published under the group. Set to "" to disable player actions.
AnimationConfig.GraphId = "rbxassetid://74279579930891"

-- Graph parameters (names must match the graph):
--   Layer (Number 0..1)  upper-body mask weight: 0 = default Roblox animation only
--   Hold  (String)       base loop: "Carry" or "Type"
--   Shot  (String)       one-shot to play: "OpenBox", "Install", "Remove", "PowerOn"
--   Fire  (Trigger)      starts the Shot
AnimationConfig.Params = table.freeze({
	Layer = "Layer",
	Hold = "Hold",
	Shot = "Shot",
	Fire = "Fire",
})

AnimationConfig.FadeSeconds = 0.2 -- Layer fade in and out
-- Exact zero stops the track. Restarting it can lose the first replicated
-- selector change, leaving other players watching the default OpenBox shot.
AnimationConfig.IdleWeight = 0.0001

-- Hand centres along each side, toward the back edge of the parcel.
AnimationConfig.Grip = table.freeze({
	SideClearance = 0.1,
	BelowCentre = 0.35,
	DepthFraction = 0.36,
})

return table.freeze(AnimationConfig)

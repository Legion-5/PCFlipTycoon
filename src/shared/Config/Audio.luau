--!strict
-- Audio behaviour. The sound IDs themselves are in shared/SoundConfig.

return table.freeze({
	MusicFadeSeconds = 2,
	MusicKey = "Bedroom", -- SoundConfig.Music key played in Stage 1
	HoverSoundCooldownSeconds = 0.06, -- stops hover sounds stacking when sweeping across buttons
})

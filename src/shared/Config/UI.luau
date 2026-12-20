--!strict
-- HUD, toasts, loading screen and settings.

return table.freeze({
	-- Scaling: the HUD is laid out for DesignResolution and scaled to the screen.
	DesignResolution = Vector2.new(1280, 720),
	MinScale = 0.6,
	MaxScale = 1.25,
	TouchMinScale = 0.8, -- keeps 56-unit buttons at >= 44 px on phones

	-- Player settings (saved in the profile)
	DefaultMusicVolume = 0.5,
	DefaultSfxVolume = 0.8,
	DefaultUiScale = 1.0,
	UserScaleMin = 0.5,
	UserScaleMax = 1.2,
	SliderStep = 0.05,
	SettingsSendDebounceSeconds = 0.6,

	-- Toasts
	ToastSeconds = 3.5,
	ToastMaxVisible = 3,
	ToastMaxLength = 120,

	-- HUD
	CashCountSeconds = 0.6,

	-- Loading screen
	LoadingMinSeconds = 1.5,
	LoadingMaxSeconds = 45, -- after this the screen fades anyway and a warning toast shows
	LoadingTips = {
		"Low-rated sellers are more likely to hide faults.",
		"Test every PC before you list it. Buyers notice faults.",
		"Never ship before you're paid.",
		"Pricing a little under market sells fast.",
		"Good deals disappear. Don't wait too long.",
	},
})

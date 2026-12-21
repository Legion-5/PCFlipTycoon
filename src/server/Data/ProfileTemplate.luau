--!strict
-- The save for a brand-new player (current schema, docs/GDD.md 6.9).
-- ProfileStore deep-copies this, and Reconcile() fills in any missing keys
-- on older saves, so new fields with defaults can be added here freely.
-- Renaming or restructuring a field needs a migration in Migrations.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)

local Template: Types.ProfileData = {
	schema = Config.Save.SchemaVersion,
	cash = Config.Economy.StartCash,
	lifetimeEarned = 0,
	lifetimeSales = 0,
	xp = 0,
	rating = Config.Economy.StartRating,
	inventory = {},
	builds = {},
	orders = {},
	playerListings = {},
	offers = {},
	ledger = {},
	unlocks = {},
	tutorialStep = 0,
	settings = {
		musicVolume = Config.UI.DefaultMusicVolume,
		sfxVolume = Config.UI.DefaultSfxVolume,
		uiScale = Config.UI.DefaultUiScale,
	},
	firstJoin = 0,
	lastSeen = 0,
	flags = {},
}

return Template

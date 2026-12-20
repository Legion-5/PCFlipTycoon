--!strict
-- Saving. Changing StoreName or KeyPrefix orphans every existing save, so don't.

return table.freeze({
	StoreName = "PCFlipTycoon_PlayerData",
	KeyPrefix = "User_", -- key = KeyPrefix .. UserId (matches Roblox's right-to-be-forgotten key pattern)
	SchemaVersion = 1, -- bump together with a new entry in server/Data/Migrations

	AutosaveSeconds = 30, -- each loaded profile is saved this often
	ImportantSaveDebounceSeconds = 10, -- extra save soon after big changes (purchases, sales)
	DataWaitTimeoutSeconds = 60, -- how long other systems wait for a profile before giving up
})

--!strict
-- Rate limits for client -> server remotes (token bucket per player per remote).
-- Capacity = burst size; RefillPerSecond = sustained rate.

export type Limit = { Capacity: number, RefillPerSecond: number }

local RateLimits: { [string]: Limit } = {
	Default = { Capacity = 10, RefillPerSecond = 4 },
	UpdateSettings = { Capacity = 4, RefillPerSecond = 1 },
	GetInitialData = { Capacity = 3, RefillPerSecond = 0.2 },
	GetInventory = { Capacity = 3, RefillPerSecond = 0.2 },
	GetMarket = { Capacity = 6, RefillPerSecond = 0.5 }, -- once per PC open
	BuyListing = { Capacity = 4, RefillPerSecond = 1 },
	GetLedger = { Capacity = 6, RefillPerSecond = 0.5 }, -- Bank app open / refresh
	BuildAction = { Capacity = 6, RefillPerSecond = 3 }, -- install / remove clicks
	PowerAction = { Capacity = 4, RefillPerSecond = 1 },
	TutorialAction = { Capacity = 3, RefillPerSecond = 1 },
	GetAway = { Capacity = 2, RefillPerSecond = 0.2 },
	JobAction = { Capacity = 5, RefillPerSecond = 2 },
	GetSelling = { Capacity = 6, RefillPerSecond = 1 },
	GetSellables = { Capacity = 6, RefillPerSecond = 1 },
	CreateListing = { Capacity = 4, RefillPerSecond = 1 },
	ListingAction = { Capacity = 5, RefillPerSecond = 1 },
	OfferAction = { Capacity = 6, RefillPerSecond = 2 },
	GetBuild = { Capacity = 6, RefillPerSecond = 0.5 }, -- Diagnostics app open
	ExitBuild = { Capacity = 3, RefillPerSecond = 1 },
}

return table.freeze({
	FolderName = "Remotes", -- ReplicatedStorage.<FolderName>, created by the server at runtime
	ClientWaitSeconds = 30, -- how long the client waits for a remote to appear
	RateLimits = table.freeze(RateLimits),
	MaxStringLength = 200, -- default cap for client-sent strings
})

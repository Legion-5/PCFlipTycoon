--!strict
-- Rate limits for client -> server remotes (token bucket per player per remote).
-- Capacity = burst size; RefillPerSecond = sustained rate.

export type Limit = { Capacity: number, RefillPerSecond: number }

local RateLimits: { [string]: Limit } = {
	Default = { Capacity = 10, RefillPerSecond = 4 },
	UpdateSettings = { Capacity = 4, RefillPerSecond = 1 },
	GetInitialData = { Capacity = 3, RefillPerSecond = 0.2 },
	GetInventory = { Capacity = 3, RefillPerSecond = 0.2 },
}

return table.freeze({
	FolderName = "Remotes", -- ReplicatedStorage.<FolderName>, created by the server at runtime
	ClientWaitSeconds = 30, -- how long the client waits for a remote to appear
	RateLimits = table.freeze(RateLimits),
	MaxStringLength = 200, -- default cap for client-sent strings
})

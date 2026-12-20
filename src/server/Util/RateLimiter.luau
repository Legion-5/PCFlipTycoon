--!strict
-- Token bucket per player. allow() spends one token; tokens refill over time.

export type RateLimiter = {
	allow: (self: RateLimiter, player: Player) -> boolean,
	forget: (self: RateLimiter, player: Player) -> (),
}

type Bucket = { tokens: number, updated: number }

local RateLimiter = {}

function RateLimiter.new(capacity: number, refillPerSecond: number): RateLimiter
	local buckets: { [Player]: Bucket } = {}
	local self = {} :: RateLimiter

	function self.allow(_: RateLimiter, player: Player): boolean
		local now = os.clock()
		local bucket = buckets[player]
		if not bucket then
			bucket = { tokens = capacity, updated = now }
			buckets[player] = bucket
		end
		bucket.tokens = math.min(capacity, bucket.tokens + (now - bucket.updated) * refillPerSecond)
		bucket.updated = now
		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	function self.forget(_: RateLimiter, player: Player)
		buckets[player] = nil
	end

	return self
end

return RateLimiter

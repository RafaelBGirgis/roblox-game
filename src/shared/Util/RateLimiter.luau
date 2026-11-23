--!strict
-- Per-player token-bucket rate limiter.
-- RateLimiter.new(maxCalls, windowSeconds): each player gets `maxCalls` tokens that refill evenly over
-- `windowSeconds`. limiter:Allow(player) spends one token and returns false when none are left.
-- Buckets are cleared automatically when a player leaves.
local Players = game:GetService("Players")

type Bucket = {
	Tokens: number,
	LastRefill: number,
}

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: {
		_capacity: number,
		_refillPerSecond: number,
		_buckets: { [Player]: Bucket },
		_removingConnection: RBXScriptConnection,
	},
	RateLimiter
))

function RateLimiter.new(maxCalls: number, windowSeconds: number): RateLimiter
	assert(maxCalls >= 1, "RateLimiter: maxCalls must be >= 1")
	assert(windowSeconds > 0, "RateLimiter: windowSeconds must be > 0")

	local buckets: { [Player]: Bucket } = {}
	local self = setmetatable({
		_capacity = maxCalls,
		_refillPerSecond = maxCalls / windowSeconds,
		_buckets = buckets,
		_removingConnection = Players.PlayerRemoving:Connect(function(player: Player)
			buckets[player] = nil
		end),
	}, RateLimiter)
	return self
end

-- Spends one token for `player`. Returns true if the call is allowed.
function RateLimiter.Allow(self: RateLimiter, player: Player): boolean
	local now = os.clock()
	local bucket = self._buckets[player]
	if bucket == nil then
		bucket = { Tokens = self._capacity, LastRefill = now }
		self._buckets[player] = bucket
	else
		local refilled = bucket.Tokens + (now - bucket.LastRefill) * self._refillPerSecond
		bucket.Tokens = math.min(self._capacity, refilled)
		bucket.LastRefill = now
	end

	if bucket.Tokens >= 1 then
		bucket.Tokens -= 1
		return true
	end
	return false
end

-- Gives `player` a full bucket again.
function RateLimiter.Reset(self: RateLimiter, player: Player)
	self._buckets[player] = nil
end

function RateLimiter.Destroy(self: RateLimiter)
	self._removingConnection:Disconnect()
	table.clear(self._buckets)
end

return RateLimiter

--!strict
-- Server side of every remote: rate limit first, then argument validation,
-- then the handler. Rejected requests are dropped silently (a cheating or
-- lagging client gets no response), and counted for debugging.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local RateLimiter = require(script.Parent.RateLimiter)

type Validator = (player: Player, ...unknown) -> boolean

local NetServer = {}

local limiters: { [string]: RateLimiter.RateLimiter } = {}
local rejected: { [string]: number } = {}

local function limiterFor(name: string): RateLimiter.RateLimiter
	local limiter = limiters[name]
	if not limiter then
		local limit = Config.Net.RateLimits[name] or Config.Net.RateLimits.Default
		limiter = RateLimiter.new(limit.Capacity, limit.RefillPerSecond)
		limiters[name] = limiter
	end
	return limiter
end

local function reject(name: string, reason: string)
	local key = name .. ":" .. reason
	rejected[key] = (rejected[key] or 0) + 1
end

Players.PlayerRemoving:Connect(function(player: Player)
	for _, limiter in limiters do
		limiter:forget(player)
	end
end)

-- Client -> server event.
function NetServer.onEvent(name: string, validate: Validator, handler: (Player, ...any) -> ())
	local remote = Net.event(name)
	local limiter = limiterFor(name)
	remote.OnServerEvent:Connect(function(player: Player, ...: unknown)
		if not limiter:allow(player) then
			reject(name, "rate")
			return
		end
		if not validate(player, ...) then
			reject(name, "args")
			return
		end
		handler(player, ...)
	end)
end

-- Client -> server request with a reply. Invalid or rate-limited calls return nil.
function NetServer.onInvoke(name: string, validate: Validator, handler: (Player, ...any) -> any)
	local remote = Net.func(name)
	local limiter = limiterFor(name)
	remote.OnServerInvoke = function(player: Player, ...: unknown): any
		if not limiter:allow(player) then
			reject(name, "rate")
			return nil
		end
		if not validate(player, ...) then
			reject(name, "args")
			return nil
		end
		return handler(player, ...)
	end
end

function NetServer.fire(name: string, player: Player, ...: any)
	if player.Parent == Players then
		Net.event(name):FireClient(player, ...)
	end
end

function NetServer.fireAll(name: string, ...: any)
	Net.event(name):FireAllClients(...)
end

function NetServer.toast(player: Player, text: string, kind: Types.ToastKind?)
	NetServer.fire("Toast", player, text, kind or "Info")
end

-- For tests and debugging: how many requests were dropped, by remote and reason.
function NetServer.getRejectedCounts(): { [string]: number }
	return table.clone(rejected)
end

-- Validator for remotes that take no arguments.
function NetServer.noArgs(_: Player, ...: unknown): boolean
	return select("#", ...) == 0
end

return NetServer

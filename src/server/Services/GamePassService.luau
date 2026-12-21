--!strict
-- Who has which game pass right now. Ownership is asked from Roblox on join and
-- every Config.Monetisation.RefreshSeconds, and never saved: it can end with a
-- free trial or a refund. Effects read GamePassService.has when they happen.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Passes = require(Shared.Passes)
local Signal = require(Shared.Util.Signal)

local NetServer = require(script.Parent.Parent.Util.NetServer)

local GamePassService = {}

local M = Config.Monetisation

-- (player, passKey, active)
GamePassService.Changed = Signal.new() :: Signal.Signal<Player, string, boolean>

type State = {
	active: { [string]: boolean },
	-- Bought or started as a trial on this server. Roblox may still answer "no"
	-- for a moment, and a trial lasts the whole session, so these stay on.
	granted: { [string]: boolean },
	forced: { [string]: boolean }, -- debug: overrides everything
}

local states: { [Player]: State } = {}

local function set(player: Player, key: string, active: boolean)
	local state = states[player]
	if not state or state.active[key] == active then
		return
	end
	state.active[key] = active
	player:SetAttribute(Passes.attribute(key), active)
	GamePassService.Changed:Fire(player, key, active)
end

-- Asks Roblox. nil when it couldn't answer.
local function ask(player: Player, id: number): boolean?
	local ok, owns = pcall(function(): boolean
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
	end)
	return if ok then owns else nil
end

-- Returns false if any check failed. A failed check keeps the last answer.
local function refresh(player: Player): boolean
	local complete = true
	for key, pass in M.Passes do
		local state = states[player]
		if not state then
			return true -- left
		end
		if state.forced[key] ~= nil then
			set(player, key, state.forced[key])
		elseif state.granted[key] then
			set(player, key, true)
		elseif pass.Id ~= 0 then
			local owns = ask(player, pass.Id)
			if owns == nil then
				complete = false
			elseif not (states[player] and states[player].granted[key]) then
				set(player, key, owns)
			end
		end
	end
	return complete
end

local function onPlayerAdded(player: Player)
	if states[player] then
		return
	end
	states[player] = { active = {}, granted = {}, forced = {} }
	local complete = refresh(player)
	for _, seconds in M.RetrySeconds do
		if complete then
			break
		end
		task.wait(seconds)
		complete = refresh(player)
	end
	if not complete and states[player] then
		warn(`[GamePassService] couldn't check every pass of {player.Name}; trying again in {M.RefreshSeconds} s`)
	end
end

-- True while the player has the pass. Doesn't yield.
function GamePassService.has(player: Player, key: string): boolean
	local state = states[player]
	return state ~= nil and state.active[key] == true
end

function GamePassService.init()
	-- Also fires for a free trial, which gives the same benefits.
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, id: number, success: boolean)
		local state = states[player]
		if not success or not state or id == 0 then
			return
		end
		for key, pass in M.Passes do
			if pass.Id == id then
				state.granted[key] = true
				set(player, key, true)
				NetServer.toast(player, `Thank you! {pass.Name} is active.`, "Success")
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		-- After every service has settled this player's sales.
		task.defer(function()
			states[player] = nil
		end)
	end)
end

function GamePassService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	task.spawn(function()
		while true do
			task.wait(M.RefreshSeconds)
			for _, player in Players:GetPlayers() do
				if states[player] then
					refresh(player)
				end
			end
		end
	end)
end

-- Debug: switches a pass on or off for this session, or back to normal (nil).
function GamePassService.debugSet(player: Player, key: string, active: boolean?): boolean
	local state = states[player]
	if not state or not M.Passes[key] then
		return false
	end
	state.forced[key] = active :: any
	if active == nil then
		set(player, key, state.granted[key] == true)
	end
	refresh(player)
	return true
end

return GamePassService

--!strict
-- Studio-only test hook, so playtests driven through the Studio MCP can poke
-- the server. Never exists in a live server.
--
-- Usage from a server-side test script:
--   game.ServerScriptService.Server.DebugHook:Invoke("addCash", userId, 100)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DataService = require(script.Parent.DataService)
local WalletService = require(script.Parent.WalletService)
local PlotService = require(script.Parent.PlotService)
local NetServer = require(script.Parent.Parent.Util.NetServer)

local DebugService = {}

type Command = (player: Player, ...any) -> any

local commands: { [string]: Command } = {
	addCash = function(player: Player, amount: number): boolean
		return WalletService.add(player, amount, "Debug", "Debug grant")
	end,
	spendCash = function(player: Player, amount: number): boolean
		return WalletService.spend(player, amount, "Debug", "Debug spend")
	end,
	summary = function(player: Player): { [string]: any }
		local data = DataService.getData(player)
		local plot = PlotService.getPlot(player)
		return {
			cash = data and data.cash,
			ledgerSize = data and #data.ledger,
			settings = data and table.clone(data.settings),
			temporary = DataService.isTemporary(player),
			plot = plot and plot.Name,
			dataStoreState = DataService.getDataStoreState(),
			rejected = NetServer.getRejectedCounts(),
		}
	end,
	saveNow = function(player: Player): boolean
		return DataService.debugSaveNow(player)
	end,
	readStored = function(player: Player): { [string]: any }?
		local stored = DataService.debugReadStored(player)
		if not stored then
			return nil
		end
		return { cash = stored.cash, schema = stored.schema, settings = table.clone(stored.settings), lastSeen = stored.lastSeen }
	end,
}

function DebugService.init()
	if not RunService:IsStudio() then
		return
	end
	local hook = Instance.new("BindableFunction")
	hook.Name = "DebugHook"
	hook.OnInvoke = function(command: string, userId: number, ...: any): any
		local fn = commands[command]
		local player = Players:GetPlayerByUserId(userId)
		if not fn or not player then
			return nil
		end
		return fn(player, ...)
	end
	hook.Parent = script.Parent.Parent
end

return DebugService

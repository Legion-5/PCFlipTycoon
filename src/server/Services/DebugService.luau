--!strict
-- Studio-only test hook, so playtests driven through the Studio MCP can poke
-- the server. Never exists in a live server.
--
-- Usage from a server-side test script:
--   game.ServerScriptService.Server.DebugHook:Invoke("addCash", userId, 100)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PartCatalog = require(ReplicatedStorage.Shared.PartCatalog)

local DataService = require(script.Parent.DataService)
local WalletService = require(script.Parent.WalletService)
local PlotService = require(script.Parent.PlotService)
local InventoryService = require(script.Parent.InventoryService)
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
		local storedParts = 0
		for _ in stored.inventory or {} do
			storedParts += 1
		end
		return { cash = stored.cash, schema = stored.schema, settings = table.clone(stored.settings), lastSeen = stored.lastSeen, parts = storedParts }
	end,
	-- grantPart(partId, condition?, trueCondition?, faults?) -> uid?
	grantPart = function(player: Player, partId: string, condition: any?, trueCondition: any?, faults: any?): string?
		if not PartCatalog.get(partId) then
			warn(`[Debug] grantPart: unknown part {partId}`)
			return nil
		end
		local part = InventoryService.add(player, partId, condition or "Good", {
			trueCondition = trueCondition,
			faults = faults,
			sourceListingId = "debug",
		})
		return part and part.uid
	end,
	removePart = function(player: Player, uid: string): boolean
		return InventoryService.remove(player, uid) ~= nil
	end,
	revealPart = function(player: Player, uid: string): any
		return InventoryService.reveal(player, uid)
	end,
	-- Full server-side records (including hidden fields), for tests.
	inventory = function(player: Player): { any }
		local out = {}
		for _, part in InventoryService.list(player) do
			table.insert(out, table.clone(part))
		end
		return out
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

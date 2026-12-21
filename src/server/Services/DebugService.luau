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
local GamePassService = require(script.Parent.GamePassService)
local WalletService = require(script.Parent.WalletService)
local PlotService = require(script.Parent.PlotService)
local InventoryService = require(script.Parent.InventoryService)
local MarketService = require(script.Parent.MarketService)
local DeliveryService = require(script.Parent.DeliveryService)
local BuildService = require(script.Parent.BuildService)
local TestService = require(script.Parent.TestService)
local ListingService = require(script.Parent.ListingService)
local BuyerService = require(script.Parent.BuyerService)
local TutorialService = require(script.Parent.TutorialService)
local JobService = require(script.Parent.JobService)
local ProgressionService = require(script.Parent.ProgressionService)
local PlayerStateService = require(script.Parent.PlayerStateService)
local NetServer = require(script.Parent.Parent.Util.NetServer)

local DebugService = {}

-- Cheapest parts that make a finished PC with a graphics card (givePc).
local STARTER_PC = {
	"case_towerworks_beige",
	"mb_ostrava_harbor2",
	"cpu_quorin_duet_d210",
	"ram_dynamo_2g_ddr2",
	"gpu_brightline_glow12",
	"sto_stackr_hdd_80",
	"psu_voltic_350",
}

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

local backups: { [Player]: any } = {}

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
	-- Playtests use real saves. backup() first, then restore() at the end puts
	-- everything back and saves it; stop the playtest right after restore().
	backup = function(player: Player): boolean
		backups[player] = deepCopy(DataService.getData(player))
		return backups[player] ~= nil
	end,
	restore = function(player: Player): boolean
		local data: any = DataService.getData(player)
		local saved = backups[player]
		if not data or not saved then
			return false
		end
		table.clear(data)
		for key, value in deepCopy(saved) do
			data[key] = value
		end
		return DataService.debugSaveNow(player)
	end,
	-- The whole save as text, and back again (to survive a rejoin test).
	exportSave = function(player: Player): string
		return game:GetService("HttpService"):JSONEncode(DataService.getData(player))
	end,
	importSave = function(player: Player, json: string): boolean
		backups[player] = game:GetService("HttpService"):JSONDecode(json)
		return true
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
	-- Marketplace (M3) -------------------------------------------------------
	-- Full feed including hidden fields (true condition, faults, takeAt).
	market = function(player: Player): { any }
		return MarketService.debugFeed(player)
	end,
	-- Makes "another buyer" take this listing in `seconds`.
	takeSoon = function(player: Player, listingId: string, seconds: number): boolean
		for _, listing in MarketService.debugFeed(player) do
			if listing.id == listingId then
				listing.takeAt = os.time() + seconds
				return true
			end
		end
		return false
	end,
	marketRefresh = function(player: Player): boolean
		return MarketService.debugRefreshNow(player)
	end,
	marketRebuild = function(player: Player): boolean
		return MarketService.debugRebuild(player)
	end,
	-- Buys without the distance check's client round trip (still runs every server check).
	buy = function(player: Player, listingId: string): any
		return MarketService.debugBuy(player, listingId)
	end,
	orders = function(player: Player): { any }
		local data = DataService.getData(player)
		return if data then data.orders else {}
	end,
	clearOrders = function(player: Player): boolean
		local data = DataService.getData(player)
		if data then
			table.clear(data.orders)
		end
		return data ~= nil
	end,
	-- Delivery (M4) ------------------------------------------------------------
	-- giveBoxes(count?, partId?) -> creates free test orders (random unlocked
	-- parts unless partId is given) that arrive at the door within a second.
	giveBoxes = function(player: Player, count: number?, partId: string?): number
		local data = DataService.getData(player)
		if not data then
			return 0
		end
		local pool = {}
		for _, def in PartCatalog.all() do
			if def.tier <= 2 then
				table.insert(pool, def)
			end
		end
		local n = math.clamp(math.floor(count or 1), 1, 6)
		for _ = 1, n do
			local def = if partId then PartCatalog.get(partId) else pool[math.random(1, #pool)]
			if not def then
				warn(`[Debug] giveBoxes: unknown part {partId}`)
				return 0
			end
			table.insert(data.orders, {
				id = game:GetService("HttpService"):GenerateGUID(false):gsub("-", ""),
				listingId = "debug",
				title = PartCatalog.displayName(def),
				items = { { partId = def.id, condition = "Good", trueCondition = "Good", faults = {} } },
				price = 0,
				orderedAt = os.time(),
				arriveAt = os.time(),
				status = "Pending",
				boxType = if def.category == "Case" then "Medium" else "Small",
			})
		end
		return n
	end,
	-- giveJunk() -> a free junk PC parcel (large box) at the door within a second.
	giveJunk = function(player: Player): boolean
		local data = DataService.getData(player)
		if not data then
			return false
		end
		local ListingGenerator = require(script.Parent.Parent.Market.ListingGenerator)
		local listing = ListingGenerator.generate(Random.new(), {
			now = os.time(),
			level = 4,
			newId = function(): string
				return "debugjunk"
			end,
			forceKind = "JunkPC",
		})
		if not listing or listing.kind ~= "JunkPC" then
			return false
		end
		table.insert(data.orders, {
			id = (game:GetService("HttpService"):GenerateGUID(false):gsub("-", "")),
			listingId = "debug",
			title = listing.title,
			items = listing.items,
			price = 0,
			orderedAt = os.time(),
			arriveAt = os.time(),
			status = "Pending",
			boxType = "Large",
		})
		return true
	end,
	arriveAll = function(player: Player): number
		return DeliveryService.debugArriveAll(player)
	end,
	-- boxAction(action, orderId): "pickUp" | "place" | "open" | "trash"
	boxAction = function(player: Player, action: string, orderId: string): string?
		return DeliveryService.debugAction(player, action, orderId)
	end,
	boxes = function(player: Player): { [string]: any }
		return DeliveryService.debugState(player)
	end,
	-- Building (M5) ------------------------------------------------------------
	-- buildAction(action, uid?): "install" | "remove" | "closePanel" | "openPanel", without sitting
	buildAction = function(player: Player, action: string, uid: string?): any
		return BuildService.debugAction(player, action, uid)
	end,
	-- Puts every part on the bench back in the inventory.
	buildClear = function(player: Player): number
		return BuildService.debugClear(player)
	end,
	buildState = function(player: Player): any
		return BuildService.getSnapshot(player)
	end,
	-- Testing (M6) ---------------------------------------------------------------
	-- givePc(category?, fault?) -> a finished starter PC on the bench, with the
	-- fault in that part. Whatever was on the bench goes back to the inventory.
	-- e.g. givePc("GPU", "Artifacting"), givePc("CPU", "RandomShutdown"), givePc("RAM", "NoBoot")
	givePc = function(player: Player, category: string?, fault: any?): boolean
		BuildService.debugClear(player)
		local uids = {}
		for _, partId in STARTER_PC do
			local def = PartCatalog.get(partId)
			assert(def, `[Debug] givePc: unknown part {partId}`)
			local part = InventoryService.add(player, partId, "Good", {
				revealed = true,
				faults = if fault and def.category == category then { fault } else nil,
				sourceListingId = "debug",
			})
			if part then
				table.insert(uids, part.uid)
			end
		end
		return BuildService.debugFinish(player, uids)
	end,
	-- Presses the power button without sitting; returns the plan.
	powerOn = function(player: Player): any
		return TestService.debugPowerOn(player)
	end,
	-- Progression and onboarding (M8) ------------------------------------------------
	-- pass("DoubleCash" | "ExpressDelivery" | "VipSeller", true | false | nil) -> as if
	-- the player owned it; nil goes back to what Roblox says.
	pass = function(player: Player, key: string, active: boolean?): boolean
		return GamePassService.debugSet(player, key, active)
	end,
	addXp = function(player: Player, amount: number): boolean
		ProgressionService.addXp(player, amount)
		return true
	end,
	tutorial = function(player: Player, step: number): boolean
		return TutorialService.debugSet(player, step)
	end,
	-- What the player could turn into cash; below Config.Jobs.StuckBelow the
	-- neighbour's job opens.
	means = function(player: Player): number
		local data = DataService.getData(player)
		return if data then JobService.means(data) else 0
	end,
	-- newPlayer(): start over as a brand-new player after the next Play. The old
	-- save is kept inside the new one; oldPlayer() brings it back the same way.
	newPlayer = function(player: Player): boolean
		local data: any = DataService.getData(player)
		if not data or data.debugOld then
			return false
		end
		local old = game:GetService("HttpService"):JSONEncode(data)
		table.clear(data)
		for key, value in deepCopy(require(script.Parent.Parent.Data.ProfileTemplate)) do
			data[key] = value
		end
		data.debugOld = old
		return DataService.debugSaveNow(player)
	end,
	oldPlayer = function(player: Player): boolean
		local data: any = DataService.getData(player)
		if not data or not data.debugOld then
			return false
		end
		local old = game:GetService("HttpService"):JSONDecode(data.debugOld)
		table.clear(data)
		for key, value in old do
			data[key] = value
		end
		return DataService.debugSaveNow(player)
	end,
	-- Selling (M7) ------------------------------------------------------------------
	-- list("bench" | partUid, ask?, declaredFaulty?) while at the PC; the price
	-- defaults to the market estimate.
	list = function(player: Player, uid: string, ask: number?, declared: boolean?): any
		return ListingService.debugCreate(player, uid, ask, declared)
	end,
	selling = function(player: Player): any
		return ListingService.debugSnapshot(player)
	end,
	-- offer(buyerType?): "Lowballer" | "Fair" | "Impatient" | "Collector" | "Scammer"
	offer = function(player: Player, buyerType: string?): any
		return BuyerService.debugOffer(player, buyerType)
	end,
	offers = function(player: Player): any
		return BuyerService.debugOffers(player)
	end,
	-- Sets XP directly (to test level-gated listings), then rebuilds the feed.
	setXp = function(player: Player, xp: number): boolean
		local data = DataService.getData(player)
		if not data then
			return false
		end
		data.xp = math.max(0, math.floor(xp))
		PlayerStateService.refresh(player)
		MarketService.debugRebuild(player)
		return true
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

--!strict
-- The guided first PC (GDD 5.10). Steps move on when the player has really
-- done them; doing something from a later step catches up. The client only
-- draws the pointers. Its two messages (the PC is open, skip) can't earn more
-- than the first step's XP.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local Guard = require(Shared.Util.Guard)
local PartCatalog = require(Shared.PartCatalog)
local Valuation = require(Shared.Valuation)

local NetServer = require(script.Parent.Parent.Util.NetServer)
local DataService = require(script.Parent.DataService)
local WalletService = require(script.Parent.WalletService)
local PlotService = require(script.Parent.PlotService)
local MarketService = require(script.Parent.MarketService)
local DeliveryService = require(script.Parent.DeliveryService)
local BuildService = require(script.Parent.BuildService)
local TestService = require(script.Parent.TestService)
local ListingService = require(script.Parent.ListingService)
local BuyerService = require(script.Parent.BuyerService)
local ProgressionService = require(script.Parent.ProgressionService)

local T = Config.Tutorial

local TutorialService = {}

local STEP: { [string]: number } = {}
for i, name in T.Steps do
	STEP[name] = i
end

local function publish(player: Player, data: Types.ProfileData)
	player:SetAttribute("TutorialStep", data.tutorialStep)
end

local function running(data: Types.ProfileData): boolean
	return data.tutorialStep >= 1 and data.tutorialStep <= #T.Steps
end

-- The junk PC every new player starts with. Never costs more than they have.
local function listing(cash: number): Types.MarketListing
	local items: { Types.ListedPart } = {}
	local priced: { Valuation.PricedPart } = {}
	local names: { [string]: string } = {}
	local function add(id: string, loose: boolean?)
		local def = PartCatalog.get(id)
		assert(def, `[TutorialService] unknown part {id}`)
		names[def.category] = def.name
		local condition = T.Condition :: Types.Condition
		table.insert(items, { partId = id, condition = condition, trueCondition = condition, faults = {}, loose = loose })
		if not loose then
			table.insert(priced, { def = def, condition = condition })
		end
	end
	for _, id in T.Parts do
		add(id)
	end
	add(T.LoosePart, true)
	return {
		id = (string.gsub(HttpService:GenerateGUID(false), "-", "")),
		kind = "JunkPC",
		category = "JunkPC",
		title = `{names.Case} PC ({names.CPU})`,
		items = items,
		missing = "RAM",
		condition = T.Condition :: Types.Condition,
		price = math.clamp(T.Price, 1, math.max(1, cash)),
		marketValue = Valuation.pcValue(priced),
		sellerName = T.SellerName,
		sellerRating = T.SellerRating,
		blurb = T.Blurb,
		postedAt = os.time(),
		pinned = true,
	}
end

local function offerJunkPc(player: Player, data: Types.ProfileData)
	if data.tutorialStep <= STEP.Buy and data.tutorialStep >= 1 then
		MarketService.pin(player, listing(data.cash))
	end
end

local function finish(player: Player, data: Types.ProfileData)
	data.tutorialStep = T.Done
	MarketService.unpin(player)
	for _, item in data.playerListings do
		item.onlyBuyer = nil
	end
	publish(player, data)
	DataService.requestSave(player)
end

-- The player did what `name` asks for.
local function reach(player: Player, name: string)
	local data = DataService.getData(player)
	if not data or not running(data) or data.tutorialStep > STEP[name] then
		return
	end
	local passed = STEP[name] - data.tutorialStep + 1
	data.tutorialStep = STEP[name] + 1
	if data.tutorialStep > STEP.Buy then
		MarketService.unpin(player)
	end
	if data.tutorialStep > #T.Steps then
		finish(player, data)
		NetServer.toast(player, "You sold your first PC! Now build the next one.", "Success")
	else
		publish(player, data)
		DataService.requestSave(player)
	end
	ProgressionService.addXp(player, passed * Config.Progression.Rewards.TutorialStep)
end

local function onLoaded(player: Player, data: Types.ProfileData)
	if data.tutorialStep == 0 then
		-- Saves from before the tutorial existed already know how to sell.
		data.tutorialStep = if data.lifetimeSales > 0 then T.Done else 1
	end
	publish(player, data)
	task.defer(offerJunkPc, player, data) -- once their feed exists
end

function TutorialService.init()
	DataService.ProfileLoaded:Connect(onLoaded)
	MarketService.OrderPlaced:Connect(function(player: Player, order: Types.Order)
		if order.tutorial then
			reach(player, "Buy")
		end
	end)
	DeliveryService.Opened:Connect(function(player: Player, order: Types.Order)
		if order.tutorial then
			reach(player, "Unpack")
		end
	end)
	BuildService.PanelClosed:Connect(function(player: Player)
		reach(player, "Install")
	end)
	TestService.Finished:Connect(function(player: Player, outcome: Types.TestOutcome)
		if outcome == "Pass" then
			reach(player, "Test")
		end
	end)
	ListingService.Listed:Connect(function(player: Player, item: Types.PlayerListing)
		local data = DataService.getData(player)
		if data and running(data) then
			item.onlyBuyer = T.Buyer
			item.nextOfferIn = T.FirstOfferSeconds
			if item.build then
				reach(player, "List")
			end
		end
	end)
	-- Selling a loose part must not skip ahead: the goal is a whole PC.
	BuyerService.Sold:Connect(function(player: Player, _: string, _: number, isPc: boolean)
		if isPc then
			reach(player, "Sell")
		end
	end)
	-- Someone who spends their money elsewhere first can still afford the junk PC.
	WalletService.CashChanged:Connect(function(player: Player, _: number, delta: number)
		local data = DataService.getData(player)
		if data and delta < 0 and running(data) then
			offerJunkPc(player, data)
		end
	end)

	local ACTIONS: { [string]: boolean } = { pcOpened = true, skip = true }
	NetServer.onEvent("TutorialAction", function(_: Player, ...: unknown): boolean
		return select("#", ...) == 1 and Guard.oneOf((...), ACTIONS)
	end, function(player: Player, action: string)
		local data = DataService.getData(player)
		if not data or not running(data) then
			return
		end
		if action == "skip" then
			finish(player, data)
		elseif data.tutorialStep == STEP.UsePc and PlotService.isAtPc(player) then
			reach(player, "UsePc")
		end
	end)
end

-- Debug: jumps to a step (1..7), or ends it (99).
function TutorialService.debugSet(player: Player, step: number): boolean
	local data = DataService.getData(player)
	if not data then
		return false
	end
	data.tutorialStep = step
	MarketService.unpin(player)
	publish(player, data)
	offerJunkPc(player, data)
	return true
end

return TutorialService

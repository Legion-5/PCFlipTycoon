--!strict
-- What the player has for sale (GDD 5.6). Listing something takes the item
-- itself: a finished PC leaves the workbench, a loose part leaves the
-- inventory. It stands in the sale corner by the door with a price tag until a
-- buyer carries it off (BuyerService), the player takes it down, or its time
-- runs out. PCs that aren't for sale any more stay there, stored; parts go back
-- to the inventory.
--
-- The client sends which item and an asking price; the price is checked
-- against the server's own market estimate.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local Guard = require(Shared.Util.Guard)
local Signal = require(Shared.Util.Signal)
local Format = require(Shared.Util.Format)
local PartCatalog = require(Shared.PartCatalog)
local Selling = require(Shared.Selling)
local Valuation = require(Shared.Valuation)

local ServerRoot = script.Parent.Parent
local NetServer = require(ServerRoot.Util.NetServer)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local InventoryService = require(script.Parent.InventoryService)
local BuildService = require(script.Parent.BuildService)

type PlayerListing = Types.PlayerListing
type Build = Types.Build
type PartInstance = Types.PartInstance
type PartDef = Types.PartDef

local O = Config.Offers

local ListingService = {}

-- (player) once their saved listings are back in the sale corner.
ListingService.Restored = Signal.new() :: Signal.Signal<Player>
-- (player, listing) when something new goes up for sale. M8 grants XP from this.
ListingService.Listed = Signal.new() :: Signal.Signal<Player, PlayerListing>

local FOLDER = "ForSale"
local BENCH = "bench"
local rng = Random.new()

local displays: { [Player]: { [string]: Model } } = {} -- listing uid -> model
local restored: { [Player]: boolean } = {}
local pushQueued: { [Player]: boolean } = {}

-- Goods -----------------------------------------------------------------------

local function goodsOfBuild(build: Build, declaredFaulty: boolean): Selling.Goods
	local parts: { Valuation.PricedPart } = {}
	local hasFault = false
	local knownFaulty = false
	local cpu: PartDef?, gpu: PartDef? = nil, nil
	local ram: { PartDef } = {}
	for _, part in build.parts do
		local def = PartCatalog.get(part.partId)
		if def then
			table.insert(parts, { def = def, condition = part.trueCondition })
			hasFault = hasFault or #part.faults > 0
			knownFaulty = knownFaulty or part.knownFaulty == true
			if def.category == "CPU" then
				cpu = def
			elseif def.category == "GPU" then
				gpu = def
			elseif def.category == "RAM" then
				table.insert(ram, def)
			end
		end
	end
	return {
		id = if build.parts[1] then build.parts[1].uid else build.id,
		parts = parts,
		isPc = true,
		quality = { cableManaged = build.cableManaged, cleaned = build.cleaned },
		passed = build.lastTestOutcome == "Pass",
		declaredFaulty = declaredFaulty or knownFaulty or (build.lastTestOutcome ~= nil and build.lastTestOutcome ~= "Pass"),
		hasFault = hasFault,
		score = Valuation.benchmarkScore(cpu, gpu, ram),
	}
end

local function goodsOfPart(part: PartInstance, declaredFaulty: boolean): Selling.Goods
	local def = PartCatalog.get(part.partId) :: PartDef
	return {
		id = part.uid,
		parts = { { def = def, condition = if part.revealed then part.trueCondition else part.condition } },
		isPc = false,
		passed = part.testedOk == true,
		declaredFaulty = declaredFaulty or part.knownFaulty == true, -- can't pretend not to know
		hasFault = #part.faults > 0,
		score = 0,
	}
end

function ListingService.goods(listing: PlayerListing): Selling.Goods
	if listing.build then
		return goodsOfBuild(listing.build, listing.declaredFaulty)
	end
	return goodsOfPart(listing.part :: PartInstance, listing.declaredFaulty)
end

local function testedLabel(goods: Selling.Goods): Types.TestedLabel
	return if goods.declaredFaulty then "Faulty" elseif goods.passed then "Passed" else "Untested"
end

local function buildTitle(build: Build): string
	local case, cpu = "Custom", "?"
	for _, part in build.parts do
		local def = PartCatalog.get(part.partId)
		if def and def.category == "Case" then
			case = def.name
		elseif def and def.category == "CPU" then
			cpu = def.name
		end
	end
	return `{case} PC ({cpu})`
end

-- Views -----------------------------------------------------------------------

local function categoryOf(listing: PlayerListing): Types.ListingCategory
	local def = if listing.part then PartCatalog.get(listing.part.partId) else nil
	return if def then def.category else "JunkPC" -- "JunkPC" is the whole-machine icon
end

local function openOffers(data: Types.ProfileData, uid: string): number
	local n = 0
	for _, offer in data.offers do
		if offer.listingUid == uid and offer.state == "Open" then
			n += 1
		end
	end
	return n
end

local function snapshot(player: Player): Types.SellingSnapshot?
	local data = DataService.getData(player)
	if not data then
		return nil
	end
	local byUid: { [string]: PlayerListing } = {}
	local listings: { Types.PlayerListingView } = {}
	for _, listing in data.playerListings do
		byUid[listing.uid] = listing
		local goods = ListingService.goods(listing)
		table.insert(listings, {
			uid = listing.uid,
			title = listing.title,
			category = categoryOf(listing),
			askPrice = listing.askPrice,
			estimate = listing.estimate,
			tested = testedLabel(goods),
			score = if goods.isPc and goods.passed then goods.score else nil,
			state = listing.state,
			secondsLeft = listing.secondsLeft,
			offers = openOffers(data, listing.uid),
		})
	end
	local offers: { Types.OfferView } = {}
	for i = #data.offers, 1, -1 do
		local offer = data.offers[i]
		local listing = byUid[offer.listingUid]
		local lines = {}
		for _, line in offer.lines do
			table.insert(lines, table.clone(line))
		end
		table.insert(offers, {
			id = offer.id,
			listingUid = offer.listingUid,
			title = offer.title,
			buyerName = offer.buyerName,
			price = offer.price,
			askPrice = if listing then listing.askPrice else offer.price,
			estimate = if listing then listing.estimate else offer.price,
			open = offer.state == "Open",
			sentAt = offer.sentAt,
			expiresAt = offer.expiresAt,
			quickUntil = offer.quickUntil,
			lines = lines,
		})
	end
	return { listings = listings, offers = offers, slots = O.ListingSlots, benchFree = BuildService.isBenchEmpty(player), serverNow = os.time() }
end

-- Sends the new state to the client soon (many changes in one step = one send).
function ListingService.push(player: Player)
	if pushQueued[player] then
		return
	end
	pushQueued[player] = true
	task.defer(function()
		pushQueued[player] = nil
		local state = snapshot(player)
		if state then
			ListingService.refreshTags(player)
			NetServer.fire("SellingState", player, state)
		end
	end)
end

-- Sale corner -------------------------------------------------------------------

local function folderOf(player: Player): Folder?
	local bedroom = PlotService.getBedroom(player)
	if not bedroom then
		return nil
	end
	local folder = bedroom:FindFirstChild(FOLDER)
	if folder and folder:IsA("Folder") then
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER
	created.Parent = bedroom
	return created
end

local function addTag(model: Model, at: CFrame)
	local anchor = Instance.new("Part")
	anchor.Name = "PriceTag"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = at * CFrame.new(0, model:GetExtentsSize().Y + 0.8, 0)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(3, 1)
	gui.MaxDistance = 28
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Theme.Colors.Ink
	label.FontFace = Theme.Fonts.Heavy
	label.TextScaled = true
	label.TextColor3 = Theme.Colors.Accent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = Theme.Radius.Small
	corner.Parent = label
	label.Parent = gui
	gui.Parent = anchor
	anchor.Parent = model
end

local function show(player: Player, listing: PlayerListing)
	local bedroom = PlotService.getBedroom(player)
	local folder = folderOf(player)
	if not bedroom or not folder then
		return
	end
	displays[player] = displays[player] or {}
	local old = displays[player][listing.uid]
	if old then
		old:Destroy()
	end
	local at = bedroom:GetPivot() * O.SaleSpots[listing.spot]
	local model: Model
	if listing.build then
		model = BuildService.assemble(listing.build, at)
	else
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local boxes = assets and assets:FindFirstChild("Boxes")
		local template = boxes and boxes:FindFirstChild("Small")
		if not template or not template:IsA("Model") then
			return
		end
		model = template:Clone()
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
			end
		end
		model:PivotTo(at)
	end
	model.Name = "Sale_" .. listing.uid
	addTag(model, at)
	model.Parent = folder
	displays[player][listing.uid] = model
	ListingService.refreshTags(player)
end

local function hide(player: Player, uid: string)
	local mine = displays[player]
	local model = mine and mine[uid]
	if model then
		mine[uid] = nil
		model:Destroy()
	end
end

function ListingService.refreshTags(player: Player)
	local data = DataService.getData(player)
	local mine = displays[player]
	if not data or not mine then
		return
	end
	for _, listing in data.playerListings do
		local model = mine[listing.uid]
		-- Look inside the tag: a loose part's box has a label of its own.
		local tag = model and model:FindFirstChild("PriceTag")
		local label = tag and tag:FindFirstChild("Text", true)
		if label and label:IsA("TextLabel") then
			label.Text = if listing.state == "Sold" then "SOLD" elseif listing.state == "Stored" then "Stored" else Format.money(listing.askPrice)
		end
	end
end

function ListingService.getDisplay(player: Player, uid: string): Model?
	local mine = displays[player]
	return mine and mine[uid]
end

-- For BuyerService ----------------------------------------------------------------

function ListingService.find(player: Player, uid: string): PlayerListing?
	local data = DataService.getData(player)
	if data then
		for _, listing in data.playerListings do
			if listing.uid == uid then
				return listing
			end
		end
	end
	return nil
end

-- The item is gone for good (sold).
function ListingService.remove(player: Player, uid: string)
	local data = DataService.getData(player)
	if data then
		for i, listing in data.playerListings do
			if listing.uid == uid then
				table.remove(data.playerListings, i)
				break
			end
		end
	end
	hide(player, uid)
	DataService.requestSave(player)
	ListingService.push(player)
end

-- Closes every open chat about a listing. `line` tells the buyer's side why.
function ListingService.closeOffers(player: Player, uid: string, line: string, except: string?)
	local data = DataService.getData(player)
	if not data then
		return
	end
	for _, offer in data.offers do
		if offer.listingUid == uid and offer.state == "Open" and offer.id ~= except then
			offer.state = "Closed"
			table.insert(offer.lines, { from = "Info", text = line })
		end
	end
end

function ListingService.scheduleOffer(player: Player, listing: PlayerListing)
	local data = DataService.getData(player)
	local rating = if data then data.rating else Config.Economy.StartRating
	listing.nextOfferIn = Selling.offerInterval(rng, listing.askPrice, listing.estimate, rating)
end

-- Off the market: a PC is stored where it stands, a part goes back to the
-- inventory (or is stored too when the inventory is full).
function ListingService.takeDown(player: Player, listing: PlayerListing, reason: string)
	ListingService.closeOffers(player, listing.uid, reason)
	local part = listing.part
	if part and InventoryService.restore(player, part) then
		ListingService.remove(player, listing.uid)
		return
	end
	listing.state = "Stored"
	DataService.requestSave(player)
	ListingService.push(player)
end

-- Requests -----------------------------------------------------------------------

local function result(ok: boolean, message: string): Types.SellingResult
	return { ok = ok, message = message }
end

local function countListed(data: Types.ProfileData): number
	local n = 0
	for _, listing in data.playerListings do
		if listing.state == "Listed" then
			n += 1
		end
	end
	return n
end

local function freeSpot(data: Types.ProfileData): number?
	local used: { [number]: boolean } = {}
	for _, listing in data.playerListings do
		used[listing.spot] = true
	end
	for spot = 1, O.MaxEntries do
		if not used[spot] then
			return spot
		end
	end
	return nil
end

local function checkAsk(ask: number, estimate: number): string?
	local low, high = Selling.askRange(estimate)
	if ask < low or ask > high then
		return `Choose a price from {Format.money(low)} to {Format.money(high)}.`
	end
	return nil
end

local NOT_AT_PC = "Use the PC in your own bedroom to sell."

local function create(player: Player, uid: string, ask: number, declaredFaulty: boolean): Types.SellingResult
	local data = DataService.getData(player)
	if not data then
		return result(false, "Still loading. Try again in a moment.")
	elseif not PlotService.isAtPc(player) then
		return result(false, NOT_AT_PC)
	elseif countListed(data) >= O.ListingSlots then
		return result(false, `You can sell {O.ListingSlots} things at a time.`)
	end
	local spot = freeSpot(data)
	if not spot then
		return result(false, "The sale corner is full. Sell or take back a stored PC first.")
	end

	local goods: Selling.Goods
	local part: PartInstance? = nil
	if uid == BENCH then
		local build = BuildService.getFinished(player)
		if not build then
			return result(false, "Finish the PC and close its side panel first.")
		end
		goods = goodsOfBuild(build, declaredFaulty)
	else
		part = InventoryService.get(player, uid)
		if not part then
			return result(false, "You don't have that part any more.")
		end
		goods = goodsOfPart(part, declaredFaulty)
	end
	local estimate = Selling.estimate(goods)
	local problem = checkAsk(ask, estimate)
	if problem then
		return result(false, problem)
	end

	local listing: PlayerListing = {
		uid = (string.gsub(HttpService:GenerateGUID(false), "-", "")),
		title = "",
		askPrice = ask,
		estimate = estimate,
		declaredFaulty = goods.declaredFaulty,
		state = "Listed",
		secondsLeft = O.ListingSeconds,
		spot = spot,
		nextOfferIn = 0,
	}
	if part then
		listing.part = InventoryService.remove(player, uid)
		listing.title = PartCatalog.displayName(PartCatalog.get(part.partId) :: PartDef)
	else
		local build = BuildService.takeFinished(player)
		if not build then
			return result(false, "Finish the PC and close its side panel first.")
		end
		listing.build = build
		listing.title = buildTitle(build)
	end
	ListingService.scheduleOffer(player, listing)
	table.insert(data.playerListings, listing)
	DataService.requestSave(player)
	show(player, listing)
	ListingService.push(player)
	ListingService.Listed:Fire(player, listing)
	return result(true, `Listed {listing.title} for {Format.money(ask)}. Offers arrive in Messages.`)
end

local function act(player: Player, action: string, uid: string, ask: number?): Types.SellingResult
	local data = DataService.getData(player)
	local listing = ListingService.find(player, uid)
	if not data or not listing then
		return result(false, "That listing is gone.")
	elseif not PlotService.isAtPc(player) then
		return result(false, NOT_AT_PC)
	elseif listing.state == "Sold" then
		return result(false, "The buyer is already on the way.")
	end

	if action == "unlist" then
		if listing.state ~= "Listed" then
			return result(false, "It isn't for sale.")
		end
		ListingService.takeDown(player, listing, "The listing was taken down.")
		return result(true, if listing.part then "Taken down. The part is back in your inventory." else "Taken down. The PC is stored in the sale corner.")
	elseif action == "relist" then
		if not ask then
			return result(false, "Choose a price.")
		end
		if listing.state == "Stored" and countListed(data) >= O.ListingSlots then
			return result(false, `You can sell {O.ListingSlots} things at a time.`)
		end
		local problem = checkAsk(ask, listing.estimate)
		if problem then
			return result(false, problem)
		end
		local wasStored = listing.state == "Stored"
		listing.askPrice = ask
		if wasStored then
			listing.state = "Listed"
			listing.secondsLeft = O.ListingSeconds
		end
		ListingService.scheduleOffer(player, listing)
		DataService.requestSave(player)
		ListingService.push(player)
		return result(true, if wasStored then `For sale again at {Format.money(ask)}.` else `New price: {Format.money(ask)}.`)
	elseif action == "bench" then
		local build = listing.build
		if listing.state ~= "Stored" or not build then
			return result(false, "Take the listing down first.")
		elseif not BuildService.putBack(player, build) then
			return result(false, "Clear your workbench first.")
		end
		ListingService.remove(player, uid)
		return result(true, "The PC is back on your workbench.")
	end
	return result(false, "Unknown action.")
end

local function sellables(player: Player): { Types.SellableView }?
	if not DataService.getData(player) then
		return nil
	end
	local out: { Types.SellableView } = {}
	local function add(uid: string, title: string, category: Types.ListingCategory, condition: Types.Condition?, goods: Selling.Goods, faulty: Selling.Goods)
		table.insert(out, {
			uid = uid,
			title = title,
			category = category,
			condition = condition,
			tested = testedLabel(goods),
			score = if goods.isPc and goods.passed then goods.score else nil,
			estimate = Selling.estimate(goods),
			estimateFaulty = Selling.estimate(faulty),
		})
	end
	local build = BuildService.getFinished(player)
	if build then
		add(BENCH, buildTitle(build), "JunkPC", nil, goodsOfBuild(build, false), goodsOfBuild(build, true))
	end
	for _, part in InventoryService.list(player) do
		local def = PartCatalog.get(part.partId)
		if def then
			local goods = goodsOfPart(part, false)
			add(part.uid, PartCatalog.displayName(def), def.category, goods.parts[1].condition, goods, goodsOfPart(part, true))
		end
	end
	return out
end

-- Lifecycle -----------------------------------------------------------------------

-- After a (re)join: check the saved listings and put them back on show.
local function restore(player: Player)
	local data = DataService.getData(player)
	if restored[player] or not data or not PlotService.getPlot(player) then
		return
	end
	restored[player] = true
	for i = #data.playerListings, 1, -1 do
		local listing = data.playerListings[i]
		local valid = type(listing.uid) == "string" and type(listing.spot) == "number" and O.SaleSpots[listing.spot] ~= nil
		if listing.build then
			for _, part in listing.build.parts do
				valid = valid and PartCatalog.get(part.partId) ~= nil
			end
		else
			valid = valid and listing.part ~= nil and PartCatalog.get(listing.part.partId) ~= nil
		end
		if not valid then
			warn(`[ListingService] {player.Name}: dropping an unreadable listing`)
			table.remove(data.playerListings, i)
		else
			show(player, listing)
		end
	end
	ListingService.Restored:Fire(player)
	ListingService.push(player)
end

local function layMat(bedroom: Instance)
	local first, last = O.SaleSpots[1].Position, O.SaleSpots[3].Position
	local mat = Instance.new("Part")
	mat.Name = "SaleMat"
	mat.Anchored = true
	mat.CanCollide = false
	mat.CanTouch = false
	mat.Material = Enum.Material.Fabric
	mat.Color = Theme.Colors.InkSoft
	mat.Size = Vector3.new(last.X - first.X + 3.6, 0.06, 2.1)
	mat.CFrame = (bedroom :: Model):GetPivot() * CFrame.new((first.X + last.X) / 2, first.Y, first.Z)
	mat.Parent = bedroom
end

function ListingService.init()
	DataService.ProfileLoaded:Connect(restore)
	PlotService.PlotClaimed:Connect(function(player: Player)
		task.defer(restore, player)
	end)
	PlotService.PlotReleasing:Connect(function(player: Player)
		for _, model in displays[player] or {} do
			model:Destroy()
		end
		displays[player] = nil
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		restored[player] = nil
		pushQueued[player] = nil
	end)

	NetServer.onInvoke("GetSelling", NetServer.noArgs, snapshot)
	NetServer.onInvoke("GetSellables", NetServer.noArgs, sellables)
	NetServer.onInvoke("CreateListing", function(_: Player, ...: unknown): boolean
		local uid, ask, declared = ...
		return select("#", ...) == 3 and Guard.id(uid) and Guard.integer(ask, 1, Config.Economy.MaxCash) and Guard.boolean(declared)
	end, create)
	local ACTIONS: { [string]: boolean } = { unlist = true, relist = true, bench = true }
	NetServer.onInvoke("ListingAction", function(_: Player, ...: unknown): boolean
		local action, uid, ask = ...
		local count = select("#", ...)
		return (count == 2 or count == 3) and Guard.oneOf(action, ACTIONS) and Guard.id(uid)
			and (ask == nil or Guard.integer(ask, 1, Config.Economy.MaxCash))
	end, act)
end

function ListingService.start()
	local plots = workspace:FindFirstChild(Config.Plots.FolderName)
	if plots then
		for _, plot in plots:GetChildren() do
			local bedroom = plot:FindFirstChild(Config.Plots.BedroomName)
			if bedroom and bedroom:IsA("Model") then
				layMat(bedroom)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		task.spawn(restore, player)
	end
end

-- Debug ------------------------------------------------------------------------------

function ListingService.debugCreate(player: Player, uid: string, ask: number?, declared: boolean?): Types.SellingResult
	local price = ask
	if not price then
		for _, view in sellables(player) or {} do
			if view.uid == uid then
				price = view.estimate
			end
		end
	end
	return create(player, uid, price or 1, declared == true)
end

function ListingService.debugSnapshot(player: Player): any
	return snapshot(player)
end

return ListingService

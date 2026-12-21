--!strict
-- The list of every remote, and helpers to get them on either side.
-- The server creates them (Net.createAll) under ReplicatedStorage.Remotes at runtime.
-- Server-side validation and rate limiting live in server/Util/NetServer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)

export type RemoteKind = "Event" | "Function"

-- Direction is noted for readers; the code doesn't depend on it.
local Definitions: { [string]: RemoteKind } = {
	-- client -> server
	GetInitialData = "Function", -- () -> InitialData?
	UpdateSettings = "Event", -- (musicVolume, sfxVolume, uiScale)
	GetInventory = "Function", -- () -> { PartView }?
	GetMarket = "Function", -- () -> MarketSnapshot?
	BuyListing = "Function", -- (listingId) -> BuyResult?
	GetLedger = "Function", -- () -> BankSnapshot?
	BuildAction = "Function", -- (action: "install" | "remove" | "closePanel" | "openPanel" | "tidy" | "step" | "cancel", uidOrToken?) -> BuildResult?
	ExitBuild = "Event", -- ()
	PowerAction = "Function", -- (action: "on" | "off") -> PowerResult?
	GetBuild = "Function", -- () -> BuildSnapshot?
	TutorialAction = "Event", -- (action: "pcOpened" | "skip")
	GetAway = "Function", -- () -> AwaySummary?
	JobAction = "Function", -- (action: "look" | "start" | "answer", category?) -> JobView?
	GetSelling = "Function", -- () -> SellingSnapshot?
	GetSellables = "Function", -- () -> { SellableView }?
	CreateListing = "Function", -- (uid: "bench" | partUid, askPrice, declaredFaulty) -> SellingResult?
	ListingAction = "Function", -- (action: "unlist" | "relist" | "bench", listingUid, askPrice?) -> SellingResult?
	OfferAction = "Function", -- (action: "accept" | "decline" | "counter", offerId, amount?) -> SellingResult?

	-- server -> client
	Toast = "Event", -- (text, kind)
	InventoryDelta = "Event", -- (added: { PartView }, removedUids: { string })
	MarketDelta = "Event", -- (added: { ListingView }, removed: { RemovedListing }, nextRefreshAt)
	BuildState = "Event", -- (kind: BuildEventKind, snapshot: BuildSnapshot?, info: { [string]: any }?)
	TestFinished = "Event", -- (outcome: TestOutcome, score, fault: TestFault?)
	LevelUp = "Event", -- (level, newTier?)
	SellingState = "Event", -- (snapshot: SellingSnapshot)
	SaleDone = "Event", -- (info: { amount, title, scam, spot })
	BuyerPickup = "Event", -- to everyone: (item: Model, plotIndex, spot, variant)
	Delivery = "Event", -- (kind: DeliveryEventKind, box: Model?, info: { [string]: any }?)
}

local Net = {}
Net.Definitions = table.freeze(Definitions)

local function folder(): Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(Config.Net.FolderName)
		if existing and existing:IsA("Folder") then
			return existing
		end
		local created = Instance.new("Folder")
		created.Name = Config.Net.FolderName
		created.Parent = ReplicatedStorage
		return created
	end
	local found = ReplicatedStorage:WaitForChild(Config.Net.FolderName, Config.Net.ClientWaitSeconds)
	assert(found and found:IsA("Folder"), "[Net] Remotes folder never appeared")
	return found
end

-- Server only. Creates every remote in Definitions. Safe to call twice.
function Net.createAll()
	assert(RunService:IsServer(), "[Net] createAll is server-only")
	local root = folder()
	for name, kind in Definitions do
		if not root:FindFirstChild(name) then
			local remote: Instance = if kind == "Event" then Instance.new("RemoteEvent") else Instance.new("RemoteFunction")
			remote.Name = name
			remote.Parent = root
		end
	end
end

local function get(name: string, kind: RemoteKind): Instance
	assert(Definitions[name] == kind, `[Net] {name} is not a remote {kind}`)
	local root = folder()
	local remote = if RunService:IsServer() then root:FindFirstChild(name) else root:WaitForChild(name, Config.Net.ClientWaitSeconds)
	assert(remote, `[Net] remote {name} is missing`)
	return remote
end

function Net.event(name: string): RemoteEvent
	return get(name, "Event") :: RemoteEvent
end

function Net.func(name: string): RemoteFunction
	return get(name, "Function") :: RemoteFunction
end

return Net

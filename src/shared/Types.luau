--!strict
-- Shared data types. The save format is ProfileData (schema version in Config.Save).
-- Later milestones extend these types; any change to saved fields needs a migration.

export type Condition = "Broken" | "Poor" | "Fair" | "Good" | "Mint"

export type Settings = {
	musicVolume: number, -- 0..1
	sfxVolume: number, -- 0..1
	uiScale: number, -- Config.UI.UserScaleMin..UserScaleMax
}

export type Transaction = {
	t: number, -- os.time()
	kind: string, -- "Purchase" | "Sale" | "Refund" | "Job" | "Debug" ...
	amount: number, -- signed dollars
	note: string,
}

-- Part categories. Junk PCs and lots are marketplace listing kinds (M3/M9),
-- not catalog parts.
export type Category = "CPU" | "Motherboard" | "RAM" | "GPU" | "Storage" | "PSU" | "Case" | "Cooler"
export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic"
export type FormFactor = "ATX" | "mATX" | "ITX"
export type RamType = "DDR2" | "DDR3" | "DDR4"
export type Fault = "NoBoot" | "Artifacting" | "RandomShutdown" | "Capacitor"

-- One catalog entry (GDD 6.1). Only the fields that apply to the category are set.
export type PartDef = {
	id: string,
	category: Category,
	brand: string, -- fictional
	name: string,
	tag: string, -- plain English: "mid-range 2014 gaming card"
	tier: number, -- 1..4
	baseValue: number, -- dollars at Good condition
	wattage: number, -- power draw in W (0 for cases and PSUs)
	perf: number, -- 0..100 (CPU, GPU, RAM; 0 for the rest)
	rarity: Rarity,
	unlockLevel: number, -- computed from tier and category (Config.Catalog)
	iconKey: string, -- placeholder icon key until the art pass (docs/ASSETS.md)
	modelName: string, -- ReplicatedStorage.Assets.Parts.<modelName> (M3+)

	socket: string?, -- CPU, Motherboard
	includesCooler: boolean?, -- CPU ships with a stock cooler
	builtInGraphics: boolean?, -- CPU can show a picture without a graphics card
	coolerSockets: { string }?, -- Cooler: sockets it fits
	ramType: RamType?, -- Motherboard, RAM
	ramSlots: number?, -- Motherboard
	sataPorts: number?, -- Motherboard
	formFactor: FormFactor?, -- Motherboard: its size. Case: the largest board it takes.
	lengthMm: number?, -- GPU length
	maxGpuLengthMm: number?, -- Case
	outputWatts: number?, -- PSU
	capacityGb: number?, -- RAM, Storage
}

-- A physical part the player owns (GDD 6.6). trueCondition and faults are
-- server-only secrets until the part is revealed (opened/tested).
export type PartInstance = {
	uid: string,
	partId: string,
	condition: Condition, -- what the listing said
	trueCondition: Condition, -- hidden until revealed
	revealed: boolean, -- true once opened/tested: the player now sees trueCondition
	faults: { Fault },
	cleanliness: number, -- 0..100 (Stage 2 refurb)
	pasteFresh: boolean,
	cableManaged: boolean,
	sourceListingId: string?,
	acquiredAt: number, -- os.time()
	testedOk: boolean?, -- was in a PC that passed Power On
	knownFaulty: boolean?, -- Power On named it as the faulty part
	earned: { [string]: boolean }?, -- motherboards: XP already paid for this PC
}

-- What the client may see of a PartInstance. Never includes hidden faults or
-- the true condition of an unrevealed part.
export type PartView = {
	uid: string,
	partId: string,
	condition: Condition,
	revealed: boolean,
	status: PartStatus?, -- nil: not tested yet
}

export type PartStatus = "Tested" | "Faulty"

-- A PC on a workbench (saved). Installed parts leave the inventory and live
-- here, in install order (that order decides which RAM / drive slot is which).
export type Build = {
	id: string,
	benchId: string, -- "Bedroom" (Stage 2 adds garage benches)
	parts: { PartInstance },
	panelClosed: boolean,
	poweredOn: boolean,
	lastTestScore: number?,
	lastTestOutcome: TestOutcome?, -- nil = not tested since the last part change
	lastFaultUid: string?, -- the last part a test blamed (it may be out of the PC by now)
	cableManaged: boolean,
	cleaned: boolean,
}

-- What the client sees of a build.
export type BuildSnapshot = {
	benchId: string,
	parts: { PartView },
	panelClosed: boolean,
	cableManaged: boolean,
	lastTestScore: number?,
	lastTestOutcome: TestOutcome?,
	faultPartId: string?, -- the faulty part the last failed test named
}

-- How a Power On test ended, as the player sees it (GDD 5.5, src/shared/PostTest).
export type TestOutcome = "Pass" | "Artifacts" | "Shutdown" | "LongBeeps" | "Silent"
export type TestBeep = "OK" | "Double" | "Long" | "None"

-- The part a failed test blames. It's always the part that really is faulty.
export type TestFault = {
	uid: string,
	partId: string,
	again: boolean, -- a different part of the same kind was blamed last time
}

export type TestPlan = {
	outcome: TestOutcome,
	beep: TestBeep,
	artifacts: boolean,
	score: number, -- what the benchmark counts up to
	seconds: number, -- when the test ends, from the button press
}

export type PowerResult = {
	ok: boolean,
	message: string,
	plan: TestPlan?,
}

export type AssemblyPrompt = {
	action: string,
	token: string,
	key: string,
	index: number,
	total: number,
	label: string,
}

export type BuildResult = {
	prompt: AssemblyPrompt?,
	ok: boolean,
	message: string,
	snapshot: BuildSnapshot?,
}

-- Server -> client build-mode events.
export type BuildEventKind = "Enter" | "Exit" | "Changed"

-- One part inside a marketplace listing or an order, with the hidden truth.
-- Server only: the client sees ListingView.
export type ListedPart = {
	partId: string,
	condition: Condition, -- what the listing says
	trueCondition: Condition,
	faults: { Fault },
	loose: boolean?, -- lies in the box instead of in the machine
}

export type ListingKind = "Part" | "JunkPC"
-- A part category, or "JunkPC" for whole machines.
export type ListingCategory = Category | "JunkPC"

-- A KerbSide listing in a player's feed (server only, not saved).
export type MarketListing = {
	id: string,
	kind: ListingKind,
	category: ListingCategory,
	title: string,
	items: { ListedPart }, -- one for a Part listing; the machine's parts for a JunkPC
	missing: Category?, -- JunkPC: the deliberately missing part
	condition: Condition, -- shown condition
	price: number,
	marketValue: number, -- at the shown condition
	sellerName: string,
	sellerRating: number,
	blurb: string,
	postedAt: number, -- os.time()
	takeAt: number?, -- good deals: when "another buyer" takes it
	pinned: boolean?, -- the tutorial's junk PC: stays until it's bought
}

-- What the client may see of a listing (no true condition, no faults, no takeAt).
export type ListingView = {
	id: string,
	kind: ListingKind,
	category: ListingCategory,
	title: string,
	partIds: { string },
	missing: string?,
	condition: Condition,
	price: number,
	marketValue: number,
	sellerName: string,
	sellerRating: number,
	blurb: string,
	postedAt: number,
	pinned: boolean?,
}

export type RemovedReason = "Taken" | "Expired" | "Bought"
export type RemovedListing = { id: string, reason: RemovedReason }

export type MarketSnapshot = {
	listings: { ListingView },
	nextRefreshAt: number,
	serverNow: number,
}

export type BuyResult = {
	ok: boolean,
	message: string,
	arriveIn: number?, -- seconds until delivery
}

export type BankSnapshot = {
	cash: number,
	lifetimeEarned: number,
	ledger: { Transaction }, -- oldest first
	serverNow: number,
}

-- A purchase on its way (saved). M4 turns it into a box at the door.
export type Order = {
	id: string,
	listingId: string,
	title: string,
	items: { ListedPart },
	price: number,
	orderedAt: number,
	arriveAt: number,
	status: string, -- "Pending" | "Delivered" (box exists) | "Opened" (empty box, parts in inventory)
	boxType: string, -- "Small" | "Medium" | "Large"
	tutorial: boolean?, -- the tutorial's junk PC
}

-- Where a box is (attribute "State" on the box model).
export type BoxState = "Door" | "Carried" | "Bench" | "Empty"

-- Server -> owner client notifications about their parcels.
export type DeliveryEventKind = "Arrived" | "PickedUp" | "PutDown" | "Opened" | "Trashed" | "Refused"

-- Selling (M7) -----------------------------------------------------------------

export type ListingState = "Listed" | "Stored" | "Sold" -- Sold = the buyer is on the way
export type TestedLabel = "Passed" | "Untested" | "Faulty"

-- Something the player has put up for sale (saved). It holds the item itself:
-- a finished PC taken off the bench, or a loose part out of the inventory.
export type PlayerListing = {
	uid: string,
	title: string,
	build: Build?,
	part: PartInstance?,
	askPrice: number,
	estimate: number, -- market estimate shown when it was listed
	declaredFaulty: boolean,
	state: ListingState,
	secondsLeft: number, -- play time before it's stored
	spot: number, -- place in the sale corner
	nextOfferIn: number, -- seconds
	onlyBuyer: string?, -- during the tutorial only this type writes
	sale: { price: number, scam: boolean, buyerType: string, buyerName: string }?,
}

export type ChatLine = { from: "Buyer" | "You" | "Info", text: string }

-- A buyer's chat (saved while open). Server only: the client sees OfferView.
export type Offer = {
	id: string,
	listingUid: string,
	title: string,
	buyerType: string,
	buyerName: string,
	price: number,
	limit: number, -- hidden
	patience: number, -- hidden
	state: "Open" | "Closed",
	sentAt: number,
	expiresAt: number,
	quickUntil: number?, -- answer before this for a bonus
	lines: { ChatLine },
}

export type PlayerListingView = {
	uid: string,
	title: string,
	category: ListingCategory,
	askPrice: number,
	estimate: number,
	tested: TestedLabel,
	score: number?, -- benchmark of a PC that passed
	state: ListingState,
	secondsLeft: number,
	offers: number, -- open ones
}

export type OfferView = {
	id: string,
	listingUid: string,
	title: string,
	buyerName: string,
	price: number,
	askPrice: number,
	estimate: number,
	open: boolean,
	sentAt: number,
	expiresAt: number,
	quickUntil: number?,
	lines: { ChatLine },
}

export type SellingSnapshot = {
	listings: { PlayerListingView },
	offers: { OfferView }, -- newest first
	slots: number,
	benchFree: boolean,
	serverNow: number,
}

-- Something the player could list right now.
export type SellableView = {
	uid: string, -- "bench" for the finished PC on the workbench
	title: string,
	category: ListingCategory,
	condition: Condition?, -- parts only
	tested: TestedLabel,
	score: number?,
	estimate: number,
	estimateFaulty: number, -- if declared faulty
}

export type SellingResult = { ok: boolean, message: string }

export type ProfileData = {
	schema: number,
	cash: number,
	lifetimeEarned: number,
	lifetimeSales: number,
	xp: number,
	rating: number,
	inventory: { [string]: PartInstance },
	builds: { Build },
	orders: { Order },
	playerListings: { PlayerListing },
	offers: { Offer },
	ledger: { Transaction },
	unlocks: { [string]: boolean },
	tutorialStep: number, -- 0 = not started, 99 = finished or skipped
	jobReadyAt: number?, -- Unix time, absent until first payout
	settings: Settings,
	firstJoin: number,
	lastSeen: number,
	flags: { [string]: boolean },
}

-- Sent to the client once on join (GetInitialData).
export type InitialData = {
	settings: Settings,
	temporary: boolean, -- true when the save couldn't load and this session won't be saved
	plotIndex: number?,
}

-- What happened while the player was away (GetAway).
export type AwaySummary = {
	seconds: number,
	parcels: number,
	offers: { { title: string, count: number, best: number } },
}

-- The neighbour's side job, as the Jobs app shows it.
export type JobView = {
	active: boolean,
	available: boolean,
	neighbour: string?,
	symptom: string?,
	choices: { string }, -- part categories
	solved: number,
	total: number,
	pay: number,
	waitSeconds: number, -- until the next job
	message: string?,
	right: boolean?,
}

export type ToastKind = "Info" | "Success" | "Warning" | "Error" | "Money"

return {}

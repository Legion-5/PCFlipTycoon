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
}

-- What the client may see of a PartInstance. Never includes hidden faults or
-- the true condition of an unrevealed part.
export type PartView = {
	uid: string,
	partId: string,
	condition: Condition,
	revealed: boolean,
}

export type Build = {
	id: string,
	benchId: string,
	caseUid: string?,
	slots: { [string]: string },
	poweredOn: boolean,
	lastTestScore: number?,
	cableManaged: boolean,
	cleaned: boolean,
}

export type Order = {
	id: string,
	listingId: string,
	arriveAt: number,
	status: string,
	boxType: string,
}

export type PlayerListing = {
	uid: string,
	itemUid: string,
	askPrice: number,
	marketAtList: number,
	state: string,
	listedAt: number,
}

export type Offer = {
	id: string,
	listingUid: string,
	buyerType: string,
	patience: number,
	price: number,
	state: string,
	sentAt: number,
	expiresAt: number,
}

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

export type ToastKind = "Info" | "Success" | "Warning" | "Error" | "Money"

return {}

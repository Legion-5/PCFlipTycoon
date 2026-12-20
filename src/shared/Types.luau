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

-- A physical part the player owns (GDD 6.6). Filled in from M2.
export type PartInstance = {
	uid: string,
	partId: string,
	condition: Condition, -- what the listing said
	trueCondition: Condition, -- hidden until tested
	faults: { string },
	cleanliness: number,
	pasteFresh: boolean,
	cableManaged: boolean,
	sourceListingId: string?,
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

--!strict
-- Save migrations. Steps[n] upgrades a save from schema n to n + 1 in place.
-- To change the save format:
--   1. bump Config.Save.SchemaVersion,
--   2. add Steps[old version] here,
--   3. update Types.ProfileData and ProfileTemplate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

type SaveTable = { [string]: any }

-- Honour Mint on previously purchased parts, including unopened boxes.
local function repairMint(part: SaveTable)
	if part.condition == "Mint" or part.trueCondition == "Mint" then
		part.trueCondition = "Mint"
		part.faults = {}
		part.knownFaulty = nil
	end
end

local function repairBuild(build: SaveTable)
	for _, part in build.parts do
		repairMint(part)
		if part.trueCondition == "Mint" and build.lastFaultUid == part.uid then
			build.lastFaultUid = nil
			if build.lastTestOutcome ~= "Pass" then
				build.lastTestOutcome = nil
				build.lastTestScore = nil
			end
		end
	end
end

local Steps: { [number]: (data: SaveTable) -> () } = {
	[1] = function(data)
		for _, part in data.inventory or {} do repairMint(part) end
		for _, order in data.orders or {} do
			for _, item in order.items or {} do repairMint(item) end
		end
		for _, build in data.builds or {} do repairBuild(build) end
		for _, listing in data.playerListings or {} do
			if listing.part then repairMint(listing.part) end
			if listing.build then repairBuild(listing.build) end
		end
	end,
}

local Migrations = {}

-- Returns true when the save is now at the current schema. Returns false when
-- the save comes from a newer version of the game or a step is missing.
-- DataService runs this on a copy, so a failure never touches the real save.
function Migrations.run(data: SaveTable): (boolean, string?)
	local current = Config.Save.SchemaVersion
	if type(data.schema) ~= "number" then
		data.schema = 1 -- saves written before versioning count as v1
	end
	if data.schema > current then
		return false, `save is schema {data.schema}, this server knows {current}`
	end
	while data.schema < current do
		local step = Steps[data.schema]
		if not step then
			return false, `no migration from schema {data.schema}`
		end
		step(data)
		data.schema += 1
	end
	return true, nil
end

return Migrations

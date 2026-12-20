--!strict
-- Save migrations. Steps[n] upgrades a save from schema n to n + 1 in place.
-- To change the save format:
--   1. bump Config.Save.SchemaVersion,
--   2. add Steps[old version] here,
--   3. update Types.ProfileData and ProfileTemplate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

type SaveTable = { [string]: any }

local Steps: { [number]: (data: SaveTable) -> () } = {
	-- [1] = function(data) -- v1 -> v2 (Stage 2: garage) goes here in M9
	-- end,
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

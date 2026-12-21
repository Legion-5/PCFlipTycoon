--!strict
-- The client's copy of the player's parts, as PartViews (no hidden data).
-- Loaded once after the save loads, then kept in sync by InventoryDelta.
-- UI from M3 onwards reads from here and listens to Changed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local PartCatalog = require(Shared.PartCatalog)
local Signal = require(Shared.Util.Signal)

type PartView = Types.PartView

local InventoryController = {}

-- Fires after any change (load or delta).
InventoryController.Changed = Signal.new() :: Signal.Signal<>

local items: { [string]: PartView } = {}

local CONDITIONS: { [string]: boolean } = { Broken = true, Poor = true, Fair = true, Good = true, Mint = true }

-- Drops anything malformed; returns a clean view or nil.
local function clean(raw: any): PartView?
	if type(raw) ~= "table" or type(raw.uid) ~= "string" or type(raw.partId) ~= "string" then
		return nil
	end
	if not PartCatalog.get(raw.partId) or not CONDITIONS[raw.condition] then
		return nil
	end
	return {
		uid = raw.uid,
		partId = raw.partId,
		condition = raw.condition,
		revealed = raw.revealed == true,
		status = if raw.status == "Faulty" or raw.status == "Tested" then raw.status else nil,
	}
end

local function applyDelta(added: unknown, removed: unknown)
	if type(added) == "table" then
		for _, raw in added :: { any } do
			local view = clean(raw)
			if view then
				items[view.uid] = view -- added or updated
			end
		end
	end
	if type(removed) == "table" then
		for _, uid in removed :: { any } do
			if type(uid) == "string" then
				items[uid] = nil
			end
		end
	end
	InventoryController.Changed:Fire()
end

-- Call once the save has loaded (after ClientState.load).
function InventoryController.load(): boolean
	local ok, result = pcall(function(): any
		return Net.func("GetInventory"):InvokeServer()
	end)
	if not ok or type(result) ~= "table" then
		return false
	end
	table.clear(items)
	applyDelta(result, nil)
	return true
end

function InventoryController.init()
	Net.event("InventoryDelta").OnClientEvent:Connect(applyDelta)
end

function InventoryController.get(uid: string): PartView?
	return items[uid]
end

-- All parts, sorted in build order then by name, known faulty ones last.
function InventoryController.list(): { PartView }
	local out = {}
	for _, view in items do
		table.insert(out, view)
	end
	local order: { [string]: number } = {}
	for i, category in PartCatalog.Categories do
		order[category] = i
	end
	table.sort(out, function(a: PartView, b: PartView): boolean
		local da = PartCatalog.get(a.partId) :: Types.PartDef
		local db = PartCatalog.get(b.partId) :: Types.PartDef
		if da.category ~= db.category then
			return order[da.category] < order[db.category]
		end
		local faultyA, faultyB = a.status == "Faulty", b.status == "Faulty"
		if faultyA ~= faultyB then
			return faultyB
		end
		if da.name ~= db.name then
			return da.name < db.name
		end
		return a.uid < b.uid
	end)
	return out
end

function InventoryController.count(): number
	local n = 0
	for _ in items do
		n += 1
	end
	return n
end

return InventoryController

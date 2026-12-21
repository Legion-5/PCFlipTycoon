--!strict
-- Works out the one thing the player should do next (GDD 5.10, objective
-- tracker). Pure: the client passes in what it knows.

local Types = require(script.Parent.Types)
local PartCatalog = require(script.Parent.PartCatalog)
local Compatibility = require(script.Parent.Compatibility)
local Config = require(script.Parent.Config)

type PartDef = Types.PartDef

local Objectives = {}

export type State = {
	level: number,
	offers: number, -- open ones
	boxes: number, -- parcels waiting to be opened
	onTheWay: { string }, -- part ids in parcels that aren't open yet
	benchParts: { string }, -- part ids installed on the bench
	panelClosed: boolean,
	testOutcome: string?,
	faultPartId: string?,
	inventory: { string }, -- part ids, without known faulty ones
}

export type Objective = { key: string, title: string, hint: string }

local LABEL: { [string]: string } = {
	Case = "case",
	Motherboard = "motherboard",
	CPU = "CPU",
	Cooler = "CPU cooler",
	RAM = "stick of RAM",
	GPU = "graphics card",
	Storage = "drive",
	PSU = "power supply",
}

local function plural(n: number, one: string, many: string): string
	return if n == 1 then `1 {one}` else `{n} {many}`
end

-- Removes and returns the first part in `pool` that could go in next.
local function takeFitting(view: Compatibility.BuildView, category: Types.Category, pool: { string }): PartDef?
	for i, id in pool do
		local def = PartCatalog.get(id)
		if def and def.category == category and Compatibility.canInstall(view, def) then
			table.remove(pool, i)
			return def
		end
	end
	return nil
end

local function cheapest(view: Compatibility.BuildView, category: Types.Category, level: number): number?
	local best: number? = nil
	for _, def in PartCatalog.byCategory(category) do
		if PartCatalog.isUnlocked(def, level) and Compatibility.canInstall(view, def) then
			best = math.min(best or math.huge, def.baseValue)
		end
	end
	return best
end

function Objectives.next(state: State): Objective
	if state.offers > 0 then
		return { key = "offers", title = "Answer your offers", hint = `{plural(state.offers, "buyer is", "buyers are")} waiting in Messages on your PC` }
	end
	if state.panelClosed then
		if state.testOutcome == nil then
			return { key = "test", title = "Test your PC", hint = "Sit at the workbench and power it on" }
		elseif state.testOutcome == "Pass" then
			return { key = "list", title = "Sell your PC", hint = "Put it up for sale in My Listings" }
		end
		local def = if state.faultPartId then PartCatalog.get(state.faultPartId) else nil
		return { key = "fix", title = "Fix your PC", hint = if def then `Swap the faulty {def.name}` else "Test it again to find the faulty part" }
	end
	if state.boxes > 0 then
		return { key = "boxes", title = "Unpack your parcels", hint = `{plural(state.boxes, "box", "boxes")} waiting. Open them at the workbench` }
	end

	-- Walk through a PC in build order with the parts the player has.
	local view = Compatibility.emptyBuild()
	for _, id in state.benchParts do
		local def = PartCatalog.get(id)
		if def then
			Compatibility.place(view, def)
		end
	end
	local inventory, onTheWay = table.clone(state.inventory), table.clone(state.onTheWay)
	local toInstall, toArrive = 0, 0
	for _, category in PartCatalog.Categories do
		local have = if category == "Case" then view.case ~= nil
			elseif category == "Motherboard" then view.motherboard ~= nil
			elseif category == "CPU" then view.cpu ~= nil
			elseif category == "Cooler" then Compatibility.coolingSatisfied(view)
			elseif category == "RAM" then #view.ram > 0
			elseif category == "GPU" then Compatibility.hasGraphics(view)
			elseif category == "Storage" then #view.storage > 0
			else view.psu ~= nil
		if have then
			continue
		end
		local def = takeFitting(view, category, inventory)
		if def then
			toInstall += 1
		else
			def = takeFitting(view, category, onTheWay)
			if def then
				toArrive += 1
			end
		end
		if not def then
			local price = cheapest(view, category, state.level)
			local label = LABEL[category]
			return {
				key = "buy" .. category,
				title = if #state.benchParts + toInstall + toArrive == 0 then "Build your next PC" else "Finish your PC",
				hint = if price then `Buy a {label} (about ${price})` else `Find a {label} that fits`,
			}
		end
		Compatibility.place(view, def)
	end
	if toArrive > 0 then
		return { key = "wait", title = "Wait for the doorbell", hint = `{plural(toArrive, "part", "parts")} on the way` }
	elseif toInstall > 0 then
		return { key = "build", title = "Build your PC", hint = "You have every part. Go to the workbench" }
	end
	return { key = "close", title = "Finish your PC", hint = "Close the side panel at the workbench" }
end

-- The next level that brings new parts, for the small line under the goal.
function Objectives.nextUnlock(level: number): string
	for tier, needed in Config.Catalog.UnlockLevelByTier do
		if needed > level then
			return `Level {needed}: tier {tier} parts`
		end
	end
	return "More coming soon"
end

return Objectives

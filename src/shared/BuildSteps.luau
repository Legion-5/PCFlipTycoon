--!strict
-- Pure helpers for a build on a bench, shared by BuildService (server) and
-- BuildController (client). A build is a list of installed parts in install
-- order; everything else (the Compatibility BuildView, the step checklist,
-- which RAM / drive slot a part sits in) is worked out from that list.

local PartCatalog = require(script.Parent.PartCatalog)
local Compatibility = require(script.Parent.Compatibility)
local Types = require(script.Parent.Types)

type PartDef = Types.PartDef

export type Installed = { uid: string, partId: string }

export type StepState = "done" | "next" | "locked" | "optional" | "skipped"

export type Step = {
	key: string, -- a Category, or "Panel"
	label: string,
	state: StepState,
	uids: { string }, -- installed parts for this step
	hint: string?, -- e.g. "Stock cooler on the CPU"
}

local BuildSteps = {}

-- The checklist, in build order (GDD 5.4).
BuildSteps.Order = table.freeze({ "Case", "Motherboard", "CPU", "Cooler", "RAM", "GPU", "Storage", "PSU", "Panel" })

local LABELS: { [string]: string } = {
	Case = "Case",
	Motherboard = "Motherboard",
	CPU = "CPU",
	Cooler = "CPU cooler",
	RAM = "RAM",
	GPU = "Graphics card (optional)",
	Storage = "Storage drive",
	PSU = "Power supply",
	Panel = "Close the side panel",
}

-- Compatibility's view of the build.
function BuildSteps.view(parts: { Installed }, panelClosed: boolean): Compatibility.BuildView
	local view = Compatibility.emptyBuild()
	for _, part in parts do
		local def = PartCatalog.get(part.partId)
		if def then
			local c = def.category
			if c == "Case" then
				view.case = def
			elseif c == "Motherboard" then
				view.motherboard = def
			elseif c == "CPU" then
				view.cpu = def
			elseif c == "Cooler" then
				view.cooler = def
			elseif c == "RAM" then
				table.insert(view.ram, def)
			elseif c == "GPU" then
				view.gpu = def
			elseif c == "Storage" then
				table.insert(view.storage, def)
			elseif c == "PSU" then
				view.psu = def
			end
		end
	end
	view.panelClosed = panelClosed
	return view
end

-- Category of an installed part and its index among that category (1 = first
-- RAM stick / drive), or nil if the uid isn't installed.
function BuildSteps.slotOf(parts: { Installed }, uid: string): (string?, number)
	local counts: { [string]: number } = {}
	for _, part in parts do
		local def = PartCatalog.get(part.partId)
		if def then
			counts[def.category] = (counts[def.category] or 0) + 1
			if part.uid == uid then
				return def.category, counts[def.category]
			end
		end
	end
	return nil, 0
end

-- The step checklist for the build mode UI.
function BuildSteps.steps(parts: { Installed }, panelClosed: boolean): { Step }
	local view = BuildSteps.view(parts, panelClosed)
	local uidsBy: { [string]: { string } } = {}
	for _, part in parts do
		local def = PartCatalog.get(part.partId)
		if def then
			uidsBy[def.category] = uidsBy[def.category] or {}
			table.insert(uidsBy[def.category], part.uid)
		end
	end

	local out: { Step } = {}
	local blocked = false -- set once a required step isn't done
	for _, key in BuildSteps.Order do
		local uids = uidsBy[key] or {}
		local state: StepState
		local hint: string? = nil
		if key == "Panel" then
			local ok = Compatibility.canClosePanel(view)
			state = if panelClosed then "done" elseif ok then "next" else "locked"
		elseif key == "Cooler" and view.cpu and view.cpu.includesCooler then
			state = "skipped"
			hint = "Stock cooler included with the CPU"
		elseif #uids > 0 then
			state = "done"
		elseif key == "GPU" then
			state = if blocked or #view.ram == 0 then "locked" else "optional"
		elseif blocked then
			state = "locked"
		else
			state = "next"
		end
		if key ~= "GPU" and key ~= "Panel" and state ~= "done" and state ~= "skipped" then
			blocked = true
		end
		table.insert(out, { key = key, label = LABELS[key], state = state, uids = uids, hint = hint })
	end
	return out
end

-- Can this installed part come out right now?
function BuildSteps.canRemove(parts: { Installed }, panelClosed: boolean, uid: string): (boolean, string?)
	local category = BuildSteps.slotOf(parts, uid)
	if not category then
		return false, "That part isn't in this PC."
	end
	return Compatibility.canRemove(BuildSteps.view(parts, panelClosed), category :: Types.Category)
end

-- True when every required part is in (the panel can close).
function BuildSteps.isComplete(parts: { Installed }): boolean
	return (Compatibility.canClosePanel(BuildSteps.view(parts, false)))
end

return BuildSteps

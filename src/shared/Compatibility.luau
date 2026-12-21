--!strict
-- Pure building rules (GDD 5.4). Works on catalog data only (no brand names in
-- the rules), so new parts need no code change. Every "no" comes with a plain-
-- English reason the build UI shows in red.
--
-- Install order: Case → Motherboard → CPU → Cooler → RAM → GPU → Storage → PSU →
-- close panel. A step needs every *required* earlier step done. The GPU is only
-- required when the CPU has no built-in graphics; otherwise it's optional and
-- can go in any time after the RAM.

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

type PartDef = Types.PartDef

local Compatibility = {}

-- What's currently in a build, as catalog entries.
export type BuildView = {
	case: PartDef?,
	motherboard: PartDef?,
	cpu: PartDef?,
	cooler: PartDef?, -- aftermarket cooler (a CPU with includesCooler has its own)
	ram: { PartDef },
	gpu: PartDef?,
	storage: { PartDef },
	psu: PartDef?,
	panelClosed: boolean,
}

-- Which board sizes each case size takes.
local CASE_FITS: { [string]: { [string]: boolean } } = {
	ATX = { ATX = true, mATX = true, ITX = true },
	mATX = { mATX = true, ITX = true },
	ITX = { ITX = true },
}

function Compatibility.emptyBuild(): BuildView
	return { ram = {}, storage = {}, panelClosed = false }
end

-- True when the CPU has cooling: its stock cooler or an installed cooler.
function Compatibility.coolingSatisfied(view: BuildView): boolean
	local cpu = view.cpu
	return cpu ~= nil and (cpu.includesCooler == true or view.cooler ~= nil)
end

-- True when the PC can show a picture: built-in graphics or a graphics card.
function Compatibility.hasGraphics(view: BuildView): boolean
	local cpu = view.cpu
	return view.gpu ~= nil or (cpu ~= nil and cpu.builtInGraphics == true)
end

-- Puts a part into the view without checking the rules (see canInstall).
function Compatibility.place(view: BuildView, def: PartDef)
	local category = def.category
	if category == "Case" then
		view.case = def
	elseif category == "Motherboard" then
		view.motherboard = def
	elseif category == "CPU" then
		view.cpu = def
	elseif category == "Cooler" then
		view.cooler = def
	elseif category == "RAM" then
		table.insert(view.ram, def)
	elseif category == "GPU" then
		view.gpu = def
	elseif category == "Storage" then
		table.insert(view.storage, def)
	elseif category == "PSU" then
		view.psu = def
	end
end

local function drawOf(def: PartDef?): number
	return if def then def.wattage else 0
end

-- Watts the PSU must supply for this build (plus `extra`, if given):
-- total draw × headroom, rounded up.
function Compatibility.requiredWatts(view: BuildView, extra: PartDef?): number
	local total = drawOf(view.motherboard) + drawOf(view.cpu) + drawOf(view.cooler) + drawOf(view.gpu)
	for _, stick in view.ram do
		total += stick.wattage
	end
	for _, drive in view.storage do
		total += drive.wattage
	end
	if extra and extra.category ~= "PSU" and extra.category ~= "Case" then
		total += extra.wattage
	end
	return math.ceil(total * Config.Build.PsuHeadroom)
end

local function wattsReason(needed: number, psu: PartDef): string
	return `Needs {needed} W; this PSU gives {psu.outputWatts or 0} W.`
end

-- Checks that an installed PSU still covers the build once `extra` is added.
local function psuCovers(view: BuildView, extra: PartDef): (boolean, string?)
	local psu = view.psu
	if not psu then
		return true, nil
	end
	local needed = Compatibility.requiredWatts(view, extra)
	if needed > (psu.outputWatts or 0) then
		return false, wattsReason(needed, psu)
	end
	return true, nil
end

-- The first required step that's still missing, as text for "Install … first."
local function missingBefore(view: BuildView, category: Types.Category): string?
	if not view.case then
		return "Put a case on the bench first."
	end
	if category == "Motherboard" then
		return nil
	end
	if not view.motherboard then
		return "Install a motherboard first."
	end
	if category == "CPU" then
		return nil
	end
	if not view.cpu then
		return "Install the CPU first."
	end
	if category == "Cooler" then
		return nil
	end
	if not Compatibility.coolingSatisfied(view) then
		return "Fit a CPU cooler first."
	end
	if category == "RAM" then
		return nil
	end
	if #view.ram == 0 then
		return "Install some RAM first."
	end
	if category == "GPU" then
		return nil
	end
	if not Compatibility.hasGraphics(view) then
		return "This CPU has no built-in graphics. Install a graphics card first."
	end
	if category == "Storage" then
		return nil
	end
	if #view.storage == 0 then
		return "Install a storage drive first."
	end
	return nil
end

-- Can `def` go into this build right now? Returns (true) or (false, reason).
function Compatibility.canInstall(view: BuildView, def: PartDef): (boolean, string?)
	if view.panelClosed then
		return false, "Open the side panel first."
	end

	local category = def.category
	if category == "Case" then
		if view.case then
			return false, "There's already a case on the bench."
		end
		return true, nil
	end

	local missing = missingBefore(view, category)
	if missing then
		return false, missing
	end

	local case = view.case :: PartDef
	local board = view.motherboard

	if category == "Motherboard" then
		if board then
			return false, "This case already has a motherboard."
		end
		local fits = CASE_FITS[case.formFactor or ""]
		if not fits or not fits[def.formFactor or ""] then
			return false, `This {def.formFactor} board doesn't fit a {case.formFactor} case.`
		end
		return true, nil
	end

	board = board :: PartDef

	if category == "CPU" then
		if view.cpu then
			return false, "The board already has a CPU."
		end
		if def.socket ~= board.socket then
			return false, `This CPU uses {def.socket}. Your board takes {board.socket}.`
		end
		return psuCovers(view, def)
	end

	if category == "Cooler" then
		local cpu = view.cpu :: PartDef
		if view.cooler then
			return false, "There's already a cooler."
		end
		if cpu.includesCooler then
			return false, "This CPU already has its stock cooler."
		end
		local sockets = def.coolerSockets or {}
		if not table.find(sockets, cpu.socket or "") then
			return false, `{def.brand} {def.name} doesn't fit {cpu.socket}.`
		end
		return psuCovers(view, def)
	end

	if category == "RAM" then
		if def.ramType ~= board.ramType then
			return false, `This is {def.ramType} RAM. Your board takes {board.ramType}.`
		end
		local slots = board.ramSlots or 0
		if #view.ram >= slots then
			return false, `Board has {slots} RAM slots and {#view.ram} are full.`
		end
		return psuCovers(view, def)
	end

	if category == "GPU" then
		if view.gpu then
			return false, "The graphics slot is already taken."
		end
		local maxLength = case.maxGpuLengthMm or 0
		if (def.lengthMm or 0) > maxLength then
			return false, `Card is {def.lengthMm} mm; this case takes {maxLength} mm.`
		end
		return psuCovers(view, def)
	end

	if category == "Storage" then
		if #view.storage >= (board.sataPorts or 0) then
			return false, "Board has no free SATA port."
		end
		return psuCovers(view, def)
	end

	if category == "PSU" then
		if view.psu then
			return false, "There's already a power supply."
		end
		local needed = Compatibility.requiredWatts(view)
		if needed > (def.outputWatts or 0) then
			return false, wattsReason(needed, def)
		end
		return true, nil
	end

	return false, "That part can't go in a PC."
end

-- Can the part in `category` come out? Parts on the board come out before the
-- board; the board comes out before the case; a separate cooler before the CPU.
function Compatibility.canRemove(view: BuildView, category: Types.Category): (boolean, string?)
	if view.panelClosed then
		return false, "Open the side panel first."
	end
	if category == "Case" then
		if not view.case then
			return false, "There's no case to remove."
		end
		if view.motherboard or view.psu or #view.storage > 0 then
			return false, "Empty the case first."
		end
		return true, nil
	end
	if category == "Motherboard" then
		if not view.motherboard then
			return false, "There's no motherboard to remove."
		end
		if view.cpu or #view.ram > 0 or view.gpu then
			return false, "Take the CPU, RAM and graphics card off the board first."
		end
		return true, nil
	end
	if category == "CPU" then
		if not view.cpu then
			return false, "There's no CPU to remove."
		end
		if view.cooler then
			return false, "Remove the cooler first."
		end
		return true, nil
	end
	local present = if category == "Cooler"
		then view.cooler ~= nil
		elseif category == "RAM" then #view.ram > 0
		elseif category == "GPU" then view.gpu ~= nil
		elseif category == "Storage" then #view.storage > 0
		elseif category == "PSU" then view.psu ~= nil
		else false
	if not present then
		return false, "There's nothing there to remove."
	end
	return true, nil
end

-- Can the side panel close? Needs every required part and enough power.
function Compatibility.canClosePanel(view: BuildView): (boolean, string?)
	if view.panelClosed then
		return false, "The panel is already closed."
	end
	local missing = missingBefore(view, "PSU")
	if missing then
		return false, missing
	end
	local psu = view.psu
	if not psu then
		return false, "Install a power supply first."
	end
	local needed = Compatibility.requiredWatts(view)
	if needed > (psu.outputWatts or 0) then
		return false, wattsReason(needed, psu)
	end
	return true, nil
end

return Compatibility

--!strict
-- Synthetic PartDefs for tests, so rule tests don't depend on catalog prices.
-- Kept outside Tests/Cases: the runner treats every module in Cases as a case.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Types)

type PartDef = Types.PartDef

local TestParts = {}

local counter = 0

-- A part with sensible defaults; `fields` overrides any of them.
function TestParts.make(category: Types.Category, fields: { [string]: any }?): PartDef
	counter += 1
	local def: { [string]: any } = {
		id = `test_{string.lower(category)}_{counter}`,
		category = category,
		brand = "Testco",
		name = `Test {category} {counter}`,
		tag = "test part",
		tier = 1,
		baseValue = 10,
		wattage = 0,
		perf = 0,
		rarity = "Common",
		unlockLevel = 1,
		iconKey = "Part_" .. category,
		modelName = category .. "_T1",
	}
	for key, value in fields or {} do
		def[key] = value
	end
	return def :: any
end

function TestParts.case(formFactor: Types.FormFactor, maxGpu: number, tier: number?): PartDef
	return TestParts.make("Case", { formFactor = formFactor, maxGpuLengthMm = maxGpu, tier = tier or 1 })
end

function TestParts.board(socket: string, ramType: Types.RamType, ramSlots: number, sataPorts: number, formFactor: Types.FormFactor, watts: number?): PartDef
	return TestParts.make("Motherboard", { socket = socket, ramType = ramType, ramSlots = ramSlots, sataPorts = sataPorts, formFactor = formFactor, wattage = watts or 0 })
end

-- Has built-in graphics unless told otherwise.
function TestParts.cpu(socket: string, includesCooler: boolean, watts: number?, perf: number?, builtInGraphics: boolean?): PartDef
	return TestParts.make("CPU", { socket = socket, includesCooler = includesCooler, builtInGraphics = builtInGraphics ~= false, wattage = watts or 0, perf = perf or 10 })
end

function TestParts.cooler(sockets: { string }, watts: number?): PartDef
	return TestParts.make("Cooler", { coolerSockets = sockets, wattage = watts or 0 })
end

function TestParts.ram(ramType: Types.RamType, watts: number?, perf: number?): PartDef
	return TestParts.make("RAM", { ramType = ramType, wattage = watts or 0, perf = perf or 5 })
end

function TestParts.gpu(lengthMm: number, watts: number?, perf: number?): PartDef
	return TestParts.make("GPU", { lengthMm = lengthMm, wattage = watts or 0, perf = perf or 20 })
end

function TestParts.storage(watts: number?): PartDef
	return TestParts.make("Storage", { wattage = watts or 0 })
end

function TestParts.psu(outputWatts: number): PartDef
	return TestParts.make("PSU", { outputWatts = outputWatts })
end

return TestParts

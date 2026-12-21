--!strict
-- Where things sit inside a PC case on the bench, and the case sizes. All in
-- "case space": origin = the bench's CaseMount attachment (bench top, case
-- centre) turned by caseFrame(); +X = the motherboard side, -X = the open
-- side (facing the build camera), +Y = up.
-- Pure layout data and maths; PartVisuals builds the models that go here.

local Types = require(script.Parent.Types)

type PartDef = Types.PartDef

local BuildLayout = {}

-- Outer case size by the case's form factor (the largest board it takes).
BuildLayout.CaseSize = table.freeze({
	ATX = Vector3.new(1.6, 3.4, 3.2),
	mATX = Vector3.new(1.5, 2.9, 2.7),
	ITX = Vector3.new(1.4, 2.4, 2.3),
} :: { [string]: Vector3 })

-- Motherboard size (height, depth) by its own form factor.
BuildLayout.BoardSize = table.freeze({
	ATX = Vector2.new(2.6, 2.4),
	mATX = Vector2.new(2.2, 2.1),
	ITX = Vector2.new(1.6, 1.6),
} :: { [string]: Vector2 })

-- Brand colours (accents on boards, RAM heat spreaders, GPU shrouds...).
BuildLayout.BrandColor = table.freeze({
	["Toastwell"] = Color3.fromHex("3B6EA8"),
	["Threadbare"] = Color3.fromHex("B5452F"),
	["Rainbow Republic"] = Color3.fromHex("1E2430"),
	["Dragonish"] = Color3.fromHex("8C1D1D"),
	["Pirate Memory"] = Color3.fromHex("222222"),
	["DownloadMore"] = Color3.fromHex("2E7D4F"),
	["Restock Never"] = Color3.fromHex("1F1F1F"),
	["Driverfire"] = Color3.fromHex("A83232"),
	["Clickodeath"] = Color3.fromHex("9EA3A8"),
	["Boomtronic"] = Color3.fromHex("2A2A2A"),
	["Glass Oven"] = Color3.fromHex("2B2F36"),
	["Hot Air Inc."] = Color3.fromHex("C9CCD1"),
} :: { [string]: Color3 })

-- Case space from the bench's CaseMount: the case is turned so its open side
-- faces the bench's -Z end, where the build camera looks in from.
function BuildLayout.caseFrame(mount: CFrame): CFrame
	return mount * CFrame.Angles(0, math.rad(-90), 0)
end

function BuildLayout.caseSize(caseDef: PartDef?): Vector3
	local form = if caseDef then caseDef.formFactor else nil
	return BuildLayout.CaseSize[form or "ATX"] or BuildLayout.CaseSize.ATX
end

function BuildLayout.boardSize(boardDef: PartDef?): Vector2
	local form = if boardDef then boardDef.formFactor else nil
	return BuildLayout.BoardSize[form or "ATX"] or BuildLayout.BoardSize.ATX
end

-- The board's centre and its scale (1 = ATX) inside a case.
local function boardFrame(caseDef: PartDef?, boardDef: PartDef?): (Vector3, number)
	local case = BuildLayout.caseSize(caseDef)
	local board = BuildLayout.boardSize(boardDef)
	local top = case.Y - 0.3
	local centre = Vector3.new(case.X / 2 - 0.16, top - board.X / 2, 0.15)
	return centre, board.X / BuildLayout.BoardSize.ATX.X
end

-- Case-space CFrame for the part in `category` (index = which RAM stick /
-- drive, from 1). Every model is built facing -X (towards the open side).
function BuildLayout.slotCFrame(category: string, index: number, caseDef: PartDef?, boardDef: PartDef?, partDef: PartDef?): CFrame
	local case = BuildLayout.caseSize(caseDef)
	local board, s = boardFrame(caseDef, boardDef)
	if category == "Case" then
		return CFrame.new(0, case.Y / 2, 0)
	elseif category == "Motherboard" then
		return CFrame.new(board)
	elseif category == "CPU" then
		return CFrame.new(board + Vector3.new(-0.06, 0.62 * s, 0.3 * s))
	elseif category == "Cooler" then
		return CFrame.new(board + Vector3.new(-0.3, 0.62 * s, 0.3 * s))
	elseif category == "RAM" then
		return CFrame.new(board + Vector3.new(-0.12, 0.55 * s, (-0.32 - 0.14 * (index - 1)) * s))
	elseif category == "GPU" then
		local length = if partDef and partDef.lengthMm then partDef.lengthMm / 100 else 2
		return CFrame.new(board + Vector3.new(-0.3, -0.25 * s, 0.4 * s - length / 2 + 0.6))
	elseif category == "Storage" then
		return CFrame.new(-case.X / 2 + 0.55, 0.25 + 0.2 * (index - 1), -case.Z / 2 + 0.6)
	elseif category == "PSU" then
		return CFrame.new(-0.05, 0.4, case.Z / 2 - 0.65)
	end
	return CFrame.new(0, case.Y / 2, 0)
end

return BuildLayout

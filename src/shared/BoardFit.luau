--!strict
-- Pre-purchase checks only. Installation still checks slot counts, power, etc.
local Types = require(script.Parent.Types)
type Part = Types.PartDef
local BoardFit = {}

export type Hint = { label: string, detail: string, match: boolean? }

-- `bench` is the board in the PC being built; `owned` are loose boards and ones
-- on their way. A part that fits any of them is worth buying.
function BoardFit.check(part: Part, bench: Part?, owned: { Part }): Hint?
	if part.category == "Motherboard" then
		local specs = `{part.socket} · {part.ramType}`
		return { label = specs, detail = `Needs {part.socket} CPU and {part.ramType} RAM` }
	end
	if part.category ~= "CPU" and part.category ~= "RAM" then
		return nil
	end
	local ram = part.category == "RAM"
	local function specOf(def: Part): string?
		return if ram then def.ramType else def.socket
	end
	local spec = specOf(part)
	if not spec then
		return nil
	end
	local onBench = if bench then specOf(bench) else nil
	local loose: { string } = {}
	for _, board in owned do
		local need = specOf(board)
		if need and not table.find(loose, need) then
			table.insert(loose, need)
		end
	end
	if onBench == spec then
		return { label = `MATCH {spec}`, detail = `Bench board matches {spec}`, match = true }
	elseif table.find(loose, spec) then
		local detail = if onBench then `Fits your loose {spec} board, not the one on the bench` else `Owned board matches {spec}`
		return { label = `MATCH {spec}`, detail = detail, match = true }
	elseif onBench then
		return { label = `WRONG {spec}`, detail = `{spec} won't fit. Bench needs {onBench}.`, match = false }
	elseif #loose > 0 then
		return { label = `WRONG {spec}`, detail = `{spec} won't fit. Owned needs {table.concat(loose, " / ")}.`, match = false }
	end
	return { label = spec, detail = `Needs a {spec} motherboard` }
end

return BoardFit

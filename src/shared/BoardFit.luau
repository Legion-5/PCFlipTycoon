--!strict
-- Pre-purchase checks only. Installation still checks slot counts, power, etc.
local Types = require(script.Parent.Types)
type Part = Types.PartDef
local BoardFit = {}

export type Hint = { label: string, detail: string, match: boolean? }

function BoardFit.check(part: Part, boards: { Part }, installed: boolean): Hint?
	if part.category == "Motherboard" then
		local specs = `{part.socket} · {part.ramType}`
		return { label = specs, detail = `Needs {part.socket} CPU and {part.ramType} RAM` }
	end
	if part.category ~= "CPU" and part.category ~= "RAM" then return nil end
	local ram = part.category == "RAM"
	local spec = if ram then part.ramType else part.socket
	if not spec then return nil end
	local required: { string } = {}
	for _, board in boards do
		local need = if ram then board.ramType else board.socket
		if need and not table.find(required, need) then table.insert(required, need) end
	end
	if #required == 0 then
		return { label = spec, detail = `Needs a {spec} motherboard` }
	end
	local matches = table.find(required, spec) ~= nil
	local source = if installed then "Bench" else "Owned"
	local needs = table.concat(required, " / ")
	return {
		label = if matches then `MATCH {spec}` else `WRONG {spec}`,
		detail = if matches then `{source} board matches {spec}` else `{spec} won't fit. {source} needs {needs}.`,
		match = matches,
	}
end

return BoardFit

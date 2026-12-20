--!strict
-- Runtime argument checks for anything that crosses the network.
-- Every check returns a boolean and never errors, whatever it is given.

local Guard = {}

function Guard.isFiniteNumber(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function Guard.number(value: unknown, min: number, max: number): boolean
	if not Guard.isFiniteNumber(value) then
		return false
	end
	local n = value :: number
	return n >= min and n <= max
end

function Guard.integer(value: unknown, min: number, max: number): boolean
	if not Guard.number(value, min, max) then
		return false
	end
	local n = value :: number
	return n == math.floor(n)
end

function Guard.string(value: unknown, maxLength: number): boolean
	return type(value) == "string" and #value <= maxLength and utf8.len(value) ~= nil
end

function Guard.id(value: unknown): boolean
	-- Server-generated ids: letters, digits, dash and underscore, 1..64 chars.
	return type(value) == "string" and #value >= 1 and #value <= 64 and string.match(value, "^[%w_%-]+$") ~= nil
end

function Guard.boolean(value: unknown): boolean
	return type(value) == "boolean"
end

function Guard.oneOf(value: unknown, allowed: { [string]: any }): boolean
	return type(value) == "string" and allowed[value] ~= nil
end

return Guard

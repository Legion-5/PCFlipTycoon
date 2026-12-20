--!strict
-- Text formatting for money, numbers and durations.

local Format = {}

local function withCommas(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local result = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if result:sub(1, 1) == "," then
		result = result:sub(2)
	end
	return result
end

function Format.number(n: number): string
	local sign = if n < 0 then "-" else ""
	return sign .. withCommas(n)
end

function Format.money(n: number): string
	local sign = if n < 0 then "-" else ""
	return sign .. "$" .. withCommas(n)
end

function Format.signedMoney(n: number): string
	if n >= 0 then
		return "+$" .. withCommas(n)
	end
	return "-$" .. withCommas(n)
end

function Format.duration(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	local minutes = total // 60
	local secs = total % 60
	if minutes >= 60 then
		return string.format("%d:%02d:%02d", minutes // 60, minutes % 60, secs)
	end
	return string.format("%d:%02d", minutes, secs)
end

function Format.percent(fraction: number): string
	return string.format("%d%%", math.floor(fraction * 100 + 0.5))
end

return Format

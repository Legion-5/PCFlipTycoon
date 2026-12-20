--!strict
-- Pure level maths shared by server and client.

local Config = require(script.Parent.Config)

local Progression = {}

-- Total XP needed to reach `level` (level 1 needs 0).
function Progression.xpForLevel(level: number): number
	local cfg = Config.Progression
	if level <= 1 then
		return 0
	end
	return math.floor(cfg.XpBase * (level - 1) ^ cfg.XpExponent + 0.5)
end

function Progression.levelForXp(xp: number): number
	local cfg = Config.Progression
	local level = 1
	while level < cfg.MaxLevel and xp >= Progression.xpForLevel(level + 1) do
		level += 1
	end
	return level
end

-- Fraction (0..1) of the way from the current level to the next.
function Progression.levelProgress(xp: number): number
	local level = Progression.levelForXp(xp)
	if level >= Config.Progression.MaxLevel then
		return 1
	end
	local low = Progression.xpForLevel(level)
	local high = Progression.xpForLevel(level + 1)
	return math.clamp((xp - low) / (high - low), 0, 1)
end

return Progression

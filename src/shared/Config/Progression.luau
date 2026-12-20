--!strict
-- XP curve: xpForLevel(n) = round(XpBase * (n - 1) ^ XpExponent), cumulative.
-- See docs/GDD.md 5.9. XP sources and unlocks are added in M8.

return table.freeze({
	XpBase = 40,
	XpExponent = 1.6,
	MaxLevel = 50,
})

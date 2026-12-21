--!strict
-- Building rules (GDD 5.4). Used by src/shared/Compatibility.

return table.freeze({
	-- The PSU must supply total draw × this.
	PsuHeadroom = 1.2,
})

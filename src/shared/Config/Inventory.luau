--!strict
-- Player inventory limits. Stage 2 shelves add a physical capacity on top.

return table.freeze({
	-- Hard ceiling on loose parts in a save, so a bug can't bloat the save.
	MaxItems = 150,
	-- Starting cleanliness of a part (0..100) before Stage 2 refurbishing.
	DefaultCleanliness = 60,
})

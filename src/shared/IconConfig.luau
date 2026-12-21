--!strict
-- Every icon image ID in one place (docs/ASSETS.md), like SoundConfig.
-- Keys match Theme.Retro.Category. An empty ID keeps the coloured
-- placeholder tile, so a missing upload never breaks the UI.
--
-- Part icons: ForgeGUI style "PCFlipTycoon" v2 (minimal), 2026-12-21. They are
-- interim: when the Blender models land they may be redone to match them
-- (PLAN.md, Blender model update). Swap IDs here only.

local IconConfig = {}

local PARTS: { [string]: string } = {
	CPU = "rbxassetid://102741665985168",
	Motherboard = "rbxassetid://71595575369952",
	RAM = "rbxassetid://77091981059254",
	GPU = "rbxassetid://123014017965825",
	Storage = "rbxassetid://77931200682541",
	PSU = "rbxassetid://94514794451024",
	Case = "rbxassetid://135351391076171",
	Cooler = "rbxassetid://121176784055391",
	JunkPC = "rbxassetid://98918944845759",
}

-- HUD icons (ForgeGUI style v2, transparent). These are Image IDs, not the
-- Decal IDs Asset Manager shows: a Decal ID doesn't load in an ImageLabel.
local HUD: { [string]: string } = {
	Cash = "rbxassetid://100880681464788",
	Star = "rbxassetid://70369219742318",
	Level = "rbxassetid://92104371773636",
	Settings = "rbxassetid://83750244601907",
	Sprint = "rbxassetid://112296083123618",
	Close = "rbxassetid://103626218072474",
	Tap = "rbxassetid://79690399403728",
	Pointer = "rbxassetid://105571436728573",
	Store = "rbxassetid://138085603470557", -- for the M14 store button
	Truck = "rbxassetid://140607757890534", -- Express Delivery in the Store
}

-- The image for a part category, or nil while it has no uploaded icon.
function IconConfig.forCategory(category: string): string?
	local id = PARTS[category]
	return if id and id ~= "" then id else nil
end

-- A HUD icon, or nil while it has no uploaded image (callers keep their glyph).
function IconConfig.hud(key: string): string?
	local id = HUD[key]
	return if id and id ~= "" then id else nil
end

IconConfig.Parts = table.freeze(PARTS)
IconConfig.Hud = table.freeze(HUD)

return table.freeze(IconConfig)

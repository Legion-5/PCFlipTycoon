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

-- The image for a part category, or nil while it has no uploaded icon.
function IconConfig.forCategory(category: string): string?
	local id = PARTS[category]
	return if id and id ~= "" then id else nil
end

IconConfig.Parts = table.freeze(PARTS)

return table.freeze(IconConfig)

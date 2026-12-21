--!strict
-- Every part in Stages 1–3 (GDD 6.1–6.3). All brands and model names are fictional:
-- they follow real naming patterns, but never a real name or model number
-- (CLAUDE.md; PartCatalog_Test checks). Each part has a short plain-English tag.
--
-- Sockets: SKT-AX1 (Toastwell CPUs, Rainbow Republic boards; DDR2 and DDR3)
--          SKT-BR2 (Threadbare CPUs, Dragonish boards; DDR3 and DDR4)
--          SKT-CR3 (tier 4, both brands; DDR4)
-- baseValue is the price in dollars at Good condition, rebased on real used
-- prices from December 2026 (sources and estimates: docs/PRICES.md). unlockLevel is filled in
-- from Config.Catalog, so moving a tier's unlock is a Config change.
-- Add a part by adding a row; the rules (Compatibility) and prices (Valuation)
-- read these fields only.

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

type PartDef = Types.PartDef
type Category = Types.Category

local PartCatalog = {}

PartCatalog.Categories = table.freeze({ "Case", "Motherboard", "CPU", "Cooler", "RAM", "GPU", "Storage", "PSU" } :: { Category })

PartCatalog.Brands = table.freeze({
	CPU = { "Toastwell", "Threadbare" },
	Motherboard = { "Rainbow Republic", "Dragonish" },
	RAM = { "Pirate Memory", "DownloadMore" },
	GPU = { "Restock Never", "Driverfire" },
	Storage = { "Clickodeath" },
	PSU = { "Boomtronic" },
	Case = { "Glass Oven", "Hot Air Inc." },
	Cooler = { "Glass Oven", "Hot Air Inc." },
} :: { [string]: { string } })

PartCatalog.Sockets = table.freeze({ "SKT-AX1", "SKT-BR2", "SKT-CR3" })

-- Row helpers: each sets the common fields; finalize() fills in the rest.
type Row = { [string]: any }

local rows: { Row } = {}

local function add(row: Row)
	table.insert(rows, row)
end

local function cpu(id: string, brand: string, name: string, tier: number, value: number, watts: number, perf: number, socket: string, includesCooler: boolean, rarity: Types.Rarity, tag: string, builtInGraphics: boolean?)
	add({ id = id, category = "CPU", brand = brand, name = name, tier = tier, baseValue = value, wattage = watts, perf = perf, rarity = rarity, tag = tag, socket = socket, includesCooler = includesCooler, builtInGraphics = builtInGraphics == true })
end

local function board(id: string, brand: string, name: string, tier: number, value: number, watts: number, socket: string, ramType: Types.RamType, ramSlots: number, sataPorts: number, formFactor: Types.FormFactor, rarity: Types.Rarity, tag: string)
	add({ id = id, category = "Motherboard", brand = brand, name = name, tier = tier, baseValue = value, wattage = watts, perf = 0, rarity = rarity, tag = tag, socket = socket, ramType = ramType, ramSlots = ramSlots, sataPorts = sataPorts, formFactor = formFactor })
end

local function ram(id: string, brand: string, name: string, tier: number, value: number, watts: number, perf: number, ramType: Types.RamType, gb: number, rarity: Types.Rarity, tag: string)
	add({ id = id, category = "RAM", brand = brand, name = name, tier = tier, baseValue = value, wattage = watts, perf = perf, rarity = rarity, tag = tag, ramType = ramType, capacityGb = gb })
end

local function gpu(id: string, brand: string, name: string, tier: number, value: number, watts: number, perf: number, lengthMm: number, rarity: Types.Rarity, tag: string)
	add({ id = id, category = "GPU", brand = brand, name = name, tier = tier, baseValue = value, wattage = watts, perf = perf, rarity = rarity, tag = tag, lengthMm = lengthMm })
end

local function storage(id: string, name: string, tier: number, value: number, watts: number, gb: number, rarity: Types.Rarity, tag: string)
	add({ id = id, category = "Storage", brand = "Clickodeath", name = name, tier = tier, baseValue = value, wattage = watts, perf = 0, rarity = rarity, tag = tag, capacityGb = gb })
end

local function psu(id: string, name: string, tier: number, value: number, output: number, rarity: Types.Rarity, tag: string)
	add({ id = id, category = "PSU", brand = "Boomtronic", name = name, tier = tier, baseValue = value, wattage = 0, perf = 0, rarity = rarity, tag = tag, outputWatts = output })
end

local function case(id: string, brand: string, name: string, tier: number, value: number, formFactor: Types.FormFactor, maxGpu: number, rarity: Types.Rarity, tag: string)
	add({ id = id, category = "Case", brand = brand, name = name, tier = tier, baseValue = value, wattage = 0, perf = 0, rarity = rarity, tag = tag, formFactor = formFactor, maxGpuLengthMm = maxGpu })
end

local function cooler(id: string, brand: string, name: string, tier: number, value: number, watts: number, sockets: { string }, rarity: Types.Rarity, tag: string)
	add({ id = id, category = "Cooler", brand = brand, name = name, tier = tier, baseValue = value, wattage = watts, perf = 0, rarity = rarity, tag = tag, coolerSockets = sockets })
end

-- The cheaper tier 1 CPU of each brand has built-in graphics, so a first PC boots
-- without a graphics card. The faster ones need a card. Toastwell brings built-in
-- graphics back from tier 3; Threadbare never does.
-- CPUs ----------------------------------------------------------------------------
--  id                              brand     name            T  $    W    perf socket     stock  rarity  tag  graphics
cpu("cpu_quorin_duet_d210", "Toastwell", "Duet D7350", 1, 6, 65, 18, "SKT-AX1", true, "Common", "basic 2008 office dual-core", true)
cpu("cpu_quorin_duet_d240", "Toastwell", "T3-2150", 1, 8, 65, 22, "SKT-AX1", true, "Common", "quick 2011 dual-core")
cpu("cpu_halvex_bi_b120", "Threadbare", "Bulk 2-Core 2190", 1, 6, 65, 19, "SKT-BR2", true, "Common", "budget 2009 dual-core", true)
cpu("cpu_halvex_bi_b150", "Threadbare", "Bulk 2-Core 2290", 1, 8, 73, 23, "SKT-BR2", true, "Common", "faster 2010 dual-core")
cpu("cpu_quorin_quadline_q6", "Toastwell", "T5-2460", 2, 11, 95, 40, "SKT-AX1", true, "Common", "solid 2011 quad-core")
cpu("cpu_quorin_quadline_q9", "Toastwell", "T5-2580", 2, 15, 95, 46, "SKT-AX1", true, "Uncommon", "fast 2011 quad-core")
cpu("cpu_halvex_tri_t300", "Threadbare", "Bulk 3-Core 3290", 2, 12, 95, 42, "SKT-BR2", true, "Uncommon", "odd 2010 three-core")
cpu("cpu_halvex_quad_x450", "Threadbare", "Bulk 4-Core 4290", 2, 16, 95, 48, "SKT-BR2", true, "Uncommon", "good-value 2012 quad-core")
cpu("cpu_quorin_corestack_c5", "Toastwell", "T7-2750", 3, 24, 84, 64, "SKT-AX1", false, "Rare", "high-end 2011 quad-core", true)
cpu("cpu_quorin_corestack_c7", "Toastwell", "T7-3780", 3, 31, 84, 74, "SKT-AX1", false, "Rare", "high-end 2012 quad-core", true)
cpu("cpu_halvex_hexa_h600", "Threadbare", "Bulk 6-Core 6290", 3, 28, 125, 68, "SKT-BR2", false, "Rare", "mid-range 2012 six-core")
cpu("cpu_halvex_octa_o800", "Threadbare", "Bulk 8-Core 8290", 3, 44, 125, 76, "SKT-BR2", false, "Rare", "many-core 2012 budget chip")
cpu("cpu_quorin_corestack_c9", "Toastwell", "T7-4890K", 4, 59, 95, 90, "SKT-CR3", false, "Epic", "top 2014 gaming quad-core", true)
cpu("cpu_halvex_octa_o900x", "Threadbare", "Bulk 8-Core 9390", 4, 62, 105, 94, "SKT-CR3", false, "Epic", "power-hungry 2013 flagship")

-- Motherboards -------------------------------------------------------------------
--    id                         brand        name          T  $    W   socket     RAM     slots sata form    rarity  tag
board("mb_ostrava_harbor2", "Rainbow Republic", "G42 Basic mATX", 1, 30, 15, "SKT-AX1", "DDR2", 2, 2, "mATX", "Common", "plain 2008 office board")
board("mb_ostrava_harbor4", "Rainbow Republic", "P46 Plus ATX", 1, 45, 18, "SKT-AX1", "DDR2", 4, 4, "ATX", "Common", "roomy 2008 desktop board")
board("mb_brackline_base_m1", "Dragonish", "A72 Basic mATX", 1, 32, 15, "SKT-BR2", "DDR3", 2, 2, "mATX", "Common", "cheap 2010 starter board")
board("mb_ostrava_ridge4", "Rainbow Republic", "H69 Plus ATX", 2, 48, 20, "SKT-AX1", "DDR3", 4, 4, "ATX", "Uncommon", "mainstream 2011 board")
board("mb_brackline_base_m2", "Dragonish", "A96 Gaming ATX", 2, 51, 20, "SKT-BR2", "DDR3", 4, 4, "ATX", "Uncommon", "gaming 2012 board")
board("mb_brackline_nano_n1", "Dragonish", "A86 Mini ITX", 2, 55, 12, "SKT-BR2", "DDR3", 2, 2, "ITX", "Uncommon", "tiny 2013 board")
board("mb_ostrava_ridge_pro", "Rainbow Republic", "Z95 Pro ATX", 3, 69, 25, "SKT-AX1", "DDR3", 4, 6, "ATX", "Rare", "enthusiast 2014 board")
board("mb_brackline_forge_f4", "Dragonish", "B155 Gaming ATX", 3, 65, 25, "SKT-BR2", "DDR4", 4, 6, "ATX", "Rare", "gaming 2015 board")
board("mb_brackline_nano_n3", "Dragonish", "B155 Mini ITX", 3, 75, 15, "SKT-BR2", "DDR4", 2, 3, "ITX", "Rare", "compact 2015 gaming board")
board("mb_ostrava_summit", "Rainbow Republic", "X98 Deluxe ATX", 4, 110, 28, "SKT-CR3", "DDR4", 4, 6, "ATX", "Epic", "luxury 2014 board")
board("mb_brackline_forge_f6", "Dragonish", "X96 Gaming mATX", 4, 95, 25, "SKT-CR3", "DDR4", 4, 6, "mATX", "Epic", "high-end 2015 gaming board")

-- RAM (per stick) ------------------------------------------------------------------
--  id                      brand     name     T  $   W  perf type    GB  rarity  tag
ram("ram_dynamo_1g_ddr2", "Pirate Memory", "Cutlass 1GB DDR2-667", 1, 3, 3, 6, "DDR2", 1, "Common", "tiny 2007 memory stick")
ram("ram_dynamo_2g_ddr2", "Pirate Memory", "Cutlass 2GB DDR2-800", 1, 6, 4, 10, "DDR2", 2, "Common", "common 2008 memory stick")
ram("ram_kettra_2g_ddr3", "DownloadMore", "Buffer 2GB DDR3-1333", 1, 5, 3, 12, "DDR3", 2, "Common", "basic 2010 memory stick")
ram("ram_dynamo_4g_ddr3", "Pirate Memory", "Cutlass 4GB DDR3-1600", 2, 11, 4, 19, "DDR3", 4, "Common", "everyday 2012 gaming RAM")
ram("ram_kettra_4g_ddr3", "DownloadMore", "Buffer 4GB DDR3-1866", 2, 12, 4, 20, "DDR3", 4, "Uncommon", "quick 2012 gaming RAM")
ram("ram_kettra_8g_ddr3", "DownloadMore", "Buffer 8GB DDR3-1600", 3, 21, 5, 30, "DDR3", 8, "Uncommon", "roomy 2013 gaming RAM")
ram("ram_dynamo_8g_ddr4", "Pirate Memory", "Cutlass 8GB DDR4-2133", 3, 25, 4, 34, "DDR4", 8, "Uncommon", "early 2015 DDR4 stick")
ram("ram_kettra_16g_ddr4", "DownloadMore", "Buffer 16GB DDR4-2400", 3, 82, 5, 45, "DDR4", 16, "Rare", "big 2015 DDR4 stick")
ram("ram_dynamo_16g_ddr4_velocity", "Pirate Memory", "Cutlass Pro 16GB DDR4-3000", 4, 90, 5, 50, "DDR4", 16, "Epic", "top-speed 2015 DDR4")

-- Graphics cards -------------------------------------------------------------------
--  id                         brand         name           T  $    W    perf mm   rarity  tag
gpu("gpu_zephra_breeze220", "Restock Never", "RN 225 1GB", 1, 18, 49, 22, 170, "Common", "entry-level 2009 card")
gpu("gpu_brightline_glow12", "Driverfire", "D5 215 512MB", 1, 14, 19, 16, 168, "Common", "weak 2010 display card")
gpu("gpu_zephra_gale540", "Restock Never", "RN 665 2GB", 2, 24, 110, 38, 210, "Uncommon", "mid-range 2012 gaming card")
gpu("gpu_brightline_flare34", "Driverfire", "D7 268 2GB", 2, 27, 80, 40, 212, "Uncommon", "good-value 2013 gaming card")
gpu("gpu_zephra_tempest760", "Restock Never", "RN 975 4GB", 3, 49, 145, 66, 267, "Rare", "mid-range 2014 gaming card")
gpu("gpu_brightline_blaze56", "Driverfire", "D9 388 8GB", 3, 51, 275, 70, 275, "Rare", "power-hungry 2015 gaming card")
gpu("gpu_zephra_cyclone_x", "Restock Never", "RN 985 X 6GB", 4, 84, 250, 92, 290, "Epic", "flagship 2015 gaming card")
gpu("gpu_brightline_nova78", "Driverfire", "D9 398 X 8GB", 4, 80, 230, 88, 280, "Epic", "high-end 2015 gaming card")

-- Storage --------------------------------------------------------------------------
--      id                      name                    T  $   W  GB    rarity  tag
storage("sto_stackr_hdd_80", "Spinner 80GB 7200RPM", 1, 5, 7, 80, "Common", "ancient 2006 hard drive")
storage("sto_stackr_hdd_250", "Spinner 250GB 7200RPM", 1, 8, 7, 250, "Common", "small 2008 hard drive")
storage("sto_stackr_hdd_500", "Spinner 500GB 7200RPM", 2, 12, 7, 500, "Common", "basic 2010 hard drive")
storage("sto_stackr_ssd_120", "Swift 120GB SSD", 2, 16, 3, 120, "Uncommon", "first-upgrade 2012 SSD")
storage("sto_stackr_hdd_2t", "Spinner 2TB 5400RPM", 3, 35, 8, 2000, "Uncommon", "big 2013 storage drive")
storage("sto_stackr_ssd_250", "Swift 250GB SSD", 3, 28, 3, 250, "Rare", "popular 2014 SSD")
storage("sto_stackr_ssd_1t", "Swift 1TB SSD", 4, 75, 4, 1000, "Epic", "luxury 2015 SSD")

-- Power supplies -------------------------------------------------------------------
--  id                  name            T  $   out  rarity  tag
psu("psu_voltic_300", "BT-300 300W", 1, 10, 300, "Common", "no-frills 2008 supply")
psu("psu_voltic_350", "BT-350 350W", 1, 12, 350, "Common", "no-frills 2009 supply")
psu("psu_voltic_450", "BT-450 450W Bronze", 2, 18, 450, "Common", "sensible 2011 supply")
psu("psu_voltic_550", "BT-550 550W Bronze", 2, 23, 550, "Uncommon", "reliable 2012 gaming supply")
psu("psu_voltic_650", "BT-650 650W Bronze", 3, 32, 650, "Rare", "solid 2013 gaming supply")
psu("psu_voltic_750", "BT-750 750W Gold", 3, 40, 750, "Rare", "efficient 2014 gaming supply")
psu("psu_voltic_850", "BT-850 850W Gold", 4, 50, 850, "Epic", "heavy-duty 2015 supply")

-- Cases ----------------------------------------------------------------------------
--   id                          brand          name          T  $   takes   GPU mm rarity  tag
case("case_towerworks_beige", "Glass Oven", "GO-110 Office", 1, 10, "mATX", 200, "Common", "dull 2006 office case")
case("case_towerworks_midi", "Glass Oven", "GO-410 Window", 1, 15, "ATX", 240, "Common", "plain 2012 mid tower")
case("case_towerworks_cube", "Glass Oven", "GO-210 Cube", 2, 22, "ITX", 220, "Uncommon", "tiny 2013 cube case")
case("case_frostline_flow", "Hot Air Inc.", "Vent 240 Airflow", 2, 25, "mATX", 260, "Uncommon", "breezy 2013 compact case")
case("case_frostline_glasshouse", "Hot Air Inc.", "Vent 530 Glass", 3, 45, "ATX", 310, "Rare", "showy 2015 mid tower")
case("case_frostline_titan", "Hot Air Inc.", "Vent 910 Full Tower", 4, 70, "ATX", 360, "Epic", "huge 2014 full tower")

-- Coolers --------------------------------------------------------------------------
--     id                          brand          name           T  $   W  sockets                              rarity  tag
cooler("cool_towerworks_stock_ax", "Glass Oven", "Boxed Fan AX", 1, 4, 2, { "SKT-AX1" }, "Common", "free-with-CPU 2008 cooler")
cooler("cool_frostline_breeze90", "Hot Air Inc.", "Huff 90 Compact", 1, 8, 3, { "SKT-AX1", "SKT-BR2" }, "Common", "small 2010 upgrade cooler")
cooler("cool_frostline_tower120", "Hot Air Inc.", "Huff 120 Tower", 2, 14, 3, { "SKT-AX1", "SKT-BR2" }, "Uncommon", "popular 2011 budget cooler")
cooler("cool_frostline_tower140", "Hot Air Inc.", "Huff 140 Twin Tower", 3, 30, 4, { "SKT-AX1", "SKT-BR2", "SKT-CR3" }, "Rare", "big 2013 quiet cooler")
cooler("cool_frostline_glacier240", "Hot Air Inc.", "Huff 240 Liquid", 4, 45, 6, { "SKT-BR2", "SKT-CR3" }, "Epic", "high-end 2014 liquid cooler")

-- Finalize -------------------------------------------------------------------------

local byId: { [string]: PartDef } = {}
local all: { PartDef } = {}
local byCategory: { [string]: { PartDef } } = {}

for _, row in rows do
	assert(byId[row.id] == nil, `[PartCatalog] duplicate id {row.id}`)
	row.unlockLevel = Config.Catalog.UnlockLevelByTier[row.tier] or math.huge
	row.iconKey = "Part_" .. row.category
	row.modelName = row.category .. "_T" .. row.tier .. "_" .. row.id
	if row.coolerSockets then
		table.freeze(row.coolerSockets)
	end
	local def = table.freeze(row) :: any
	byId[def.id] = def
	table.insert(all, def)
end

local categoryOrder: { [string]: number } = {}
for i, category in PartCatalog.Categories do
	categoryOrder[category] = i
	byCategory[category] = {}
end

table.sort(all, function(a: PartDef, b: PartDef): boolean
	if a.category ~= b.category then
		return categoryOrder[a.category] < categoryOrder[b.category]
	end
	if a.tier ~= b.tier then
		return a.tier < b.tier
	end
	if a.baseValue ~= b.baseValue then
		return a.baseValue < b.baseValue
	end
	return a.id < b.id
end)
for _, def in all do
	table.insert(byCategory[def.category], def)
end
for _, list in byCategory do
	table.freeze(list)
end
table.freeze(all)

-- The part with this id, or nil.
function PartCatalog.get(id: string): PartDef?
	return byId[id]
end

-- Every part, sorted by category (build order), tier, then price. Read-only.
function PartCatalog.all(): { PartDef }
	return all
end

-- Every part in a category, sorted by tier then price. Read-only.
function PartCatalog.byCategory(category: Category): { PartDef }
	return byCategory[category] or {}
end

function PartCatalog.isUnlocked(def: PartDef, level: number): boolean
	return level >= def.unlockLevel
end

-- "Toastwell Duet D2-210"
function PartCatalog.displayName(def: PartDef): string
	return def.brand .. " " .. def.name
end

return PartCatalog

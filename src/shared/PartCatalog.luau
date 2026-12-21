--!strict
-- Every part in Stages 1–3 (GDD 6.1–6.3). All brands and model names are fictional.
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

local function cpu(id: string, brand: string, name: string, tier: number, value: number, watts: number, perf: number, socket: string, includesCooler: boolean, rarity: Types.Rarity, builtInGraphics: boolean?)
	add({ id = id, category = "CPU", brand = brand, name = name, tier = tier, baseValue = value, wattage = watts, perf = perf, rarity = rarity, socket = socket, includesCooler = includesCooler, builtInGraphics = builtInGraphics == true })
end

local function board(id: string, brand: string, name: string, tier: number, value: number, watts: number, socket: string, ramType: Types.RamType, ramSlots: number, sataPorts: number, formFactor: Types.FormFactor, rarity: Types.Rarity)
	add({ id = id, category = "Motherboard", brand = brand, name = name, tier = tier, baseValue = value, wattage = watts, perf = 0, rarity = rarity, socket = socket, ramType = ramType, ramSlots = ramSlots, sataPorts = sataPorts, formFactor = formFactor })
end

local function ram(id: string, brand: string, tier: number, value: number, watts: number, perf: number, ramType: Types.RamType, gb: number, rarity: Types.Rarity)
	add({ id = id, category = "RAM", brand = brand, name = `{gb} GB {ramType}`, tier = tier, baseValue = value, wattage = watts, perf = perf, rarity = rarity, ramType = ramType, capacityGb = gb })
end

local function gpu(id: string, brand: string, name: string, tier: number, value: number, watts: number, perf: number, lengthMm: number, rarity: Types.Rarity)
	add({ id = id, category = "GPU", brand = brand, name = name, tier = tier, baseValue = value, wattage = watts, perf = perf, rarity = rarity, lengthMm = lengthMm })
end

local function storage(id: string, name: string, tier: number, value: number, watts: number, gb: number, rarity: Types.Rarity)
	add({ id = id, category = "Storage", brand = "Clickodeath", name = name, tier = tier, baseValue = value, wattage = watts, perf = 0, rarity = rarity, capacityGb = gb })
end

local function psu(id: string, name: string, tier: number, value: number, output: number, rarity: Types.Rarity)
	add({ id = id, category = "PSU", brand = "Boomtronic", name = name, tier = tier, baseValue = value, wattage = 0, perf = 0, rarity = rarity, outputWatts = output })
end

local function case(id: string, brand: string, name: string, tier: number, value: number, formFactor: Types.FormFactor, maxGpu: number, rarity: Types.Rarity)
	add({ id = id, category = "Case", brand = brand, name = name, tier = tier, baseValue = value, wattage = 0, perf = 0, rarity = rarity, formFactor = formFactor, maxGpuLengthMm = maxGpu })
end

local function cooler(id: string, brand: string, name: string, tier: number, value: number, watts: number, sockets: { string }, rarity: Types.Rarity)
	add({ id = id, category = "Cooler", brand = brand, name = name, tier = tier, baseValue = value, wattage = watts, perf = 0, rarity = rarity, coolerSockets = sockets })
end

-- The cheaper tier 1 CPU of each brand has built-in graphics, so a first PC boots
-- without a graphics card. The faster ones need a card. Toastwell brings built-in
-- graphics back from tier 3; Threadbare never does.
-- CPUs ----------------------------------------------------------------------------
--  id                              brand     name            T  $    W    perf socket     stock  rarity  graphics
cpu("cpu_quorin_duet_d210", "Toastwell", "Duet D2-210", 1, 6, 65, 18, "SKT-AX1", true, "Common", true)
cpu("cpu_quorin_duet_d240", "Toastwell", "Duet D2-240", 1, 8, 65, 22, "SKT-AX1", true, "Common")
cpu("cpu_halvex_bi_b120", "Threadbare", "Bi B-120", 1, 6, 65, 19, "SKT-BR2", true, "Common", true)
cpu("cpu_halvex_bi_b150", "Threadbare", "Bi B-150", 1, 8, 73, 23, "SKT-BR2", true, "Common")
cpu("cpu_quorin_quadline_q6", "Toastwell", "Quadline Q6", 2, 11, 95, 40, "SKT-AX1", true, "Common")
cpu("cpu_quorin_quadline_q9", "Toastwell", "Quadline Q9", 2, 15, 95, 46, "SKT-AX1", true, "Uncommon")
cpu("cpu_halvex_tri_t300", "Threadbare", "Tri T-300", 2, 12, 95, 42, "SKT-BR2", true, "Uncommon")
cpu("cpu_halvex_quad_x450", "Threadbare", "Quad X-450", 2, 16, 95, 48, "SKT-BR2", true, "Uncommon")
cpu("cpu_quorin_corestack_c5", "Toastwell", "Corestack C5", 3, 24, 84, 64, "SKT-AX1", false, "Rare", true)
cpu("cpu_quorin_corestack_c7", "Toastwell", "Corestack C7", 3, 31, 84, 74, "SKT-AX1", false, "Rare", true)
cpu("cpu_halvex_hexa_h600", "Threadbare", "Hexa H-600", 3, 28, 125, 68, "SKT-BR2", false, "Rare")
cpu("cpu_halvex_octa_o800", "Threadbare", "Octa O-800", 3, 44, 125, 76, "SKT-BR2", false, "Rare")
cpu("cpu_quorin_corestack_c9", "Toastwell", "Corestack C9", 4, 59, 95, 90, "SKT-CR3", false, "Epic", true)
cpu("cpu_halvex_octa_o900x", "Threadbare", "Octa O-900X", 4, 62, 105, 94, "SKT-CR3", false, "Epic")

-- Motherboards -------------------------------------------------------------------
--    id                         brand        name          T  $    W   socket     RAM     slots sata form    rarity
board("mb_ostrava_harbor2", "Rainbow Republic", "Harbor 2", 1, 30, 15, "SKT-AX1", "DDR2", 2, 2, "mATX", "Common")
board("mb_ostrava_harbor4", "Rainbow Republic", "Harbor 4", 1, 45, 18, "SKT-AX1", "DDR2", 4, 4, "ATX", "Common")
board("mb_brackline_base_m1", "Dragonish", "Base M1", 1, 32, 15, "SKT-BR2", "DDR3", 2, 2, "mATX", "Common")
board("mb_ostrava_ridge4", "Rainbow Republic", "Ridge 4", 2, 48, 20, "SKT-AX1", "DDR3", 4, 4, "ATX", "Uncommon")
board("mb_brackline_base_m2", "Dragonish", "Base M2", 2, 51, 20, "SKT-BR2", "DDR3", 4, 4, "ATX", "Uncommon")
board("mb_brackline_nano_n1", "Dragonish", "Nano N1", 2, 55, 12, "SKT-BR2", "DDR3", 2, 2, "ITX", "Uncommon")
board("mb_ostrava_ridge_pro", "Rainbow Republic", "Ridge Pro", 3, 69, 25, "SKT-AX1", "DDR3", 4, 6, "ATX", "Rare")
board("mb_brackline_forge_f4", "Dragonish", "Forge F4", 3, 65, 25, "SKT-BR2", "DDR4", 4, 6, "ATX", "Rare")
board("mb_brackline_nano_n3", "Dragonish", "Nano N3", 3, 75, 15, "SKT-BR2", "DDR4", 2, 3, "ITX", "Rare")
board("mb_ostrava_summit", "Rainbow Republic", "Summit", 4, 110, 28, "SKT-CR3", "DDR4", 4, 6, "ATX", "Epic")
board("mb_brackline_forge_f6", "Dragonish", "Forge F6", 4, 95, 25, "SKT-CR3", "DDR4", 4, 6, "mATX", "Epic")

-- RAM (per stick) ------------------------------------------------------------------
--  id                      brand     T  $   W  perf type    GB  rarity
ram("ram_dynamo_1g_ddr2", "Pirate Memory", 1, 3, 3, 6, "DDR2", 1, "Common")
ram("ram_dynamo_2g_ddr2", "Pirate Memory", 1, 6, 4, 10, "DDR2", 2, "Common")
ram("ram_kettra_2g_ddr3", "DownloadMore", 1, 5, 3, 12, "DDR3", 2, "Common")
ram("ram_dynamo_4g_ddr3", "Pirate Memory", 2, 11, 4, 19, "DDR3", 4, "Common")
ram("ram_kettra_4g_ddr3", "DownloadMore", 2, 12, 4, 20, "DDR3", 4, "Uncommon")
ram("ram_kettra_8g_ddr3", "DownloadMore", 3, 21, 5, 30, "DDR3", 8, "Uncommon")
ram("ram_dynamo_8g_ddr4", "Pirate Memory", 3, 25, 4, 34, "DDR4", 8, "Uncommon")
ram("ram_kettra_16g_ddr4", "DownloadMore", 3, 82, 5, 45, "DDR4", 16, "Rare")
ram("ram_dynamo_16g_ddr4_velocity", "Pirate Memory", 4, 90, 5, 50, "DDR4", 16, "Epic")

-- Graphics cards -------------------------------------------------------------------
--  id                         brand         name           T  $    W    perf mm   rarity
gpu("gpu_zephra_breeze220", "Restock Never", "Breeze 220", 1, 18, 49, 22, 170, "Common")
gpu("gpu_brightline_glow12", "Driverfire", "Glow 12", 1, 14, 19, 16, 168, "Common")
gpu("gpu_zephra_gale540", "Restock Never", "Gale 540", 2, 24, 110, 38, 210, "Uncommon")
gpu("gpu_brightline_flare34", "Driverfire", "Flare 34", 2, 27, 80, 40, 212, "Uncommon")
gpu("gpu_zephra_tempest760", "Restock Never", "Tempest 760", 3, 49, 145, 66, 267, "Rare")
gpu("gpu_brightline_blaze56", "Driverfire", "Blaze 56", 3, 51, 275, 70, 275, "Rare")
gpu("gpu_zephra_cyclone_x", "Restock Never", "Cyclone X", 4, 84, 250, 92, 290, "Epic")
gpu("gpu_brightline_nova78", "Driverfire", "Nova 78", 4, 80, 230, 88, 280, "Epic")

-- Storage --------------------------------------------------------------------------
--      id                      name                    T  $   W  GB    rarity
storage("sto_stackr_hdd_80", "Spinner 80 GB HDD", 1, 5, 7, 80, "Common")
storage("sto_stackr_hdd_250", "Spinner 250 GB HDD", 1, 8, 7, 250, "Common")
storage("sto_stackr_hdd_500", "Spinner 500 GB HDD", 2, 12, 7, 500, "Common")
storage("sto_stackr_ssd_120", "Swift 120 GB SSD", 2, 16, 3, 120, "Uncommon")
storage("sto_stackr_hdd_2t", "Spinner 2 TB HDD", 3, 35, 8, 2000, "Uncommon")
storage("sto_stackr_ssd_250", "Swift 250 GB SSD", 3, 28, 3, 250, "Rare")
storage("sto_stackr_ssd_1t", "Swift 1 TB SSD", 4, 75, 4, 1000, "Epic")

-- Power supplies -------------------------------------------------------------------
--  id                  name            T  $   out  rarity
psu("psu_voltic_300", "Basic 300 W", 1, 10, 300, "Common")
psu("psu_voltic_350", "Basic 350 W", 1, 12, 350, "Common")
psu("psu_voltic_450", "Steady 450 W", 2, 18, 450, "Common")
psu("psu_voltic_550", "Steady 550 W", 2, 23, 550, "Uncommon")
psu("psu_voltic_650", "Prime 650 W", 3, 32, 650, "Rare")
psu("psu_voltic_750", "Prime 750 W", 3, 40, 750, "Rare")
psu("psu_voltic_850", "Apex 850 W", 4, 50, 850, "Epic")

-- Cases ----------------------------------------------------------------------------
--   id                          brand          name          T  $   takes   GPU mm rarity
case("case_towerworks_beige", "Glass Oven", "Beige Box", 1, 10, "mATX", 200, "Common")
case("case_towerworks_midi", "Glass Oven", "Midi Tower", 1, 15, "ATX", 240, "Common")
case("case_towerworks_cube", "Glass Oven", "Cube Mini", 2, 22, "ITX", 220, "Uncommon")
case("case_frostline_flow", "Hot Air Inc.", "Flow M", 2, 25, "mATX", 260, "Uncommon")
case("case_frostline_glasshouse", "Hot Air Inc.", "Glasshouse", 3, 45, "ATX", 310, "Rare")
case("case_frostline_titan", "Hot Air Inc.", "Titan", 4, 70, "ATX", 360, "Epic")

-- Coolers --------------------------------------------------------------------------
--     id                          brand          name           T  $   W  sockets                              rarity
cooler("cool_towerworks_stock_ax", "Glass Oven", "Stock Fan AX", 1, 4, 2, { "SKT-AX1" }, "Common")
cooler("cool_frostline_breeze90", "Hot Air Inc.", "Breeze 90", 1, 8, 3, { "SKT-AX1", "SKT-BR2" }, "Common")
cooler("cool_frostline_tower120", "Hot Air Inc.", "Tower 120", 2, 14, 3, { "SKT-AX1", "SKT-BR2" }, "Uncommon")
cooler("cool_frostline_tower140", "Hot Air Inc.", "Tower 140", 3, 30, 4, { "SKT-AX1", "SKT-BR2", "SKT-CR3" }, "Rare")
cooler("cool_frostline_glacier240", "Hot Air Inc.", "Glacier 240", 4, 45, 6, { "SKT-BR2", "SKT-CR3" }, "Epic")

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

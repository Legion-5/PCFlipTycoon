# PCFlipTycoon: Game Design Document (Stages 1–3)

Status: v0.2, approved by the owner on 2026-12-20 (names OK for now; may change after review of §6.2). Values marked *(tune)* are starting points that the balance simulation (M13) will confirm or change. Every tunable number lives in `src/shared/Config` (see section 9).

Working title: PCFlipTycoon. All brands, sites and suppliers are fictional.

---

## 1. Pitch

**Name (owner decision 2026-12-21): Build A PC Empire.** The repo and script names keep the working title PCFlipTycoon.

You are a broke teenager with $150, an old desktop and a bedroom. You shop a second-hand marketplace on your in-game PC, wait for parcels, build working computers by hand, haggle with buyers and reinvest. Stages 1–3 cover the bedroom, the garage, and your first supplier contract. A storefront teaser closes the early game.

Target feel: calm, readable tycoon rhythm with a satisfying hands-on loop (buy → unbox → build → test → sell). Quality bar: front-page tycoons such as "Build an AI".

## 2. Pillars

1. **Hands-on first.** Almost every action is physical: you carry boxes, open them, click parts into slots, press the power button.
2. **Find the fault.** Bad listings hide faults. Good play is detective work: swap parts, test, learn which seller to trust.
3. **Honest pricing.** Buyers respond to price in a readable way. Pricing above market gets fewer offers. Overselling and scams cost reputation.
4. **Calm rhythm.** Short timers, no punishing fail states, a clear objective at all times. Never a softlock.

## 3. Player journey (target timings)

| Milestone | Target time | Notes |
|---|---|---|
| First purchase | < 60 s | Cheap RAM stick or junk PC, shown in tutorial |
| First PC built and listed | ~ 3–4 min | Tutorial path |
| First PC sold | ~ 5 min | One NPC offer accepted |
| Level 6, seven sales, rating ≥ 3.5★ | ~ 25 min | Garage prerequisites (simulated, M13) |
| Garage unlock event | 25–35 min | Phone message, fly-through, plot expands |
| Supplier email | 60–90 min | Reputation threshold |
| Storefront teaser | End of Stage 3 | "Coming soon" |

## 4. Core loop (Stage 1)

```
Marketplace listing ──buy──► Delivery timer ──► Box at door ──carry──► Bench
      ▲                                                             │
      │                                                             ▼
 Reinvest cash ◄── Pickup ◄── Accept offer ◄── Offers ◄── List PC ◄── Build ◄── Open box + parts
                                                             │
                                                        Power On (POST)
```

## 5. Systems

### 5.1 Economy
- Money is **integer dollars** (no floats). Server is the only writer.
- Starting cash: **$150**. Starting inventory: none. The old desktop in the bedroom is a permanent prop and the Stage 1 test rig (no sale).
- Sources: sales of PCs and parts, junk-lot strip sales (Stage 2), supplier resales (Stage 3), neighbour side jobs.
- Sinks: marketplace purchases, refurb consumables, upgrades, contract payments. Shipping is free and the garage unlock costs nothing (it is gated by progress, see 10).

**Cheapest buildable PC** (the softlock reference): motherboard + CPU with stock cooler + RAM + storage + PSU + case, no GPU (the CPU has built-in graphics) ≈ **$67** at Good condition. **Every KerbSide feed can supply one** (see 5.2), at about $100 or less.

**Market value formula**

```
market = round( Σ partValue(p) × conditionMult(p) × (1 + buildBonus) × marketNoise )
partValue(p)   = catalog.baseValue(p) (tier-scaled, see 6.2)
conditionMult  = Broken 0.15 | Poor 0.50 | Fair 0.75 | Good 0.90 | Mint 1.00
buildBonus     = cableMgmt (0–5%) + cleaned (0–4%) + fresh paste (0–3%)
marketNoise    = 1 ± 10% per listing, drawn once per PC, drifts ±3% per in-game hour
PC value adds a chassis premium of 0–8 % for case quality  *(tune)*
A finished PC that passed its test is worth 30 % more than its parts (FinishedPremium)
```

A PC with a hidden fault sells for its market value minus 30 % *(the buyer finds the fault)*, and it can be returned by a buyer (rating hit). Faults are found by testing before sale; a tested clean PC gets the full value.

**Performance score** (POST benchmark and buyer pricing): `score = 0.55·CPU.perf + 0.35·GPU.perf (0 if iGPU) + 0.10·RAM.perf`, scaled 0–1000. Score maps to the "tier" label shown to buyers.

### 5.2 Marketplace (KerbSide)
- Feed holds **48 listings**. Filters: category (CPU, Motherboard, RAM, GPU, Storage, PSU, Case, Cooler, Junk PC, Lots (Stage 2)). Sort: price, newest.
- Every listing: icon, title, price, displayed condition (Broken/Poor/Fair/Good/Mint), seller name and rating (1–5★), time posted.
- **Refresh:** every **30 s** a batch of 6–9 listings expires and the feed refills (all categories roll; parts are limited to the tiers the player has unlocked).
- **Starter PC guarantee:** every time a feed is filled, it's checked for one complete, compatible, fault-free tier 1 PC with every part at no more than 1.1 × base value. It also always holds a working tier 1 listing in **every** category, coolers and graphics cards included. Whatever is missing is added, and a sold listing is replaced at once, so the feed can briefly hold a few more than 48 listings. Hidden faults still exist on other listings.
- **Good deals get taken:** a listing priced < 70 % of market by a seller rated ≥ 3.5★ has a **time-to-live of 60–150 s**. If you have not bought it, an "other buyer" takes it (toast "Gone: someone else bought that").
- **Misleading listings:** the displayed condition may be **one tier better** than the true condition. Chance = `0.35 × (1 − sellerRating/5)`. A Good part cannot be advertised as Mint. The true condition is only revealed after the part is opened/tested.
- **Faults:** Mint always works. Good rolls 1–2% per eligible part by seller rating. Both rules cover shown and true grades. Lower grades use 6–22%, with guaranteed faults on eligible Broken parts. Junk PC components halve non-guaranteed chances. Fault types: `NoBoot` (RAM, PSU, Motherboard), `Artifacting` (GPU), `RandomShutdown` (CPU thermal, PSU).
- The feed favours models with fewer copies. Each unlocked RAM generation gets singles and two-packs, each CPU socket gets a single, and drives get two-packs. Packs cost 90% of the rolled unit price times quantity, rounded to whole dollars. One order delivers separately usable parts. Random offers have a 4% junk PC chance, and at least one junk PC is always in stock.
- **Tier mix (M13):** a random listing first picks its tier by the player's best unlocked tier, then the part by rarity. Best tier 2: 45/55. Best tier 3: 25/30/45. Best tier 4: 15/20/30/35. Without this, new tiers were too rare to ever build a PC from.
- CPU and RAM labels compare against the bench motherboard first, otherwise loose or incoming boards. Mismatches show the required spec and require Buy anyway. The bench still validates capacity and all other build rules.
- Buying shows the total price and a compatibility or delivery note. Server checks cash, stock and ownership, then creates an **Order**.

### 5.3 Delivery and boxes
- Delivery timer: **20–45 s** *(upgrade in Stage 2: −25 % per level, 2 levels)*.
- Arrival: doorbell sound, a toast, and a box spawns at the bedroom door (box size matches item: small (parts), medium (PC parts like cases), large (junk PCs)).
- (M12) The player action graph moves the upper body only. Each viewer fits both hands to the parcel sides using the box dimensions. At the workbench, install and removal play when the server commits the change.
- **Carry pose:** press prompt to pick up; player holds box with carry animation, speed reduced to 70 %. One box at a time in Stage 1; hand cart in Stage 2 carries 3.
- **Open:** at a bench, prompt "Open box": tape-rip sound, flaps tween open (0.5 s), part pops out with a small bounce. Box is then marked empty.
- **Empty box:** prompt "Trash (+$2)". Recycling refund is a small reward, not a sink.

### 5.4 Building
- **Bench** holds an open PC case (the "build case"). Prompt "Build" enters **build mode**: camera tweens to the case, HUD shows the part tray and checklist.
- Parts in hand: compatible slots glow green, incompatible show red on hover.
- Select a part, then tap the slot or Install to begin. Use the numbered target or the labeled button for each step. The server checks each step and commits only at the end. Cancel or leaving the stool discards unfinished work. Completed installs snap into place.
- **Steps** (each a click or tap with its own tween and sound): place the motherboard on its standoffs and screw it in; lift the CPU socket lever, drop the CPU in (pin-1 triangle lines up), lower the lever; apply thermal paste, then seat and screw the cooler and plug in its fan cable; open the RAM clips and push the sticks in until they click; remove the slot cover, insert the GPU, screw it in; slide in and screw the drive, connect SATA data and power; mount the PSU, then plug in the 24-pin, CPU 8-pin and GPU power cables; close the side panel with its thumbscrews. Removal reverses the steps.
- Stock coolers use the cooler steps within the CPU sequence. Installation paste does not grant the later refurbishment bonus. GPU power connects when both parts are present.
- Before closing a complete PC, optionally route and tie cables for the configured +5% value bonus. Opening the panel preserves it. Changing installed parts clears it.
- **Install order:** (Case on the bench) → Motherboard → CPU → Cooler → RAM → GPU → Storage → PSU → close panel. A step is locked until the previous *required* step is done. A CPU with **built-in graphics** (`builtInGraphics`, counts as 0 GPU performance) makes the GPU optional, so storage can go in straight after the RAM. Any other CPU needs a graphics card before the storage step and to close the panel. *"This CPU has no built-in graphics. Install a graphics card first."* A CPU that ships with a stock cooler (`includesCooler`) needs no separate cooler, and a second cooler is refused.
- Parts added after the PSU are rechecked against it, so a hungry GPU can be refused with the wattage reason.
- **Compatibility rules** (each failure gives a plain-English reason):
  - CPU socket must equal motherboard socket. *"This CPU uses SKT-BR2. Your board takes SKT-AX1."*
  - Cooler: must support the CPU socket. *"Frostline cooler doesn't fit SKT-BR2."*
  - RAM type must equal the board's RAM type (DDR2/DDR3/DDR4). Slot count: no more sticks than slots. *"Board has 2 slots and 2 are full."*
  - GPU needs a PCIe x16 slot (every board Stage 1–3 has one) and must fit the case's length. *"Card is 280 mm; this case takes 240 mm."*
  - Storage: SATA port count. *"Board has no free SATA port."*
  - Form factor: board must fit the case (ATX case takes ATX, mATX, ITX; mATX case takes mATX, ITX; ITX case takes ITX).
  - PSU: wattage must cover total draw × 1.2 headroom. *"Needs 412 W; this PSU gives 350 W."*
  - Close panel only when the PSU is in.
- **Remove:** use X and perform the reverse sequence to return the part to inventory for free. Order is the build in reverse where it matters: open the panel first; a separate cooler comes off before the CPU; CPU, RAM and GPU come off before the board; the case only when it's empty.
- BuildLayout defines slot transforms. Each part uses a Mount attachment aligned with its model pivot.

### 5.5 Testing (POST)
- "Power On" button at the bench once the side panel is closed. The result shows on a test monitor. Sequence (about 7 s):
  1. Fans spin up (tween + sound), PSU beep.
  2. Monitor: BIOS-style screen (retro font, boot log lines).
  3. POST beep (single = OK, long/double = RAM or GPU fault).
  4. Desktop or error screen.
  5. Benchmark score counter ticks up to the score.
- **Faults and symptoms**:
  - `NoBoot`: black screen and the PC stops by itself. Bad RAM gives three long beeps; a bad PSU or board is silent. Fix by swapping the part.
  - `Artifacting`: two quick beeps, then coloured blocks on screen during the benchmark; score reads ~60 % lower.
  - `RandomShutdown`: the PC cuts out at a random moment during the benchmark, always before the score. (Was a 35 % chance per boot; changed in M6, see section 15.)
  - Several faults: the earliest symptom shows first (silent, long beeps, then shutdown or blocks).
- **A fault always belongs to one part, never to the PC** (owner rule, 2026-12-21). A failed test **names that part**, and it's never wrong: swap it for a good one and the symptom is gone. With several faulty parts, each test names one.
- The named part stays marked **FAULTY** in the tray, on the bench and when sold (it can only be sold as faulty). Parts from a PC that passed show "works". If the replacement is faulty too, the test says so.
- The "Diagnostics" app explains every symptom.
- Stage 2: the part-tester bench tests one part's health before installing.

### 5.6 Listings (selling)
- **My Listings** app: what's for sale (price, offers, time left) and **Sell something**: the finished PC on the bench (panel closed) or any loose part.
- **Listing takes the item.** A PC leaves the bench, so the next build can start; a part leaves the inventory (shown as a small box). It stands in the **sale corner** by the door with a price tag. 4 spots.
- **Tested status:** *Tested* (passed Power On; sold parts count too if they were in a PC that passed), *Untested*, or *Faulty* (failed its test, or the player ticks "Sell as faulty"). Faulty is worth 30 % less but is honest. The market estimate never hints at a fault the player doesn't know about.
- **Asking price slider:** from 40 % to 200 % of the market estimate, with a green tick at the market price. Above 110 % the app warns "Few buyers at this price". Each item has its own fixed market noise (± 10 %).
- Listing slots: **2** in Stage 1; upgrades add more in Stage 2 (5 → 8 → 12).
- A listing stays up for **8 minutes** of play. Then (or when taken down) a PC is **stored** in the sale corner, free to relist or put back on an empty bench; a part goes back to the inventory.

### 5.7 Offers and negotiation
- Base interval per listing: 25–60 s. Above market: `interval × (1 + (ask/market − 1) × 2.5)`. Below market: `× ask/market`, at least 0.6. Each star above 3 speeds it up by 5 %. At most 3 open offers per listing; an offer waits 3 minutes.
- Asking above (below) market also moves offers up (down) by a quarter of the difference, at most 10 %. Only collectors offer more than the asking price.
- **Buyer types.** The type, the limit and the patience (0–100) stay on the server.

| Type | Opening offer vs value | Hidden limit | Behaviour | Share of offers |
|---|---|---|---|---|
| Lowballer | 60–75 % | 78–90 % | Starts far low | 25 % |
| Fair | 85–100 % | 100–112 % | Reasonable | 35 % |
| Impatient | 80–95 % | 95–105 % | Leaves after 45 s, little patience; +5 % if accepted within 15 s | 15 % |
| Collector | 110–130 % | 130–145 % | Rare, only PCs with score ≥ 600 | 5 % |
| Scammer | 95–105 % | none | Agrees to any price. Always wants it shipped first. Accepting = item lost, no money | 20 %, only after the first sale |

- **Actions** in **Messages**: Accept, Ask for more (counter), Decline.
- **Counter:** between the offer and the asking price. Within the buyer's limit it's accepted with a chance equal to their patience. Otherwise they come back halfway (never above the limit) and lose 15–25 patience, 20 more for a greedy counter (over 125 % of the limit). At 0 they leave.
- **Scammer lesson:** every scammer line mentions shipping first or paying later. Declining says "Good call"; being scammed explains the trick.

### 5.8 Pickup and reputation
- After a deal the buyer walks in from the street, picks the item up (about 5–6 s) and carries it off. Clients animate it; the server settles the sale at the pickup moment. If the seller leaves first, it's settled at once.
- Floating "+$" at the sale corner, cha-ching, and the buyer's comment.
- **Seller Rating** (1–5★, starts at 3.0):
  - Sold as described (tested, or declared faulty): +0.10
  - Untested and fine: no change
  - Untested and it was faulty: −0.25 (and offers were 30 % lower: buyers notice)
  - Scammed: −0.40
  - Collector sale: +0.10 extra
- Your rating affects buyers only (see 5.7). Misleading marketplace listings depend on the *seller's* rating, not yours.

### 5.9 Progression
- Each motherboard earns 15 XP for completing a build, 10 for passing POST and 5 for listing, once each. Its reward history survives removal and rejoining. Sales earn rounded price / 10. Each tutorial step and completed neighbour job earns 10 XP.
- **Level curve:** `xpForLevel(n) = round(35 × (n − 1)^1.41)` cumulative (tuned in M13). Level 3 = 93 XP, Level 6 = 339 XP, Level 9 = 657 XP.
- Simulated typical player (M13): first purchase 0:31, first sale 1:57, level 6 at 24:43, seventh sale at 26:06, level 9 at 51:00. Takings grow from about $350 to $1,000 per 15 minutes. Details in docs/PRICES.md.
- **Unlocks by level:**
  - Levels gate **tiers, never categories**: a PC needs a part from nearly every category, so locking one softlocks new players.
  - L1: tier 1 parts in every category, and junk PCs
  - L3: tier 2 parts (93 XP, with the first sale)
  - L6: tier 3 parts (339 XP, about 25 min); garage prerequisite (with rating ≥ 3.5★ and seven sales); lots (Stage 2)
  - L7 (later, with the phone in U1): "KerbSide Mobile", a phone upgrade to shop from anywhere. Same feed and prices as the desk PC.
  - L9: tier 4 parts (657 XP, about 51 min); supplier prerequisite
  - `Tests/Economy_Test` checks these timings; change them in `Config.Catalog.UnlockLevelByTier`.
- Seller Rating and XP are separate: XP is for unlocks; rating is for trust and offers.

### 5.10 Onboarding (tutorial)
- First join: loading screen → short intro camera → bedroom. Tap Skip twice within three seconds to leave the guide.
- Steps, one instruction at a time, with arrow beams and highlight outlines:
  1. Use the PC (ProximityPrompt on desk).
  2. Buy the pinned $45 Fair junk PC. Delivery takes eight seconds.
  3. Pick up the box when the doorbell rings.
  4. Open the box and install the missing RAM stick. The tutorial junk PC arrives with its RAM stick loose in the box ("seller pulled it out"), so no second purchase is needed (see 6.4).
  5. Boot it (Power On).
  6. List it.
  7. Accept a Fair offer in Messages and watch pickup. The first buyer responds after eight seconds. Stored PCs get a Sell again prompt.
- After the tutorial: **objective tracker** in the top-left corner: one active goal with a short hint (e.g., "Build your next PC: buy a CPU ($24)").
- The saved step resumes after rejoin. Existing sellers bypass the guide. The tracker shows the next tier unlock and a goal based on current offers, boxes, inventory and bench state.

### 5.11 Offline earnings
- While the player is away, each active listing can accumulate offers at the same rates, capped: **max 3 pending offers per listing, max 8 total**, and only from the last **2 hours**.
- Offers queue as "unread". On join: a **"While you were away"** window lists offers received and their best value. No money is paid automatically; the player still accepts each offer.
- The summary also counts deliveries that arrived while away. It opens once if anything happened.

### 5.12 Softlock prevention
- After the tutorial, every five seconds check cash plus 70% of estimated stock value, including inventory, builds, listings and unopened orders. Below $100, show Jobs on the desk PC.
- Identify the faulty category from four choices for three symptoms. A wrong answer pauses input for three seconds. Success pays $55 and 10 XP. The three-minute cooldown persists across rejoins in the optional jobReadyAt Unix timestamp.
- Shelf or box clutter can never block: trash is always available.

---

## 6. Data model

### 6.1 PartCatalog (static, in `src/shared/PartCatalog.luau`)

As built in M2 (`src/shared/Types.luau`). Junk PCs and lots are marketplace **listing kinds** (M3/M9), not catalog categories.

```lua
export type Category = "CPU" | "Motherboard" | "RAM" | "GPU" | "Storage" | "PSU" | "Case" | "Cooler"
export type Condition = "Broken" | "Poor" | "Fair" | "Good" | "Mint"
export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic"

export type PartDef = {
    id: string,            -- "cpu_quorin_duet_d210"
    category: Category,
    brand: string,         -- fictional
    name: string,
    tag: string,           -- "mid-range 2014 gaming card"
    tier: number,          -- 1..4
    baseValue: number,     -- dollars at Good condition
    wattage: number,       -- power draw in W; 0 for cases and PSUs
    perf: number,          -- 0–100 (CPU, GPU, RAM; 0 for the rest)
    rarity: Rarity,
    unlockLevel: number,   -- computed: Config.Catalog.UnlockLevelByTier[tier]
    iconKey: string,       -- placeholder icon key ("Part_<Category>") until the art pass
    modelName: string,     -- ReplicatedStorage.Assets.Parts.<modelName> ("<Category>_T<tier>")

    socket: string?,            -- CPU, Motherboard
    includesCooler: boolean?,   -- CPU ships with a stock cooler (tiers 1–2)
    builtInGraphics: boolean?,  -- CPU shows a picture without a graphics card
    coolerSockets: { string }?, -- Cooler: sockets it fits
    ramType: RamType?,          -- Motherboard, RAM
    ramSlots: number?,          -- Motherboard
    sataPorts: number?,         -- Motherboard
    formFactor: FormFactor?,    -- Motherboard: its size; Case: the largest board it takes
    lengthMm: number?,          -- GPU
    maxGpuLengthMm: number?,    -- Case
    outputWatts: number?,       -- PSU
    capacityGb: number?,        -- RAM, Storage
}
```

Only valid properties per category are set; the rules engine (6.5) reads these fields and does not hard-code brands. Clients `require` PartCatalog directly (it's in ReplicatedStorage and holds no secrets), so there is no CatalogService.

### 6.2 Brands (fictional parodies, approved 2026-12-20; naming rule updated 2026-12-20)
Each brand jokes about a reputation. Names follow the rule in CLAUDE.md: real-world **patterns**, never real names, near-misspellings, sound-alikes, logos or real model numbers.

All 67 parts are named this way (approved and rolled out 2026-12-21; `PartCatalog.luau` has the full list). `PartCatalog_Test` refuses real brand words and a list of real model numbers, and checks that names match the specs.

| Category | Brand | Colours | Pattern | Example | Tag |
|---|---|---|---|---|---|
| CPU | Toastwell | cool blue | T3 / T5 / T7 + four digits, K = fast (Duet = older) | T7-3780 | high-end 2012 quad-core |
| CPU | Threadbare | burnt orange | Bulk + core count + four digits | Bulk 8-Core 8290 | many-core 2012 budget chip |
| Motherboard | Rainbow Republic | navy, multicolour fins | chipset letter + number + line + size | Z95 Pro ATX | enthusiast 2014 board |
| Motherboard | Dragonish | dark red | chipset letter + number + line + size | B155 Gaming ATX | gaming 2015 board |
| RAM | Pirate Memory | yellow, black label | Cutlass + size + DDR speed | Cutlass 4GB DDR3-1600 | everyday 2012 gaming RAM |
| RAM | DownloadMore | blue | Buffer + size + DDR speed | Buffer 8GB DDR3-1600 | roomy 2013 gaming RAM |
| GPU | Restock Never | leaf green | RN + series number + memory | RN 975 4GB | mid-range 2014 gaming card |
| GPU | Driverfire | warm red | D5 / D7 / D9 + number + memory | D9 388 8GB | power-hungry 2015 gaming card |
| Storage | Clickodeath | grey-green label | Spinner (HDD) or Swift (SSD) + size + type | Spinner 500GB 7200RPM | basic 2010 hard drive |
| PSU | Boomtronic | black, amber fan | BT + wattage + rating | BT-650 650W Bronze | solid 2013 gaming supply |
| Case | Glass Oven | white, purple trim | GO + number + feature | GO-410 Window | plain 2012 mid tower |
| Case | Hot Air Inc. | silver, purple trim | Vent + number + feature | Vent 240 Airflow | breezy 2013 compact case |
| Cooler | Hot Air Inc. | silver, purple fan | Huff + fan size + type | Huff 120 Tower | popular 2011 budget cooler |

"80+" is a certification trademark, so PSUs say only "Bronze" or "Gold". Every part has a `tag` with its year, shown in KerbSide.

**The brands**
- CPUs: **Toastwell** (runs hot), **Threadbare** (endless cores, budget feel). Model names are invented.
- Motherboards: **Rainbow Republic** (RGB on everything), **Dragonish** (gamer-dragon branding).
- RAM: **Pirate Memory**, **DownloadMore** ("download more RAM").
- GPUs: **Restock Never** (always sold out), **Driverfire** (great value, wobbly drivers).
- Storage: **Clickodeath** (HDDs that click before dying).
- PSU: **Boomtronic** (suspiciously cheap).
- Cases/coolers: **Glass Oven** (all-glass, no airflow), **Hot Air Inc.**
- Marketplace: **KerbSide**. Suppliers (Stage 3): **Halden Components**, **Quayside Parts Co**, **Brackwater Surplus**.
- Part ids (`cpu_quorin_…`) keep the old brand words: they are save keys, so they never change.

Sockets: `SKT-AX1` (Toastwell / Rainbow Republic, DDR2 and DDR3), `SKT-BR2` (Threadbare / Dragonish, DDR3 and DDR4). `SKT-CR3` (tier 4, both brands, DDR4) arrives with Stage 3 suppliers.

### 6.3 Parts (full list: `src/shared/PartCatalog.luau`, 67 parts)
Prices follow real used prices from December 2026; sources and estimates are in `docs/PRICES.md`.

| Category | Count | Tier 1 → tier 4 range | Notes |
|---|---|---|---|
| CPU | 14 | Duet D7350 $6 / perf 18 → Bulk 8-Core 9390 $62 / perf 94 | Tier 1–2 ship with a stock cooler. Built-in graphics: Duet D7350, Bulk 2-Core 2190, T7-2750, T7-3780, T7-4890K |
| Motherboard | 11 | G42 Basic (DDR2, 2 slots, mATX) $30 → X98 Deluxe (CR3, DDR4) $110 | |
| RAM | 9 | 1 GB DDR2 $3 → 16 GB DDR4 $90 | per stick |
| GPU | 8 | D5 215 $14 → RN 985 X $84 / 290 mm / 250 W | Restock Never RN, Driverfire D5/D7/D9 |
| Storage | 7 | Spinner 80GB $5 → Swift 1TB SSD $75 | |
| PSU | 7 | BT-300 $10 → BT-850 Gold $50 | |
| Case | 6 | GO-110 Office (mATX, 200 mm GPU) $10 → Vent 910 (ATX, 360 mm) $70 | |
| Cooler | 5 | Boxed Fan AX $4 → Huff 240 Liquid $45 | |

Examples:

| id | category | name | tier | base | W | socket | RAM | perf | rarity |
|---|---|---|---|---|---|---|---|---|---|
| cpu_quorin_duet_d210 | CPU | Duet D7350 | 1 | 6 | 65 | SKT-AX1 | – | 18 | Common |
| cpu_quorin_quadline_q9 | CPU | T5-2580 | 2 | 15 | 95 | SKT-AX1 | – | 46 | Uncommon |
| cpu_halvex_tri_t300 | CPU | Bulk 3-Core 3290 | 2 | 12 | 95 | SKT-BR2 | – | 42 | Uncommon |
| mb_ostrava_harbor2 | Motherboard | G42 Basic mATX | 1 | 30 | 15 | SKT-AX1 | DDR2×2 | – | Common |
| ram_dynamo_2g_ddr2 | RAM | Cutlass 2GB DDR2-800 | 1 | 6 | 4 | – | DDR2 | 10 | Common |
| gpu_zephra_breeze220 | GPU | RN 225 1GB | 1 | 18 | 49 | – | – | 22 | Common |
| psu_voltic_350 | PSU | BT-350 350W | 1 | 12 | 0 | – | – | – | Common |

The cheapest complete PC (GO-110 Office + G42 Basic + Duet D7350 + 2GB DDR2 + Spinner 80GB + BT-300) is $67 of parts at Good condition (needs 110 W with headroom). Unlock levels: tier 1 at L1, tier 2 at L3, tier 3 at L6, tier 4 at L9, the same for every category.

### 6.4 Junk PCs
A junk PC is a **listing kind** whose content is a list of `PartInstance` (see 6.6). Each junk PC has at least one **deliberate gap** (missing RAM, or missing PSU). Parts inside are tier 2 at most and never above the player's level. Example: "Tower PC, DDR3 board + CPU + PSU, **no RAM**, Poor condition, $64, rated 3.5★". The tutorial's junk PC is a fixed listing whose RAM stick ships loose in the same box, so the player can finish the tutorial on the starting $150 with money left over.

### 6.5 Compatibility rules
Pure module `src/shared/Compatibility.luau` (built in M2). It reads PartCatalog fields only, so Stage 2–3 parts need no code change. It works on a `BuildView` (`{ case, motherboard, cpu, cooler, ram = {}, gpu, storage = {}, psu, panelClosed }`, catalog entries):
- `canInstall(view, def) → (ok, reason?)`: install order plus every rule in 5.4.
- `canRemove(view, category) → (ok, reason?)`: removal order.
- `canClosePanel(view) → (ok, reason?)`.
- `requiredWatts(view, extra?)`: total draw × `Config.Build.PsuHeadroom` (1.2), rounded up.
- `coolingSatisfied(view)`, `emptyBuild()`.

`BuildService` (M5) turns a saved `Build` into a `BuildView` and calls these on the server; the client calls the same functions only to light up slots.

### 6.6 PartInstance (runtime item)
```lua
export type PartInstance = {
    uid: string,           -- server-generated GUID
    partId: string,
    condition: Condition,  -- displayed
    trueCondition: Condition, -- hidden until tested
    faults: { string },    -- hidden; "NoBoot" | "Artifacting" | "RandomShutdown" | "Capacitor" (Stage 2)
    cleanliness: number,   -- 0–100 (Stage 2 refurb)
    pasteFresh: boolean,   -- Stage 2 refurb
    cableManaged: boolean, -- build quality, set during build
    sourceListingId: string?,
    revealed: boolean,     -- true once opened/tested: the player now sees trueCondition
    acquiredAt: number,    -- os.time()
}
```
The client only ever receives a **PartView** `{ uid, partId, condition, revealed }`, where `condition` is the true condition once revealed and the listed one before. Faults and an unrevealed true condition never leave the server. (`revealed` and `acquiredAt` were added in M2 while every saved inventory was still empty, so that update kept the original schema; the load step defaults `revealed` to false.)

### 6.7 Build
```lua
export type Build = {
    id: string,
    benchId: string,
    caseUid: string?,
    slots: { [string]: string? },  -- slotName -> PartInstance uid
    poweredOn: boolean,
    lastTestScore: number?,
    lastTestOutcome: string?,  -- "Pass" | "Artifacts" | "Shutdown" | "LongBeeps" | "Silent"; nil = untested
    cableManaged: boolean,
    cleaned: boolean,
}
```

### 6.8 Listing, Order, Offer
```lua
export type Listing = {         -- marketplace (world-wide feed) entry
    id: string, kind: "Part" | "JunkPC",
    partId: string?, contents: { string }?,
    displayedCondition: Condition,
    price: number, sellerRating: number,
    postedAt: number, expiresAt: number,
    faultRolled: boolean,
}
export type Order = { id: string, listingId: string, arriveAt: number, status: "Pending" | "Delivered" | "Opened", boxType: string }
```
Selling uses `PlayerListing` (the item itself: a `Build` or a `PartInstance`, plus price, state `Listed | Stored | Sold`, time left and sale-corner spot) and `Offer` (a buyer's chat with its hidden type, limit and patience). Both are in `src/shared/Types.luau`; clients only get `PlayerListingView` and `OfferView`.

### 6.9 Profile (saved, schema v2)

On migration, remove faults and stale fault markers from Mint purchases in inventory, builds, listings and orders. Clear failed results that blamed those parts.
```lua
export type Profile = {
    schema: number,             -- 2
    cash: number,
    lifetimeEarned: number,
    lifetimeSales: number,
    xp: number,
    rating: number,             -- 3.0 start
    inventory: { [string]: PartInstance },  -- uid -> instance
    builds: { Build },
    orders: { Order },
    playerListings: { PlayerListing },
    offers: { Offer },
    ledger: { Transaction },    -- last 200, for Bank
    unlocks: { [string]: boolean },   -- "Garage", "Supplier", ...
    tutorialStep: number,       -- 0 = not started, 99 = done/skipped
    settings: { musicVol: number, sfxVol: number, uiScale: number },
    lastSeen: number,
    flags: { [string]: boolean }, -- one-time tips shown, etc.
}
```
Stage 2–3 add `garage`, `benches`, `shelves`, `contracts`, etc. via migration v2, v3.

Transaction: `{ t: number, kind: string, amount: number, note: string }`.

### 6.10 Saving
- ProfileStore-style **session lock**: one live session per key, autosave every 30 s (and on significant change, debounced), save on leave, `game:BindToClose` flushes all profiles and waits up to 25 s.
- Key: `"User_" .. player.UserId` (matches the Roblox user-ID-in-key pattern for right-to-be-forgotten; see Roblox best practices).
- Schema version field and a `Migrations[n]` table. Failing to load a profile → player gets a "data unavailable, playing temporarily" banner and nothing is saved over the real data (no overwrite on error).

---

## 7. Server services and client controllers

### Server (`src/server`)
- `Boot` (entry): wires services, creates remotes, starts the loop.
- `DataService`: profiles, session locks, migrations, autosave, BindToClose.
- `PlotService`: assigns one of 6 plots, clones the bedroom template, owns plot attributes and access checks (only the owner can change things on a plot).
- (No `CatalogService`: PartCatalog is shared data the client requires directly.)
- `WalletService` (built in M1): the single writer for cash, with ledger entries.
- `InventoryService` (built in M2): add, remove, get, list, reveal parts; `Changed` signal; remotes `GetInventory` and `InventoryDelta` carry PartViews only. Boxes and trash join it in M4 (cash goes through `WalletService`).
- `Tests` (Studio only): unit tests in `src/server/Tests/Cases`, run during Play with `require(game.ServerScriptService.Server.Tests.RunUnitTest)()`. They live under ServerScriptService (not ServerStorage) so Rojo manages them and clients never get them.
- `MarketService`: feed generation, refresh timer, buy, good-deal takeover, fault rolling.
- `DeliveryService`: orders, timers, box spawns.
- `BuildService`: build state, install and remove with rules check, POST and fault symptoms.
- `ListingService`: player listings, asking price checks, sale corner.
- `BuyerService`: offers, counters, pickup, rating, offline offers. The rules are in `src/shared/Selling`, shared with `Tests/EconomySim`.
- `ProgressionService`: XP, levels, unlocks, rating.
- `TutorialService`, `OfflineService`, `SideJobService`, plus later `GarageService`, `RefurbService`, `JunkService`, `ContractService`.

### Client (`src/client`)
- `Controllers`: `Boot`, `PCController` (camera tween, desktop open/close), `DesktopController` (windows, taskbar), `BuildController`, `DeliveryController` (carry, open), `CashPopupController`, `TutorialController`, `ObjectiveController`, `SettingsController`, `ToastController`.
- `UI`: screens built from `Theme` components.
- Client never sends prices or money. It sends intents: "buy listing X", "accept offer Y", "install part Z in slot S".

### Shared (`src/shared`)
- `Config` (all tunables), `Types`, `Theme`, `SoundConfig` (sound IDs), `PartCatalog`, `Compatibility`, `Valuation` (market and benchmark formulas, pure), `Util` (Trove/Maid, Signal wrapper, Format, Tween helper, RateLimit), `Net` (typed remote wrappers).

### Remotes and validation
- Remotes created by the server under `ReplicatedStorage.Remotes` (runtime, not Rojo).
- Every incoming request goes through `Net.validate(schema)` for argument types, then `RateLimit` (token bucket per player per action), then ownership and distance checks (player within 12 studs of the bench or PC).
- Server never trusts client-sent money or values; the client only sends IDs and choices.

---

## 8. UI screens

**Shared HUD (modern style)**
1. Loading screen (logo, progress, tip)
2. HUD top bar: cash (animated count), rating stars, level and XP bar
3. Objective tracker under the HUD with the next tier unlock
4. Toast stack (bottom-centre, queued, max 3 visible)
5. Floating "+$" numbers (world-space and HUD)
6. Settings panel: music volume, SFX volume, UI scale (50–120 %)
7. "While you were away" summary window
8. Tutorial overlay: one-line instruction card with Skip
9. Prompt card for "Build / Open / Pick up"
10. Confirm dialog (buy, sell, cancel contract)

**In-game desktop (retro style, full-screen on monitor)**
11. Boot screen and boot sound
12. Desktop: icons, taskbar, clock, draggable windows
13. Marketplace: category tabs, sort, feed list, listing detail panel, Buy button
14. My Listings: list rows, asking-price slider with market tick, offers count, Relist
15. Messages: buyer chat list, chat thread with Accept / Counter / Decline, counter entry box
16. Bank: balance, transaction list, earnings sparkline (last 24 in-game hours)
17. Diagnostics (Stage 1 help): symptom to suspect-group hint
18. Jobs with symptom, four choices, progress and payout
19. Power button and BIOS/POST screen

**Build mode (world UI)**
20. Build HUD: part tray, checklist (order of steps with lock state), error/success message strip
21. Slot highlights (green/red) and reason tooltip
22. Exit build mode button

**Stage 2**
23. Garage unlock phone message (phone UI with notification)
24. Shelf inventory panel (matches physical shelves, drag to shelf slot)
25. Hand cart indicator
26. Refurb station: scrub minigame, paste minigame, capacitor replacement
27. Junk lot shop (bulk lots, mystery bundles)
28. Part-tester bench panel
29. Upgrades panel (delivery speed, listing slots, price insight charts)

**Stage 3**
30. Supplier email (phone or Messages)
31. Contract builder: supplier, categories, quantity, frequency, discount %, length, cancellation penalty summary
32. Pallet delivery notice and pallet view
33. Storefront teaser: "Coming soon" card

---

## 9. Config (tunables)

All values in `src/shared/Config` (one module per concern: `Config.Economy`, `Config.Marketplace`, `Config.Delivery`, `Config.Build`, `Config.Offers`, `Config.Progression`, `Config.Garage`, `Config.Supplier`, `Config.UI`, `Config.Save`). No numeric literals in game logic.

Key starting values (*tune*):

| Key | Value |
|---|---|
| Start cash | 150 |
| Start rating | 3.0 |
| Market refresh interval | 30 s |
| Feed size | 48 |
| Good-deal TTL | 60–150 s |
| Delivery timer | 20–45 s |
| Listing slots (Stage 1) | 2 |
| Listing lifetime | 8 min |
| Offer base interval | 25–60 s |
| Impatient timeout | 45 s, bonus within 15 s |
| Neighbour job pay | $55, cooldown 3 min |
| Trash refund | $2 |
| PSU headroom | 1.2 |
| Autosave | 30 s |
| Offline cap | 2 h, 3/listing, 8 total |

---

## 10. Stage 2: The Garage

**Unlock (event):** Garage unlock needs **Level 6, rating ≥ 3.5★, 7 lifetime sales** (M13; was level 5 and 6 sales). The phone buzzes with a message from a relative (Aunt Rosa) offering her garage. The camera flies through the garage, then the plot grows to attach it (a second template, `Garage`, built in Studio, cloned on unlock and tween-in from the side).

**Workbenches:** start with **2** (the bedroom bench plus one garage bench). Buy a 3rd for **$350**, 4th for **$600**. Each bench has its own build case.

**Shelving:** base capacity **30 slots** for loose parts and boxes. Shelf unit **$150** adds 20 slots, up to 4 units (110 total). Shelf UI matches physical shelves (drag from inventory onto a shelf bay).

**Hand cart:** **$120**. Carries up to **3 boxes** at once; boxes stack on the cart and are dropped at a bench or shelf.

**Refurb station:** $3 consumables per use. Three minigames:
- **Scrub (dust):** wipe the part's dust with a sweeping motion; reaching 100 % raises `cleanliness`. Condition up by one step after the part's cleanliness reaches 100 and no other faults.
- **Paste:** spread a thin even line on the CPU; fresh paste adds the build bonus and lowers thermal `RandomShutdown` chance.
- **Capacitor:** a bad capacitor (fault `Capacitor`) must be swapped; a replacement costs $6 and removes the fault.

**Junk lots:** **$25 bulk e-waste lot** (3–6 parts, half broken) and **$60 mystery bundle** (tier 2 parts, 20 % fault chance). Strip lots at a bench for parts, sell spares individually.

**Part-tester bench:** $200. Tests one part in 10 s and reveals its true condition and faults, no full build needed.

**Upgrades:**
- Faster delivery: −25 % timer per level, 2 levels ($180, $350).
- Listing slots: 2 → 5 → 8 → 12 ($120, $240, $400).
- Price insight: price history chart on each listing (unlock $200).

**Stage 2 has no hard end.** Once the garage is unlocked, the objective tracker points at the Stage 3 requirements.

---

## 11. Stage 3: First supplier deal

**Unlock:** rating ≥ **4.5★**, Level **9**, lifetime revenue ≥ **$3,000**, Garage owned. A **supplier email** from **Halden Components** (regional) arrives in Messages.

**Contract builder** (a Stage 3 app in the desktop, plus the garage office):
- Supplier: Halden Components (regional, cheap, slow), Quayside Parts Co (mid, better range), Brackwater Surplus (cheap, lots of Poor stock).
- Categories: any of CPU, Motherboard, RAM, GPU, Storage, PSU, Case, Cooler.
- Quantity per delivery: 10 / 25 / 50 items.
- Delivery frequency: every 5 / 10 / 20 real minutes.
- Discount: 5–15 % off catalogue base, scaled by supplier and contract length.
- Length: 1 / 2 / 4 cycles.
- Cancellation penalty: 25 % of remaining contract value.

**Delivery:** each cycle a **pallet** arrives at the garage loading bay. Pallets hold the full quantity in boxes; unpack with the box flow (open each box) or leave on the pallet to sell as a bulk lot. Supplier stock is **Mint/New**, no faults, so it sells at the top of the value range; that is the business trade-off (you pay the discount, carry the inventory cost).

**Money:** contract cost is charged per cycle. If cash is short, the contract pauses (not cancelled) with a warning. Penalty applies only if you cancel.

**Stage 3 end: Storefront teaser.** A "Coming soon: your own store" card with a short camera pan over an empty shopfront (placeholder), marked "Coming soon". No Stage 4 mechanics.

---

## 12. Art direction and assets

- **Minimal style (owner decision 2026-12-21):** the whole game is minimalist. Simple blocky low-poly shapes with soft bevels, flat matte colours (at most three per object plus a small amber accent), soft even lighting, generous empty space, no decorative detail. The HUD stays clean and quiet: fewer borders, fewer colours, more space. Reference: the owner's render of the plots street (soft sage ground, off-white houses, slate-blue roofs). ForgeGUI style "PCFlipTycoon" v2 (docs/ASSETS.md) is the source of truth for generated art.
- **Desk PC grows with the player (owner idea 2026-12-21, not built yet):** a starting player's desk PC is old, so KerbOS looks retro. At set levels the player can upgrade their own desk PC, and the OS upgrades with it: a cleaner, more minimal desktop each time, ending on a modern minimal OS. Needs a plan (levels, costs, how many OS looks) and the owner's OK before building; noted in docs/UPDATES.md as U7.
- **Palette (one, shared):** warm off-white walls `#EDE6DA`, desk oak `#8A5A3B`, carpet teal-grey `#4E6B72`, accent amber `#F2A33A`, cool screen blue `#2D5C8F`, success green `#3FA66B`, warning red `#D9534F`, ink `#1E2430`.
- **Scale:** Roblox character scale (an R15 avatar is about 5 studs tall). Desk about 5 × 2.5 × 2.6 studs, PC case about 1 × 2 × 2 studs; parts are scaled up roughly 1.5× so they read and are easy to tap on mobile.
- **Lighting:** warm daytime bedroom with a soft monitor glow; ShadowMap on, Bloom subtle, ColorCorrection neutral.
- **Placeholder art:** Parts and unions with consistent materials. Every new model lives under `ReplicatedStorage.Assets` in named folders:
  - `Assets.Parts` (one model per `modelName`, with attachments for sockets)
  - `Assets.Boxes` (small, medium, large)
  - `Assets.Templates` (Bedroom, Garage, PlotBase)
  - `Assets.Props` (desk, monitor, bench, shelf, cart, doorbell, pallet)
  - `Assets.NPC` (buyer rig variant)
- Real meshes can replace any `Assets.*` model without code changes.
- **Icons:** the marketplace uses a placeholder icon key set (`iconId`). Real icons later.
- **Audio:** all IDs in `src/shared/SoundConfig`. Placeholders until the owner provides or approves Roblox audio IDs.
- **Fonts:** the HUD uses Builder Sans; the desktop uses a monospace font (Roboto Mono or Code) inside a retro window frame.

---

## 13. Input, UI scaling, platforms

- PC, mobile and controller. Each anchored HUD group gets its own `UIScale` (so corner groups stay in their corners), from screen size (design 1280×720, clamped 0.6–1.25) times the user's UI scale setting. On touch the scale never drops below 0.8.
- Touch targets ≥ 44 px (HUD buttons are 56 units, so ≥ 44 px at the touch minimum).
- The top-right corner holds no buttons: Roblox's player list sits there and takes clicks. Menu buttons go in a vertical rail on the left edge.
- Interactions use **ProximityPrompts** (desk, box, bench, slots via click detectors where needed, door).
- **Decided:** input uses the **Input Action System** (InputContext / InputAction / InputBinding, one binding per device), built at runtime from `Config.Input` by `InputController`. `Workspace.PlayerScriptsUseInputActionSystem` is Enabled.
- **Decided:** audio uses classic `Sound` objects with Music and SFX `SoundGroup`s; every ID lives in `SoundConfig` with a description.
- `UserInputService.PreferredInput` chooses button prompts (keyboard labels, gamepad glyphs, touch buttons).

### 13.1 Sprint (added before M2, owner request)
- Unlimited sprint, no stamina. Walk 16, sprint 26 (`Config.Movement`); speed tweens over 0.25 s and the camera FOV widens 70 → 78 while sprinting.
- Keyboard: hold **Left Shift** (`Gameplay.SprintHold`). Gamepad: **click the left stick** to toggle (`Gameplay.SprintToggle`); it switches off after you stand still for 0.4 s. Touch: a round **SPRINT** toggle button placed just above Roblox's jump button (same action, through an `InputBinding.UIButton`).
- **Shift Lock is disabled** (`StarterPlayer.EnableMouseLockOption = false`) so Left Shift doesn't toggle mouse lock. Keep it off.
- "Can sprint" flag: `MovementController.blockSprint(reason)` on the client (returns an unblock function), or the server sets the player attribute `SprintBlocked = true`. M3 (in-game PC), M4 (carrying a box) and M5 (build mode) must block sprint while active. Blocking also cancels a sprint toggle.
- Considered and not used for now: Roblox's Character Controller Library (built-in Sprinting ability). It's a Studio beta that every collaborator would have to enable and it replaces the whole movement system; revisit when it leaves beta.

---

## 14. Non-goals (early game)

- ~~No monetisation in Stages 1–3.~~ Changed 2026-12-20: monetisation is planned as PLAN M14, after the core game: game passes 2x Cash (149 R$), Express Delivery (49 R$), and VIP Seller (199 R$). The repeatable Extra Listing Slot product (15 R$ each, capped) comes with the garage (U2, decided 2026-12-21), because one bench never fills two slots. Cash income goes through `WalletService` and delivery times through `Config`, so each multiplier is added in one place. No pay-to-skip and no random paid items.
- No trading between players and no player-to-player sales.
- No storefront mechanics (teaser only).
- Visiting: other players can walk into a plot and look, but cannot touch items (server rejects non-owners).

---

## 15. Decisions made for the typical player (not yet approved)

- Money is integer dollars. Ratings use half-star steps.
- Marketplace feed of 48 listings, expiry and refresh as in 5.2.
- Junk PCs always contain one deliberate gap so the tutorial can teach RAM/PSU installs.
- The old desktop is a prop, not a sellable item.
- Scammer offers are shown as normal offers with a "ship first" line. There's no scam detector to make it easy.
- Garage unlock uses level, rating and sales count (not only cash) so pacing does not depend on a lucky week.
- A broke player can diagnose a neighbour’s symptoms without buying a replacement part. The quiz needs no repair station.
- (M3) **Each player has their own KerbSide feed**, rolled for their level and not saved (a rejoin rolls a new one). Players never compete for the same listing; the "other buyers" who take good deals are simulated. Every feed keeps at least 5 listings at $30 or less so a new player can buy within a minute.
- (M3) A purchase is saved as an `Order` that holds the listed parts (with their hidden truth); M4 delivers it as a box. Buying requires standing within 14 studs of your own desk.
- (M3) The marketplace shows a "Market est." price at the listed condition, so players can spot deals; the true condition stays hidden.
- (M5) Build mode starts with the **Build** prompt (keyboard B, gamepad L1, so it never clashes with E prompts on a bench box) and seats you on the bench stool; leaving the stool ends it. The build camera looks into the case from the end of the bench, so the seated player stays in view.
- (M5) A junk PC (large box) opened while the bench is empty goes straight onto the bench as a build with only its missing part to add; otherwise it unboxes as loose parts.
- (2026-12-20, owner) Levels unlock tiers, not categories. The old gates (case and cooler L2, GPU L3, junk PCs L4) left new players without a case, so no PC could be finished.
- (2026-12-20) **Built-in graphics:** the cheaper tier 1 CPU of each brand (Duet D7350, Bulk 2-Core 2190) boots without a card; the faster ones (T3-2150, Bulk 2-Core 2290) and all tier 2 CPUs need one. A first PC is cheap and simple, and a graphics card is the first real upgrade. Toastwell brings built-in graphics back from tier 3; Threadbare never does.
- (M7) Buyers have a hidden **maximum**, not a "floor ratio" as first written: with a floor, asking for more would always have worked.
- (M7) Sold PCs leave the bench right away and wait in a sale corner, so one bench doesn't block the next build.
- (M7) "Sell as faulty" lets players get rid of broken things honestly.
- (M7) No scammers before the first sale, so nobody loses their very first PC.
- (M7) Open chats end when the player leaves. New offers for the time away are rolled on rejoin (max 3 per listing, 8 in total, 2 hours).
- (M12) Only a sudden shutdown sparks and smokes. A PC that won't start shows nothing extra, so effects never hint at the wrong part.
- (M6) A PC with a `RandomShutdown` fault **always** fails its test. At a 35 % chance per boot, a faulty PC would usually pass, and the player would only learn about it from an angry buyer.
- (M6) A test counts only if it runs to the end. Powering off, opening the panel or leaving the bench cancels it, and changing any part clears the last result.
- (M6, changed 2026-12-21) The test names the faulty part. At first it only listed suspects, but in a playtest the removed faulty CPU went back in by mistake, because nothing told it apart from the new one.
- (M4) Opening a box reveals each part's true condition (with a "Not as described" or "Lucky!" toast). Faults stay hidden until testing (M6).
- (M4) Boxes are put down only at the workbench (small/medium on the bench, large on the floor beside it), one at a time. Dying while carrying returns the box to the door.
- (M3) While the PC is open the character can't move or jump (`MovementController.freeze`); the HUD stats hide, toasts stay.

---

## 16. Open questions

See `docs/PLAN.md` section "Questions for the owner". Nothing in Stages 1–3 is built until the owner approves the plan.

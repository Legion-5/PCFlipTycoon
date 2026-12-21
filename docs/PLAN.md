# PCFlipTycoon: Build Plan

Status legend: ⬜ not started · 🟨 in progress · ✅ done · ⏸ blocked

The design is in `docs/GDD.md`. Milestones follow the order in CLAUDE.md. After each milestone: self-playtest via Studio MCP, fix issues, update CHANGELOG / KNOWN_ISSUES / this file, commit and push, then **stop for the owner's playtest report**.

---

## Handoff (2026-12-20, Partner → Legion)
- **Done and tested:** M1, M1.5 (sprint), M2, M3 (in-game PC, KerbSide, Bank) and M4 (parcels and boxes), plus custom prompt cards. Owner playtests passed; details and test steps are in `docs/CHANGELOG.md`.
- **Next: M5, building and compatibility. Not started.** See the M5 section below and GDD §5.4, §6.5, §6.7. Use effort **high** (it defines rules).
- **Building blocks ready for M5:** `Compatibility` (all install/remove rules with reasons), `InventoryService` (parts are revealed when unboxed), `Bedroom.Bench.BuildCase` placeholder with the `Bench.Top.CaseMount` attachment, `MovementController.freeze(reason)` for build mode, `PromptController` cards for any new prompts, `UI/Retro` and `UI/Components` for UI.
- **Decide in M5:** whether opening a junk-PC box should put the machine straight onto the bench as a build (the tutorial in GDD 5.10 assumes it) instead of loose parts.
- **Before starting:** pull, read `CLAUDE.md`, the GDD and `docs/KNOWN_ISSUES.md`. Make sure the Studio place has `Assets.Templates.Bedroom` and `Assets.Boxes` (the Mac session built them in Studio and saved the place).

## M0 · Project setup and design docs — ✅
- ✅ CLAUDE.md committed (`e8c97d2`), launcher .bat files committed (`41b56b6`)
- ✅ Existing place inspected (empty Baseplate template plus Rojo stub scripts)
- ✅ `docs/GDD.md`, `docs/PLAN.md`, `docs/CHANGELOG.md`, `docs/KNOWN_ISSUES.md` drafted
- ✅ Owner answered the questions (see the end of this file) and approved the GDD and plan
- ⏸ Push to GitHub: this Claude Code session can't authenticate to GitHub (see KNOWN_ISSUES). The owner pushes for now.

## M1 · Project skeleton and saving — ✅ (owner playtest passed 2026-12-20; rejoin saving verified with real DataStores)
1. ✅ Folder layout: `src/server/{Services,Data,Util,Vendor}`, `src/client/{Controllers,UI}`, `src/shared/{Config,Util}`. Server and client entry scripts rewritten. Rojo `Hello` stub deleted.
2. ✅ Util: `Trove`, `Signal`, `Guard` (argument checks), `Format`, `TweenUtil`; server `RateLimiter` (token bucket).
3. ✅ `Net` + server `NetServer`: remotes created at runtime under `ReplicatedStorage.Remotes`; every handler goes rate limit → validator → handler, and rejections are counted.
4. ✅ `Config` (Economy, Save, Plots, Net, UI, Input, Progression, Audio), `Theme`, `SoundConfig` (Creator Store IDs with descriptions), `Types`, `Progression`.
5. ✅ `DataService` on vendored ProfileStore (Apache-2.0): session lock, schema v1, `Migrations` (run on a copy, never saves half-migrated data), autosave 30 s, save on leave, BindToClose (handled by ProfileStore), key `User_<UserId>`, temporary profile with a warning toast when loading fails.
6. ✅ `WalletService`: the only code that changes cash; ledger entries, lifetime earnings, `CashChanged` signal. (M2's `InventoryService` handles parts only.)
7. ✅ `PlotService`: 6 plots, claim on join, release on leave, `OwnerUserId` attribute, sign shows the owner, spawn on own plot, `isOwner` helper.
8. ✅ Client: loading screen (fades out once data is loaded and the character is on the plot), HUD (cash with count-up and floating +$/−$, level and XP bar, rating), left menu rail with settings, toast queue (3 visible), settings panel (music / SFX / UI scale, saved to the profile), Input Action System contexts (`Menu.Back` = Backspace / gamepad B), music and UI sounds.
9. ✅ Studio: `ReplicatedStorage.Assets.Templates.PlotBase` and `Workspace.Plots.Plot1–6`.
10. ✅ Studio-only `DebugService` (`DebugHook` BindableFunction) for MCP tests.

**Done when:** join → loading screen → spawn on own plot, HUD shows $150. Cash change via a test command persists across rejoin. Two clients get two plots. Leaving and `BindToClose` save without errors.
**Self-test results:** see CHANGELOG.

## M1.5 · Sprint (owner request before M2) — ✅ built and self-tested
`Config.Movement`, `Gameplay` input context (`SprintHold` LeftShift, `SprintToggle` ButtonL3 + touch button), `MovementController` (speed/FOV tweens, `blockSprint`, server `SprintBlocked` attribute), mobile SPRINT button above the jump button, Shift Lock disabled in StarterPlayer. Strict `luau-lsp` check now runs clean on `src/` (Vendor excluded).

## M2 · Part catalog and inventory — ✅ (owner playtest passed 2026-12-20: 53/53 unit tests in the Server command bar)
1. ✅ `PartCatalog` with 67 Stage 1–3 parts (8 categories, tiers 1–4, fictional brands per GDD §6.2, sockets AX1 / BR2 / CR3). Unlock levels come from `Config.Catalog`.
2. ✅ `Types`: Category, Rarity, FormFactor, RamType, Fault, PartDef, PartInstance (+ `revealed`, `acquiredAt`), client-safe `PartView`.
3. ✅ `Valuation` (pure): condition multipliers, part value, PC value (build bonus, case premium, market noise, hidden-fault penalty), RAM perf cap, benchmark score. Tunables in `Config.Valuation`.
4. ✅ `Compatibility` (pure): `canInstall` / `canRemove` / `canClosePanel` / `requiredWatts` with reason text for every GDD §5.4 rule. Headroom in `Config.Build`.
5. ✅ `InventoryService` (add, remove, get, list, reveal, `Changed`; `MaxItems` cap; drops saved parts missing from the catalog) + remotes `GetInventory` / `InventoryDelta` (PartViews only) + client `InventoryController`.
6. ✅ Unit tests in `src/server/Tests` (53 cases across PartCatalog, Valuation, Compatibility), run in Play via the Studio MCP.
7. ✅ DebugHook commands `grantPart`, `removePart`, `revealPart`, `inventory`.

**Done when:** tests pass; inventory survives rejoin; a debug command grants parts. **All three verified** (see CHANGELOG).

## M3 · In-game PC and marketplace — ✅ (owner playtest passed 2026-12-20)
1. Studio: bedroom template (walls, door, bed, desk, old desktop, monitor, bench with open case, trash can) per the GDD palette, under `Assets.Templates.Bedroom`.
2. `PCController`: "Use PC" prompt, camera tween to monitor, exit with back/B/escape. Calls `MovementController.blockSprint("PC")` while open (also M4 carrying, M5 build mode).
3. Retro desktop: boot screen and sound, taskbar, clock, draggable windows (mouse, touch, gamepad focus).
4. `MarketService` + Marketplace app: feed of 24, category filter, sort, listing detail, buy confirm, refresh timer, good-deal takeover, misleading conditions, fault rolls.
5. Bank app (balance, ledger, sparkline). Shells for My Listings and Messages.

**Done when:** a player can open the PC, browse, filter, sort and buy; cash drops server-side; another client cannot buy from someone else's PC.
**Result:** all five steps built. Each player has their own feed, and buying requires standing at your own desk, so nobody can buy through another plot's PC. Purchases are saved as `Order`s; M4 turns them into boxes. Details and test steps in CHANGELOG.

## M4 · Delivery and boxes — ✅ (owner playtest passed 2026-12-20, after two fixes: bench prompt conflict, cash float width)
Orders and timers, doorbell, box spawn at the door (3 sizes), pick-up with carry pose, open at the bench (tape rip, flaps, pop), trash for $2. Pending orders survive rejoin (box spawns on return).
**Result:** all built (see CHANGELOG). Not yet: a real carry animation (arms stay at the sides; needs an uploaded animation, listed in ASSETS.md) and an inventory screen (M5's part tray shows unboxed parts).

## M5 · Building and compatibility — ⬜
Build mode camera, part tray, slot highlights, install with snap tween and sound, red/green reasons, step order, remove parts, close panel. Build state saved.

**Detailed, hands-on building with real-looking parts** (added 2026-12-20, partner request):
- **Every part looks like the real thing**, not a box: built from Parts and unions under `ReplicatedStorage.Assets.Parts` (one model per `modelName`, with named attachments for its slot). Motherboard with sockets, RAM slots, PCIe slot, SATA ports and VRM heatsinks; CPU with pin grid and heat spreader; tower and stock coolers with fins and fans; RAM sticks with chips and a notch; GPUs with shrouds, fans and a backplate; HDDs and SSDs; PSUs with fan grille and cable bundle; cases with a glass or steel side panel, drive cages and fans.
- **Each part is unique:** colours, labels (SurfaceGui text with the brand and model), fan count, heatsink shape and size vary by brand and tier, so a tier-4 GPU looks clearly better than a tier-1 one. Tier and brand variations come from data in `PartCatalog`, not separate code.
- **Multi-step installs** (each step a click or tap with its own tween and sound): place the motherboard on its standoffs and screw it in; lift the CPU socket lever, drop the CPU in (pin-1 triangle lines up), lower the lever; apply thermal paste, then seat and screw the cooler and plug in its fan cable; open the RAM clips and push the sticks in until they click; remove the slot cover, insert the GPU, screw it in; slide in and screw the drive, connect SATA data and power; mount the PSU, then plug in the 24-pin, CPU 8-pin and GPU power cables; close the side panel with its thumbscrews. Removal reverses the steps.
- **Mobile and controller friendly:** every step is a big highlighted hotspot (≥ 44 px) and the step list shows what's next; gamepad cycles hotspots with the D-pad.
- Cable management (GDD 5.1 build bonus) becomes a quick optional step: route and tie the cables for the +5 % value bonus.
- Effort: Opus **high** (rules plus a lot of geometry). No ForgeGUI 3D models unless the owner approves specific ones; Parts and unions only.

**Brand names: satirical parodies of real companies** (added 2026-12-20, partner request). Rename the brands in `PartCatalog` and GDD 6.2 to funny parodies that players recognise, while staying clearly fictional as CLAUDE.md requires. Rules, to keep clear of Roblox IP takedowns and trademark trouble:
- Never the real name, a one-letter change, or a sound-alike close enough to be mistaken for it (no "Intell", "Nvidea", "AMB").
- No real logos, trademark colour schemes, slogans or real model numbers.
- The joke can play on the company's reputation instead (e.g. a CPU brand famous for running hot, a GPU brand that's always out of stock, a PSU brand that's suspiciously cheap).
- Propose the full list to both owners for approval before it goes in; the change is a data-only edit (brand strings in `PartCatalog` and the names in GDD 6.2), done at the start of M5.

## M6 · Testing / POST — ⬜
Power On sequence (beep, fans, BIOS screen, benchmark counter), fault symptoms (NoBoot, Artifacting, RandomShutdown), Diagnostics app hints, part-swap diagnosis.

## M7 · Listings, offers and negotiation — ⬜
My Listings with the asking-price slider and market tick, listing slots and expiry, offer timers by price ratio, five buyer types with hidden patience, Accept / Counter / Decline, scammer lesson, NPC pickup walk, cash popup, rating update, offline offers with caps.

## M8 · Progression and onboarding — ⬜
XP, levels, category and tier unlocks, rating stars, the 7-step skippable tutorial with beams and highlights, objective tracker, "While you were away" window, neighbour side job (softlock guard).

## M8.5 · Phone — ⬜
Added 2026-12-20 (partner request). Comes before M9 because the garage unlock (Aunt Rosa's message) and the Stage 3 supplier email arrive on the phone.
- **Phone in the HUD:** a phone button on the left rail (and a keybind / gamepad button through the Input Action System). The phone slides up from the bottom right as a modern-style handset (Theme HUD style, not retro). Back closes it.
- **Vibrate and ring:** `Phone.Vibrate` sound and a shake tween with a badge count when something new arrives; a notification banner slides down from the phone's top edge even while it's closed.
- **Apps:**
  - **Messages:** story contacts (Aunt Rosa, suppliers, the neighbour) with chat threads; buyer offers also notify here and open the PC's Messages app or let the player Accept / Decline on the go (server-validated, same rules as M7).
  - **Notifications:** delivery arrived, offer received, listing expired, level up, good deal ending soon on a saved listing.
  - **Orders:** pending deliveries with countdowns (from M4 orders).
  - **Wallet:** balance and the last few transactions (read-only, from the Bank data).
  - **Settings:** opens the existing settings panel.
- **Data:** a server `PhoneService` owns messages and notifications, saved in the profile (capped list, schema migration), sent to the client as views; story messages are data in a `Config.Phone` / `PhoneScript` module so M9 and M10 only add entries.
- Works with mouse, touch (≥ 44 px targets) and gamepad (selection navigation).
- Effort: Opus **medium**.

## M9 · Garage (Stage 2) — ⬜
Unlock event (phone message, fly-through, plot expands), 2 → 4 benches, shelving with capacity and matching shelf UI, hand cart, refurb station (scrub, paste, capacitor), junk lots and mystery bundles, part-tester bench, upgrades (delivery speed, listing slots, price-history insight). Schema v2 migration.

## M10 · Suppliers (Stage 3) — ⬜
Supplier email, contract builder UI, pallet deliveries to the garage, pause on low cash, cancellation penalty, storefront "Coming soon" teaser. Schema v3 migration.

## M11 · Art and audio pass (ForgeGUI) — ⬜
Added to CLAUDE.md on 2026-12-20. Work from `docs/ASSETS.md` only. Order of preference per asset: our ForgeGUI library → free Creator Store → ForgeGUI public library → new generation. Lock one style with a single test asset and get the owner's OK first. Before every paid call, tell the owner what, how many and the estimated credits, and wait. Batch generations (sprite sheets / icon sets). Upload under the group; record IDs in ASSETS.md and Config (SoundConfig, an IconConfig), never in scripts. No 3D models unless the owner approves a specific one.

## M12 · Polish pass — ⬜
Tween everything, hover and press states, particles, sounds for every action, mobile and controller pass (44 px targets, PreferredInput glyphs), performance pass (no per-frame loops where events work, Trove cleanup audit), zero errors or warnings in a full playthrough, edge cases (leave mid-action, shutdown, missing data).

**Player animations** (added 2026-12-20, partner request). Animate the player character for every hands-on action, so the loop feels physical:
- Using the PC: sit on the desk chair and type while the desktop is open; stand up on exit.
- Carrying a box (M4): two-handed carry pose, slower walk; set the box down at the bench.
- Opening a box: tear-open motion at the bench.
- Building (M5): reach and push for installing a part, pull for removing one; screwdriver motion when closing the panel.
- Power On (M6): press the power button; small celebration on a good benchmark, head-scratch on a fault.
- Trash, cash received, level up: short one-shot reactions.
Use the R15 Animator with animation assets listed in `docs/ASSETS.md` (free Creator Store or uploaded under the group; IDs in an `AnimationConfig`, never in scripts). Roblox's `generate_animation` tool in Studio can make placeholders. Follow current Roblox best practice (Animation Graphs, the Avatar Joint Upgrade) and check it before starting. Earlier milestones may add simple versions (e.g. the M4 carry pose); this pass makes them consistent and polished.

## M13 · Balance simulation — ⬜
`tools/` or a server-only test module that simulates a typical player using the real `Config` and `Valuation` and prints a timeline. Tune Config until: first purchase < 60 s, first sale ≈ 5 min, garage 25–35 min, supplier 60–90 min, no softlock. Also simulate a player who owns the M14 passes (2x Cash, Express Delivery, extra slots) and check that free players are not left far behind.

## M14 · Monetisation (game passes and developer products) — ⬜
Added 2026-12-20 (partner request, confirmed by Legion; replaces the earlier "no monetisation in Stages 1–3" decision, see Questions answer 7). Prices are in Robux:

| Item | Type | Price | Effect |
|---|---|---|---|
| 2x Cash | Game pass | 149 | Doubles all sale income (applied in `WalletService`, not to refunds or debug grants) |
| Express Delivery | Game pass | 49 | Deliveries arrive 50 % faster (stacks with the Stage 2 delivery upgrade) |
| VIP Seller | Game pass | 199 | +10 % on NPC offer prices and a gold name tag |
| Extra Listing Slot | Developer product (repeatable) | 15 each | +1 saved listing slot per purchase, capped at 10 bought slots |

1. **Humans:** create the three passes and the developer product in the Creator Dashboard (the game is group-owned, so Robux go to the group), then give Claude the IDs.
2. `Config.Monetisation`: pass and product IDs, prices for display, effect values, the slot cap. No IDs in scripts.
3. `GamePassService` (server): checks ownership on join (`UserOwnsGamePassAsync`, cached, pcall with retry) and on `PromptGamePassPurchaseFinished`; exposes `has(player, passKey)` and player attributes for the client.
4. `ProcessReceipt` handler for Extra Listing Slot: grants exactly once per receipt (purchase ids stored in the profile), saves before returning `PurchaseGranted`, and refuses past the cap.
5. Hook effects into `WalletService` (2x), the delivery timer (Express), BuyerService offers (VIP), and listing slots.
6. Client: a Store button on the HUD left rail opens a store panel (Theme style) with prompts through `MarketplaceService`; owned passes show "Owned".
7. Policy: no pay-to-skip of the tutorial, no random paid items (no PolicyService odds needed). Test purchases in Studio (they're free there).
8. Save schema: `purchases` (receipt ids) and `boughtListingSlots`, via a migration.

**Done when:** each pass can be bought in a Studio test and takes effect immediately and after rejoin; a slot purchase is granted once even if the receipt is retried; free players see no ads or nags beyond the Store button.

---

## Questions for the owner — answered 2026-12-20

**Answers:** (1) Yes, vendor ProfileStore at `src/server/Vendor/ProfileStore.luau`. (2) Use the Input Action System; CLAUDE.md updated; the owner enabled `Workspace.PlayerScriptsUseInputActionSystem`. (3) Classic `Sound` for now. (4) Pick free Creator Store sounds and list every ID in SoundConfig with a description. (5) Names are fine for now. (6) Studio edits are OK, but only inside our own clearly named folders, never touching anything outside them. (7) No monetisation in Stages 1–3; keep the design open for a few game passes later (e.g. 2x cash, faster delivery), not built. **Changed 2026-12-20 by the partner:** monetisation is now planned as M14 (game passes and a developer product, prices in the M14 section). Legion confirmed on 2026-12-20.

Correction: ProfileStore's license is **Apache-2.0**, not MIT as written in Q1 below. The license text is in `third_party/ProfileStore.LICENSE`.

1. **Saving library.** CLAUDE.md asks for ProfileStore or an equivalent. My recommendation: vendor ProfileStore (open source) as a ModuleScript file under `src/server/Vendor/ProfileStore.luau`, so it's managed by Rojo with no new mapping. Alternative: write our own session-lock wrapper. OK to vendor ProfileStore?
2. **Input.** CLAUDE.md says ContextActionService. Roblox's current guidance is that ContextActionService is being sunset in favour of the **Input Action System** (InputContext / InputAction), which handles keyboard, gamepad and touch in one binding. My recommendation: use the Input Action System. That needs one Studio setting only you can flip (`Workspace.PlayerScriptsUseInputActionSystem = Enabled`). Switch, or keep ContextActionService as written?
3. **Audio.** Roblox now recommends the new Audio API (AudioPlayer, Wire, AudioEmitter); the classic `Sound` object still works and is not deprecated. My recommendation: keep classic `Sound` for this early game (simpler, fits the SoundConfig ID list), revisit later. OK?
4. **Sound IDs.** I can't upload audio. Should I pick free-to-use sounds from the Roblox Creator Store (I'll list them in SoundConfig for you to check), or will you or your collaborator upload your own?
5. **Fictional names.** Marketplace **KerbSide**; brands Quorin, Halvex, Ostrava, Brackline, Dynamo, Kettra, Zephra, Brightline, Stackr, Voltic, Tower Works, Frostline; suppliers Halden Components, Quayside Parts Co, Brackwater Surplus; the relative is Aunt Rosa. Any you want changed?
6. **Studio edits and Team Create.** In M1/M3 I'll build plot and bedroom geometry in Studio under `ReplicatedStorage.Assets` and `Workspace.Plots`. Should I avoid working in Studio while your collaborator is in the place, or is concurrent editing fine?
7. **Monetisation.** I've assumed none in Stages 1–3 (no game passes or dev products). Correct?

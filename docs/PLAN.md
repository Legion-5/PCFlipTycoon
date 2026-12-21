# PCFlipTycoon: Build Plan

Status legend: ⬜ not started · 🟨 in progress · ✅ done · ⏸ blocked

The design is in `docs/GDD.md`. Milestones follow the order in CLAUDE.md. After each milestone: self-playtest via Studio MCP, fix issues, update CHANGELOG / KNOWN_ISSUES / this file, commit and push, then **stop for the owner's playtest report**.

---

## Handoff (2026-12-20)
The owner is handing the next milestone to the collaborator, working from his own computer.

- **Done and tested:** M1 (skeleton and saving), M1.5 (sprint) and M2 (part catalog and inventory). Owner playtests passed; details and test steps are in `docs/CHANGELOG.md`.
- **Next: M3, the in-game PC and KerbSide marketplace. Not started.** See the M3 section below and GDD §5.1 and §8.
- **Before starting:** pull the latest from GitHub; read `CLAUDE.md`, the GDD and `docs/KNOWN_ISSUES.md`. Run the unit tests during Play (`require(game.ServerScriptService.Server.Tests.RunUnitTest)()`) and make sure Rojo has synced before pressing Play. Building blocks ready for M3: `PartCatalog`, `Valuation`, `Compatibility`, `InventoryService`, `WalletService`, `InventoryController`, and `MovementController.blockSprint("PC")` for while the PC is open.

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

## M4 · Delivery and boxes — ✅ built and self-tested 2026-12-20 (waiting for the owner's playtest)
Orders and timers, doorbell, box spawn at the door (3 sizes), pick-up with carry pose, open at the bench (tape rip, flaps, pop), trash for $2. Pending orders survive rejoin (box spawns on return).
**Result:** all built (see CHANGELOG). Not yet: a real carry animation (arms stay at the sides; needs an uploaded animation, listed in ASSETS.md) and an inventory screen (M5's part tray shows unboxed parts).

## M5 · Building and compatibility — ⬜
Build mode camera, part tray, slot highlights, install with snap tween and sound, red/green reasons, step order, remove parts, close panel. Build state saved.

## M6 · Testing / POST — ⬜
Power On sequence (beep, fans, BIOS screen, benchmark counter), fault symptoms (NoBoot, Artifacting, RandomShutdown), Diagnostics app hints, part-swap diagnosis.

## M7 · Listings, offers and negotiation — ⬜
My Listings with the asking-price slider and market tick, listing slots and expiry, offer timers by price ratio, five buyer types with hidden patience, Accept / Counter / Decline, scammer lesson, NPC pickup walk, cash popup, rating update, offline offers with caps.

## M8 · Progression and onboarding — ⬜
XP, levels, category and tier unlocks, rating stars, the 7-step skippable tutorial with beams and highlights, objective tracker, "While you were away" window, neighbour side job (softlock guard).

## M9 · Garage (Stage 2) — ⬜
Unlock event (phone message, fly-through, plot expands), 2 → 4 benches, shelving with capacity and matching shelf UI, hand cart, refurb station (scrub, paste, capacitor), junk lots and mystery bundles, part-tester bench, upgrades (delivery speed, listing slots, price-history insight). Schema v2 migration.

## M10 · Suppliers (Stage 3) — ⬜
Supplier email, contract builder UI, pallet deliveries to the garage, pause on low cash, cancellation penalty, storefront "Coming soon" teaser. Schema v3 migration.

## M11 · Art and audio pass (ForgeGUI) — ⬜
Added to CLAUDE.md on 2026-12-20. Work from `docs/ASSETS.md` only. Order of preference per asset: our ForgeGUI library → free Creator Store → ForgeGUI public library → new generation. Lock one style with a single test asset and get the owner's OK first. Before every paid call, tell the owner what, how many and the estimated credits, and wait. Batch generations (sprite sheets / icon sets). Upload under the group; record IDs in ASSETS.md and Config (SoundConfig, an IconConfig), never in scripts. No 3D models unless the owner approves a specific one.

## M12 · Polish pass — ⬜
Tween everything, hover and press states, particles, sounds for every action, mobile and controller pass (44 px targets, PreferredInput glyphs), performance pass (no per-frame loops where events work, Trove cleanup audit), zero errors or warnings in a full playthrough, edge cases (leave mid-action, shutdown, missing data).

## M13 · Balance simulation — ⬜
`tools/` or a server-only test module that simulates a typical player using the real `Config` and `Valuation` and prints a timeline. Tune Config until: first purchase < 60 s, first sale ≈ 5 min, garage 25–35 min, supplier 60–90 min, no softlock.

---

## Questions for the owner — answered 2026-12-20

**Answers:** (1) Yes, vendor ProfileStore at `src/server/Vendor/ProfileStore.luau`. (2) Use the Input Action System; CLAUDE.md updated; the owner enabled `Workspace.PlayerScriptsUseInputActionSystem`. (3) Classic `Sound` for now. (4) Pick free Creator Store sounds and list every ID in SoundConfig with a description. (5) Names are fine for now. (6) Studio edits are OK, but only inside our own clearly named folders, never touching anything outside them. (7) No monetisation in Stages 1–3; keep the design open for a few game passes later (e.g. 2x cash, faster delivery), not built.

Correction: ProfileStore's license is **Apache-2.0**, not MIT as written in Q1 below. The license text is in `third_party/ProfileStore.LICENSE`.

1. **Saving library.** CLAUDE.md asks for ProfileStore or an equivalent. My recommendation: vendor ProfileStore (open source) as a ModuleScript file under `src/server/Vendor/ProfileStore.luau`, so it's managed by Rojo with no new mapping. Alternative: write our own session-lock wrapper. OK to vendor ProfileStore?
2. **Input.** CLAUDE.md says ContextActionService. Roblox's current guidance is that ContextActionService is being sunset in favour of the **Input Action System** (InputContext / InputAction), which handles keyboard, gamepad and touch in one binding. My recommendation: use the Input Action System. That needs one Studio setting only you can flip (`Workspace.PlayerScriptsUseInputActionSystem = Enabled`). Switch, or keep ContextActionService as written?
3. **Audio.** Roblox now recommends the new Audio API (AudioPlayer, Wire, AudioEmitter); the classic `Sound` object still works and is not deprecated. My recommendation: keep classic `Sound` for this early game (simpler, fits the SoundConfig ID list), revisit later. OK?
4. **Sound IDs.** I can't upload audio. Should I pick free-to-use sounds from the Roblox Creator Store (I'll list them in SoundConfig for you to check), or will you or your collaborator upload your own?
5. **Fictional names.** Marketplace **KerbSide**; brands Quorin, Halvex, Ostrava, Brackline, Dynamo, Kettra, Zephra, Brightline, Stackr, Voltic, Tower Works, Frostline; suppliers Halden Components, Quayside Parts Co, Brackwater Surplus; the relative is Aunt Rosa. Any you want changed?
6. **Studio edits and Team Create.** In M1/M3 I'll build plot and bedroom geometry in Studio under `ReplicatedStorage.Assets` and `Workspace.Plots`. Should I avoid working in Studio while your collaborator is in the place, or is concurrent editing fine?
7. **Monetisation.** I've assumed none in Stages 1–3 (no game passes or dev products). Correct?

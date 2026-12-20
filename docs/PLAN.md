# PCFlipTycoon: Build Plan

Status legend: ⬜ not started · 🟨 in progress · ✅ done · ⏸ blocked

The design is in `docs/GDD.md`. Milestones follow the order in CLAUDE.md. After each milestone: self-playtest via Studio MCP, fix issues, update CHANGELOG / KNOWN_ISSUES / this file, commit and push, then **stop for the owner's playtest report**.

---

## M0 · Project setup and design docs — 🟨 waiting for owner approval
- ✅ CLAUDE.md committed (`e8c97d2`), launcher .bat files committed (`41b56b6`)
- ✅ Existing place inspected (empty Baseplate template plus Rojo stub scripts)
- ✅ `docs/GDD.md`, `docs/PLAN.md`, `docs/CHANGELOG.md`, `docs/KNOWN_ISSUES.md` drafted
- ⬜ Owner answers the questions below and approves the GDD and plan
- ⏸ Push to GitHub: this Claude Code session can't authenticate to GitHub (see KNOWN_ISSUES). The owner pushes for now.

## M1 · Project skeleton and saving — ⬜
1. Folder layout: `src/server/Services`, `src/client/Controllers`, `src/client/UI`, `src/shared/{Config,Types,Util}`. Replace the Rojo `Hello` stubs with `Boot` entry scripts (the stubs are ours to replace; nothing else in the place changes).
2. Util: `Trove` (cleanup), `Signal`, `RateLimit` (token bucket), `Format` (money, time), `Tween` helpers.
3. `Net`: server creates remotes under `ReplicatedStorage.Remotes` at runtime; typed wrappers with argument validators.
4. `Config` modules with every tunable from GDD §9. `Theme` (HUD and retro tokens). `SoundConfig` with placeholder IDs.
5. `DataService`: session-locked profiles (see Q1), schema v1 from GDD §6.9, `Migrations` table, autosave 30 s, save on leave, `BindToClose`, key `User_<UserId>`, never overwrite on load failure.
6. `PlotService`: 6 plot slots (`Workspace.Plots`), assigns on join, frees on leave, `OwnerUserId` attribute, `isOwner(player, instance)` helper.
7. Client: loading screen, HUD shell (cash, rating, level bar), toast queue, settings panel (music / SFX / UI scale, saved to profile).
8. Studio: a plain plot base template (`ReplicatedStorage.Assets.Templates.PlotBase`) and 6 plot markers.

**Done when:** join → loading screen → spawn on own plot, HUD shows $150. Cash change via a test command persists across rejoin. Two clients get two plots. Leaving and `BindToClose` save without errors.

## M2 · Part catalog and inventory — ⬜
1. `PartCatalog` with all Stage 1–3 parts (≈ 60 parts, 8 categories, tiers 1–4, fictional brands per GDD §6.2).
2. `Types` for PartDef, PartInstance, Build, Listing, Order, Offer, Profile.
3. `Valuation` (pure): market value, condition multipliers, benchmark score.
4. `Compatibility` (pure): every rule in GDD §5.4 with reason text.
5. `InventoryService`: add/remove part instances, single cash writer with ledger entries.
6. Unit tests for `Valuation` and `Compatibility` (run through Studio MCP).

**Done when:** tests pass; inventory survives rejoin; a debug command grants parts.

## M3 · In-game PC and marketplace — ⬜
1. Studio: bedroom template (walls, door, bed, desk, old desktop, monitor, bench with open case, trash can) per the GDD palette, under `Assets.Templates.Bedroom`.
2. `PCController`: "Use PC" prompt, camera tween to monitor, exit with back/B/escape.
3. Retro desktop: boot screen and sound, taskbar, clock, draggable windows (mouse, touch, gamepad focus).
4. `MarketService` + Marketplace app: feed of 24, category filter, sort, listing detail, buy confirm, refresh timer, good-deal takeover, misleading conditions, fault rolls.
5. Bank app (balance, ledger, sparkline). Shells for My Listings and Messages.

**Done when:** a player can open the PC, browse, filter, sort and buy; cash drops server-side; another client cannot buy from someone else's PC.

## M4 · Delivery and boxes — ⬜
Orders and timers, doorbell, box spawn at the door (3 sizes), pick-up with carry pose, open at the bench (tape rip, flaps, pop), trash for $2. Pending orders survive rejoin (box spawns on return).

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

## M11 · Polish pass — ⬜
Tween everything, hover and press states, particles, sounds for every action, mobile and controller pass (44 px targets, PreferredInput glyphs), performance pass (no per-frame loops where events work, Trove cleanup audit), zero errors or warnings in a full playthrough, edge cases (leave mid-action, shutdown, missing data).

## M12 · Balance simulation — ⬜
`tools/` or a server-only test module that simulates a typical player using the real `Config` and `Valuation` and prints a timeline. Tune Config until: first purchase < 60 s, first sale ≈ 5 min, garage 25–35 min, supplier 60–90 min, no softlock.

---

## Questions for the owner (answer before M1)

1. **Saving library.** CLAUDE.md asks for ProfileStore or an equivalent. My recommendation: vendor ProfileStore (open source, MIT) as a ModuleScript file under `src/server/Vendor/ProfileStore.luau`, so it's managed by Rojo with no new mapping. Alternative: write our own session-lock wrapper. OK to vendor ProfileStore?
2. **Input.** CLAUDE.md says ContextActionService. Roblox's current guidance is that ContextActionService is being sunset in favour of the **Input Action System** (InputContext / InputAction), which handles keyboard, gamepad and touch in one binding. My recommendation: use the Input Action System. That needs one Studio setting only you can flip (`Workspace.PlayerScriptsUseInputActionSystem = Enabled`). Switch, or keep ContextActionService as written?
3. **Audio.** Roblox now recommends the new Audio API (AudioPlayer, Wire, AudioEmitter); the classic `Sound` object still works and is not deprecated. My recommendation: keep classic `Sound` for this early game (simpler, fits the SoundConfig ID list), revisit later. OK?
4. **Sound IDs.** I can't upload audio. Should I pick free-to-use sounds from the Roblox Creator Store (I'll list them in SoundConfig for you to check), or will you or your collaborator upload your own?
5. **Fictional names.** Marketplace **KerbSide**; brands Quorin, Halvex, Ostrava, Brackline, Dynamo, Kettra, Zephra, Brightline, Stackr, Voltic, Tower Works, Frostline; suppliers Halden Components, Quayside Parts Co, Brackwater Surplus; the relative is Aunt Rosa. Any you want changed?
6. **Studio edits and Team Create.** In M1/M3 I'll build plot and bedroom geometry in Studio under `ReplicatedStorage.Assets` and `Workspace.Plots`. Should I avoid working in Studio while your collaborator is in the place, or is concurrent editing fine?
7. **Monetisation.** I've assumed none in Stages 1–3 (no game passes or dev products). Correct?

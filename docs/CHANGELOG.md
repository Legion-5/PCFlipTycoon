# Changelog

## 2026-12-20 · M2 part catalog and inventory
**Shared** (`src/shared`)
- `PartCatalog`: 67 parts (14 CPUs, 11 boards, 9 RAM, 8 GPUs, 7 storage, 7 PSUs, 6 cases, 5 coolers), tiers 1–4, all fictional (GPU names are now Zephra Breeze/Gale/Tempest/Cyclone and Brightline Glow/Flare/Blaze/Nova). `get`, `all`, `byCategory`, `isUnlocked`, `displayName`.
- `Valuation` (pure): condition multipliers, `partValue`, `pcValue` (build bonus, case premium, noise, hidden-fault penalty), `benchmarkScore` (0–1000).
- `Compatibility` (pure): `canInstall`, `canRemove`, `canClosePanel`, `requiredWatts`, with a plain-English reason for every refusal.
- `Types`: part types and the client-safe `PartView`. New Config modules: `Catalog`, `Valuation`, `Build`, `Inventory`.
- `Net`: `GetInventory` (rate-limited) and `InventoryDelta`.

**Server**
- `InventoryService`: add / remove / get / list / reveal parts, inventory cap, saves on change, drops saved parts missing from the catalog. The true condition and faults never leave the server.
- `DebugHook`: `grantPart`, `removePart`, `revealPart`, `inventory`; `readStored` now reports the saved part count.
- `Tests/`: a unit-test runner and 53 tests (PartCatalog, Valuation, Compatibility).

**Client**
- `InventoryController`: loads the inventory after the save loads, applies deltas, validates incoming data. No inventory UI yet (that comes with the PC apps and shelves).

**Self-test (Studio MCP, real DataStores)**
- Unit tests: 53 run, 53 passed.
- `luau-lsp analyze` strict: 0 errors.
- Granted 3 parts (one listed Good but really Poor, with a fault). Client payload only had `uid, partId, condition, revealed`; the bad RAM showed "Good". Unknown part ids are refused.
- Reveal sent a delta showing the true condition; remove sent a removal delta; removing twice returns false.
- Stopped and replayed: inventory came back with the removed part gone, the reveal kept, and the hidden fault still on the server. Save showed 2 parts.
- `GetInventory` spam: 3 answered, the rest rejected.
- Test parts removed afterwards; your save is back to 0 parts and $150. Console clean apart from one deliberate debug warning.

**Owner playtest (2026-12-20):** passed. Unit tests run from the Server command bar: 53/53 pass. Sprint works on keyboard (controller and mobile not reported).

**How to playtest M2** (there's no inventory screen yet, so this uses the Server command bar during Play)
1. Play. In the Server command bar: `print(require(game.ServerScriptService.Server.Tests.RunUnitTest)())` → the Output should end with `[SUMMARY] 53 run, 53 passed, 0 failed`.
2. `local p = game.Players:GetPlayers()[1]; print(game.ServerScriptService.Server.DebugHook:Invoke("grantPart", p.UserId, "cpu_quorin_duet_d210", "Good"))` prints a part id.
3. Stop, Play again, then `print(#game.ServerScriptService.Server.DebugHook:Invoke("inventory", game.Players:GetPlayers()[1].UserId))` → 1 (the part survived the rejoin).
4. To clean up: `local h = game.ServerScriptService.Server.DebugHook; local id = game.Players:GetPlayers()[1].UserId; for _, r in h:Invoke("inventory", id) do h:Invoke("removePart", id, r.uid) end`.

## 2026-12-20 · Sprint, strict type check, cleanup
- **Sprint** (GDD §13.1): hold Left Shift; gamepad click left stick (toggle, ends when you stand still); mobile SPRINT toggle button above the jump button. Walk 16 / sprint 26 in `Config.Movement`, tweened speed, FOV 70 → 78. Unlimited, no stamina.
- New `Gameplay` InputContext (`SprintHold`, `SprintToggle`); `InputController.bindUiButton` for touch bindings.
- "Can sprint" flag: `MovementController.blockSprint(reason)` (client) and the `SprintBlocked` player attribute (server).
- **Shift Lock disabled**: `StarterPlayer.EnableMouseLockOption` set to false in Studio (the only change outside our folders, as requested).
- Deleted the Rojo `Hello` stub. Ran `luau-lsp analyze` in strict mode: fixed 12 type errors (Trove, Components, Loading/Toast controllers, DataService, server boot); now 0 errors.
- Slider values are rounded so saved settings don't carry float noise.

**Self-test:** Shift → speed 26 and FOV 78, release → 16 / 70. Server `SprintBlocked` stops a held sprint and it resumes when cleared. iPhone 17 Pro simulator: SPRINT button 56 px, centred 12 px above the jump button, no overlap; tap toggles on (orange, 26) and off. Rejoin with real DataStores (API access now on) kept cash and settings. No errors or warnings. Gamepad L3 could not be simulated by the test tools; please test with a controller.

**How to playtest sprint**
1. Play. Hold W + Left Shift: you speed up and the view widens slightly; release Shift to slow down. Shift should no longer toggle Shift Lock.
2. With a controller: click the left stick while moving to sprint; stop moving and it turns off.
3. Device Simulator → a phone → Play: a round SPRINT button sits above the jump button. Tap to toggle (it turns orange while on).
4. Server command bar during Play: `game.Players:GetPlayers()[1]:SetAttribute("SprintBlocked", true)` → sprint stops and won't start; set it to `nil` to allow it again.

## 2026-12-20 · M1 project skeleton and saving
**Server** (`src/server`)
- `init.server.luau` boots services in order: Data → Wallet → PlayerState → Settings → Plot → Debug.
- `Vendor/ProfileStore.luau`: ProfileStore by loleris, commit 9580f7c, unchanged except a header comment. Apache-2.0; license in `third_party/`.
- `Data/ProfileTemplate`, `Data/Migrations` (schema v1, migrations run on a copy).
- `Services/DataService`: session-locked profiles, autosave 30 s, save on leave, BindToClose (via ProfileStore), kick message if the save is opened elsewhere, temporary profile and warning if loading fails.
- `Services/WalletService`: the single cash writer, with ledger (max 200 entries) and lifetime earnings.
- `Services/PlayerStateService`: Cash / XP / Level / Rating attributes and the `GetInitialData` remote.
- `Services/SettingsService`: validated `UpdateSettings`.
- `Services/PlotService`: 6 plots, owner sign, spawn on own plot, `isOwner`.
- `Services/DebugService`: Studio-only `DebugHook` (addCash, spendCash, summary, saveNow, readStored).
- `Util/NetServer` (rate limit → validate → handle, rejection counters), `Util/RateLimiter`.

**Shared** (`src/shared`)
- `Config/*`, `Theme`, `SoundConfig`, `Types`, `Progression`, `Net`, `Util/{Signal,Trove,Guard,Format,TweenUtil}`.

**Client** (`src/client`)
- `init.client.luau` boot sequence; controllers: UI (per-group UIScale, touch minimum), Sound (Music/SFX groups, preload, music fade), Input (Input Action System contexts, menu stack with Back), ClientState, Loading, Toast, HUD, Settings; `UI/Components` (button, slider, label, panel).

**Studio** (only new, clearly named instances)
- `ReplicatedStorage.Assets.Templates.PlotBase` (72×72 pad, curb, path, owner sign, spawn point).
- `Workspace.Plots.Plot1–6` (two rows of three facing a central street).

**Self-test (Studio MCP playtest, 1 client)**
- Spawned on Plot1, HUD showed $150, level 1 (0/40 XP), rating 3.0; Plot1 `OwnerUserId` set.
- addCash 25 / spendCash 10 → $165 with 2 ledger entries; overspend refused; `saveNow` + `readStored` returned cash 165 (Studio mock store, as API access is off).
- 4 toasts sent: 3 shown, the 4th queued and shown after the first left.
- Settings: opens from the gear, UI scale +10% applied to the HUD, closed with Backspace, server stored `uiScale = 1.1`.
- Bad `UpdateSettings` calls (string, NaN, out of range, extra arg) all rejected; 10-call spam rate-limited.
- All sounds loaded; music playing. No script errors or warnings in the output.
- Fixed during testing: the settings button sat in the top-right corner, where Roblox's player list swallows clicks; it moved to a left menu rail. "✕" glyph missing in Builder Sans; changed to "X".

**How to playtest M1**
1. Make sure `start-rojo.bat` is running and the Rojo plugin is connected; then press Play in Studio.
2. Expect: a dark "PC FLIP TYCOON" loading screen with a tip, then a fade to your plot. HUD top-left shows $150, level 1, ★ 3.0; music starts.
3. Click the gear on the left edge: settings open with a dim background. Drag or use −/+ on each slider; music and SFX volume and UI size change instantly. Close with X, a click outside, or Backspace (gamepad B).
4. Persistence (needs Game Settings → Security → "Enable Studio Access to API Services" on): change a setting, stop, Play again; it should stick. In the command bar during Play (Server view): `game.ServerScriptService.Server.DebugHook:Invoke("addCash", game.Players:GetPlayers()[1].UserId, 100)` → the HUD counts up with a "+$100" float; stop and Play again → cash is still higher.
5. Two players: Test tab → Clients and Servers → 2 players. Each spawns on a different plot, and the signs show their names.
6. Output should show no red or yellow lines from our scripts.

## 2026-12-20 · M0 project setup and design docs
- Committed CLAUDE.md (project brief) and the two launcher scripts (`start-claude.bat`, `start-rojo.bat`).
- Inspected the Studio place: default Baseplate and SpawnLocation, Rojo stub scripts (`Server`, `Client`, `Shared.Hello`), nothing else.
- Added `docs/GDD.md` (systems, data schemas, UI screens, economy tables, unlock flow) and `docs/PLAN.md` (milestones M0–M12, open questions).
- No game code or Studio changes yet.

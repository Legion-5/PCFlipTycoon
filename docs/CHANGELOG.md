# Changelog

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

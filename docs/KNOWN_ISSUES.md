# Known issues

## Tooling
- **GitHub access from Claude Code sessions (one machine so far).** `git` is not on PATH; sessions use the copy bundled with GitHub Desktop (`%LOCALAPPDATA%\GitHubDesktop\app-<version>\resources\app\git\cmd\git.exe`). Fetch, pull and push over HTTPS fail with "could not read Username" because the session can't prompt for credentials. Workaround: the owner pulls and pushes from GitHub Desktop. A permanent fix is to install Git for Windows with Git Credential Manager, or to sign in with the GitHub CLI, so git can authenticate without a prompt.
- **Strict type check** uses `luau-lsp analyze` with a Rojo sourcemap (`sourcemap.json`, gitignored) and Roblox definitions, excluding `src/server/Vendor`. The `luau-lsp` binary isn't in `rokit.toml` yet; adding it there (ask first) would let both collaborators run the same check.
- **Unit tests run in Play only** (they live in ServerScriptService), from the Server command bar or the Studio MCP. Rojo must have synced before Play starts: a playtest copies the place as it is at that moment, so a file saved just before pressing Play may be missing from that run.
- **Studio MCP `execute_luau` on the Client** gets its own copy of required modules, so it can't read the live `InventoryController` state; tests check the remotes directly instead.
- **Studio MCP test tools:** simulated gamepad buttons (e.g. L3) don't register as gamepad input, so gamepad paths need a real controller. In the Device Simulator, simulated clicks land offset from the target; calibrate before clicking.

## Game / Studio settings
- **M5 template changes are in the place only:** the stool is now a Seat, `BuildAnchor` + Build prompt were added and `BuildCase` removed (bedroom template). Save the place (File → Save to Roblox).
- **Build mode placeholder parts:** simple shapes from `PartVisuals`; RAM sticks are partly hidden behind the GPU on small boards. Phase 5.3 brings detailed models.
- **Build mode untested on phone and controller** (tray and buttons are 44 px+ and gamepad-selectable, but not tried on a device).
- **Server command bar / MCP can't reach the playtest server while collaborators are in the live session** ("Another user is already debugging the Server DataModel"; MCP: "Target is not reachable"). Run debug commands when you're alone in the place, or restart the playtest after they leave.
- **No carry animation yet.** The box is welded in front of the character but the arms stay down. A carry animation has to be uploaded under the group (ASSETS.md).
- **No inventory screen yet.** Unboxed parts are in the inventory but only show in toasts and the pop effect until M5's build tray.
- **Junk PCs unbox as loose parts.** The tutorial (GDD 5.10) wants the junk PC to land on the bench as a build. M5 should decide whether opening a Large box places the machine straight onto the bench.
- **Box positions aren't saved.** On rejoin every unopened box is back at the door, and a box left opened (empty) is gone.
- **The bedroom template lives in the place, not in git.** `ReplicatedStorage.Assets.Templates.Bedroom` was built through the Studio MCP. Save/publish the place (File → Save to Roblox) so the other collaborator and live servers have it. If it's missing, plots stay empty and the output warns.
- **Marketplace feeds are per player and not saved.** A rejoin rolls a new feed. That's intended: listings are short-lived, and orders are saved.
- **Studio MCP clicks:** `user_mouse_input` x/y are GUI coordinates (without the 58 px top-bar inset that screenshots include), and clicking by `instance_path` can miss inside the PC desktop (a ScreenGui that ignores the inset). Work out points from `AbsolutePosition` instead.
- **Studio MCP screenshots don't draw AlwaysOnTop billboards** (prompt cards, unbox pop labels). To see them in a capture, switch `AlwaysOnTop` off temporarily on the client.
- **Phone layout of the PC is untested in a device emulator** (the narrow "one panel at a time" KerbSide layout was built but only desktop-sized windows were checked). Gamepad navigation inside the PC is untested with a real controller.
- **Studio API access** is now on, so saves persist in Studio playtests (your own test save is real data).
- **Shift Lock must stay off** (`StarterPlayer.EnableMouseLockOption = false`), or Left Shift will both sprint and toggle mouse lock.
- **Max players should be 6** (one plot each). It's a game setting (Game Settings → Places), not something our code controls. A 7th player gets no plot and a warning in the output.
- **Loading screen starts from StarterPlayerScripts**, not ReplicatedFirst (ReplicatedFirst isn't mapped in Rojo). The default Roblox loading screen shows briefly first.
- **Community sound IDs to check.** Several SoundConfig entries are community uploads (marked `source = "community"`). They loaded fine in testing, but please listen and swap any you don't like.
- **No inventory screen yet.** M2 adds the inventory data and sync only; players first see parts in M3 (PC apps) and M4 (boxes). Part icons are placeholders until the art pass.
- **Your save has Debug ledger entries** from the M1/M1.5 tests (cash is back at $150 and the inventory is empty). Harmless; they'll show in the Bank app's history.
- **Top-right corner is unusable for buttons** because Roblox's player list sits there and takes clicks. HUD menu buttons go in the left rail.

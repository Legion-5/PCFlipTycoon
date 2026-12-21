# Known issues

## Tooling
- **Asset Manager uploads can come back as Decals.** An ImageLabel can't load a Decal ID. Get the image ID with `InsertService:LoadAsset(decalId)` in the Studio command bar (the Decal's `Texture`), check it belongs to the group, and put that in IconConfig. The part icons came back as Images; the HUD icons as Decals.
- **GitHub access from Claude Code sessions (one machine so far).** `git` is not on PATH; sessions use the copy bundled with GitHub Desktop (`%LOCALAPPDATA%\GitHubDesktop\app-<version>\resources\app\git\cmd\git.exe`). Fetch, pull and push over HTTPS fail with "could not read Username" because the session can't prompt for credentials. Workaround: the owner pulls and pushes from GitHub Desktop. A permanent fix is to install Git for Windows with Git Credential Manager, or to sign in with the GitHub CLI, so git can authenticate without a prompt.
- **Strict type check** uses `luau-lsp analyze` with a Rojo sourcemap (`sourcemap.json`, gitignored) and Roblox definitions, excluding `src/server/Vendor`. The `luau-lsp` binary isn't in `rokit.toml` yet; adding it there (ask first) would let both collaborators run the same check.
- **Run tests in fresh Play** (Edit cached pre-M8 Config and reported six false failures) (they live in ServerScriptService), from the Server command bar or the Studio MCP. Rojo must have synced before Play starts: a playtest copies the place as it is at that moment, so a file saved just before pressing Play may be missing from that run.
- **Studio MCP `execute_luau` on the Client** gets its own copy of required modules, so it can't read the live `InventoryController` state; tests check the remotes directly instead.
- **Studio MCP test tools:** simulated gamepad buttons (e.g. L3) don't register as gamepad input, so gamepad paths need a real controller. In the Device Simulator, simulated clicks land offset from the target; calibrate before clicking.

## Game / Studio settings
- **M14 purchases are untested.** The pass IDs are in, but nobody has made a Studio test purchase yet. The group owner (Partner) owns every pass automatically, so Legion has to do it, and the owner's balance playtests need the passes switched off (docs/CHANGELOG.md). Effects were tested with the debug command only.
- **M12 performance** was measured in Studio on a Mac only (about 49 fps). Check a real phone and a full server of 6.
- **M12 phase 3 checks left:** nobody has listened to the seven new bench sounds yet. The pressed state for A on a controller is untested on a real one.
- **`Workspace.Rig` ships with the place.** The animation dummy stands about 120 studs from the plots. Move it out of Workspace before release; ask the partner first, the Graph Editor uses it.
- **Desktop clarity.** Full-screen CanvasGroup removed. Studio text looked sharp, but check the first seconds of opening on the affected device.
- **M8 device checks.** Skip worked on simulated Galaxy A16 in landscape. Test the full tutorial on touch and a physical controller. Studio classified simulated Button A as keyboard input.
- **Studio-only template changes** (saved to Roblox 2026-12-21). the stool is now a Seat, `BuildAnchor` + Build prompt were added and `BuildCase` removed (bedroom template). Git does not store this template.
- **M5 owner checks.** Desktop bench checked with starter parts. Check higher tiers, small-board clearance, and label readability. Steps use animated targets and previews. Individual moving hardware awaits the Blender update. The preview currently generates geometry, so match it to any imported replacements.
- **Prices are a December 2026 snapshot.** Many cheap parts, all cases and DDR2 are estimates (docs/PRICES.md). RAM is unusually expensive right now. Recheck before release.
- **M7 checks left:** haggling with a controller, a second player watching a pickup, and the buyer walking through boxes at the door (they pass through on purpose). KerbOS on phones was checked in the device simulator (735×413 and 780×360) for My Listings and Messages only.
- **Buyers are plain coloured avatars** with Roblox's default walk and no carry pose until the art and polish passes.
- **`UI/Apps/Placeholder.luau` is unused** since M7; delete it when the owner agrees.
- **Playtests use real saves.** Use the debug commands `backup` / `restore` (or `exportSave` / `importSave` across a rejoin) around tests that sell or give things.
- **Economy timings are simulated** (M13), not measured with real players. Garage and refurb costs in the GDD haven't been retuned for the new prices.
- **Built-in graphics rule and old saves:** a PC closed before 2026-12-20 with a CPU that now needs a card stays closed and still boots; the rule applies once it's opened.
- **M6 checks left:** the test monitor is untested on phone and controller; beeps, fan loop and shutdown sound need a listen; fans on another player's PC need a second player.
- **Strict type check not run on M5.4–M6 from the Mac:** `luau-lsp` isn't installed there.
- **Build mode untested on phone and controller** (tray and buttons are 44 px+ and gamepad-selectable, but not tried on a device).
- **Server command bar / MCP can't reach the playtest server while collaborators are in the live session** ("Another user is already debugging the Server DataModel"; MCP: "Target is not reachable"). Run debug commands when you're alone in the place, or restart the playtest after they leave.
- **M12 animation checks.** The small parcel was checked on a Galaxy A06 simulation. Check medium and large boxes, different avatar proportions and a second player's view. Server parameter replication was checked in solo Play.
- **Desk chair.** The desk freezes the player where they use the prompt and the graph animates typing. The chair is a decorative Part, so the player may be standing or facing away. Seating needs a separate chair interaction. The bench already uses a Seat.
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
- **Your save has Debug ledger entries** from the M1/M1.5 tests (cash is back at $150 and the inventory is empty). Harmless; they'll show in the Bank app's history.
- **Top-right corner is unusable for buttons** because Roblox's player list sits there and takes clicks. HUD menu buttons go in the left rail.

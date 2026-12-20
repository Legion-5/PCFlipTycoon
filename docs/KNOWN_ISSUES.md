# Known issues

## Tooling
- **GitHub access from Claude Code sessions (one machine so far).** `git` is not on PATH; sessions use the copy bundled with GitHub Desktop (`%LOCALAPPDATA%\GitHubDesktop\app-<version>\resources\app\git\cmd\git.exe`). Fetch, pull and push over HTTPS fail with "could not read Username" because the session can't prompt for credentials. Workaround: the owner pulls and pushes from GitHub Desktop. A permanent fix is to install Git for Windows with Git Credential Manager, or to sign in with the GitHub CLI, so git can authenticate without a prompt.
- **No strict type-check run yet.** M1 code was written for `--!strict` but hasn't been run through `luau-lsp analyze` (the run was not approved in the M1 session). Studio's Script Analysis panel shows strict-mode warnings for the synced scripts in the meantime.
- **`src/shared/Hello.luau` (Rojo stub) still exists.** It's unused; delete it (it was due to be removed in M1).

## Game / Studio settings
- **Saves don't persist in Studio until API access is on.** Game Settings → Security → "Enable Studio Access to API Services". Without it, ProfileStore uses a mock store and the output shows two expected lines: `DataStoreService: StudioAccessToApisNotAllowed…` and `[ProfileStore]: Roblox API services unavailable - data will not be saved`.
- **Max players should be 6** (one plot each). It's a game setting (Game Settings → Places), not something our code controls. A 7th player gets no plot and a warning in the output.
- **Loading screen starts from StarterPlayerScripts**, not ReplicatedFirst (ReplicatedFirst isn't mapped in Rojo). The default Roblox loading screen shows briefly first.
- **Community sound IDs to check.** Several SoundConfig entries are community uploads (marked `source = "community"`). They loaded fine in testing, but please listen and swap any you don't like.
- **Top-right corner is unusable for buttons** because Roblox's player list sits there and takes clicks. HUD menu buttons go in the left rail.

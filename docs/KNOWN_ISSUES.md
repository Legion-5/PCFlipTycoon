# Known issues

## Tooling
- **GitHub access from Claude Code sessions (one machine so far).** `git` is not on PATH; sessions use the copy bundled with GitHub Desktop (`%LOCALAPPDATA%\GitHubDesktop\app-<version>\resources\app\git\cmd\git.exe`). Fetch, pull and push over HTTPS fail with "could not read Username" because the session can't prompt for credentials. Workaround: the owner pulls and pushes from GitHub Desktop. A permanent fix is to install Git for Windows with Git Credential Manager, or to sign in with the GitHub CLI, so git can authenticate without a prompt.

## Game
- None yet (no game code).

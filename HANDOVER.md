# HANDOVER.md: PCFlipTycoon

This file is how the two of us pass the project back and forth. It's written for **Codex and Claude Code** to follow, on either person's computer.

- **Legion**: Windows and Legion-Mac, owns the GitHub repo (Legion-5/PCFlipTycoon).
- **Partner**: macOS.

The game itself lives in a Roblox group's Team Create place. The code lives in this repo and reaches Studio through Rojo. The project brief and rules are in `AGENTS.md` and `CLAUDE.md`; this file covers **setup and handover**.

---

## 1. Current status (rewrite this at every handover)

| Field | Value |
|---|---|
| Last updated | 2026-12-21 (Partner, mid-session) |
| Handed over by | Legion (Legion-Mac) |
| Handed to | Partner (macOS) |
| Currently working | Partner (macOS), 2026-12-21 |
| Rojo connected by | Partner (macOS), 2026-12-21 |
| Done and tested | M1–M4 and M5.1–5.2 owner tested. M5.3–M8 built. M8 and KerbSide updates passed 138/138 in fresh Play. Schema 2 repairs old Mint purchases. Desktop tutorial through pickup, rejoin, Jobs and mobile Skip checked. Review fixes (tutorial ending early, false WRONG labels) passed 139/139. |
| In progress | **M12 phase 2, player animations (paused mid-step, see "Phase 2 notes" below).** 6 animations generated and owned by the group; IDs in `src/shared/AnimationConfig.luau`. Next: build the Animation Graph in Studio from code, owner publishes it, then wire it in. Nothing animates in game yet. |
| Next step | High effort. **Read `CODEX_HANDOFF.md` first** (full state and steps for phase 2), then the "Phase 2 notes" below. |
| Open items | Decide whether KerbSide should always stock a junk PC (docs/CHANGELOG.md). Verify full touch and controller playthroughs and higher-tier fit. Third contributor can take the Blender update in docs/PLAN.md when available. |

---

## 2. Rules for Claude

- **Some steps only a human can do**: accepting invites, logging in through a browser, clicking in Roblox Studio's UI, passwords. For those, tell the human exactly what to click, step by step, and wait for them to say it's done. Never ask for or type a password.
- **Only one Rojo connection at a time.** Before starting Rojo, check "Rojo connected by" in section 1 and ask the human to confirm the other person isn't connected. Two Rojo connections in one Team Create place overwrite each other's scripts.
- **Always `git pull` before Rojo starts**, so old files never sync over newer code.
- **Keep `README.md` current.** Whenever something is finished (milestone, fix, requested feature), update its Progress row or add a line to Recently finished, in the same commit.
- **Push before you stop.** A handover isn't done until `git status` says the branch is up to date with `origin` and nothing is waiting to be pushed.
- Follow `CLAUDE.md` for everything about the game itself (milestones, ForgeGUI credit rules, Team Create rules).

---

## 3. First-time setup: macOS (Partner)

Run each check first and skip any step that's already done.

**3.1 Check the tools.** Run `claude --version`, `git --version`, `brew --version` and `gh --version`, and note which are missing.

**3.2 GitHub access (human).** The human accepts the invite to **Legion-5/PCFlipTycoon**, from their email or github.com/notifications.

**3.3 Git login on this Mac.** Test with `git ls-remote https://github.com/Legion-5/PCFlipTycoon.git`.
- If it fails: install the GitHub CLI (`brew install gh`; if Homebrew is missing, ask the human to install it from brew.sh). Then ask the human to run `gh auth login` **in a separate Terminal window**, because it's interactive. They choose GitHub.com → HTTPS → Login with a web browser. Then run `gh auth setup-git` and test again.
- Linking GitHub to a Claude account only helps Claude's cloud sessions. This local session needs git on the Mac to be logged in.

**3.4 Get the project.** If it isn't already cloned: `mkdir -p ~/RobloxGames && cd ~/RobloxGames && git clone https://github.com/Legion-5/PCFlipTycoon.git`. Work in `~/RobloxGames/PCFlipTycoon` from now on.

**3.5 Install Rojo through Rokit.**
- `curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash`
- Then use `export PATH="$HOME/.rokit/bin:$PATH"` in this session (new Terminal windows pick it up automatically).
- In the project folder run `rokit install`. If it asks to trust a tool interactively, ask the human to run it in Terminal and answer **yes**.
- Run `rojo plugin install`.
- Check with `rojo --version`. It should match the version in `rokit.toml`.

**3.6 Studio setup (human; give these steps exactly).**
1. Fully quit Roblox Studio (Cmd+Q) and reopen it, so the Rojo plugin loads. Open the **group's game** (not a new baseplate).
2. Open **Assistant Settings → MCP Servers**:
   - turn **on** "Enable Studio as MCP server"
   - turn **off** "Data access". Its hook errors in Claude Code and isn't needed.
   - open **Quick connect → Claude Code CLI**, click the **copy** button next to the command, and paste the command into this chat.
3. Run the pasted command in the project folder. It registers the Roblox Studio MCP server for this folder.
4. Tell the human to restart Claude Code in the project folder, because MCP servers load at startup. After the restart, `/mcp` should list **Roblox_Studio** as connected.

**3.7 Make Mac launchers.** Create these two files in the repo root, run `chmod +x` on both, and commit them:

`start-rojo.command`
```bash
#!/bin/bash
cd "$(dirname "$0")"
export PATH="$HOME/.rokit/bin:$PATH"
echo "Pulling latest changes..."
git pull --ff-only || { echo "git pull failed. Fix this before starting Rojo."; read -n 1; exit 1; }
rojo serve
```

`start-claude.command`
```bash
#!/bin/bash
cd "$(dirname "$0")"
export PATH="$HOME/.rokit/bin:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
claude --model opus --effort medium "Read CLAUDE.md and HANDOVER.md, then do 'Start of every session' in HANDOVER.md section 5."
```

If macOS blocks a double-click the first time, the human right-clicks the file → **Open** → **Open**.

**3.8 Done.** Go to section 5.

---

## 4. First-time setup: Windows (Legion; already done, kept for reference)

- Claude Code: `irm https://claude.ai/install.ps1 | iex` in PowerShell. Git for Windows from git-scm.com.
- Rokit: `Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression`, then in the project folder `rokit install` and `rojo plugin install`.
- Git login for Claude Code: `winget install GitHub.cli`, then in a new window `gh auth login` and `gh auth setup-git`. Until this is done, push from GitHub Desktop instead.
- Studio MCP: in Assistant Settings → MCP Servers, turn the server **on** and Data access **off**. Then run in the project folder: `claude mcp add --transport stdio Roblox_Studio -- "cmd.exe" "/c" "cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat"`
- Launchers: `start-rojo.bat` and `start-claude.bat` in the repo root. **Pull in GitHub Desktop before double-clicking start-rojo.**

---

## 5. Start of every session

1. **Check nobody else is working.** Read section 1. If "Currently working" or "Rojo connected by" names the other person, stop and ask the human to check with them first.
2. **Pull.** Run `git pull --ff-only`. On Mac, `start-rojo.command` already does this.
3. **Claim the session.** In section 1, set "Currently working" and "Rojo connected by" to this person and today's date. Commit with the message `handover: <name> starting session` and push, so the other person can see it.
4. **Studio and Rojo (human).** Open Studio with the group game. Start Rojo (the launcher, or `rojo serve` in the project folder), then in Studio: **Plugins → Rojo → Connect**.
5. **Catch up.** Read section 1, then `README.md` (progress board and recently finished), `docs/PLAN.md`, `docs/KNOWN_ISSUES.md` and the end of `docs/CHANGELOG.md`. Summarize for the human in 3–5 lines: where things stand and what's next.
6. **Model and effort.** Tell the human which effort level the next milestone needs (section 7). They switch with `/model opus` and `/effort medium` or `/effort high`.
7. Wait for the human's go-ahead, then work as `CLAUDE.md` says.

---

## 6. End of session / handing over

Do this when the human says they're stopping, or as soon as their usage is running low.

1. Finish the current step, or pause at a safe point. Never stop halfway through an edit that leaves the game broken. If you must, say so clearly in "In progress".
2. Update `README.md` (Progress table, Recently finished, Last updated), `docs/PLAN.md` (milestone status), `docs/CHANGELOG.md` and `docs/KNOWN_ISSUES.md`.
3. **Rewrite section 1:** date, who's handing over, who it goes to, set "Currently working" and "Rojo connected by" to **Nobody**, what's done and tested, what's half-done, the exact next step with its effort level, and any open items or notes.
4. Add one line to the log in section 8.
5. Commit with `handover: <name> → <other name>` and push. Confirm with `git status` that nothing is left to push.
6. Tell the human to: stop Rojo (Ctrl+C or close its window), save the place in Studio (**File → Save to Roblox**), and message the other person that it's their turn.

---

## 7. Model and effort guide

| Milestone type | Model and effort |
|---|---|
| Defines data or rules: part catalog, building and compatibility, testing/POST, offers and negotiation, balance simulation, saving changes | Opus, **high** |
| Mostly screens and objects on top of existing rules: in-game PC and marketplace, delivery, listings, progression and onboarding, garage, suppliers, art and audio pass, polish pass | Opus, **medium** |
| Small requests between milestones (a button, a sound swap, one bug) | Sonnet, medium |
| A bug that's survived two fix attempts | Opus, high |

---

## 8. Handover log

- 2026-12-20: Legion → Partner. M1, sprint and M2 done and tested. Next: M3 (effort medium).
- 2026-12-20: Partner → Legion. Mac setup done; M3 and M4 done and tested, plus custom prompt cards. Next: M5 (effort high).
- 2026-12-20: Partner → Legion. M5.3–5.4 built and Studio tested. Next is M6 (high effort).
- 2026-12-21: Legion (Legion-Mac) → Partner. M6–M8 and KerbSide fixes pushed, 138/138 tests passed. Studio saved. Next owner playtest, then M11 with approval (medium effort).
- 2026-12-21: Legion (Legion-Mac) → Partner. Reviewed M8, fixed the tutorial ending early and false WRONG labels, 139/139 tests passed. Next owner playtest, then M11 with approval (medium effort).

---

## Phase 2 notes (M12 player animations, 2026-12-21, for whoever continues: Claude Code or Codex)

**Done:** six group-owned animations (ids and lengths in `src/shared/AnimationConfig.luau`). Their KeyframeSequences are in Studio under `ServerStorage.RBX_ASSISTANT_ANIMGEN` (`PCFlip_*`; `Unused_Long_*` are rejected 8–10 s versions). Owner chose an **Animation Graph** (Roblox best practice) over plain clips.

**How Studio stores a graph** (read from a test graph the owner made in the Graph Editor, at `ServerStorage.RBX_ANIMSAVES.Rig.Graph`, rig `Workspace.Rig` from Avatar → Character → My Avatar):
- `AnimationGraphDefinition` with child `AnimationNodeDefinition`s (NodeType, NodeId, ordered input pins) and an `AnimationRigData` child.
- Wires: an `ObjectValue` child named after the input pin, `Value` = source node, attribute `InputId` (GUID).
- Node properties are attributes, e.g. clip `AnimationId`, `PlayMode` (EnumItem `Enum.AnimationNodePlayMode.*`), `TrimStart`, `TrimEnd`, `Speed`.
- **Parameters:** an attribute on the graph holding the default value (e.g. `Probe=false`, `Speed=1`) **plus** a `Folder` named `Parameter_<Name>` with attributes `AnimGraph_BindingName=<Name>`, `AnimGraph_ParameterType=Number|Boolean|…`, `RBX_IsParameterDefinition=true`, and a child `Folder` `node` (with a `Configuration` for editor layout).
- **Binding a node property to a parameter:** set the property attribute to the string `param::<Name>` (e.g. clip `Speed=param::Speed`).
- Editor layout lives in a `Configuration` child per node (`AnimGraph_Position`, `AnimGraph_Size`, `AnimGraph_ZIndex`).
- Default pins: OneShot `{Base, OneShot}`, Mask `{Pose}`, GraphOutput `{Pose}`; Select and Clip start empty (`AddInputPin`).

**Graph to build (named `PCFlipActions`, in the owner's test graph so it keeps the rig data):**
GraphOutput.Pose ← Mask (upper body only: UpperTorso, Head, arms and hands = 1, LowerTorso and legs = 0; `Weight=param::Layer`) ← OneShot (`Trigger=param::Fire`) with Base ← Select(`Selection=param::Hold`; inputs `Carry`, `Type` loops) and OneShot ← Select(`Selection=param::Shot`; inputs `OpenBox`, `Install`, `Remove`, `PowerOn`, PlayMode OnceAndHold). Parameters: Layer (Number, 0), Hold (String "Carry"), Shot (String "OpenBox"), Fire (Trigger). Unknowns to verify in the Graph Editor: the String/Trigger parameter type names, and how the Mask node's mask is stored (an ObjectValue child with joint-name weight attributes per the AnimationNodeType docs).

**Status 2026-12-21:** the graph's nodes and wires are built at `ServerStorage.RBX_ANIMSAVES.Rig.PCFlipActions` (owner's test graph backed up as `Graph_TestBackup`). Scripts **cannot** create parameter definitions (`RBX_IsParameterDefinition` needs CoreScript permission), so the owner adds the four parameters in the Graph Editor's parameter pane: Layer (Number), Hold (String), Shot (String), Fire (Trigger). Nodes already reference them as `param::<Name>`.

**Then:**
1. Owner opens the graph in the Graph Editor, checks it previews (set Layer 1, switch Hold, fire Shot), and publishes it under the group. Put the id in `AnimationConfig.GraphId`.
2. New client `AnimationController`: load the graph on the local character's Animator (re-load on respawn), play it, drive parameters with `SetParameter` (Automatic authority mode: client only). Hold=Carry while the player attribute `Carrying` is true; Hold=Type while the desk PC is open (`DesktopController.Opened`/close); shots on box open (DeliveryController), install/remove (BuildController), Power On (TestController). Fade `Layer` over `FadeSeconds`; keep Layer 1 while holding or during a shot.
3. Buyers (BuyerVisitController) can reuse the Carry clip later.
4. Fresh Play tests (`require(game.ServerScriptService.Server.Tests.RunUnitTest)()`), Device Simulator check, docs (CHANGELOG, ASSETS animation rows, KNOWN_ISSUES "No carry animation"), commit, push, owner playtest.

**Owner's test save:** the owner's real save is stored inside the test save. Before ending, in Play run the debug command `oldPlayer` (`game.ServerScriptService.Server.DebugHook:Invoke("oldPlayer", userId)`), stop Play, then save the place (File → Save to Roblox).

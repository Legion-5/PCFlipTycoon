# Codex handoff: M12 phase 2 (player animations)

> **Archived on 2026-12-21.** Section 5 is complete through the handoff for owner playtesting. PCFlipActions is published as 74279579930891. The $169 save has already been restored. Do not repeat the upload or the save command below. Follow HANDOVER.md section 1 and the playtest at the top of docs/CHANGELOG.md for current work.

Written 2026-12-21 by Claude Code (Partner's Mac session) so Codex can continue without the chat history. Read this whole file first, then `AGENTS.md` (project brief, rules), then `HANDOVER.md` sections 1, 2, 5 and 6 (session rules). The owner is the person running you; ask them before anything a rule says needs their OK.

---

## 1. Where the project stands

- Game name: **Build A PC Empire** (repo and code name stay PCFlipTycoon).
- Launch order (docs/PLAN.md): M5–M8 built (owner playtest of M8 steps 5–7 still open) → **M11 art and audio: done** except dashboard uploads → **M12 polish: in progress** → M14 monetisation → M13 balance. Garage/phone/suppliers are post-launch (docs/UPDATES.md).
- M12 is split into phases, one owner playtest each:
  1. Minimal UI and phone layout: **done and owner-approved** (HUD, bench, desk PC, Settings).
  2. **Player animations: in progress (this handoff).**
  3. Feel: tweens, sounds, particles on every action.
  4. Stability and performance: zero errors in a full playthrough, edge cases.
- Tests: 140/140 pass in fresh Play. Run them during Play from the Studio MCP on the **Server** datamodel:
  `return game:GetService("HttpService"):JSONEncode(require(game.ServerScriptService.Server.Tests.RunUnitTest)(nil, 240))`
- Everything is committed and pushed on `main`.

## 2. Environment on this Mac

- Repo: `/Users/kish/Desktop/RobloxGames/build_pc_empire/PCFlipTycoon`. Always `git pull --ff-only` first.
- Rojo: run `./start-rojo.command` in the repo (it pulls, then serves on port 34872). In Studio: Plugins → Rojo → Connect. If Rojo isn't running, Studio silently keeps old scripts: before testing, check a new string exists in the synced script's `Source` via the Studio MCP (Edit datamodel).
- Studio is open on the group place (placeId 138489670581383, group 967590139). Use the Roblox Studio MCP for inspection, playtests and screenshots, never to edit Rojo-managed scripts.
- Fresh Play after every code change (Studio caches old modules in Edit).
- Studio MCP quirks learned today:
  - `execute_luau` on the Client gets its own copy of modules; use it for inspection, not to call live controllers.
  - To open the bench or desk PC in Play: move the character near `Workspace.Plots.Plot1.Bedroom.Bench.BuildAnchor` or `...Desk.PromptAnchor` (offset +4 on Z worked for the desk) and call `prompt:InputHoldBegin(); task.wait(0.1); prompt:InputHoldEnd()` on the ProximityPrompt (`BuildPrompt`, `UsePC`) from a Client `execute_luau`. Simulated key presses didn't trigger prompts.
  - Mouse clicks via `user_mouse_input` with `instance_path` work on desktop size; with the Device Simulator on they land in the wrong place. Switch to a device only after opening the screen you want to see.
  - Device Simulator: record the start state, and restore with `StudioDeviceSimulatorService:StopSimulationAsync()` (Edit or Client datamodel). The owner closes the toolbar themselves.
  - Controller selection boxes in screenshots come from Studio's simulated input, not from the game.

## 3. Phase 2: what's done

**Six animations,** generated with Studio's `generate_animation` (free), published under the **group** (verified with `MarketplaceService:GetProductInfo`). IDs, lengths and the planned graph parameters are in `src/shared/AnimationConfig.luau`:

| Key | Asset | Length | Use |
|---|---|---|---|
| Carry | 99283408120330 | 3.2 s loop | holding a box (and later buyers carrying a PC) |
| Type | 92080689490507 | 1.6 s loop | seated typing while the desk PC is open |
| OpenBox | 82289912095562 | 2.0 s once | opening a box at the bench |
| Install | 81518571498266 | 1.5 s once | seated: reach in and push a part |
| Remove | 130933586804744 | 1.5 s once | seated: reach in and pull a part |
| PowerOn | 103096060840687 | 1.5 s once | seated: tap the power button |

Their KeyframeSequences are in Studio under `ServerStorage.RBX_ASSISTANT_ANIMGEN` (`PCFlip_*`). `Unused_Long_*` are rejected 8–10 s versions (also published to the group, unused). Lesson: `generate_animation` makes long, slow clips unless you pass `duration`. Short durations with long multi-step prompts fail with "Malformed Output"; keep prompts to one simple action.

**The owner chose an Animation Graph** (Roblox's current best practice) over playing clips directly. The graph's nodes and wires are built at:
`ServerStorage.RBX_ANIMSAVES.Rig.PCFlipActions` (the rig is `Workspace.Rig`, added via Avatar → Character → My Avatar). The owner's earlier test graph is backed up next to it as `Graph_TestBackup`.

Graph structure (all node properties are attributes; parameter links are the string `param::<Name>`):

```
GraphOutput.Pose ← UpperBody (MaskNode, Weight = param::Layer,
                     child ObjectValue "Mask" with attributes: UpperTorso, Head, LeftUpperArm,
                     LeftLowerArm, LeftHand, RightUpperArm, RightLowerArm, RightHand = 1;
                     LowerTorso, legs and feet = 0)
  └ Pose ← Action (OneShotNode, Trigger = param::Fire, Interruptible = true)
      ├ Base    ← HoldSelect (SelectNode, Selection = param::Hold; pins Carry, Type → Loop clips)
      └ OneShot ← ShotSelect (SelectNode, Selection = param::Shot; pins OpenBox, Install, Remove,
                                PowerOn → OnceAndHold clips)
```

Why a mask: the graph track sits on top of Roblox's default Animate script. Joints outside the mask (or the whole body at Layer 0) should show the default walk, idle and sit. **This is an assumption to verify:** that masked-out joints, and Layer 0, let the default animations show through.

## 4. How Studio stores a graph (learned by inspecting the owner's test graph)

- `AnimationGraphDefinition` → children `AnimationNodeDefinition` (NodeType, NodeId GUID, ordered input pins via `AddInputPin`), an `AnimationRigData`, and parameter folders.
- Wire: `ObjectValue` child named after the input pin, `Value` = source node, attribute `InputId` = GUID.
- Clip node attributes: `AnimationId`, `PlayMode` (EnumItem `Enum.AnimationNodePlayMode.*`), `Speed`, `TrimStart`, `TrimEnd`.
- Default pins: GraphOutput `{Pose}`, Mask `{Pose}`, OneShot `{Base, OneShot}`; Select and Clip start empty.
- **Parameters:** a graph attribute holding the default value, **plus** a `Folder` named `Parameter_<Name>` with attributes `AnimGraph_BindingName`, `AnimGraph_ParameterType` (`Number`, `Boolean`, …) and `RBX_IsParameterDefinition=true`. **Scripts cannot set `RBX_` attributes** (CoreScript permission), so parameters must be added in the Graph Editor by a human.
- Editor layout: a `Configuration` child per node (`AnimGraph_Position`, `AnimGraph_Size`, `AnimGraph_ZIndex`, `AnimGraph_DisplayName`).

## 5. What's left, in order

### Step A: the owner finishes the graph (human steps, in Studio, Play stopped)
Give the owner these steps and wait for them:
1. Click the Rig in the 3D view, open Avatar → Graph Editor, then Graph → open **PCFlipActions**.
2. In the parameter pane add: `Layer` (Number), `Hold` (String), `Shot` (String), `Fire` (Trigger). Exact names.
3. Preview: Layer 1, Hold `Carry` → holds a box; Hold `Type` → typing; Shot `OpenBox` + Fire → rips a box open.
4. Check the UpperBody node's mask shows arms and head on and legs off. If the mask is empty, the `Mask` ObjectValue format is wrong: fix it in the editor (mask picker → HumanoidRigDescription, tick the upper body) and inspect what the editor stores, so you can document it.
5. Publish the graph under the **group**, then paste the ID. Put it in `AnimationConfig.GraphId`.

If the preview doesn't respond, compare the graph with a fresh one made in the editor (see section 4) and fix the attribute names or values. Don't guess repeatedly: inspect what the editor writes.

### Step B: code (client only; `Workspace.AuthorityMode` is Automatic, so SetParameter from the owning client replicates)
New `src/client/Controllers/AnimationController.luau` (`--!strict`, Trove cleanup):
- On each character spawn: wait for `Humanoid` → `Animator`; `Instance.new("Animation")` with `AnimationConfig.GraphId`; `animator:LoadAnimation(animation)`; set `Priority = Enum.AnimationPriority.Action`; `Play()`; set Layer 0. If `GraphId` is empty, do nothing (no errors, no warnings).
- State: `hold: "Carry" | "Type" | nil`, plus an active-shot timer. Layer target = 1 if hold or a shot is active, else 0. Fade Layer over `AnimationConfig.FadeSeconds` with per-frame `SetParameter` only while fading (disconnect when done, no permanent per-frame loop). Start fading out `FadeSeconds` before a shot ends.
- `AnimationController.setHold(name: string?)` and `AnimationController.shot(name: string)` (sets `Shot`, then `Fire` true; Trigger parameters reset themselves).
- Hooks (call into AnimationController; keep it one-way to avoid require cycles):
  - Carry: player attribute `Carrying` (true/false), already used in `DeliveryController.luau`.
  - Type: `DesktopController.Opened` (line ~785) → hold Type; desktop close (`DesktopController.close`, line ~837) → hold nil.
  - OpenBox: `DeliveryController.luau` `animateOpen(box)` (line ~102/125) or where `TapeRip` plays (~219).
  - Install / Remove: `BuildController.luau`, where `PartSnap` (~826) and `PartRemove` (~986) play.
  - PowerOn: `TestController.luau` `powerOn()` (~251).
- Init in `src/client/init.client.luau` after the other controllers.
- Buyers (BuyerVisitController) can reuse Carry later. Leave it unless trivial.

### Step C: test
- Fresh Play, 140/140 tests, no errors or warnings in the output.
- Watch it: carry a box (`DebugHook:Invoke("giveBoxes", userId, 1)` then `arriveAll`, pick it up), open the desk PC (typing), open a box at the bench, install and remove a part (`givePc`, `buildAction`), and Power On (`powerOn`). Check that walking still uses the default legs while carrying, that the seated pose stays seated, and that nothing sticks after an action. Check another player sees it if possible (Studio Test → 2 players).
- Device Simulator quick look on a phone.

### Step D: docs, commit, push, owner playtest
- docs/CHANGELOG.md (new entry with playtest steps), docs/ASSETS.md (Animation and 3D rows: final IDs), docs/KNOWN_ISSUES.md (remove "No carry animation yet"; add anything new), README.md (M12 row and Recently finished), docs/PLAN.md (M12 phase 2 status).
- Commit and push; then stop for the owner's playtest (AGENTS.md "How to work").

## 6. Before the session ends (important)
- The owner's **real save** is stored inside their test save (debug `newPlayer` earlier). In Play, on the Server datamodel, run
  `game.ServerScriptService.Server.DebugHook:Invoke("oldPlayer", game.Players:GetPlayers()[1].UserId)`,
  then stop Play. Their real save ($169) comes back on the next join. Do this once, at the end.
- HANDOVER.md section 6: update README/PLAN/CHANGELOG/KNOWN_ISSUES, rewrite section 1, add a log line, commit `handover: <name> → <name>`, push, and confirm `git status` is clean.
- Tell the owner to stop Rojo, then **File → Save to Roblox** (the graph, the Studio-only changes and the generated animations' KeyframeSequences live in the place, not in git).

## 7. Other open items (not this phase)
- Owner uploads on the Creator Dashboard: game icon `concepts/forgegui/game_icon_hero_pc_punchier.png`, thumbnails `concepts/gflow/thumbnail_a.jpg` / `thumbnail_b.jpg` (folders are next to the repo, in `build_pc_empire/concepts`), rename the experience to Build A PC Empire.
- M8 owner walkthrough steps 5–7 (docs/CHANGELOG.md "Owner walkthrough").
- Decide whether KerbSide should always stock a junk PC.
- ForgeGUI: ~2,000 credits left on the Free plan (~2,000 per image). Always ask the owner before any paid generation. Style "PCFlipTycoon" v2 (id `099b0524-3a61-4367-9580-9211f0be0972`). ForgeGUI can't upload to the group: the owner uploads via Studio Asset Manager; Asset Manager may return **Decal** IDs, so resolve the Image ID with `InsertService:LoadAsset(decalId)` → the Decal's `Texture` before putting it in IconConfig.
- U7 idea (desk PC and OS upgrades with level) and the minimal style decision are in docs/GDD.md §12 and docs/UPDATES.md.

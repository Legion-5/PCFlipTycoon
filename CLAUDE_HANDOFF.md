# Build A PC Empire · Codex → Claude Code

**21 December 2026 · M12 phase 2 is built and awaiting the owner's playtest.** The game changes are in `61b9615` on `main`. The previous session closed in `4c6fe8a`. The older `CODEX_HANDOFF.md` is archived.

## Resume here

1. Read `CLAUDE.md` and `HANDOVER.md` sections 1, 2, 5 and 6. Use section 5 for the session checks. The repo on Partner's Mac is `/Users/kish/Desktop/RobloxGames/build_pc_empire/PCFlipTycoon`.
2. At the handoff check, Studio was in Edit on group place `138489670581383`. Rojo was still connected on Partner's Mac at port 34872. Check the current status before starting another connection. The owner still needs to confirm stopping Rojo and using **File → Save to Roblox**. The graph asset was published separately. The editable graph, rig and generated clip sources live in the place.
3. Ask for the owner's results from the [M12 phase 2 checklist](docs/CHANGELOG.md#2026-12-21--m12-phase-2-player-animations-partner-macos). If they have feedback, reproduce it in fresh Play and address it first. Wait for approval before starting M12 phase 3 (Opus, medium effort) on tweens, sounds and particles.

**The owner's real $169 save was restored.** Codex verified the balance and cleared backup flag, then stopped Play. Do not repeat `oldPlayer`. Studio uses real saves. Back up before any new test that changes player data and restore afterward.

## What to verify

- Check the carry grip with medium and large boxes, different avatar proportions and a second player watching. Server parameter replication passed in solo Studio. A second client was not tested.
- Typing follows the desktop opening and closing. The desk chair is a decorative Part, so players can stand or face away. The bench uses a real Seat. Discuss any chair replacement with the owner before changing existing instances.
- Fresh Play passed 140/140. Codex checked walking while carrying after respawn, unboxing, seated PSU removal and installation, Power On, pose release and a Galaxy A06 landscape carry preview. The simulator was reset to default. No temporary QA scripts remain.

## Implementation details worth keeping

- Group `967590139` owns `PCFlipActions` (`74279579930891`). See `src/shared/AnimationConfig.luau` and [the asset list](docs/ASSETS.md). No upload or generation is needed.
- The editable graph is `ServerStorage.RBX_ANIMSAVES.Rig.PCFlipActions`. Its mask points to `SharedMasks.PCFlipUpperBody` with nested joint weights. The original attribute-only mask produced an empty-mask error.
- `src/client/Controllers/AnimationController.luau` waits for default Animate startup because it clears earlier tracks on respawn. Keep the tiny idle track weight while fading Layer to zero. Stopping the track caused the server to receive OpenBox instead of the next selected action. The delivery controller cleans up the hand IK when the box leaves the carried state.
- Edit scripts in `src/` through Rojo. Verify sync in Edit and start fresh Play after changes. Run the existing suite on the **Server** data model.

```luau
return game:GetService("HttpService"):JSONEncode(require(game.ServerScriptService.Server.Tests.RunUnitTest)(nil, 240))
```

Other open work is tracked in [HANDOVER.md](HANDOVER.md), [PLAN.md](docs/PLAN.md) and [KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md). M8 walkthrough steps 5–7 and Creator Dashboard uploads remain open.

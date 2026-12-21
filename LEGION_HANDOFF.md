# Build A PC Empire · Partner → Legion

> **Archived 2026-12-21.** Legion finished this handoff: M12 was approved, and M13 and M14 followed. HANDOVER.md section 1 has the current state.

**21 December 2026 · M12 phase 2 is built and awaiting the owner's playtest.** The game changes are in `61b9615` on `main`. Partner stopped Rojo on the Mac, verified Studio had no unsaved changes and closed the Team Create place. Legion can take over. The older `CODEX_HANDOFF.md` is archived.

## Resume here

1. Read the project brief for your assistant (`AGENTS.md` for Codex or `CLAUDE.md` for Claude Code) and follow [HANDOVER.md](HANDOVER.md) section 5. Pull `main` with `git pull --ff-only` before starting Rojo, then claim the session as Legion.
2. Open group place `138489670581383` in Studio and connect one Rojo session. The editable graph, rig and generated clip sources live in the place. Verify `ReplicatedStorage.Shared.AnimationConfig` contains graph ID `74279579930891` before pressing Play.
3. Start with the [M12 phase 2 owner checklist](docs/CHANGELOG.md#2026-12-21--m12-phase-2-player-animations-partner-macos). Review any owner feedback and reproduce issues in fresh Play. Wait for owner approval before starting M12 phase 3 (medium effort) on tweens, sounds and particles.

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

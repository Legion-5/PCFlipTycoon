# PCFlipTycoon

A Roblox tycoon about buying used PC parts, building PCs and flipping them (early game: bedroom → garage → first supplier). Two people work on it, each with Claude Code; the code reaches Studio through Rojo.

**This README is the one-page progress board.** Update it every time something is finished (a milestone, a fix, a feature someone asked for), in the same commit as the work. Claude Code reads it at the start of every session (HANDOVER.md section 5) and updates it before every handover (section 6).

| File | What it's for |
|---|---|
| `README.md` (this file) | Where the project stands, at a glance |
| `HANDOVER.md` | Who's working, setup on Windows/macOS, start and end of session steps |
| `CLAUDE.md` | The project brief and rules for Claude |
| `docs/PLAN.md` | Milestones and the details of each |
| `docs/CHANGELOG.md` | What changed, how it was tested, and how to playtest it |
| `docs/KNOWN_ISSUES.md` | Known problems and workarounds |
| `docs/GDD.md` | Game design |
| `docs/ASSETS.md` | Art and audio still needed |

## Progress

> **Handed to Legion for M6.** M5 is built and tested in Studio. Owner playtest pending. See HANDOVER.md and docs/CHANGELOG.md.

Last updated: 2026-12-20 by Partner (macOS)

| # | Milestone | Status | Notes |
|---|---|---|---|
| M0 | Project setup and design docs | ✅ Done | GDD and plan approved |
| M1 | Skeleton and saving | ✅ Done | ProfileStore saves, HUD, settings, plots |
| M1.5 | Sprint | ✅ Done | Keyboard tested; controller untested |
| M2 | Part catalog and inventory | ✅ Done | 67 parts, valuation, compatibility rules |
| M3 | In-game PC and KerbSide marketplace | ✅ Done | Bedroom, KerbOS desktop, marketplace, Bank |
| M4 | Delivery and boxes | ✅ Done | Doorbell, carry, open at the bench, trash |
| M5 | Building and compatibility | 🧪 | Catalog models, guided installs and removals, optional cable management. 77/77 tests passed. |
| M6 | Testing / POST | ⬜ | |
| M7 | Listings, offers and negotiation | ⬜ | |
| M8 | Progression and onboarding | ⬜ | |
| M9 | Garage (Stage 2) | ⬜ | |
| M10 | Suppliers (Stage 3) | ⬜ | |
| M11 | Art and audio pass (ForgeGUI) | ⬜ | |
| M12 | Polish pass | ⬜ | |
| M13 | Balance simulation | ⬜ | |

Status: ⬜ not started · 🟨 in progress · ✅ done (owner playtest passed) · 🧪 built, waiting for the owner's playtest

## Recently finished

Newest first. One line each; details are in `docs/CHANGELOG.md`. Keep about the last 10.

- 2026-12-20 · M5.4 guided assembly and reverse removal, panel thumbscrews and optional +5% cable bonus
- 2026-12-20 · M5.3 catalog models at the bench. Independent Blender upgrade planned in docs/PLAN.md
- 2026-12-20 · M5.2 build mode: sit at the bench, install/remove parts, close panel, junk PCs onto the bench
- 2026-12-20 · M5.1 parody brand names (Toastwell, Threadbare, Restock Never, ...)
- 2026-12-20 · Custom interaction prompt cards (HUD style, stacked, tap to use)
- 2026-12-20 · Fix: cash "+$" float no longer stretches the cash display
- 2026-12-20 · Fix: "Put box down" hidden while the bench is busy (box couldn't be trashed)
- 2026-12-20 · Debug command `giveBoxes` for test parcels
- 2026-12-20 · M4 delivery and boxes
- 2026-12-20 · M3 in-game PC, KerbSide marketplace, Bank
- 2026-12-20 · macOS setup and Mac launchers (`start-rojo.command`, `start-claude.command`)

## How to update this file

When something is finished:
1. Change its row in **Progress** (status and a short note), or add a line at the top of **Recently finished**.
2. Set **Last updated** to today's date and your name.
3. Commit it together with the work.

## Getting started

Setup for each computer is in `HANDOVER.md` (section 3 for macOS, section 4 for Windows). To build the place from the files alone:

```bash
rojo build -o "PCFlipTycoon.rbxlx"
```

Day to day, open the group's place in Studio, run `rojo serve` (or the launcher), and connect with Plugins → Rojo → Connect. See [the Rojo documentation](https://rojo.space/docs).

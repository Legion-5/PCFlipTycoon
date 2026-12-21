# PCFlipTycoon: Build A PC Empire

The game is called **Build A PC Empire** (decided 2026-12-21); PCFlipTycoon stays as the repo and code name.

A Roblox tycoon about buying used PC parts, building PCs and flipping them (early game: bedroom → garage → first supplier). Two people work on it with Codex or Claude Code; the code reaches Studio through Rojo.

**This README is the one-page progress board.** Update it every time something is finished (a milestone, a fix, a feature someone asked for), in the same commit as the work. Claude Code reads it at the start of every session (HANDOVER.md section 5) and updates it before every handover (section 6).

| File | What it's for |
|---|---|
| `README.md` (this file) | Where the project stands, at a glance |
| `HANDOVER.md` | Who's working, setup on Windows/macOS, start and end of session steps |
| [LEGION_HANDOFF.md](LEGION_HANDOFF.md) | Legion's starting point for the M12 phase 2 owner playtest |
| `CODEX_HANDOFF.md` | M12 phase 2 implementation history and Studio notes |
| `AGENTS.md` and `CLAUDE.md` | Project briefs for Codex and Claude |
| `docs/PLAN.md` | Milestones and the details of each |
| `docs/CHANGELOG.md` | What changed, how it was tested, and how to playtest it |
| `docs/KNOWN_ISSUES.md` | Known problems and workarounds |
| `docs/GDD.md` | Game design |
| `docs/ASSETS.md` | Art and audio still needed |
| `docs/PRICES.md` | Where part prices come from, and the economy check |

## Progress

> **M14 (Store) is built and needs the three pass IDs** ([how to create them](docs/CHANGELOG.md)). M13 (balance) is ready for the owner playtest. M11: minimal style locked, part and HUD icons in game. M8 owner playtest steps 5–7 still open ([walkthrough](docs/CHANGELOG.md)).

Last updated: 2026-12-21 by Legion (Legion-Mac)

| # | Milestone | Status | Notes |
|---|---|---|---|
| M0 | Project setup and design docs | ✅ Done | GDD and plan approved |
| M1 | Skeleton and saving | ✅ Done | ProfileStore saves, HUD, settings, plots |
| M1.5 | Sprint | ✅ Done | Keyboard tested; controller untested |
| M2 | Part catalog and inventory | ✅ Done | 67 parts, valuation, compatibility rules |
| M3 | In-game PC and KerbSide marketplace | ✅ Done | Bedroom, KerbOS, 48 listings, 30-second refresh, Bank |
| M4 | Delivery and boxes | ✅ Done | Doorbell, carry, open at the bench, trash |
| M5 | Building and compatibility | 🧪 | Catalog models, guided installs and removals, optional cable management. 77/77 tests passed. |
| M6 | Testing / POST | 🧪 | Power On, test monitor, 4 symptoms, spinning fans, Diagnostics app. 100/100 tests passed. |
| M7 | Listings, offers and negotiation | 🧪 | Sale corner, price slider, 5 buyer types, haggling, scams, pickup walk, offline offers. 121/121 tests passed. |
| M8 | Progression and onboarding | 🧪 | 139/139 tests passed after review fixes |
| M9 | Garage (Stage 2) | ⬜ | |
| M10 | Suppliers (Stage 3) | ⬜ | |
| M11 | Art and audio pass (ForgeGUI) | 🟨 | Minimal style, part and HUD icons, sounds and branding done. Icon and thumbnails to upload on the Creator Dashboard |
| M12 | Polish pass | ✅ Done | HUD, animations, sounds and effects, stability |
| M13 | Balance simulation | 🧪 | Income grows with the tiers, faster levels, 148/148 tests passed |
| M14 | Store and game passes | 🟨 | Built, 151/151 tests passed. Needs the pass IDs and a test purchase |

Status: ⬜ not started · 🟨 in progress · ✅ done (owner playtest passed) · 🧪 built, waiting for the owner's playtest

## Recently finished

Newest first. One line each; details are in `docs/CHANGELOG.md`. Keep about the last 10.

- 2026-12-21 · M14: Store with 2x Cash, Express Delivery and VIP Seller; waiting for the pass IDs
- 2026-12-21 · M13: new tiers fill the shop, levels come faster, income keeps growing, simulator covers three hours and the passes
- 2026-12-21 · M12 phase 4: sound and prompt cards survive a respawn; leaks, junk requests, dying and leaving checked
- 2026-12-21 · M12 phase 3: bench step sounds, sliding panels, dust, sparks, HUD bumps. Studio passed 143/143
- 2026-12-21 · M12 phase 2 adds carry, typing, unboxing, install, removal and Power On. Studio passed 140/140.
- 2026-12-21 · M12 phase 1: bench and desk PC fit phones; tutorial hint never covers Done or window buttons
- 2026-12-21 · M12 phase 1: minimal HUD (one slim stats pill) and a phone-friendly tutorial hint
- 2026-12-21 · M11: named Build A PC Empire; game icon and 2 thumbnails ready
- 2026-12-21 · M11: owner approved all community sounds
- 2026-12-21 · M11: HUD icons (cash, rating, settings, sprint, close, tap, tutorial arrow, level-up)
- 2026-12-21 · M11: minimal art style, and ForgeGUI part icons for all 9 categories in KerbOS and on the bench
- 2026-12-21 · KerbSide reliability and compatibility warnings, 48 offers, two-packs and 30-second refresh. Studio passed 138/138.
- 2026-12-21 · M8 guided first sale, XP, objectives, offline summary and Jobs. Fixed hovering RAM.
- 2026-12-21 · Fix: a failed test names the faulty part, and that part stays marked
- 2026-12-21 · M7 selling: list PCs and parts, haggle in Messages, spot scammers, buyers pick things up
- 2026-12-21 · All 67 parts renamed after real naming patterns, with tags and brand colours
- 2026-12-20 · Real used prices for all 67 parts, finished PCs worth 30 % more, economy simulation and target test (docs/PRICES.md)
- 2026-12-20 · KerbSide always stocks a working tier 1 part in every category
- 2026-12-20 · Fix: new-player softlock. All categories open at level 1, levels unlock tiers, some CPUs have built-in graphics, feeds always hold a buildable starter PC
- 2026-12-20 · Fix: bench hotspots sat 58 px below their target (top bar height)
- 2026-12-20 · M6 testing: Power On, BIOS and benchmark on a test monitor, fault symptoms, Diagnostics app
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

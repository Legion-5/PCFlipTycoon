# PCFlipTycoon: Build Plan

Status legend: ⬜ not started · 🟨 in progress · ✅ done · ⏸ blocked

The design is in `docs/GDD.md`. Milestones follow the order in CLAUDE.md. After each milestone: self-playtest via Studio MCP, fix issues, update CHANGELOG / KNOWN_ISSUES / this file, commit and push, then **stop for the owner's playtest report**.

**Launch scope (decided 2026-12-20, partner request):** this file holds only the core game needed for launch: the full Stage 1 bedroom loop (buy → deliver → build → test → list → sell), progression and onboarding, art, polish, balance and monetisation. Everything that can ship later as a content update (phone, garage, suppliers, extra build depth and extra animations) lives in `docs/UPDATES.md`. Milestone numbers are kept so old references still work; the launch order is M5 → M6 → M7 → M8 → M11 → M12 → M14 → M13.

---

## Handoff (2026-12-20, Partner → Legion)
- **Done and tested:** M1, M1.5 (sprint), M2, M3 (in-game PC, KerbSide, Bank) and M4 (parcels and boxes), plus custom prompt cards. Owner playtests passed; details and test steps are in `docs/CHANGELOG.md`.
- M5.1–5.4 built. Studio checks passed, owner playtest pending. See CHANGELOG.md for the checklist.
- Legion takes **M6 · Testing / POST** (high effort). Begin with a complete, closed build. Keep fault data server-side. The art update below can proceed independently.
- **Before starting:** pull, read `CLAUDE.md`, the GDD and `docs/KNOWN_ISSUES.md`. Make sure the Studio place has `Assets.Templates.Bedroom` and `Assets.Boxes` (the Mac session built them in Studio and saved the place).

## M0 · Project setup and design docs — ✅
- ✅ CLAUDE.md committed (`e8c97d2`), launcher .bat files committed (`41b56b6`)
- ✅ Existing place inspected (empty Baseplate template plus Rojo stub scripts)
- ✅ `docs/GDD.md`, `docs/PLAN.md`, `docs/CHANGELOG.md`, `docs/KNOWN_ISSUES.md` drafted
- ✅ Owner answered the questions (see the end of this file) and approved the GDD and plan
- ⏸ Push to GitHub: this Claude Code session can't authenticate to GitHub (see KNOWN_ISSUES). The owner pushes for now.

## M1 · Project skeleton and saving — ✅ (owner playtest passed 2026-12-20; rejoin saving verified with real DataStores)
1. ✅ Folder layout: `src/server/{Services,Data,Util,Vendor}`, `src/client/{Controllers,UI}`, `src/shared/{Config,Util}`. Server and client entry scripts rewritten. Rojo `Hello` stub deleted.
2. ✅ Util: `Trove`, `Signal`, `Guard` (argument checks), `Format`, `TweenUtil`; server `RateLimiter` (token bucket).
3. ✅ `Net` + server `NetServer`: remotes created at runtime under `ReplicatedStorage.Remotes`; every handler goes rate limit → validator → handler, and rejections are counted.
4. ✅ `Config` (Economy, Save, Plots, Net, UI, Input, Progression, Audio), `Theme`, `SoundConfig` (Creator Store IDs with descriptions), `Types`, `Progression`.
5. ✅ `DataService` on vendored ProfileStore (Apache-2.0): session lock, schema v1, `Migrations` (run on a copy, never saves half-migrated data), autosave 30 s, save on leave, BindToClose (handled by ProfileStore), key `User_<UserId>`, temporary profile with a warning toast when loading fails.
6. ✅ `WalletService`: the only code that changes cash; ledger entries, lifetime earnings, `CashChanged` signal. (M2's `InventoryService` handles parts only.)
7. ✅ `PlotService`: 6 plots, claim on join, release on leave, `OwnerUserId` attribute, sign shows the owner, spawn on own plot, `isOwner` helper.
8. ✅ Client: loading screen (fades out once data is loaded and the character is on the plot), HUD (cash with count-up and floating +$/−$, level and XP bar, rating), left menu rail with settings, toast queue (3 visible), settings panel (music / SFX / UI scale, saved to the profile), Input Action System contexts (`Menu.Back` = Backspace / gamepad B), music and UI sounds.
9. ✅ Studio: `ReplicatedStorage.Assets.Templates.PlotBase` and `Workspace.Plots.Plot1–6`.
10. ✅ Studio-only `DebugService` (`DebugHook` BindableFunction) for MCP tests.

**Done when:** join → loading screen → spawn on own plot, HUD shows $150. Cash change via a test command persists across rejoin. Two clients get two plots. Leaving and `BindToClose` save without errors.
**Self-test results:** see CHANGELOG.

## M1.5 · Sprint (owner request before M2) — ✅ built and self-tested
`Config.Movement`, `Gameplay` input context (`SprintHold` LeftShift, `SprintToggle` ButtonL3 + touch button), `MovementController` (speed/FOV tweens, `blockSprint`, server `SprintBlocked` attribute), mobile SPRINT button above the jump button, Shift Lock disabled in StarterPlayer. Strict `luau-lsp` check now runs clean on `src/` (Vendor excluded).

## M2 · Part catalog and inventory — ✅ (owner playtest passed 2026-12-20: 53/53 unit tests in the Server command bar)
1. ✅ `PartCatalog` with 67 Stage 1–3 parts (8 categories, tiers 1–4, fictional brands per GDD §6.2, sockets AX1 / BR2 / CR3). Unlock levels come from `Config.Catalog`.
2. ✅ `Types`: Category, Rarity, FormFactor, RamType, Fault, PartDef, PartInstance (+ `revealed`, `acquiredAt`), client-safe `PartView`.
3. ✅ `Valuation` (pure): condition multipliers, part value, PC value (build bonus, case premium, market noise, hidden-fault penalty), RAM perf cap, benchmark score. Tunables in `Config.Valuation`.
4. ✅ `Compatibility` (pure): `canInstall` / `canRemove` / `canClosePanel` / `requiredWatts` with reason text for every GDD §5.4 rule. Headroom in `Config.Build`.
5. ✅ `InventoryService` (add, remove, get, list, reveal, `Changed`; `MaxItems` cap; drops saved parts missing from the catalog) + remotes `GetInventory` / `InventoryDelta` (PartViews only) + client `InventoryController`.
6. ✅ Unit tests in `src/server/Tests` (53 cases across PartCatalog, Valuation, Compatibility), run in Play via the Studio MCP.
7. ✅ DebugHook commands `grantPart`, `removePart`, `revealPart`, `inventory`.

**Done when:** tests pass; inventory survives rejoin; a debug command grants parts. **All three verified** (see CHANGELOG).

## M3 · In-game PC and marketplace — ✅ (owner playtest passed 2026-12-20)
1. Studio: bedroom template (walls, door, bed, desk, old desktop, monitor, bench with open case, trash can) per the GDD palette, under `Assets.Templates.Bedroom`.
2. `PCController`: "Use PC" prompt, camera tween to monitor, exit with back/B/escape. Calls `MovementController.blockSprint("PC")` while open (also M4 carrying, M5 build mode).
3. Retro desktop: boot screen and sound, taskbar, clock, draggable windows (mouse, touch, gamepad focus).
4. `MarketService` + Marketplace app: feed of 24, category filter, sort, listing detail, buy confirm, refresh timer, good-deal takeover, misleading conditions, fault rolls.
5. Bank app (balance, ledger, sparkline). Shells for My Listings and Messages.

**Done when:** a player can open the PC, browse, filter, sort and buy; cash drops server-side; another client cannot buy from someone else's PC.
**Result:** all five steps built. Each player has their own feed, and buying requires standing at your own desk, so nobody can buy through another plot's PC. Purchases are saved as `Order`s; M4 turns them into boxes. Details and test steps in CHANGELOG.

## M4 · Delivery and boxes — ✅ (owner playtest passed 2026-12-20, after two fixes: bench prompt conflict, cash float width)
Orders and timers, doorbell, box spawn at the door (3 sizes), pick-up with carry pose, open at the bench (tape rip, flaps, pop), trash for $2. Pending orders survive rejoin (box spawns on return).
**Result:** all built (see CHANGELOG). Not yet: a real carry animation (arms stay at the sides; needs an uploaded animation, listed in ASSETS.md) and an inventory screen (M5's part tray shows unboxed parts).

## M5 · Building and compatibility — 🧪 built, owner playtest pending
Build mode camera, part tray, slot highlights, install with snap tween and sound, red/green reasons, step order, remove parts, close panel. Build state saved.

**Phases (approved 2026-12-20):**
- ✅ **5.1 Brands:** parody names swapped (see GDD 6.2).
- ✅ **5.2 Build core:** Build prompt (B / L1) seats you on the bench stool; camera, step checklist, parts tray, green/red slots with reasons, install / remove / close panel, server-checked and saved; junk PCs unbox onto an empty bench. Placeholder part shapes (`PartVisuals`).
- 🧪 **5.3 Real-looking parts:** detailed models per category and tier under `Assets.Parts`, brand variation from data; `PartVisuals.build` switches to them.
- 🧪 **5.4 Multi-step installs:** lever / paste / screws / cables per part, removal in reverse, optional cable tidying (+5 %).

**Detailed, hands-on building with real-looking parts** (added 2026-12-20, partner request):
- **Every part looks like the real thing**, not a box: built from Parts and unions under `ReplicatedStorage.Assets.Parts` (one model per `modelName`, with named attachments for its slot). Motherboard with sockets, RAM slots, PCIe slot, SATA ports and VRM heatsinks; CPU with pin grid and heat spreader; tower and stock coolers with fins and fans; RAM sticks with chips and a notch; GPUs with shrouds, fans and a backplate; HDDs and SSDs; PSUs with fan grille and cable bundle; cases with a glass or steel side panel, drive cages and fans.
- **Each part is unique:** colours, labels (SurfaceGui text with the brand and model), fan count, heatsink shape and size vary by brand and tier, so a tier-4 GPU looks clearly better than a tier-1 one. Tier and brand variations come from data in `PartCatalog`, not separate code.
- **Installs at launch** follow the guided steps in GDD §5.4. A future quick-build option is tracked in U4.
- **Mobile and controller friendly:** every slot is a big highlighted hotspot (≥ 44 px) and the checklist shows what's next; gamepad cycles hotspots with the D-pad.
- Effort: Opus **high** (rules plus a lot of geometry). No ForgeGUI 3D models unless the owner approves specific ones; Parts and unions only.

**Brand names: satirical parodies of real companies** (added 2026-12-20, partner request). Rename the brands in `PartCatalog` and GDD 6.2 to funny parodies that players recognise, while staying clearly fictional as CLAUDE.md requires. Rules, to keep clear of Roblox IP takedowns and trademark trouble:
- Never the real name, a one-letter change, or a sound-alike close enough to be mistaken for it (no "Intell", "Nvidea", "AMB").
- No real logos, exact trademark colours, slogans or real model numbers. (Updated 2026-12-20: colours may hint at the real company, and models follow real naming patterns. See CLAUDE.md and GDD 6.2.)
- The joke can play on the company's reputation instead (e.g. a CPU brand famous for running hot, a GPU brand that's always out of stock, a PSU brand that's suspiciously cheap).
- Propose the full list to both owners for approval before it goes in; the change is a data-only edit (brand strings in `PartCatalog` and the names in GDD 6.2), done at the start of M5.

## Blender model update

**Third contributor · when available · independent of milestones.** Keep the generated parts playable throughout. Start with one complete starter PC for a fit check before making the full range. Use fictional branding, readable silhouettes at bench distance, consistent scale and material detail that holds up close on mobile.

1. **Cover every PartCatalog entry.** Prioritize cases (removable side panels, rails, drive cages and fans), motherboards (socket lever, RAM clips, PCIe and SATA), CPUs (pin 1, spreader and bundled cooler variants), separate coolers, RAM, GPUs, HDDs, SSDs and PSUs. Reuse base meshes where appropriate and vary shrouds, finishes, labels and fans by tier and brand.
2. **Assembly details** include plugs, cable bundles and ties, thumbscrews, brackets, thermal paste and screwdriver. Keep fans, clips, levers and panels separate with pivots at their axes.
3. **Next visible props** include the KerbOS desktop tower, monitor, keyboard, mouse, workbench, stool and delivery boxes with hinged flaps. Match the current seat, prompts, screen, box grips and CaseMount. Later, review garage shelving, cart and test bench when those designs exist.

**Import checklist**
- Supply editable .blend sources, one named FBX per drop-in model, UVs and portable texture files with relative paths. Apply transforms, check normals and avoid Blender-only shaders. Use shared textures and simple collision geometry.
- For each part, use the exact PartCatalog.modelName (`Category_T<tier>_<id>`). Match BuildLayout dimensions in studs and the installed model's -X facing. Include a scale reference and a manifest mapping catalog ID to export and texture files.
- Test in a staging folder first. In Studio set PrimaryPart and pivot to match Mount, retain the Nameplate and direct SidePanel part where applicable. Verify clips, cable ties, fan clearance, panel movement and slot alignment on small and large boards. Check mobile performance with six populated benches.
- After review, put approved group-owned models under ReplicatedStorage.Assets.Parts using the exact keys. Check both the assembly preview and final installed model. Record IDs and remaining work in ASSETS.md. Keep fallback generation for missing keys.

## M6 · Testing / POST — 🧪 built, owner playtest pending
Power On sequence (beep, fans, BIOS screen, benchmark counter), fault symptoms (NoBoot, Artifacting, RandomShutdown), Diagnostics app hints, part-swap diagnosis.
- `PostTest` (pure rules: hidden faults → symptom), `TestService` (server decides the result and when it ends), `TestController` (test monitor), `PoweredPcController` (fans, glow and sound for everyone nearby), `UI/Apps/Diagnostics`, numbers in `Config.Testing`.
- For M7: `build.lastTestOutcome` / `lastTestScore` are saved on the build and cleared when a part changes. nil means untested. For M8: grant XP from `TestService.Finished` (guard against repeat tests of the same PC).

## M7 · Listings, offers and negotiation — 🧪 built, owner playtest pending
- `Selling` (pure rules), `ListingService`, `BuyerService`, `SellingController`, `BuyerVisitController`, apps My Listings and Messages, numbers in `Config.Offers`, texts in `Config.Buyers`.
- For M8: grant XP from `ListingService.Listed` and `BuyerService.Sold`; a "While you were away" window can replace the toast in `BuyerService.catchUp`.

My Listings with the asking-price slider and market tick, listing slots and expiry, offer timers by price ratio, five buyer types with hidden patience, Accept / Counter / Decline, scammer lesson, NPC pickup walk, cash popup, rating update, offline offers with caps.

## M7.5 · Phone — 📋 PROPOSED, waiting for the owner's OK
Owner request 2026-12-21. Replaces U1 in `docs/UPDATES.md`; story messages (Aunt Rosa, suppliers) still come with U2 and U3.

**Opening it:** B on keyboard, D-pad Up on gamepad, a phone button on the left rail (all devices). One `Phone` action in `Config.Input`, like sprint. The same key, or Back, closes it.
- **Key clash:** the bench's Build prompt uses B today. It moves to **R** (gamepad stays L1).

**How it behaves:** a modern handset (HUD style) slides up at the bottom right; on phones it fills the height. You can walk around with it open. It also opens in build mode, so you can answer a buyer mid-build. It stays shut at the desk PC, while carrying a box and during a repair minigame.

**Home screen:** clock, cash, app icons with badges, and:

| App | What it does |
|---|---|
| Messages | Buyer chats, same as on the desk PC |
| Offers | Open offers as cards, best first: Accept, Ask for more, Decline |
| My Listings | What's for sale: price, take down, relist, sell something |
| Bank | Balance and recent transactions |
| Notifications | The last 20: deliveries, offers, listings that ended, reviews, scams. Tap one to open the right app |
| KerbSide | Greyed out: "Level 7". See the shopping upgrade |

A banner slides in and the phone buzzes when something arrives while it's closed. This replaces most toasts.

**Rules:** selling and answering offers now work anywhere on your own plot. Buying still needs the desk PC. The server checks both.

**Build order:** 1) input, handset and home screen; 2) shared logic, so the phone and desk apps can't drift apart, then Offers, Messages, My Listings; 3) Bank, Notifications (`PhoneService`, saved, capped at 20) and banners; 4) phone sizes, controller, playtest.

**Later: shopping app upgrade.** "KerbSide Mobile" unlocks at **level 7**, between tier 3 (L6) and tier 4 (L9), where no reward exists yet. Same feed and prices as the desk PC, so it saves walking and isn't a second shop.

## M7.6 · Repair — 📋 PROPOSED, waiting for the owner's OK
Owner request 2026-12-21: gives a reason to buy Poor and Broken parts.

**Tools**, bought once in a new Tools tab on KerbSide:
- **Part tester, $15.** Hold a loose part to it for 3 s: shows its fault and what's wrong. Works before you build with it.
- **Soldering station, $35.** Sits on the desk. Needs the tester's result (or a failed Power On) first, so you know what to fix.

After both, $100 of the starting $150 is left, and the dearest guaranteed starter PC costs $98. So they can't softlock anyone.

**Repairs**, one minigame per kind of damage, 15–20 s each:

| Repair | Parts | Minigame | Supplies |
|---|---|---|---|
| Replace capacitors | PSU, motherboard | Pull the bulging ones, put new ones in the right way round | Capacitors, $2 |
| Reflow joints | RAM, graphics card, CPU | Hold the iron on each joint and let go in the green zone | Solder, $1 |
| Swap a fan | Cooler, CPU with a stock cooler, graphics card | Undo the screws, drop in the new fan, plug it in | Fan, $3 |

- **Result:** a good job removes the fault and raises condition one step, a perfect one two steps. The most a Stage 1 repair reaches is **Good**.
- **Failing** costs the supplies, never the part.
- A repaired part shows "Repaired" and counts as tested, so it sells without a rating risk.
- Cases and drives can't be repaired in Stage 1.
- **Scrap** any part for about 10 % of its value; Broken ones also give one spare supply.
- The station shows the part's value now and after the repair, so players see what's worth fixing. Boards, graphics cards and coolers are; a $3 RAM stick isn't.

**Economy.** Measured today at level 1: a feed has 0.5 Broken and 2.5 Poor repairable parts, worth +$9.50 and +$4 when brought to Fair. That's too few to live on. So:
- Broken goes from 5 % to about 15 % of single parts (about 2 per feed), Poor from 16 % to about 20 %.
- Target: repairing pays about as well per minute as building ($29 per PC in about 5 min), and best when the repaired part goes into a PC you sell.
- `EconomySim` gets a repairer who buys Poor and Broken parts. `Economy_Test` checks that this earns between 80 % and 130 % of the builder's profit, and that the first sale and garage targets still hold.
- `StarterPc_Test` must still pass, plus a new case: after buying both tools, a starter PC is still affordable.

**Stage 2 refurb station** stays the upgrade: reaches Mint, cleans cases and drives, thermal paste, and repairs in half the time. The GDD's $200 part-tester bench becomes a "test a whole shelf at once" machine, because the hand tester now does single parts.

**Build order:** 1) rules, tools, supplies and tests; 2) tester; 3) station and the three minigames (mouse, touch, controller); 4) scrap, economy tuning, playtest.

## M8 · Progression and onboarding — ⬜
XP, levels, tier unlocks, rating stars, the 7-step skippable tutorial with beams and highlights, objective tracker, "While you were away" window, neighbour side job (softlock guard).
At launch, levels unlock part tiers only (every category is open from level 1; tell the player at L3, L6 and L9 what's new). Story unlocks (garage, supplier) come with their updates; the objective tracker's last goal can tease "More coming soon".

_M8.5 Phone, M9 Garage and M10 Suppliers moved to `docs/UPDATES.md` (U1–U3)._

## M11 · Art and audio pass (ForgeGUI) — ⬜
Added to CLAUDE.md on 2026-12-20. Work from `docs/ASSETS.md` only. Order of preference per asset: our ForgeGUI library → free Creator Store → ForgeGUI public library → new generation. Lock one style with a single test asset and get the owner's OK first. Before every paid call, tell the owner what, how many and the estimated credits, and wait. Batch generations (sprite sheets / icon sets). Upload under the group; record IDs in ASSETS.md and Config (SoundConfig, an IconConfig), never in scripts. No 3D models unless the owner approves a specific one.

## M12 · Polish pass — ⬜
Tween everything, hover and press states, particles, sounds for every action, mobile and controller pass (44 px targets, PreferredInput glyphs), performance pass (no per-frame loops where events work, Trove cleanup audit), zero errors or warnings in a full playthrough, edge cases (leave mid-action, shutdown, missing data).

**Player animations** (added 2026-12-20, partner request). Animate the player character for every hands-on action, so the loop feels physical:
- Using the PC: sit on the desk chair and type while the desktop is open; stand up on exit.
- Carrying a box (M4): two-handed carry pose, slower walk; set the box down at the bench.
- Opening a box: tear-open motion at the bench.
- Building (M5): reach and push for installing a part, pull for removing one.
- Power On (M6): press the power button.
Extra reactions (celebrations, head-scratch, cash and level-up moments, screwdriver work) are update U5 in `docs/UPDATES.md`.
Use the R15 Animator with animation assets listed in `docs/ASSETS.md` (free Creator Store or uploaded under the group; IDs in an `AnimationConfig`, never in scripts). Roblox's `generate_animation` tool in Studio can make placeholders. Follow current Roblox best practice (Animation Graphs, the Avatar Joint Upgrade) and check it before starting. Earlier milestones may add simple versions (e.g. the M4 carry pose); this pass makes them consistent and polished.

## M13 · Balance simulation — ⬜
Started early: `Tests/EconomySim` covers the bedroom (Stage 1) with the real selling rules and GDD numbers for XP. Still to do: switch it to the real M8 code, add the garage, suppliers and passes. Check that $3,000 revenue by 60–90 min still works at the new prices.
`tools/` or a server-only test module that simulates a typical player using the real `Config` and `Valuation` and prints a timeline. Tune Config until: first purchase < 60 s, first sale ≈ 5 min, a satisfying level curve through the Stage 1 content, no softlock. (Garage 25–35 min and supplier 60–90 min targets apply when U2 and U3 ship.) Also simulate a player who owns the M14 passes (2x Cash, Express Delivery, extra slots) and check that free players are not left far behind.

## M14 · Monetisation (game passes and developer products) — ⬜
Added 2026-12-20 (partner request, confirmed by Legion; replaces the earlier "no monetisation in Stages 1–3" decision, see Questions answer 7). Prices are in Robux:

| Item | Type | Price | Effect |
|---|---|---|---|
| 2x Cash | Game pass | 149 | Doubles all sale income (applied in `WalletService`, not to refunds or debug grants) |
| Express Delivery | Game pass | 49 | Deliveries arrive 50 % faster (stacks with the garage delivery upgrade once U2 ships) |
| VIP Seller | Game pass | 199 | +10 % on NPC offer prices and a gold name tag |
| Extra Listing Slot | Developer product (repeatable) | 15 each | +1 saved listing slot per purchase, capped at 10 bought slots |

1. **Humans:** create the three passes and the developer product in the Creator Dashboard (the game is group-owned, so Robux go to the group), then give Claude the IDs.
2. `Config.Monetisation`: pass and product IDs, prices for display, effect values, the slot cap. No IDs in scripts.
3. `GamePassService` (server): checks ownership on join (`UserOwnsGamePassAsync`, cached, pcall with retry) and on `PromptGamePassPurchaseFinished`; exposes `has(player, passKey)` and player attributes for the client.
4. `ProcessReceipt` handler for Extra Listing Slot: grants exactly once per receipt (purchase ids stored in the profile), saves before returning `PurchaseGranted`, and refuses past the cap.
5. Hook effects into `WalletService` (2x), the delivery timer (Express), BuyerService offers (VIP), and listing slots.
6. Client: a Store button on the HUD left rail opens a store panel (Theme style) with prompts through `MarketplaceService`; owned passes show "Owned".
7. Policy: no pay-to-skip of the tutorial, no random paid items (no PolicyService odds needed). Test purchases in Studio (they're free there).
8. Save schema: `purchases` (receipt ids) and `boughtListingSlots`, via a migration.

**Done when:** each pass can be bought in a Studio test and takes effect immediately and after rejoin; a slot purchase is granted once even if the receipt is retried; free players see no ads or nags beyond the Store button.

---

## Questions for the owner — answered 2026-12-20

**Answers:** (1) Yes, vendor ProfileStore at `src/server/Vendor/ProfileStore.luau`. (2) Use the Input Action System; CLAUDE.md updated; the owner enabled `Workspace.PlayerScriptsUseInputActionSystem`. (3) Classic `Sound` for now. (4) Pick free Creator Store sounds and list every ID in SoundConfig with a description. (5) Names are fine for now. (6) Studio edits are OK, but only inside our own clearly named folders, never touching anything outside them. (7) No monetisation in Stages 1–3; keep the design open for a few game passes later (e.g. 2x cash, faster delivery), not built. **Changed 2026-12-20 by the partner:** monetisation is now planned as M14 (game passes and a developer product, prices in the M14 section). Legion confirmed on 2026-12-20.

Correction: ProfileStore's license is **Apache-2.0**, not MIT as written in Q1 below. The license text is in `third_party/ProfileStore.LICENSE`.

1. **Saving library.** CLAUDE.md asks for ProfileStore or an equivalent. My recommendation: vendor ProfileStore (open source) as a ModuleScript file under `src/server/Vendor/ProfileStore.luau`, so it's managed by Rojo with no new mapping. Alternative: write our own session-lock wrapper. OK to vendor ProfileStore?
2. **Input.** CLAUDE.md says ContextActionService. Roblox's current guidance is that ContextActionService is being sunset in favour of the **Input Action System** (InputContext / InputAction), which handles keyboard, gamepad and touch in one binding. My recommendation: use the Input Action System. That needs one Studio setting only you can flip (`Workspace.PlayerScriptsUseInputActionSystem = Enabled`). Switch, or keep ContextActionService as written?
3. **Audio.** Roblox now recommends the new Audio API (AudioPlayer, Wire, AudioEmitter); the classic `Sound` object still works and is not deprecated. My recommendation: keep classic `Sound` for this early game (simpler, fits the SoundConfig ID list), revisit later. OK?
4. **Sound IDs.** I can't upload audio. Should I pick free-to-use sounds from the Roblox Creator Store (I'll list them in SoundConfig for you to check), or will you or your collaborator upload your own?
5. **Fictional names.** Marketplace **KerbSide**; brands Quorin, Halvex, Ostrava, Brackline, Dynamo, Kettra, Zephra, Brightline, Stackr, Voltic, Tower Works, Frostline; suppliers Halden Components, Quayside Parts Co, Brackwater Surplus; the relative is Aunt Rosa. Any you want changed?
6. **Studio edits and Team Create.** In M1/M3 I'll build plot and bedroom geometry in Studio under `ReplicatedStorage.Assets` and `Workspace.Plots`. Should I avoid working in Studio while your collaborator is in the place, or is concurrent editing fine?
7. **Monetisation.** I've assumed none in Stages 1–3 (no game passes or dev products). Correct?

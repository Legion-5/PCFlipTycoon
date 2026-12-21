# PCFlipTycoon: Post-launch updates

Content that ships after launch as game updates. The launch game is in `docs/PLAN.md`; design details stay in `docs/GDD.md` (sections noted per update). Don't start any of these until every launch milestone in PLAN.md is done, unless both owners agree.

Every update follows the same rules as a milestone: self-playtest through the Studio MCP, update CHANGELOG / KNOWN_ISSUES and this file, commit and push, then stop for the owners' playtest. Updates that change the save need a schema migration. Mark status here: ⬜ not started · 🟨 in progress · ✅ shipped.

Suggested order: U1 → U2 → U3 (each unlocks the next), U4 and U5 any time after launch.

---

## U1 · Phone — ⬜ (was M8.5)
**Postponed by the owner on 2026-12-21** ("not a priority right now"). The newer plan below comes first; the older notes after it still apply where they don't conflict. Both the owner's OK and a fresh look at the plan are needed before building.

### Plan (2026-12-21)
Story messages (Aunt Rosa, suppliers) still come with U2 and U3.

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

### Older notes
Added 2026-12-20 (partner request). Ships before or with U2, because the garage unlock (Aunt Rosa's message) and the supplier email arrive on the phone.
- **Phone in the HUD:** a phone button on the left rail (and a keybind / gamepad button through the Input Action System). The phone slides up from the bottom right as a modern-style handset (Theme HUD style, not retro). Back closes it.
- **Vibrate and ring:** `Phone.Vibrate` sound and a shake tween with a badge count when something new arrives; a notification banner slides down from the phone's top edge even while it's closed.
- **Apps:**
  - **Messages:** story contacts (Aunt Rosa, suppliers, the neighbour) with chat threads; buyer offers also notify here and open the PC's Messages app or let the player Accept / Decline on the go (server-validated, same rules as M7).
  - **Notifications:** delivery arrived, offer received, listing expired, level up, good deal ending soon on a saved listing.
  - **Orders:** pending deliveries with countdowns (from M4 orders).
  - **Wallet:** balance and the last few transactions (read-only, from the Bank data).
  - **Settings:** opens the existing settings panel.
- **Data:** a server `PhoneService` owns messages and notifications, saved in the profile (capped list, schema migration), sent to the client as views; story messages are data in a `Config.Phone` / `PhoneScript` module so U2 and U3 only add entries.
- Works with mouse, touch (≥ 44 px targets) and gamepad (selection navigation).
- Effort: Opus **medium**.

## U2 · Garage (Stage 2) — ⬜ (was M9; GDD §10)
Unlock event (phone message, fly-through, plot expands), 2 → 4 benches, shelving with capacity and matching shelf UI, hand cart, refurb station (scrub, paste, capacitor), junk lots and mystery bundles, part-tester bench, upgrades (delivery speed, listing slots, price-history insight). Schema migration. Unlock needs level 6, rating ≥ 3.5★ and seven sales, which lands at about 26 minutes in the M13 simulation. Add the garage's benches, slots and costs to `EconomySim`.
**Extra Listing Slot** (developer product, 15 Robux each, moved here from M14 on 2026-12-21): +1 saved listing slot per purchase, at most 10. More benches finally fill the slots; check with `EconomySim`'s "+2 slots" run before selling it. A human creates the product on the Creator Dashboard. `ProcessReceipt` grants once per receipt (ids stored in the profile), saves before returning `PurchaseGranted` and refuses past the cap. Needs `purchases` and `boughtListingSlots` in the save, via the U2 migration.
Effort: Opus **high** (new rules and saving changes).

## U3 · Suppliers (Stage 3) — ⬜ (was M10; GDD §11)
Supplier email (on the phone), contract builder UI, pallet deliveries to the garage, pause on low cash, cancellation penalty, storefront "Coming soon" teaser. Schema migration. Balance target: first supplier contract at about 60–90 minutes.
Effort: Opus **high**.

## U4 · Quick build option — ⬜
Detailed assembly and cable management moved into M5.4. Consider an optional quick-build setting or earned upgrade for experienced players. Preserve server compatibility checks and inventory ownership.

## U5 · Extra player animations — ⬜ (from M12)
Launch M12 animates the core actions (PC, carry, open, install, power). This update adds personality: a celebration on a good benchmark, a head-scratch on a fault, a screwdriver motion when closing the panel, and short one-shot reactions for trash, cash received and level up. IDs in `AnimationConfig` and `docs/ASSETS.md`, as in M12.
Effort: Opus **medium**.

## U6 · Repair: part tester and soldering station — ⬜ (was M7.6)
**Postponed by the owner on 2026-12-21.** Needs the owner's OK before building. It answers "why buy poor parts?", so it would be a Stage 1 feature. Building it changes the economy: rerun `Economy_Test` and `StarterPc_Test`.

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

## Blender model update · independent artist schedule
The third contributor can work when available, including before launch. See the [brief in PLAN.md](PLAN.md#blender-model-update) and track deliveries in ASSETS.md. Existing generated models remain available while replacements are reviewed.

## U7 · Desk PC and OS upgrades — ⬜
Owner idea 2026-12-21. The player's own desk PC starts old, so KerbOS starts retro. At set levels the player can upgrade the desk PC, and the OS look upgrades with it: each step cleaner and more minimal, ending on a modern minimal OS (GDD 12). Needs a plan and the owner's OK: which levels, what each upgrade costs, how many OS looks, and whether upgrades add anything besides looks (for example faster KerbSide refresh). Theme work only for the OS looks; no extra paid art unless approved.
Effort: Opus **medium**.

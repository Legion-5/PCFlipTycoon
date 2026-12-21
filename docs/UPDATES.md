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
Unlock event (phone message, fly-through, plot expands), 2 → 4 benches, shelving with capacity and matching shelf UI, hand cart, refurb station (scrub, paste, capacitor), junk lots and mystery bundles, part-tester bench, upgrades (delivery speed, listing slots, price-history insight). Schema migration. Balance target: garage unlocks at about 25–35 minutes of play (re-run the M13 simulation).
Effort: Opus **high** (new rules and saving changes).

## U3 · Suppliers (Stage 3) — ⬜ (was M10; GDD §11)
Supplier email (on the phone), contract builder UI, pallet deliveries to the garage, pause on low cash, cancellation penalty, storefront "Coming soon" teaser. Schema migration. Balance target: first supplier contract at about 60–90 minutes.
Effort: Opus **high**.

## U4 · Quick build option — ⬜
Detailed assembly and cable management moved into M5.4. Consider an optional quick-build setting or earned upgrade for experienced players. Preserve server compatibility checks and inventory ownership.

## U5 · Extra player animations — ⬜ (from M12)
Launch M12 animates the core actions (PC, carry, open, install, power). This update adds personality: a celebration on a good benchmark, a head-scratch on a fault, a screwdriver motion when closing the panel, and short one-shot reactions for trash, cash received and level up. IDs in `AnimationConfig` and `docs/ASSETS.md`, as in M12.
Effort: Opus **medium**.

## Blender model update · independent artist schedule
The third contributor can work when available, including before launch. See the [brief in PLAN.md](PLAN.md#blender-model-update) and track deliveries in ASSETS.md. Existing generated models remain available while replacements are reviewed.

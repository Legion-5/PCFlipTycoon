# PCFlipTycoon: Post-launch updates

Content that ships after launch as game updates. The launch game is in `docs/PLAN.md`; design details stay in `docs/GDD.md` (sections noted per update). Don't start any of these until every launch milestone in PLAN.md is done, unless both owners agree.

Every update follows the same rules as a milestone: self-playtest through the Studio MCP, update CHANGELOG / KNOWN_ISSUES and this file, commit and push, then stop for the owners' playtest. Updates that change the save need a schema migration. Mark status here: ⬜ not started · 🟨 in progress · ✅ shipped.

Suggested order: U1 → U2 → U3 (each unlocks the next), U4 and U5 any time after launch.

---

## U1 · Phone — ⬜ (was M8.5)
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

## U4 · Detailed multi-step building — ⬜ (from M5)
Added 2026-12-20 (partner request). Launch M5 already has real-looking, unique part models that snap in with one click; this update turns each install into a hands-on sequence:
- **Steps** (each a click or tap with its own tween and sound): place the motherboard on its standoffs and screw it in; lift the CPU socket lever, drop the CPU in (pin-1 triangle lines up), lower the lever; apply thermal paste, then seat and screw the cooler and plug in its fan cable; open the RAM clips and push the sticks in until they click; remove the slot cover, insert the GPU, screw it in; slide in and screw the drive, connect SATA data and power; mount the PSU, then plug in the 24-pin, CPU 8-pin and GPU power cables; close the side panel with its thumbscrews. Removal reverses the steps.
- **Cable management** becomes a quick optional step: route and tie the cables for the +5 % value bonus (GDD 5.1).
- Every step is a big hotspot (≥ 44 px); gamepad cycles hotspots with the D-pad. Keep a setting or a later "quick build" upgrade so experienced players aren't slowed down.
- Effort: Opus **high**.

## U5 · Extra player animations — ⬜ (from M12)
Launch M12 animates the core actions (PC, carry, open, install, power). This update adds personality: a celebration on a good benchmark, a head-scratch on a fault, a screwdriver motion when closing the panel, and short one-shot reactions for trash, cash received and level up. IDs in `AnimationConfig` and `docs/ASSETS.md`, as in M12.
Effort: Opus **medium**.

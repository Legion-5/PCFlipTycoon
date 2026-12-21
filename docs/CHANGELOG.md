# Changelog

## 2026-12-21 · M14 pass IDs added (Partner, macOS)
- The three passes exist under the group, and their IDs are in `Config/Monetisation.luau`: 2x Cash 2129572420 (149 Robux), Express Delivery 2129850666 (49), VIP Seller 2132334730 (199). Roblox returns the right name, price and group for each, and all are for sale.
- Pass pictures were made from the HUD icons, with a flat 2D truck for Express Delivery. The in-game Store shows a matching truck (Hud_Truck, image 140607757890534); the Sprint button keeps its shoe.
- **Tested:** 151/151 in fresh Play, no errors. The Store shows 149, 199 and 49 Robux to a player without the passes and "Owned" to one who has them.
- **The group owner (Partner) owns every pass automatically**, so the test purchase needs another account: Legion, in Studio. Steps are under "Owner playtest, once the IDs are in" below.
- **Balance playtests by the group owner** now run with all three passes on. To play as a free player, run this in the Server command bar after each Play start, once for each of `DoubleCash`, `ExpressDelivery` and `VipSeller`:
  `game.ServerScriptService.Server.DebugHook:Invoke("pass", game.Players:GetPlayers()[1].UserId, "DoubleCash", false)`

## 2026-12-21 · M14 Store and game passes (Legion, on the Mac)
**Waiting for the three pass IDs.** Until they're in `Config/Monetisation.luau` the Store shows "Soon", and the Store button is hidden in live servers.
- **Store:** a button on the left rail opens the three passes. It never opens by itself and stays hidden during the tutorial. Prices come from Roblox on the player's own device, so regional prices are right.
- **2x Cash** doubles what a sale pays, not XP, jobs or recycling. **Express Delivery** halves the delivery time. **VIP Seller** raises offers by 10% and gives a gold name over the head and on the plot sign.
- **Ownership** is asked from Roblox on join and every minute, and never saved. Roblox now has free trials for passes, and those end. A purchase works at once.
- **Phones:** the menu buttons sit side by side on short screens, clear of the objective card and the joystick.
- **Checked against abuse:** reselling loose parts with 2x Cash earns less than building PCs at every level, in a simulation.
- **Tested:** 151/151 in fresh Play, no errors or warnings. Effects tested with `DebugHook:Invoke("pass", userId, "DoubleCash", true)`: an $80 sale paid $160, parcels took 14–23 s, the gold name survives a respawn and goes with the pass, leaving during a sale still paid double. Not tested: a purchase through Roblox, which needs the IDs.

**Creating the passes (a human)**
1. create.roblox.com → the group → Build A PC Empire → **Monetization → Passes → Create pass**.
2. Make three: 2x Cash (149 Robux), Express Delivery (49), VIP Seller (199). Each needs a name, description, category and a round picture of at most 512×512.
3. Set the price under the pass's **Sales** settings. Hover over it, **⋯ → Copy Asset ID**, and give the three IDs to Claude.

**Owner playtest, once the IDs are in**
1. Open the Store. The real prices show. Buy a pass in Studio: test purchases are free there.
2. It says "Owned" at once and works. Stop and start Play: is it still owned?
3. Look at the Store on a phone.

## 2026-12-21 · M13 Balance (Legion, on the Mac)
The owner approved M12. M13 was done before M14; the planned pass values are simulated.
- **Problem found:** income stopped growing after 30 minutes. Takings stayed at $450–550 per 15 minutes for hours and a PC sold for about $130, even with tier 4 unlocked. Only about 5% of listings were tier 4 at level 9, so nobody could build a tier 4 PC.
- **Shop:** a random listing picks its tier by the player's best unlocked tier (`Config.Market.TierWeights`), then the part by rarity. At level 9 about a third is tier 4. The cheap starter parts stay guaranteed.
- **Junk PCs:** at least one is always in stock (the open question from the M8 review).
- **Levels:** `XpExponent` 1.6 → 1.41. Tier 3 opens at about 25 minutes (was 39), tier 4 at 51 (was 91), with a level about every 7–10 minutes. Existing players may find themselves a level higher.
- **Garage requirement (for U2):** level 6 and seven sales instead of level 5 and six, so it still lands at 25–35 minutes.
- **Simulator:** up to three hours, three play styles (careful, typical, careless), changing ratings, haggling, scams, and the M14 passes. `EconomySim.compare()` prints everything.
- **Passes, for M14:** all of them together make a player about 10% faster to level 9, so free players aren't left behind. **Extra Listing Slot does nothing in the bedroom:** with one bench the two slots never fill. 2x Cash mostly piles up, because Stage 1 has little to spend it on.
- **Tested:** 148/148 in fresh Play, no errors or warnings. Five new balance tests. A full tier 4 PC was put on the bench: everything fits.
- **Owner playtest**
  1. Open KerbSide. With tier 2 unlocked, about half of the parts should be tier 2, and Junk PCs should never be empty.
  2. Play on to level 6. Do the levels come at a nice pace? Do the new parts feel like a step up?
  3. Look at your sale prices over time. Do they climb?

## 2026-12-21 · M12 phase 4: stability and performance (Legion, on the Mac)
- **Fixed: no sound after dying (since M1).** The sounds and music lived in a folder in PlayerGui, which Roblox clears on respawn. They're in SoundService now.
- **Fixed: invisible prompt cards after dying (since M4).** Same cause; the keys still worked, but "E · Use PC" wasn't drawn.
- **Fixed:** a small leak of finished level-up and away cards in the UI scaling list.
- **Junk requests:** 812 wrong calls over every remote (wrong types, NaN, huge text, fake ids). No errors, no money changed.
- **Leaks:** opening and closing all KerbOS apps returns to exactly the same instance count. Five bench visits and three respawns leave nothing of ours behind.
- **Dying** with the desk PC open, during a test and halfway through a panel step: camera, movement, HUD and prompts all come back, the bench keeps its parts.
- **Leaving** with a box in hand and a buyer on the way: the plot is empty for the next player. After rejoining the sale was paid and both boxes were at the door.
- **Speed:** about 49 fps in Studio on this Mac, with the server at 0.2 ms per step. Not measured on a phone.
- **Tested:** 143/143 in fresh Play, no errors or warnings.

**Owner playtest for all of M12**
1. Reset your character (Esc → Reset). Music still plays, and the "E · Use PC" card shows at the desk.
2. Install a CPU and RAM at the bench and close the panel. Listen: is any sound wrong or too loud?
3. Buy a part, carry it to the bench and open it. Hands hold the box, dust, the part rises out.
4. Press Power On, on a working PC and on a faulty one if you have it.
5. Sell something while you stand in the room.
6. On a phone: do the bench, the desk PC and one sale.
7. With a second player: do they see you carry, type and build?

## 2026-12-21 · M12 phase 3: tweens, sounds and particles (Legion, on the Mac)
Phase 2 (player animations) was approved after a check of all six actions, large and medium boxes and a reset while carrying.
- **Bench sounds:** every assembly step has its own sound (screw, lever, clip, plug, paste, side panel, handling) and a small spark. The step names map to sounds in `Config.Build.StepSounds`.
- **Bench motion:** the panels slide in and out, a finished step flashes green in the list, and the glass side panel slides on and off.
- **Boxes:** dust when a box lands, is picked up or put down, scraps when it's opened, and the doorbell lights up. The real part models rise out of the box instead of coloured blocks.
- **Tests:** a pass throws sparkles and pops the score. A failure shakes the monitor; a sudden shutdown also sparks and smokes.
- **HUD:** cash, rating and level bump when they change, with "+$20", "+0.1 rating" and "+2 XP" side by side next to the stats pill. The XP bar fills up before a new level starts. A level-up also bursts around the player.
- **Controller:** buttons show the pressed state for A. **Icons** load at the start.
- **Spawn:** the camera starts behind the player, looking at their house.
- All effects are data in `Config/Effects.luau`, played by `EffectsController`. New sounds are free Pro Sound Effects clips; `region` in SoundConfig cuts out the useful part.
- **Fixed:** the price tag of a loose part for sale said "Label" (since M7; the price was written on the box's own label). The floating HUD texts were hidden behind the objective card (since M12 phase 1).
- **Tested:** 143/143 in fresh Play, no errors or warnings in the final run. In the game: unboxing, opening and closing the panel, a full CPU install, a passed and a failed test, a level-up, a sale, and the bench on a simulated Galaxy A16. The sounds were checked to play, but nobody has listened to them yet.
- **Owner playtest**
  1. **Listen** at the bench: install a CPU (lever, paste, screws, fan plug), some RAM (clips) and close the side panel. Is any sound wrong or too loud?
  2. Buy a part, then pick up, put down and open the box. Watch the dust and the part rising out.
  3. Power on a working PC, then a faulty one if you have it.
  4. Sell something while you stand in the room. Look at the numbers next to your cash.
  5. Does anything feel slow or too busy?

## 2026-12-21 · M12 phase 2 player animations (Partner, macOS)

The group owns PCFlipActions (74279579930891). It plays two loops and four one-shot actions on the upper body. Each client fits hands to the sides of carried boxes. The default walk and bench sit continue underneath.

- The editor requires a mask reference. `UpperBody.Mask.Value` points to `SharedMasks.PCFlipUpperBody` inside the graph. The Humanoid Rig Description stores nested NumberValues with root and leg weights at 0 and waist through wrists and head at 1.
- The client waits for the default Animate script to start, since startup clears existing tracks. Layer fades over 0.2 seconds. The track also fades to 0.0001 to release the pose while preserving replication of the next selection. At exact zero Studio restarted the track with OpenBox on the server.
- Fresh Play passed 140/140. Checked Type on desktop open and release on close, carrying and walking after respawn, unboxing, seated PSU removal and reinstall, Power On and release. Checked server selections and a Galaxy A06 landscape carry preview. No game-script errors or warnings. Studio's MCP reported its own camera reset. Restored the owner's $169 save and stopped Play.
- Still to check with the owner are a second client, different avatar sizes and larger parcels. The desk chair is decorative and does not seat the player.

**Owner playtest**

1. Press Play. Open the desk PC, then close it and walk away. Check the arms relax. A second player can watch the typing while KerbOS covers your screen.
2. Buy a part, collect the parcel and walk to the bench. Check both hands reach toward the box and the legs walk normally. Put it down and open it. The arms should move once and relax.
3. At the bench, press B. Open a complete PC, remove the PSU, reinstall it, close the panel and press Power On. Check the player stays seated and each reach ends. Leave the bench and walk.
4. Reset the character and pick up another box. If possible, repeat with a large junk PC and a second player watching. Report the action, box size and avatar if a pose sticks or misses.

## 2026-12-21 · M12 phase 1, part 2: bench, desk PC and Settings on phones (Partner, macOS)
- **Bench screen:** fits any screen now. On short screens (phones in landscape) the steps list runs down the left and the message strip and tray sit on the right, so nothing overlaps and the case stays in view. On desktop and tablets the layout is as before, with the tray and strip capped to the screen width. Lighter panels without borders.
- **Tutorial hint:** at the bench it sits top-right, clear of the header and Done. On the desk PC it sits on the front window's title bar (clear of its X), or top-right of an empty desktop (clear of the icons); placed from the window itself, so phones with safe areas line up. Slightly more solid, so a title never shows through.
- **Edge arrow:** when the target is off-screen to the left, the arrow stays clear of the settings button.
- **Checked:** Settings fits on a Galaxy A06 as it was. The controller highlight boxes seen in Studio screenshots come from Studio's simulated input; the game only selects buttons for a real controller.
- **Tested:** 140/140 in fresh Play, no errors. Bench on desktop and Galaxy A06, desk PC (empty desktop and KerbSide open) on desktop and Galaxy A06, Settings on both.
- **Not done:** the toasts keep their current look; the KerbOS apps stay retro (U7). A real controller is still untested.
- **Playtest:** sit at the bench and open the desk PC on desktop and in the phone simulator, with the tutorial on; open KerbSide, My Listings and Messages.

## 2026-12-21 · M12 phase 1: minimal HUD and phone layout (Partner, macOS)
- **Why:** on phones the three stat pills and the tutorial card filled the top third to half of the screen (checked in the Device Simulator on a Galaxy A06 and an iPhone 17 Pro).
- **HUD:** one slim, see-through pill in the top-left: cash, rating and level with a thin XP bar (the exact XP numbers are no longer shown). Round, quiet settings button. New `Theme.HudTransparency`.
- **Tutorial hint:** a slim pill at the bottom centre in the room, at most half the screen wide, so on phones it sits between the joystick and the jump button and the middle of the view stays clear. Skip is a small ✕ (tap twice: "Sure?"). Over the desk PC, bench and test monitor it stays at the top as before. The arrow keeps clear of the hint.
- **Toasts** lift above the tutorial hint while it shows.
- **Objective card** (after the tutorial) and the phone sprint button use the same lighter style.
- **Tested:** 140/140 in fresh Play, no errors. Checked in the room on desktop, Galaxy A06, iPhone 17 Pro and iPad Air, including a toast over the hint. Not checked yet: the hint over the desk PC, bench and test monitor, Settings, and a controller.
- **Playtest:** walk around the room on desktop and in the phone simulator; open the desk PC and sit at the bench with the tutorial on; let a toast appear while the hint shows; level up and earn cash to see the floats.

## 2026-12-21 · M11 started: minimal style and part icons (Partner, macOS)
- **Owner playtest of M8 (partial):** steps 1–4 passed. Steps 1–3 were played on the old save, where the tutorial was already finished, so the guided tutorial itself didn't run for them. Steps 5–7 (rejoin and accept, Skip and Jobs, touch and controller) are still open.
- **Minimal style for the whole game** (owner decision, GDD 12). ForgeGUI style "PCFlipTycoon" v2 made from the owner's reference render.
- **Part icons:** one ForgeGUI 3×3 sheet for all 9 icons (8 categories and junk PCs), sliced and uploaded under the group by the owner (Asset Manager). IDs in `src/shared/IconConfig.luau`. KerbOS tiles (KerbSide, My Listings, details, Diagnostics) and the bench tray show them; an empty ID falls back to the coloured tile. The icons are interim until the Blender models land.
- **Credits:** about 2,000 per image on the Free plan (2 images: the GPU style test and the sheet). About 6,000 left.
- **Tried and reverted:** a checklist version of the tutorial card. It didn't fit phones.
- **New idea recorded:** U7, the desk PC and its OS upgrade as the player levels (retro → minimal).
- **Tested:** 140/140 in fresh Play. All 9 images are owned by the group and load in game.
- **Playtest:** open KerbSide and check each category's icon in the feed, the details panel and My Listings, then sit at the bench and check the tray.
- **HUD icons:** a second ForgeGUI sheet (coin, star, level badge, gear, sprint shoe, close, tap hand, pointer arrow, shopping bag), cut out to transparent and uploaded under the group. The cash and rating pills, settings button, settings close, phone sprint button, touch prompts (hand instead of TAP), the tutorial arrow and the level-up banner use them. The level pill keeps its number. About 4,000 credits left.
- **Sound check:** the owner listened to all 8 community-uploaded sounds (hover, success, level-up, fan, hard drive, short circuit, tape rip, phone vibrate) and kept them all.
- **Branding:** the game is named **Build A PC Empire** (loading screen updated). Game icon: one ForgeGUI image (hero beige PC with coins) plus a free colour boost. Thumbnails: 2 made with gflow in the same style, with the title. Both still need uploading on the Creator Dashboard. ForgeGUI credits left: about 2,000.
- **Playtest the HUD:** check the coin, star and gear in the room, the arrow on the tutorial, the hand on prompts in the phone simulator, the sprint button on a phone and the close button in Settings.

## 2026-12-21 · Two fixes after reviewing M8 (Legion, on the Mac)
- **Tutorial:** selling a loose part no longer ends the tutorial or pays the XP for skipped steps. Only selling a PC finishes it.
- **KerbSide:** RAM and CPUs that fit a loose or ordered motherboard show MATCH, even with a different board on the bench. The details say "Fits your loose DDR3 board, not the one on the bench".
- **Tested:** 139/139 in fresh Play, no errors or warnings. In the game: sold a loose stick on step 4 (stayed on step 4), sold a PC (tutorial finished), and checked the labels with a DDR2 PC on the bench and a loose DDR3 board.
- **To decide:** random listings are junk PCs 4% of the time. In a simulation about 1 feed in 7 had none. Always keep one in stock?

## 2026-12-21 · Legion-Mac handover

Saved the Team Create place to Roblox after verifying the normal save settings. Play and Rojo are stopped. The owner walkthrough below remains open. No live release was published.

## 2026-12-21 · KerbSide playtest fixes

- Mint purchases always work. Schema 2 repairs existing Mint parts on load. Good rolls 1–2% per eligible component. One seeded sample of 10,000 random single-part offers produced 0 faults among 1,356 Mint parts and 40 among 3,650 advertised Good parts.
- The desktop draws text directly. A flat overlay handles fades. The intermittent blur could not be reproduced reliably.
- 48 offers, shorter rows, 30-second refresh, fewer duplicate models, guaranteed single sticks and two-packs per unlocked RAM generation, both CPU sockets and storage packs. A pack is sold for one total and opened into separate items.
- Studio passed 138/138 in fresh Play using mock storage. The 100-player simulation reached first sale at 1:57 and garage readiness at 25:47. The simulated builder buys singles for individual slots.
- Playtest with a G42 board. Check DDR3 and SKT-BR2 warnings, then cancel. DDR2 and SKT-AX1 should match. Buy a two-pack, open the box and check for two unique parts. Reopen the desk PC and check text clarity immediately and after a refresh.

## 2026-12-21 · M8 progression and onboarding — ready for owner playtest

- The snap animation uses a temporary copy. The installed RAM stayed at identical client and server coordinates after the animation.
- Taking down a tutorial PC now points to Sell again. Job cooldowns persist across servers. Added tests for saved cooldowns and duplicate motherboard XP.
- Fresh Studio Play passed 134/134. All 115 project scripts compiled. Edit mode retained an obsolete Config, so run the suite in fresh Play after Rojo sync.
- Tested in isolated saves. Desktop purchase through pickup included debug-assisted box handling and travel. Rejoined at steps 6 and 7, received an offline offer, accepted in Messages and reached level 3. Also checked relisting, Jobs, the level 6 banner and Skip on desktop and simulated Galaxy A16.

### Owner walkthrough

1. Use a fresh test account in Studio Play. Returning sellers bypass the guide. Check the camera releases and only one instruction appears.
2. Open the desk PC, buy the pinned $45 KerbSide PC, shut down, collect the delivery and open it on the bench.
3. Install the loose RAM and finish the assembly prompts. Check that the stick sits in the slot. Close the panel, power on and wait for a pass.
4. Restart Play. Follow My Listings → Sell something → bench PC → Put it up for sale. Take it down once and follow Sell again.
5. Leave for two minutes, rejoin, dismiss the away summary and accept in Messages. Watch pickup, cash, XP and the next objective.
6. On another fresh test profile, press Skip twice. Below $100 in combined means, use Jobs at the desk and answer three questions. Confirm $55 and 10 XP, then check the cooldown after rejoining.
7. Repeat on touch and a real controller. Check focus, Skip, the narrow bench controls and accepting the offer.

- **Written:** XP and levels with tier unlocks, level-up banner, 7-step skippable tutorial (beam, arrow, outline, pulsing frame), objective tracker, "While you were away" window, Jobs app for broke players.
- **Bench:** a finished build offers "Close panel" on the message strip; the button at the end of the parts list was easy to miss.
- Players spawn facing their house.
- **Economy simulation** uses the real tutorial, XP and job numbers: first purchase 0:31, first sale 1:57, level 5 at 27:51.

## 2026-12-21 · Fix: "replaced the part, same fault" (Legion, on the Mac)
Owner playtest: a PC kept failing after the CPU and PSU were replaced.
- **Cause:** the original faulty CPU was still installed. The test listed two suspects without saying which, and a removed faulty part went back to the tray looking like any other, so it was easy to put it back in and sell the good one. The hints, the swap code and the replacements were fine.
- **Fix:** a failed test names the exact part. That part is marked FAULTY from then on, sorted last in the tray, warned about before installing, and can only be sold as faulty. Parts from a passed PC show "works". A faulty replacement is reported as "faulty too".
- The server still sends nothing about the fault until the test is over.
- **Tested:** 5 new tests (every fault on every part, faulty replacements, pairs of faults), 121/121 in Studio Play. Replayed the reported case in the game: wrong swap, right swap, old CPU back in, faulty replacement. No errors or warnings.
- **Owner playtest:** power on your PC. It should name the Duet D7350. Swap that CPU for a working one and test again.

## 2026-12-21 · M7 Listings, offers and negotiation (Legion, on the Mac)
- **My Listings:** sell the finished PC on the bench or a loose part. The price slider marks the market estimate and warns when it's too high. Untested things can be sold as faulty, honestly. Take down, reprice, store, relist, or put a PC back on the bench.
- **Sale corner** by the door: whatever is for sale stands there with a price tag, so the bench is free for the next build.
- **Messages:** buyers write with offers. Accept, ask for more or decline. Five buyer types with hidden limits and patience; the icon shows unread chats. Scammers want it shipped first and never pay; none show up before the first sale.
- **Pickup:** the buyer walks in, takes the item and carries it out. Money, "+$", rating and a comment follow. Leaving during a pickup still pays out.
- **Offline:** listings collect offers while the player is away.
- The server owns values, limits and results; the client never gets a buyer's type, limit or patience, or a hint about a hidden fault.
- Debug: `list`, `offer(type?)`, `offers`, `selling`, and `backup` / `restore` / `exportSave` / `importSave` for testing on a real save.
- **Tested in Studio Play:** 116/116 unit tests, no errors or warnings. Sold a PC through the UI, haggled, got scammed, sold a hidden fault, stored, relisted, refused bad prices and requests, left during a pickup and rejoined. My Listings and Messages checked on desktop and two phone sizes.
- **Owner playtest**
  1. Build a PC, test it, then open **My Listings → Sell something** on the desk PC. Set a price and put it up for sale. Look at the sale corner by the door.
  2. Wait for offers (25–60 s) and open **Messages**. Ask one buyer for more, more than once. Does the haggling feel fair?
  3. Accept, leave the PC and watch the buyer pick it up.
  4. After your first sale scammers can write. Can you tell who they are? Try accepting one.
  5. Sell a loose part, once as it is and once as faulty.
  6. Leave something for sale, stop playing for a few minutes and rejoin.
  To skip the wait: `game.ServerScriptService.Server.DebugHook:Invoke("offer", game.Players:GetPlayers()[1].UserId, "Fair")` in the Server command bar.

## 2026-12-21 · Recognizable part names (Legion, on the Mac)
- **All 67 parts renamed** after real naming patterns, like T7-3780, RN 975 4GB and Cutlass 4GB DDR3-1600. Brands, specs, prices and part ids are unchanged, so saves carry over.
- Two approved samples changed because they matched real laptop chips: RN 965 → **RN 975**, D9 385 → **D9 388**.
- **Tags:** every part has one, like "mid-range 2014 gaming card". KerbSide shows it in the list and the details.
- **Colours:** new brand colours, plus second colours for fans, trims and board fins (`BuildLayout.BrandTrim`).
- Junk PC contents now read "Motherboard: P46 Plus ATX", without the brand, so lines fit.
- **Tests:** real model numbers and more brand words are refused, names must match specs, and names and tags are checked. 100/100 passed in Studio Play, no errors or warnings. KerbSide and one part of most brands checked by eye.
- **Owner playtest:** browse KerbSide and read the names out loud: does any sound too close to a real product? Look at your PC on the bench in its new colours.

## 2026-12-20 · Guaranteed stock and real used prices (Legion, on the Mac)
Owner playtest feedback after M3.
- **Guaranteed stock:** every feed always holds a working, fairly priced tier 1 listing in all eight categories, at every level. A sold, taken or expired listing is replaced at once. Coolers went from about 1 to 2 per feed.
- **Prices:** all 67 parts rebased on December 2026 used prices. CPUs and graphics cards got much cheaper, motherboards more expensive. Sources, estimates and the full before/after list: `docs/PRICES.md`.
- **Economy:** starting cash stays **$150**. A finished, tested PC is worth 30 % more than its parts (`FinishedPremium`, used by selling in M7), and the XP curve is a bit gentler (`XpBase` 40 → 35). Honest sales will give +0.10 rating instead of +0.05 (GDD, M8).
- **`Tests/EconomySim`** plays the bedroom as typical new players. It showed the old numbers missed the targets: $8 profit per PC and level 5 only after 40 min. `Config.Offers` holds the GDD's selling numbers for it and for M7.
- **Names:** CLAUDE.md rule updated; samples in GDD 6.2 wait for the owner's OK. Nothing renamed yet.
- **Tests:** stock and restock in `StarterPc_Test`, new `Economy_Test`. 98/98 passed in Studio Play, no errors or warnings.
- **Owner playtest:** open every KerbSide tab; each should have something. Buy the only cooler and check another appears. Compare prices with docs/PRICES.md. Existing saves keep their cash and parts, but parts are now worth the new prices.

## 2026-12-20 · Fix: new-player softlock (Legion, on the Mac)
Owner playtest: a level 1 player couldn't finish a PC, because cases were locked until level 2.
- **Unlocks:** every category and junk PCs are open from level 1. Levels unlock tiers: tier 1 at L1, tier 2 at **L3** (was L2), tier 3 at L6, tier 4 at L9. `CategoryMinLevel` and `JunkPcLevel` are gone from Config. Junk PCs no longer contain parts above the player's level.
- **Built-in graphics:** new CPU field. Duet D2-210, Bi B-120 and the Corestack CPUs boot without a card. Every other CPU now **needs** a graphics card (before, every CPU worked without one). KerbSide shows it in the CPU's details, and the bench explains it.
- **Feed guarantee** (`Market/FeedFiller`, split out of `MarketService`): every feed can supply one complete, working, fairly priced tier 1 PC. Without it, 63 % of simulated first feeds had no complete working PC for sale even with all categories open.
- **Tests:** new `StarterPc_Test` (150 new-player feeds, 40 part-by-part buying runs with refreshes in between, higher levels, and a check that a feed without cases is caught). 93/93 passed in Studio Play. KerbSide checked at level 1: all tabs open, no errors or warnings.
- **Owner playtest:** at level 1, open KerbSide and check Cases, Coolers, GPUs and Junk PCs all sell. Build a PC with a Duet D2-210 or Bi B-120 and no graphics card, then test it. Try a D2-240 or B-150: the bench should ask for a card after the RAM.

## 2026-12-20 · M6 Testing / POST (Legion, on the Mac)
- **Power On** at the bench once the side panel is closed (button on the case, in the steps list and on the message strip). A test monitor shows a boot log naming the parts in the case, the POST beep, KerbOS and a benchmark counting up to the score.
- **Symptoms:** silent (PSU or board), three long beeps (RAM), coloured blocks and a low score (GPU), sudden shutdown (PSU or CPU). The server picks the result from the hidden faults and never sends the fault or the part to the client.
- **Fans spin, glow and hum** on any running PC, for every player nearby. The hub and blades of each fan are now one `FanRotor` model in `PartVisuals`.
- **Diagnostics** app on KerbOS: every symptom with its suspects, the last test's match on top.
- Results are saved on the build and cleared when a part changes. No save migration needed (optional field).
- Fix: bench hotspots (also the M5 assembly targets) were drawn 58 px below their target.
- Debug: `givePc(category?, fault?)`, `powerOn`. **`givePc` adds free parts to your real save**; remove them with `removePart`.
- **Tested in Studio Play:** 85/85 unit tests. Checked a healthy PC, all seven category/fault pairs, fixing a PC by removing its bad GPU, cancelling, leaving the bench mid-test, powering on unseated or with the panel open, and bad remote arguments. No errors or warnings. The hotspot fix was checked in a second run (Power on and a motherboard install target). Phone, controller, sounds and a second player weren't checked.
- **Owner playtest**
  1. Build a PC (or run `game.ServerScriptService.Server.DebugHook:Invoke("givePc", game.Players:GetPlayers()[1].UserId)` in the Server command bar), press B at the bench, close the panel and choose **Power on**. It should beep once and show a score.
  2. Repeat with `"GPU", "Artifacting"`, `"RAM", "NoBoot"`, `"PSU", "NoBoot"` and `"CPU", "RandomShutdown"` after the UserId. Listen to the beeps.
  3. On a faulty one, open the panel, swap or remove the suspect, close it and test again.
  4. Open **Diagnostics** on the desk PC after a failed test.
  5. Press **Power off**, or Back, halfway through a test: nothing should be recorded.

## 2026-12-20 · M5.4 guided assembly (Partner, macOS)
- Added ordered installs, reverse removals, stock cooling, optional cable routing and tying, and two-step panel controls. The server issues a new token per step. Only the final step moves parts. Completed builds use the existing save fields.
- Studio Play passed 77/77 tests. Desktop checks covered bench models, cancelling, rejecting a repeated step, applying and clearing cable management, closing and reopening the panel, and removing and reinstalling the same RAM via the UI. Restored the original six-part build. Rojo build passed.
- **Owner playtest** — sit with B, select a compatible part and choose Install. Alternate numbered targets and the action button. Cancel halfway and check inventory. Repeat to finish. Try a wrong socket or RAM type and check the reason.
- Finish the PC, select Tidy cables, route and tie, then close the panel with thumbscrews. Reopen, remove RAM via X and check the +5% flag clears. Reinstall and try closing without tying. Check phone and controller too. POST is M6.
- Added the independent Blender update to PLAN.md and ASSETS.md. U4 now tracks a future quick-build option.

## 2026-12-20 · M5.3 workbench models
- Generate a model per catalog entry in ReplicatedStorage.Assets.Parts on first use. Catalog IDs and saved builds are unchanged. Each clone has a Mount attachment and a brand/model label.
- Check all eight categories at the bench. Swap an HDD for an SSD of the same tier, compare low and high tier GPUs, then close and reopen the panel.

## 2026-12-20 · M5 phases 5.1 (brands) and 5.2 (build core) (Partner, macOS)
Stopped after 5.2 at the owner's request; 5.3 (detailed part models) and 5.4 (multi-step installs) are next.

**5.1 Brands (approved by the owner):** Quorin → Toastwell, Halvex → Threadbare, Zephra → Restock Never, Brightline → Driverfire, Ostrava → Rainbow Republic, Brackline → Dragonish, Dynamo → Pirate Memory, Kettra → DownloadMore, Stackr → Clickodeath, Voltic → Boomtronic, Tower Works → Glass Oven, Frostline → Hot Air Inc. Data only (`PartCatalog`, tests, GDD 6.2, KerbOS boot text). Part ids keep the old words, because they are save keys.

**Studio** (bedroom template)
- `Bench.Stool` is now a **Seat** facing the bench, with `CanTouch` off, so only the server seats you.
- New `Bench.BuildAnchor` with the **Build** prompt (keyboard **B**, gamepad **L1**). It's owner-only and hidden while you carry a box.
- Removed the decorative `Bench.BuildCase`: real cases come from your inventory now.

**Shared**
- `BuildSteps` (pure): the Compatibility view of a build, the step checklist (done / next / locked / optional / skipped), RAM and drive slot indexes, removal rules.
- `BuildLayout`: case and board sizes by form factor, brand colours, and where each part sits in the case. `caseFrame` turns the case so its open side faces the build camera.
- `PartVisuals`: placeholder 3D parts built from data (a board with socket, RAM and PCIe slots; a CPU; stock or tower coolers; RAM with heat spreaders; GPUs with 1–3 fans and a brand stripe; HDD / SSD; PSU; a case with a glass side panel). Phase 5.3 replaces the shapes.
- `Types.Build` is reshaped: installed parts live in the build, in install order. No migration was needed, because every saved `builds` list was empty. Also new: `BuildSnapshot`, `BuildResult`, remotes `BuildAction` (rate-limited), `ExitBuild` and `BuildState`. Build camera and snap settings are in `Config.Build`.

**Server**
- `BuildService`:
  - The Build prompt seats you on the stool and starts build mode. It's refused while carrying a box or if someone else is on the stool.
  - **install / remove / closePanel / openPanel** each check that you're in build mode and still on your own stool, own the part, and pass `Compatibility`.
  - Installed parts leave the inventory and are saved in the build. Removed parts go back with their condition and hidden faults.
  - It draws the PC on the bench for everyone. The build comes back after a rejoin.
  - Leaving the stool by any route ends build mode.
- `InventoryService.restore` keeps a part's uid and hidden data.
- **Junk PCs:** opening a large (junk-PC) box on an empty bench puts the whole machine on the bench with only its missing part left to add. The toast says "… is on your workbench. Press B there to finish it."
- `DebugHook`: `buildAction`, `buildClear`, `buildState`, `giveJunk`.
- Tests: `BuildSteps_Test` (6 cases), 71 in total.

**Client**
- `BuildController`:
  - **Camera:** freezes movement and tweens the camera to the far end of the bench, so you can see yourself sitting on the stool next to the open case.
  - **Header:** Workbench, cash and **Done**.
  - **Step checklist** (left): ✓ done, › next, • locked. Each installed part has an **X** remove button, red when it can come out, and there's a Close/Open side panel button.
  - **Parts tray** (bottom): your inventory as cards, outlined green if they fit.
  - **Message strip:** a green "fits" with an **Install** button, or a red reason such as "Install a motherboard first." or "The board already has a CPU."
  - **Slot glow:** the slot glows green or red in 3D, with an **Install here** button on a green slot.
  - **Snap:** parts drop in with sparks and a click.
  - **Leaving:** Done or Backspace / gamepad B stands you up and puts everything back.
- `DeliveryController`: hides prompts marked `HideWhileCarrying`, and shows the junk-PC "on your workbench" toast.

**Self-test (Studio MCP playtest, your save)**
- Unit tests 71/71, before and after the UI work.
- **B** at the bench: seated on the stool (`SeatPart = Stool`, `Sit = true`), build UI open, walk speed 0.
- Clicked the case card → green ghost slot and "fits … Install". Clicked **Install**: the case appeared on the bench.
- Debug installs of the rest: "Install a motherboard first." for early RAM, "The board already has a CPU." for a second CPU. Full PC: board, CPU (stock cooler step skipped), 2 × DDR3, GPU, SSD, PSU.
- Clicked **Close side panel**: the glass panel appeared, "The PC is built!", and remove buttons greyed until reopened.
- **Done** and **Backspace**: stood up; walk 16, jump, camera, HUD and prompts restored.
- Stopped and replayed: the build came back on the bench (8 parts).
- `giveJunk` → large box → bench → open: case, board, CPU, HDD and PSU on the bench, RAM missing. Installed a DDR3 stick into the gap.
- Output: no errors or warnings from our scripts.
- **Your save now:** the PC you built during the test was taken apart back into your inventory for the junk-PC test. The bench holds the junk PC (Flow case, Nano N1, Tri T-300, HDD, PSU) plus the DownloadMore DDR3 stick I added; its panel is open.

**How to playtest 5.2**
1. Rojo connected, Play. Walk to the workbench (right side of the room) and press **B** (gamepad L1). You sit on the stool and the camera moves to look into the case.
2. Click a part card in the tray. A green outline and glowing slot mean it fits: press **Install** (or the "Install here" button on the slot). Red shows why it doesn't fit.
3. Work through the list: case, motherboard, CPU, cooler (skipped for stock-cooled CPUs), RAM, graphics card (optional), storage, power supply. Then **Close side panel**.
4. Open the panel again and press a red **X** to take a part out; it goes back to the tray.
5. **Done** or **Backspace** to stand up. Rejoin: the build is still on the bench.
6. Junk PCs: `game.ServerScriptService.Server.DebugHook:Invoke("buildClear", game.Players:GetPlayers()[1].UserId)` to empty the bench, then `...:Invoke("giveJunk", ...)`. Carry the big box to the bench, open it, and the machine appears on the bench with one part missing.

## 2026-12-20 · M4 delivery and boxes (Partner, macOS)
**Studio** (new instances only)
- `ReplicatedStorage.Assets.Boxes`: `Small`, `Medium` and `Large` cardboard boxes (body, two hinged flaps with `Hinge` attachments, tape, a "KerbSide" shipping label).
- Bedroom template: `Bench.Top.BoxSpot` and `Structure.Floor.BoxFloorSpot` attachments, a `Bench.BoxDropAnchor` part with the "Put box down" prompt, and the trash can moved 3 studs left so it doesn't overlap the box spots by the door.

**Shared**
- `Config.Delivery` (door spots and stacking, carry speed 70 %, carry offset, prompt range, $2 trash refund, flap and pop timings). New `Delivery` remote (server → client). Types `BoxState`, `DeliveryEventKind`.

**Server**
- `DeliveryService`:
  - When an order's timer ends, a box of the right size appears on the next free spot inside the door (6 spots, then it stacks).
  - Prompts on the box: **Pick up** at the door; **Open box** (E) and **Pick up** (F) on the bench; **Trash (+$2)** when empty. The server checks the plot owner on every prompt.
  - Carrying: one box at a time, welded in front of the character. The player gets the `Carrying` attribute and sprint is blocked.
  - **Put box down** at the workbench: small and medium boxes go on the bench, large ones on the floor beside it. One box at the bench at a time.
  - Opening puts every part into the inventory with its **true condition shown** (faults stay hidden) and marks the order Opened.
  - Trashing pays $2 and deletes the order.
  - Dying or respawning while carrying sends the box back to the door.
  - Rejoining: delivered boxes are back at the door, boxes left open are gone, and orders that arrived while you were away are delivered with an "N parcels arrived while you were away" toast.
- `MarketService`: the parcel limit (10) and the inventory room check now count boxes still waiting to be opened.
- `DebugHook`: `arriveAll`, `boxAction(action, orderId)`, `boxes`.

**Client**
- `DeliveryController`:
  - Box prompts show only on your own plot, and "Put box down" only while you carry a box.
  - Sounds: doorbell (3D at the door bell) with a "Ding-dong! Parcel at the door" toast, pick-up, drop, tape rip, trash.
  - Opening animation: flaps swing open and the tape vanishes, for everyone watching. The owner also sees the parts pop out as coloured blocks with name and condition.
  - Toasts: "Unboxed …", "Not as described: X is Poor, not Good." when a part is worse than listed, and "Lucky! …" when it's better.
- `MovementController`: 70 % walk speed while carrying.
- `SoundController.playAt`: 3D sounds that use the SFX volume.

**Self-test (Studio MCP playtest, your real save)**
- On join, the 3 orders from your M3 playtest arrived as "away" deliveries. I bought 2 cheap parts ($3, left as boxes for you), and `arriveAll` delivered them with the doorbell. 5 boxes sat on the door spots without overlapping.
- Real **E** prompt on your junk PC box (Large): carried, walk speed 11.2 (70 %), sprint blocked. **E** on "Put box down" at the bench: placed on the floor spot, walk speed back to 16. The bench prompt was hidden on the other 5 plots.
- **E** to open: tape rip, flaps opened, parts popped. Toasts: "Unboxed Flow M PC (Quad X-450): 5 parts." and one better-than-listed CPU. The 5 parts are in the inventory, revealed, faults hidden.
- **E** to trash: +$2 (15 → 17); the box and its order were removed.
- Debug actions: picking up a second box → "Your hands are full"; putting a second box on a busy bench → refused; dying while carrying → the box went back to the door and `Carrying` cleared.
- Stopped and replayed: the 4 remaining boxes came back at the door, cash $17, 5 parts in the inventory.
- Unit tests 65/65. Output: no errors or warnings from our scripts.

**Fix after the owner's first M4 playtest:** an empty box on the bench sometimes couldn't be trashed, and no new box could be put down. Cause: while carrying a box next to a full bench, "Trash" (E) and "Put box down" (E) both showed, and Roblox gave the key press to "Put box down", which the server refused because the bench was busy. Now the bench's drop anchor gets a `Busy` attribute and clients hide "Put box down" until the bench is free. Re-tested with that exact sequence: E trashed the box (+$2), then E put the carried box down.

**HUD fix (owner request):** the floating "+$2" / "-$14" was parented inside the cash pill, whose horizontal list layout counted its fixed 160-unit width and stretched the pill while it showed. Floats now live in their own `CashFloats` layer (same position and scale as the top-left group, no layout) and size to their text. Checked: the pill stayed 96–98 px wide while a "+$2" float (26 px) showed.

**Custom interaction prompts (owner request):** new client `PromptController`. Every ProximityPrompt in the world now uses `Style = Custom` and shows our own card in the HUD style: a dark pill with an amber key cap (keyboard key, the gamepad button image, or "TAP" on touch), the action in bold and the object name below. It pops in and fades out, flashes when used, and fills with a progress bar on hold prompts. Several prompts on one object stack in one list with the E action on top (a bench box shows "Open box" above "Pick up"). Clicking or tapping a card uses it. Checked: card on a door box, stacked cards on a bench box in the right order, and a mouse click on the "Open box" card opened the box. No errors.

**How to playtest M4**
1. Rojo connected, Play. You start with 4 boxes inside your door (from your earlier test buys).
2. Walk to a box and press **E** (gamepad X) to pick it up. You walk slower and can't sprint.
3. Go to the workbench (right side of the room): a **Put box down** prompt appears. Press E. Small boxes go on the bench; the big junk-PC box goes on the floor beside it.
4. Press **E** to open it. Expect a tape rip, the flaps swing open, the parts float up with their names, and an "Unboxed …" toast. Parts sold worse than described show a yellow "Not as described" toast.
5. Press **E** again to trash the empty box: +$2 with a cash sound.
6. Try to pick up a second box while carrying one ("Your hands are full"), and to put a box on a bench that already has one.
7. Buy something cheap on the PC and wait 20–45 s near the door: doorbell and "Ding-dong!" toast, and a new box appears.
8. Stop and Play again: unopened boxes are back by the door.

## 2026-12-20 · M3 in-game PC and KerbSide marketplace (Partner, macOS)
**Studio** (new instances only)
- `ReplicatedStorage.Assets.Templates.Bedroom` (104 parts, GDD palette): walls with a door and window, carpet, rug, bed, wardrobe, desk with a beige CRT monitor (`Desk.Monitor.Screen` with a SurfaceGui), keyboard, lamp, old tower, chair, workbench with an open build case and a `CaseMount` attachment (M5), trash can (M4), doorbell, and an invisible `Door.DeliveryPoint` (M4). `Desk.PromptAnchor` holds the "Use PC" ProximityPrompt; `Desk.CameraPoint` is where the camera goes.
- Nothing else in the place was changed. Plots get the bedroom at runtime (see below).

**Shared**
- `Config.Market` (feed size, refresh, seller ratings, category and condition odds, misleading and fault odds, price bands, good-deal rules, junk-PC rules, delivery times, seller names, listing blurbs) and `Config.PC` (use distance, camera and boot timings, Bank sizes).
- `Types`: `ListedPart`, `MarketListing` (server), `ListingView` (client-safe), `RemovedListing`, `MarketSnapshot`, `BuyResult`, `BankSnapshot`; `Order` now carries its items (still schema v1: every saved `orders` list was empty).
- `Net`: `GetMarket`, `BuyListing`, `GetLedger` (all rate-limited) and `MarketDelta`.
- `Theme.Retro`: field, selection, category and condition colours, app tile colours, symbol font.

**Server**
- `Market/ListingGenerator` (pure, seeded `Random`): single parts by unlocked category, rarity and condition; misleading condition (one step better, likelier from low-rated sellers); hidden faults by category; price bands; good-deal take timers; junk PCs (level 4+) that are complete working machines (checked with `Compatibility`) minus one RAM or PSU.
- `MarketService`: one 24-listing feed per player, a refresh batch every 90 s, good deals taken by "other buyers", at least 5 listings at $30 or less. `BuyListing` checks: listing in your feed, you're within 14 studs of your own desk, fewer than 10 parcels on the way, room in the inventory, cash. It then charges through `WalletService` and saves an `Order` (M4 delivers it).
- `PlotService` clones the bedroom onto all 6 plots at start; `getBedroom`, `getPcAnchor`.
- `WalletService`: `GetLedger` for the Bank app.
- `DebugHook`: `market`, `marketRefresh`, `marketRebuild`, `takeSoon`, `buy`, `orders`, `clearOrders`, `setXp`.
- Tests: `ListingGenerator_Test` (12 cases). 65 tests in total.

**Client**
- `PCController`: the prompt shows only on your own plot. Using it freezes movement, tweens the camera to the monitor and opens the desktop. Shut down, Back (Backspace / gamepad B), walking away, dying or respawning closes it and restores everything.
- `MovementController.freeze(reason)`: stops walking, jumping and sprint. With the Input Action System on there is no PlayerModule to disable, so it goes through the Humanoid.
- `DesktopController`: BIOS boot on the first open each session (then a quick fade), desktop icons, draggable windows (mouse and touch) that shrink to fit small screens, focus and z-order, a taskbar with window buttons, cash and clock, and confirm dialogs. Back closes the top pop-up, then the top window, then the PC.
- `UI/Retro`: the retro kit (bevels, buttons with hover/press/selection states, fields, category tiles, star rating).
- Apps: **KerbSide** (tabs incl. locked ones, sort, feed with condition / seller ★ / age / price, detail panel with specs or a junk PC's contents and missing part, market estimate, Buy with confirm; wide = side by side, narrow = one at a time), **Bank** (balance, lifetime earned, balance graph, history), and **My Listings** and **Messages** as placeholders until M7.
- `MarketController`: client feed cache, validates everything from the server.
- HUD stats and the menu rail hide while the PC is open; toasts stay visible.

**Self-test (Studio MCP playtest, 1 client, real DataStores)**
- Unit tests: 65 run, 65 passed (before and after the UI work).
- Six plots got bedrooms; the Use PC prompt was enabled only on my plot (Plot1).
- E at the desk: camera moved to the monitor, BIOS boot, desktop. WalkSpeed 0 while open.
- KerbSide: 24 level-1 listings; selected an Ostrava Harbor 4 ($23), confirmed. Cash went from $150 to $127, a Pending order with 1 item and a Small box was saved, a replacement listing appeared, and a success toast showed.
- Server checks: buying 40 studs from the desk → "Use the PC in your own bedroom to buy."; unknown id → "That listing is gone."; wrong argument types or counts → dropped. (Teleporting away also auto-closed the PC.)
- Bank showed $127 and the purchase line. Backspace closed Bank, a second Backspace closed the PC. Camera, walk speed 16, jump, HUD and touch controls all came back.
- At level 4 (debug): 5 junk PCs in the feed. The Junk PCs tab filtered them; the detail showed the contents and the missing part.
- Forced a good-deal takeover on the selected listing: "Gone: someone else bought that." and a new listing filled the slot. Forced refresh: the feed stayed at 24 and the countdown reset. Sort cycled; dragging the title bar moved and clamped the window.
- Output: no errors or warnings from our scripts.
- Afterwards my test save was put back: XP 0, no orders, $150 (a Debug ledger entry covers the refund).

**Owner playtest (2026-12-20):** passed. PC, KerbSide, buying and Bank work; junk PCs checked at level 4 via `setXp` (the Server command bar didn't respond while collaborators were in the live session, see KNOWN_ISSUES).

**How to playtest M3**
1. Rojo connected (`start-rojo.command` / `start-rojo.bat`), then Play.
2. Walk into the bedroom (the door faces the street) to the desk on the back wall and press **E** ("Use PC"). Gamepad: X. Mobile: tap the prompt.
3. Expect: the camera glides to the monitor, a short BIOS screen with a hard-drive sound and a startup chime, then the teal KerbOS desktop. Your HUD stats hide, and you can't walk.
4. Open **KerbSide**. Try the tabs (GPUs, Cases, Coolers and Junk PCs are greyed until you level up and show "Reach level N"), cycle **Sort**, click a listing, and read the details.
5. Press **Buy**, then **Buy** in the dialog. Expect: cash goes down (taskbar and later the HUD), a toast "Bought … arrives in about N s", and the listing is replaced. (The parcel itself arrives in M4; the order is saved now.)
6. Open **Bank**: your balance and the purchase appear. Drag a window by its title bar; click a taskbar button to bring a window forward.
7. Press **Backspace** (gamepad B) to close windows one by one and then the PC, or use **Shut down**. Walking away also closes it.
8. Wait about 90 s with KerbSide open: a few listings disappear and new ones slide in ("New listings in …" counts down).
9. Phone check (Device Emulator, e.g. iPhone landscape): windows fill the screen, KerbSide shows the list and the details one at a time with a "< Back to listings" button, and the window close button is big.
10. Optional (Server command bar during Play): `game.ServerScriptService.Server.DebugHook:Invoke("setXp", game.Players:GetPlayers()[1].UserId, 240)` jumps to level 4 to see junk PCs; set it back to 0 afterwards.

## 2026-12-20 · M2 part catalog and inventory
**Shared** (`src/shared`)
- `PartCatalog`: 67 parts (14 CPUs, 11 boards, 9 RAM, 8 GPUs, 7 storage, 7 PSUs, 6 cases, 5 coolers), tiers 1–4, all fictional (GPU names are now Zephra Breeze/Gale/Tempest/Cyclone and Brightline Glow/Flare/Blaze/Nova). `get`, `all`, `byCategory`, `isUnlocked`, `displayName`.
- `Valuation` (pure): condition multipliers, `partValue`, `pcValue` (build bonus, case premium, noise, hidden-fault penalty), `benchmarkScore` (0–1000).
- `Compatibility` (pure): `canInstall`, `canRemove`, `canClosePanel`, `requiredWatts`, with a plain-English reason for every refusal.
- `Types`: part types and the client-safe `PartView`. New Config modules: `Catalog`, `Valuation`, `Build`, `Inventory`.
- `Net`: `GetInventory` (rate-limited) and `InventoryDelta`.

**Server**
- `InventoryService`: add / remove / get / list / reveal parts, inventory cap, saves on change, drops saved parts missing from the catalog. The true condition and faults never leave the server.
- `DebugHook`: `grantPart`, `removePart`, `revealPart`, `inventory`; `readStored` now reports the saved part count.
- `Tests/`: a unit-test runner and 53 tests (PartCatalog, Valuation, Compatibility).

**Client**
- `InventoryController`: loads the inventory after the save loads, applies deltas, validates incoming data. No inventory UI yet (that comes with the PC apps and shelves).

**Self-test (Studio MCP, real DataStores)**
- Unit tests: 53 run, 53 passed.
- `luau-lsp analyze` strict: 0 errors.
- Granted 3 parts (one listed Good but really Poor, with a fault). Client payload only had `uid, partId, condition, revealed`; the bad RAM showed "Good". Unknown part ids are refused.
- Reveal sent a delta showing the true condition; remove sent a removal delta; removing twice returns false.
- Stopped and replayed: inventory came back with the removed part gone, the reveal kept, and the hidden fault still on the server. Save showed 2 parts.
- `GetInventory` spam: 3 answered, the rest rejected.
- Test parts removed afterwards; your save is back to 0 parts and $150. Console clean apart from one deliberate debug warning.

**Owner playtest (2026-12-20):** passed. Unit tests run from the Server command bar: 53/53 pass. Sprint works on keyboard (controller and mobile not reported).

**How to playtest M2** (there's no inventory screen yet, so this uses the Server command bar during Play)
1. Play. In the Server command bar: `print(require(game.ServerScriptService.Server.Tests.RunUnitTest)())` → the Output should end with `[SUMMARY] 53 run, 53 passed, 0 failed`.
2. `local p = game.Players:GetPlayers()[1]; print(game.ServerScriptService.Server.DebugHook:Invoke("grantPart", p.UserId, "cpu_quorin_duet_d210", "Good"))` prints a part id.
3. Stop, Play again, then `print(#game.ServerScriptService.Server.DebugHook:Invoke("inventory", game.Players:GetPlayers()[1].UserId))` → 1 (the part survived the rejoin).
4. To clean up: `local h = game.ServerScriptService.Server.DebugHook; local id = game.Players:GetPlayers()[1].UserId; for _, r in h:Invoke("inventory", id) do h:Invoke("removePart", id, r.uid) end`.

## 2026-12-20 · Sprint, strict type check, cleanup
- **Sprint** (GDD §13.1): hold Left Shift; gamepad click left stick (toggle, ends when you stand still); mobile SPRINT toggle button above the jump button. Walk 16 / sprint 26 in `Config.Movement`, tweened speed, FOV 70 → 78. Unlimited, no stamina.
- New `Gameplay` InputContext (`SprintHold`, `SprintToggle`); `InputController.bindUiButton` for touch bindings.
- "Can sprint" flag: `MovementController.blockSprint(reason)` (client) and the `SprintBlocked` player attribute (server).
- **Shift Lock disabled**: `StarterPlayer.EnableMouseLockOption` set to false in Studio (the only change outside our folders, as requested).
- Deleted the Rojo `Hello` stub. Ran `luau-lsp analyze` in strict mode: fixed 12 type errors (Trove, Components, Loading/Toast controllers, DataService, server boot); now 0 errors.
- Slider values are rounded so saved settings don't carry float noise.

**Self-test:** Shift → speed 26 and FOV 78, release → 16 / 70. Server `SprintBlocked` stops a held sprint and it resumes when cleared. iPhone 17 Pro simulator: SPRINT button 56 px, centred 12 px above the jump button, no overlap; tap toggles on (orange, 26) and off. Rejoin with real DataStores (API access now on) kept cash and settings. No errors or warnings. Gamepad L3 could not be simulated by the test tools; please test with a controller.

**How to playtest sprint**
1. Play. Hold W + Left Shift: you speed up and the view widens slightly; release Shift to slow down. Shift should no longer toggle Shift Lock.
2. With a controller: click the left stick while moving to sprint; stop moving and it turns off.
3. Device Simulator → a phone → Play: a round SPRINT button sits above the jump button. Tap to toggle (it turns orange while on).
4. Server command bar during Play: `game.Players:GetPlayers()[1]:SetAttribute("SprintBlocked", true)` → sprint stops and won't start; set it to `nil` to allow it again.

## 2026-12-20 · M1 project skeleton and saving
**Server** (`src/server`)
- `init.server.luau` boots services in order: Data → Wallet → PlayerState → Settings → Plot → Debug.
- `Vendor/ProfileStore.luau`: ProfileStore by loleris, commit 9580f7c, unchanged except a header comment. Apache-2.0; license in `third_party/`.
- `Data/ProfileTemplate`, `Data/Migrations` (schema v1, migrations run on a copy).
- `Services/DataService`: session-locked profiles, autosave 30 s, save on leave, BindToClose (via ProfileStore), kick message if the save is opened elsewhere, temporary profile and warning if loading fails.
- `Services/WalletService`: the single cash writer, with ledger (max 200 entries) and lifetime earnings.
- `Services/PlayerStateService`: Cash / XP / Level / Rating attributes and the `GetInitialData` remote.
- `Services/SettingsService`: validated `UpdateSettings`.
- `Services/PlotService`: 6 plots, owner sign, spawn on own plot, `isOwner`.
- `Services/DebugService`: Studio-only `DebugHook` (addCash, spendCash, summary, saveNow, readStored).
- `Util/NetServer` (rate limit → validate → handle, rejection counters), `Util/RateLimiter`.

**Shared** (`src/shared`)
- `Config/*`, `Theme`, `SoundConfig`, `Types`, `Progression`, `Net`, `Util/{Signal,Trove,Guard,Format,TweenUtil}`.

**Client** (`src/client`)
- `init.client.luau` boot sequence; controllers: UI (per-group UIScale, touch minimum), Sound (Music/SFX groups, preload, music fade), Input (Input Action System contexts, menu stack with Back), ClientState, Loading, Toast, HUD, Settings; `UI/Components` (button, slider, label, panel).

**Studio** (only new, clearly named instances)
- `ReplicatedStorage.Assets.Templates.PlotBase` (72×72 pad, curb, path, owner sign, spawn point).
- `Workspace.Plots.Plot1–6` (two rows of three facing a central street).

**Self-test (Studio MCP playtest, 1 client)**
- Spawned on Plot1, HUD showed $150, level 1 (0/40 XP), rating 3.0; Plot1 `OwnerUserId` set.
- addCash 25 / spendCash 10 → $165 with 2 ledger entries; overspend refused; `saveNow` + `readStored` returned cash 165 (Studio mock store, as API access is off).
- 4 toasts sent: 3 shown, the 4th queued and shown after the first left.
- Settings: opens from the gear, UI scale +10% applied to the HUD, closed with Backspace, server stored `uiScale = 1.1`.
- Bad `UpdateSettings` calls (string, NaN, out of range, extra arg) all rejected; 10-call spam rate-limited.
- All sounds loaded; music playing. No script errors or warnings in the output.
- Fixed during testing: the settings button sat in the top-right corner, where Roblox's player list swallows clicks; it moved to a left menu rail. "✕" glyph missing in Builder Sans; changed to "X".

**How to playtest M1**
1. Make sure `start-rojo.bat` is running and the Rojo plugin is connected; then press Play in Studio.
2. Expect: a dark "PC FLIP TYCOON" loading screen with a tip, then a fade to your plot. HUD top-left shows $150, level 1, ★ 3.0; music starts.
3. Click the gear on the left edge: settings open with a dim background. Drag or use −/+ on each slider; music and SFX volume and UI size change instantly. Close with X, a click outside, or Backspace (gamepad B).
4. Persistence (needs Game Settings → Security → "Enable Studio Access to API Services" on): change a setting, stop, Play again; it should stick. In the command bar during Play (Server view): `game.ServerScriptService.Server.DebugHook:Invoke("addCash", game.Players:GetPlayers()[1].UserId, 100)` → the HUD counts up with a "+$100" float; stop and Play again → cash is still higher.
5. Two players: Test tab → Clients and Servers → 2 players. Each spawns on a different plot, and the signs show their names.
6. Output should show no red or yellow lines from our scripts.

## 2026-12-20 · M0 project setup and design docs
- Committed CLAUDE.md (project brief) and the two launcher scripts (`start-claude.bat`, `start-rojo.bat`).
- Inspected the Studio place: default Baseplate and SpawnLocation, Rojo stub scripts (`Server`, `Client`, `Shared.Hello`), nothing else.
- Added `docs/GDD.md` (systems, data schemas, UI screens, economy tables, unlock flow) and `docs/PLAN.md` (milestones M0–M12, open questions).
- No game code or Studio changes yet.

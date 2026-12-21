# Project: PCFlipTycoon (working title), a Roblox PC-flipping tycoon (EARLY GAME ONLY)

This file is the project brief. Every Claude Code session on this project, by either collaborator, follows it.

## Your role
Act as a senior Roblox engineer and game designer. Build the first three stages of this game to a shippable, polished standard, not a prototype. Quality bar: front-page Roblox tycoons like "Build an AI" (Lucky Loop). That means an in-world computer you shop from, physical boxes delivered to your plot, satisfying hands-on building, and a calm, readable tycoon rhythm.

## The fantasy
The player starts as a broke teenager in a small bedroom with an old desktop and $150. They scroll a second-hand marketplace on their in-game PC, buy cheap used parts from roughly the 2008–2015 era, build working PCs by hand, list them for sale, haggle with NPC buyers and reinvest. Later the game grows into a garage workshop, supplier contracts, a store chain and finally a hardware monopoly. In this task, build ONLY Stages 1–3 below, but design the data structures so later stages can be added without rewrites.

## Our setup (read carefully)
- This is an EXISTING Team Create place owned by a Roblox group. Two people work on it, and both may use Claude Code at different times.
- Before changing anything, inspect the place through the Roblox Studio MCP tools and summarize what's already there (services, folders, models, scripts). Never delete, rename, move or restructure existing instances or scripts without asking me first.
- Rojo is already set up in this folder (rokit.toml, default.project.json). Rojo manages ONLY these three folders:
  - src/shared -> ReplicatedStorage.Shared
  - src/server -> ServerScriptService.Server
  - src/client -> StarterPlayer.StarterPlayerScripts.Client
  Don't add other services, properties or mappings to default.project.json without asking.
- Write and edit all scripts as files in src/. Use the Studio MCP tools only for building geometry and UI in the place, inspecting the game, running test code and playtesting, never for editing scripts that Rojo manages.
- The code lives in a private GitHub repo (Legion-5/PCFlipTycoon). At the start of every session, pull the latest changes. After each milestone (or when I say I'm stopping), commit with a clear message and push.

## Tech rules
- --!strict in every file (except vendored third-party code in src/server/Vendor, kept unchanged). Layout: src/server (Services), src/client (Controllers, UI), src/shared (Config, Types, Util). One module per system.
- The server is in charge: it owns cash, inventory, listings and offers, and it checks every RemoteEvent and RemoteFunction (argument types, rate limits, ownership, distance). Never trust the client with prices or money.
- Saving: ProfileStore (or an equivalent session-locked DataStore wrapper) with a versioned schema and a migration function. Autosave, save on leave, and handle BindToClose.
- Every number you might tune (prices, timers, offer odds, XP curve, unlock costs) lives in src/shared/Config. No magic numbers in game logic.
- Parts come from data: a PartCatalog module defines every part with id, category, brand, name, tier, base value, wattage, socket, RAM type, form factor, performance score and rarity.
- Brand, product and website names are FICTIONAL but should feel recognizable. Copy real-world naming PATTERNS, never the names: series plus model number for GPUs, 3/5/7-style CPU tiers, spec-style RAM and PSU names (DDR3-1600, 650W Bronze). Never use a real brand or product-line name, a near-misspelling or sound-alike of one, a real logo or slogan, or a real model number (trademark risk on Roblox). Brand colors may hint at the real company but shouldn't copy its exact shade or trade dress. Every part gets a short plain-English tag, like "mid-range 2014 gaming card".
- Placeholder art uses Parts and unions, but it should look intentional: one palette, correct scale, good lighting. Put every new model in a clearly named folder (e.g. ReplicatedStorage.Assets) so we can swap in real meshes later. Don't overwrite existing models.
- Must work on PC, mobile and controller: UI scales, touch targets are at least 44px, interactions use ProximityPrompts, and input goes through the Input Action System (InputContext / InputAction / InputBinding, one binding per device), not ContextActionService. Workspace.PlayerScriptsUseInputActionSystem is Enabled in the place.
- Up to 6 players per server, each given their own plot. Other players can visit and look but can't touch your things.

## Stage 1: The Bedroom (first ~20 minutes)
1. IN-GAME COMPUTER: Walk to the desk, use the "Use PC" ProximityPrompt, and the camera tweens to the monitor. A full-screen retro desktop opens (taskbar, clock, draggable windows, boot sound). Apps:
   - Marketplace (a fictional used-goods site): a scrolling feed of used parts and whole "junk PCs". Each listing shows an icon, title, price, condition (Broken/Poor/Fair/Good/Mint), seller rating and time posted. Filter by category; sort by price or newest. Listings refresh on a timer, and good deals get bought by "other buyers" if the player waits too long. Some listings are misleading (worse condition than described), and that risk is higher with low-rated sellers.
   - My Listings: PCs and parts the player is selling, plus incoming offers.
   - Messages: buyer chats and offers.
   - Bank: balance, transaction history and a small earnings graph.
2. DELIVERY: Purchases arrive as cardboard boxes at the bedroom door after a short delivery timer, with a doorbell and a notification. The player picks up a box (carry pose), takes it to the bench and opens it: a tape-rip sound, the flaps tween open and the part pops out. Empty boxes can go in the trash for a few dollars.
3. BUILDING: A bench holds an open PC case. In build mode the camera focuses on the case, and compatible slots light up while the player holds a part. Click or tap to install, with a snap tween and a click sound. Rules: motherboard, then CPU (socket must match), then cooler, then RAM (DDR type and slot count must match), then GPU, then storage, then PSU (wattage must cover total draw), then close the panel. Show clear red/green messages that explain WHY a part doesn't fit. Parts can be removed again.
4. TESTING: "Power On" starts POST: a beep, fans spin, the monitor shows a BIOS-style screen, then a benchmark score. Faulty parts from bad listings cause symptoms (no boot, artifacting, random shutdown), so the player finds the fault by swapping parts.
5. VALUE AND SELLING: Market value = part performance + condition + a build-quality bonus (cable management, cleaning), plus some random market variation. The player sets an asking price with a slider that marks market value. NPC buyers send offers over time. Buyer types: Lowballer, Fair, Impatient, Collector and Scammer (asks you to ship before paying; the game teaches you to decline). The player can Accept, Counter or Decline; counters use each buyer's hidden patience meter. Pricing above market brings fewer and slower offers.
6. PICKUP: After the player accepts, the NPC buyer walks to the door and carries the PC away. Show a cash popup with a cha-ching sound and update reputation.
7. PROGRESSION: Cash, Seller Rating (stars, affected by honesty and quality) and XP/level. Every part category and junk PCs are buyable from level 1; leveling up unlocks higher-TIER parts (never whole categories, which would softlock new players).

## Stage 2: The Garage
- The unlock is an event: a phone message from a relative offering their garage, a short camera fly-through, and the plot expands to attach the garage.
- More workbenches (start with 2, buy up to 4) so several PCs can be built at once.
- Shelving with limited capacity for loose parts and boxes. The inventory UI matches the physical shelves.
- A hand cart for carrying several boxes at once.
- Refurb station: clean dust (scrubbing minigame), replace thermal paste (spreading minigame), fix bad capacitors. Each one raises the part's condition.
- Junk lots: buy cheap bulk e-waste lots or mystery bundles, strip them for parts, and sell spare parts individually.
- A part-tester bench that checks one part's health before you install it.
- Upgrades: faster delivery, more listing slots, and better market insight (price history charts).

## Stage 3: First supplier deal (end of early game)
- Unlocks at a reputation threshold, when a small regional supplier emails the player.
- Contract UI: choose a supplier, part categories, quantity per delivery, delivery frequency, discount %, contract length and a cancellation penalty. Contracts deliver pallets to the garage automatically.
- This introduces the business layer. End with a teaser for the next stage (a storefront) marked "Coming soon".

## Economy targets
Choose the unlock costs and values yourself so these timings hold. Write a script that simulates a typical player and prints the timeline.
- First purchase within 60 seconds of joining.
- First PC sold within about 5 minutes.
- Garage unlocks at about 25–35 minutes of play.
- First supplier contract at about 60–90 minutes.
- No softlocks: if cash plus sellable inventory is less than the cheapest buildable PC, offer a "fix a neighbor's PC" side job.
- While offline, listings keep getting offers (capped), and a "While you were away" summary shows them when the player rejoins.

## Onboarding
First-time players get a guided, skippable tutorial with arrow beams and highlights: use the PC, buy a junk PC listing, pick up the box, install the missing RAM stick, boot it, list it, accept an offer. Show only one instruction at a time. After the tutorial, keep an objective tracker in a corner of the screen.

## Polish (must-haves)
- Every action gives feedback: tweened UI (nothing appears instantly), sounds (all IDs kept in one SoundConfig), particles where they fit, floating "+$" numbers, and hover and press states on buttons.
- One UI design system in a Theme module: fonts, colors, corner radius and spacing. Use a clean modern style for the HUD and a retro old-OS style only inside the in-game computer.
- A toast notification system with a queue. Settings for music volume, SFX volume and UI scale. A loading screen and a smooth first spawn.
- No errors or warnings in the output during a full playthrough. Handle players leaving mid-action, server shutdowns and missing data cleanly.
- Performance: use events instead of per-frame loops where possible, and clean up every connection with a Trove/Maid pattern.

## Art and audio assets (ForgeGUI): conserve credits
We have a ForgeGUI account (AI asset generator: icons, GUI art, thumbnails, sound effects, music, 3D models). Its credits are limited and cost real money, so treat every generation as expensive.

When to use it
- NOT before the core loop works. Until the "art and audio pass" milestone, use placeholders only (Parts, simple Frames, text labels, solid-color icons). The one exception: a single style test (one asset) when I ask for it.
- Use it only for assets players actually see and where quality matters: marketplace part icons, the in-game PC's app icons/wallpaper, key HUD icons (cash, rating, XP), the game icon and thumbnails, and sounds that can't be found for free.
- Don't use it for anything a free source covers. Order of preference for every asset: 1) something already in our ForgeGUI personal library or project (search it first), 2) the free Roblox Creator Store / Toolbox (sounds especially), 3) ForgeGUI's public library search, 4) a new ForgeGUI generation, last.
- 3D models are the most expensive: none in Stages 1–3 unless I approve a specific one (e.g. a hero PC case model).

How to spend
- Keep docs/ASSETS.md as the single list of art and audio needs: for each, what it's for, size, source chosen (free / library / generate), status, and the final asset ID. Write every needed asset there first; never generate ad hoc mid-milestone.
- Lock a style first: create one ForgeGUI style for the game (clean, readable, slightly retro-tech, consistent palette from the Theme module) and generate ONE test asset with it. Show me, wait for my OK, then reuse that same style for everything so nothing has to be regenerated for being off-style.
- Batch: generate in small, planned batches from ASSETS.md (e.g. all CPU icons together), not one-offs.
- Before ANY paid ForgeGUI call, tell me what you'll generate, how many, and the estimated credit cost, and wait for my OK. Search, listing, status and style-reading calls are fine without asking.
- Never regenerate or "try another version" without asking. If a result is close, tweak it in Studio (color, crop, UIGradient, ImageColor3) instead of regenerating. Never retry a job whose outcome is unknown.
- Prefer one sprite sheet / icon set generation over many single icons when ForgeGUI supports it.
- If ForgeGUI reports insufficient credits, stop all paid calls and tell me.
- If the ForgeGUI tools aren't available in your session, don't stall: add the requests to docs/ASSETS.md with ready-to-use prompts and keep building with placeholders; I'll generate them.

Uploading
- The game is owned by a Roblox group, so images and sounds must be uploaded under the group (or be public Creator Store assets), or they may not load in game. Record every final asset ID in ASSETS.md and in the relevant Config module (SoundConfig, an IconConfig, etc.), never hard-coded in scripts.

## How to work
1. First: commit this CLAUDE.md and push it. Then inspect the existing place through the Studio MCP and report what you find.
2. Before writing game code, write docs/GDD.md (systems, data schemas, list of UI screens, economy tables, unlock flow) and docs/PLAN.md with numbered milestones. Ask me about anything unclear, and wait for my OK.
3. Build one milestone at a time, in this order: project skeleton and saving, part catalog and inventory, in-game PC and marketplace, delivery and boxes, building and compatibility, testing/POST, listings, offers and negotiation, progression and onboarding, Garage, suppliers, an art and audio pass (ForgeGUI, following the credit rules above), a polish pass, the balance simulation.
4. After each milestone: playtest it yourself through the Studio MCP where you can, fix what you find, summarize what changed, give me exact steps to playtest it, commit and push, then STOP until I report back.
5. Keep README.md (the progress board), docs/CHANGELOG.md and docs/KNOWN_ISSUES.md up to date, and mark in docs/PLAN.md which milestones are done, so whichever of us opens the next session knows where things stand.
6. If something is unclear mid-build, choose whatever feels best to a typical Roblox player and note the choice in the GDD.
7. Whenever a milestone adds something that will need real art or sound, add it to docs/ASSETS.md as you go (with placeholder in use), so the art and audio pass is one planned batch.
8. At the start and end of every session, follow HANDOVER.md sections 5 and 6.

# Art and audio assets

The single list of art and audio the game needs (CLAUDE.md, "Art and audio assets"). Add every need here as soon as a milestone uses a placeholder for it. Nothing gets generated ad hoc: the art and audio pass (PLAN M11) works through this list in planned batches.

**Source order:** 1) our ForgeGUI library/project → 2) free Creator Store / Toolbox → 3) ForgeGUI public library → 4) new ForgeGUI generation (ask first, with count and credit estimate).
**Style:** ForgeGUI style **"PCFlipTycoon" v2, minimal** (v1 was less minimal) (style id `099b0524-3a61-4367-9580-9211f0be0972`), created 2026-12-21 from the owner's reference render of the plots (soft low-poly 3D, matte sage / off-white / slate blue, wood and cardboard, amber accent F2A33A). Reference image asset `5ee8f936-893b-44d7-9343-688b2918c7d7`. Use type `icon_gfx` with `style_application: text_and_images` so the reference image applies.
**Style test (2026-12-21):** one `Part_GPU` icon, job `92cd8cce-7742-4ecf-b026-d9d8b8a57b5d`, saved locally as `concepts/forgegui/style_test_part_gpu.png` (1024×1024, no watermark). Owner asked for a minimal style for the whole game (GDD 12), so the style was revised to v2.
**Part icon sheet (2026-12-21):** one 3×3 sheet of all 9 part icons in style v2, job `685a0edc-7036-4852-b072-004d1b681cb2` (about 2,000 credits each image on the Free plan: 10,000 → 7,986 after the test). Sheet at `concepts/forgegui/part_icon_sheet_3x3.png`, sliced to 256×256 files in `concepts/forgegui/icons/` (named by iconKey). Owner approved the set on 2026-12-21 and uploaded it under the group (Group 967590139, checked in Studio). **These icons are interim:** when the Blender models arrive (PLAN.md, Blender model update), each part's look will change and vary by brand and tier, so the icons may be redone to match, ideally rendered from the final models. Keep icons behind IconConfig keys so swapping them needs no code change. IDs are in `src/shared/IconConfig.luau`.
**Upload:** under the Roblox group (or public Creator Store assets). Record final IDs here and in Config (SoundConfig / IconConfig), never in scripts.

Status: `placeholder` (in game, temporary) · `chosen` (source picked, not in game) · `final` (in game, ID recorded).

## High priority for the art pass
| Asset | Used for | Placeholder now | Source plan | Status |
|---|---|---|---|---|
| **Better PC case and part models** (owner request 2026-12-21) | the bench, the sale corner, buyers carrying PCs: what players look at most | blocky models built from Parts (`PartVisuals`), brand colours from `BuildLayout` | Blender models from the third contributor (see "Blender update" below and the brief in PLAN.md). Cases first, then graphics cards, motherboards and coolers | needed, not started |

## Images: HUD (M1)
HUD sheet (2026-12-21): one ForgeGUI 3×3 sheet in style v2 (brief only, no reference image), job `e797775b-0627-4994-afb2-e49a8aad8e4a`, background cut out locally. Files in `concepts/forgegui/hud/`. Uploaded under the group; **IconConfig uses the Image IDs below, not the Decal IDs Asset Manager lists** (a Decal ID doesn't load in an ImageLabel). Hud_Store (image 138085603470557) waits for the M14 store button.

| Asset | Used for | Size | Placeholder now | Source plan | Status | Final ID |
|---|---|---|---|---|---|---|
| Cash icon | HUD cash pill badge | 64×64 | "$" text on accent circle | library → generate (icon set) | final (Hud_Cash) | 100880681464788 |
| Tutorial pointer | Guide players to the desk, parcel and bench | 64×64 | Arrow glyph and Beam | Free icon set or retain glyph | final (Hud_Pointer) | 105571436728573 |
| Level-up banner | Show unlocked parts | 512×128 | Theme frame and text | Keep live text, free decorative frame | badge added (Hud_Level); frame keeps live text | 92104371773636 |
| Jobs icon | Neighbour help on KerbOS | 64×64 | JOB text tile | Shared desktop icon sheet | placeholder | |
| XP / level icon | HUD level badge | 64×64 | level number on purple circle | keep number; maybe a frame | pill keeps the number; Hud_Level used on the level-up banner | 92104371773636 |
| Rating star | HUD rating badge, star ratings in apps | 64×64 | "★" text glyph | Creator Store / icon set | final (Hud_Star) | 70369219742318 |
| Settings gear | Left rail settings button | 64×64 | "⚙" text glyph | icon set | final (Hud_Settings) | 83750244601907 |
| Sprint icon | Mobile SPRINT toggle | 64×64 | "SPRINT" text | icon set (running shoe / chevrons) | final (Hud_Sprint) | 112296083123618 |
| Truck icon | Express Delivery in the Store | 256×256 | none | drawn locally, flat 2D, no credits | final (Hud_Truck) | 140607757890534 |
| Close icon | Panel close buttons | 48×48 | "X" text | icon set | final (Hud_Close), HUD-style close buttons only; KerbOS keeps its retro X | 103626218072474 |

## Images: branding
| Asset | Used for | Size | Placeholder now | Source plan | Status | Final ID |
|---|---|---|---|---|---|---|
| Game logo | Loading screen title | 1024×512 | "BUILD A PC / EMPIRE" text | kept as styled text (minimal style, no credits) | final (text) | |
| Game icon | Experience icon | 512×512 | none | ForgeGUI style v2, job `206b9111-d8d2-4963-abed-ba23e7585d11`, then a free local colour boost: `concepts/forgegui/game_icon_hero_pc_punchier.png` | chosen, owner uploads on the Creator Dashboard | |
| Thumbnails | Experience page | 1920×1080 ×3 | none | 2 made with gflow (Nano Banana 2.1, 1376×768, ForgeGUI art as references, title "BUILD A PC EMPIRE"): `concepts/gflow/thumbnail_a.jpg`, `thumbnail_b.jpg`; the owner's plots render can be a third | chosen, owner uploads on the Creator Dashboard | |

## Images: part icons (M2 data, shown from M3)
Each catalog part has `iconKey = "Part_<Category>"` (`src/shared/PartCatalog.luau`), so one icon per category covers all 67 parts. The future IconConfig maps these keys to asset IDs.

| iconKey | Used for | Size | Placeholder now | Source plan | Status | Final ID |
|---|---|---|---|---|---|---|
| Part_CPU | marketplace, inventory, shelves | 128×128 | coloured tile with a short code ("CPU"), colours in `Theme.Retro.Category` | one icon set / sprite sheet of all 8 | final (interim, see Blender note) | 102741665985168 |
| Part_Motherboard | 〃 | 128×128 | 〃 | 〃 | final (interim, see Blender note) | 71595575369952 |
| Part_RAM | 〃 | 128×128 | 〃 | 〃 | final (interim, see Blender note) | 77091981059254 |
| Part_GPU | 〃 | 128×128 | 〃 | 〃 | final (interim, see Blender note) | 123014017965825 |
| Part_Storage | 〃 | 128×128 | 〃 | 〃 | final (interim, see Blender note) | 77931200682541 |
| Part_PSU | 〃 | 128×128 | 〃 | 〃 | final (interim, see Blender note) | 94514794451024 |
| Part_Case | 〃 | 128×128 | 〃 | 〃 | final (interim, see Blender note) | 135351391076171 |
| Part_Cooler | 〃 | 128×128 | 〃 | 〃 | final (interim, see Blender note) | 121176784055391 |

| JunkPC | marketplace junk-PC listings | 128×128 | grey tile "PC" | same icon set | final (interim, see Blender note) | 98918944845759 |

Brand colours for icons and models are in `BuildLayout.BrandColor` and `BrandTrim` (they hint at real companies; never copy a real logo or exact shade).

Optional later: per-tier tints (via `ImageColor3`, no extra assets).

## Images: planned (later milestones, listed early so batches can be planned)
| Asset | Milestone | Notes |
|---|---|---|
| In-game PC app icons (KerbSide, My Listings, Messages, Bank, Diagnostics) | M3, M6 (placeholder in) | 72×72 tiles with "KS / SELL / MSG / BANK / TEST" text, colours `Theme.Retro.AppColors`; want one retro icon set |
| KerbOS wallpaper / logo | M3 (placeholder in) | big faint "KerbOS" text on teal; a small pixel logo would do |
| Monitor idle screen | M3 (placeholder in) | SurfaceGui text "KerbOS / press any key" on the desk CRT |

## Interaction prompts
| Asset | Used for | Placeholder now | Source plan | Status |
|---|---|---|---|---|
| Key cap / touch "tap" icon | prompt cards (`PromptController`) | amber rounded square with the key letter; gamepad uses Roblox's own button images | Hud_Tap on touch (image 79690399403728) | final |

## Animation and 3D (M4–M12)

Studio generated the six R15 clips. The Graph Editor combines them in PCFlipActions. Group 967590139 owns all seven assets. The runtime IDs live in `src/shared/AnimationConfig.luau`.

| Asset | Use | Playback | Final asset ID |
|---|---|---|---|
| PCFlipActions | Player upper body | Graph | 74279579930891 |
| Carry | Hold a parcel | Loop 3.2 s | 99283408120330 |
| Type | Desk PC | Loop 1.6 s | 92080689490507 |
| OpenBox | Tear open a parcel | Once 2.0 s | 82289912095562 |
| Install | Push a part into place | Once 1.5 s | 81518571498266 |
| Remove | Pull a part out | Once 1.5 s | 130933586804744 |
| PowerOn | Press the button | Once 1.5 s | 103096060840687 |


| Asset | Used for | Placeholder now | Source plan | Status |
|---|---|---|---|---|
| Cardboard boxes S / M / L | parcels (M4) | Parts in `Assets.Boxes` (body, flaps, tape, label) | keep Parts; maybe a cardboard texture (Creator Store) | placeholder |
| Buyers (5 looks), walk and carry animation | pickup (M7) | default R15 bodies in plain colours (`BuyerService`), Roblox's default walk, no carry pose | free Creator Store clothing/hair; carry animation shared with the player's | placeholder |
| Sale corner mat and price tags | listings (M7) | a dark mat Part and a text tag, made in code | keep, maybe a small sign | placeholder |
| Unboxed part pop | opening a box (M4) | coloured block + name label | real part models from `Assets.Parts` (M5) | placeholder |

## Audio (M1, all free Creator Store, in `src/shared/SoundConfig.luau`)
Every sound is currently a free Creator Store sound. **Owner listen-check 2026-12-21: all 8 community uploads approved, none replaced.** No generation planned unless a sound can't be found for free.

| Key | Status | Note |
|---|---|---|
| UI.Click / Open / Close | final (Roblox) | |
| UI.Hover | final (community, approved 2026-12-21) | |
| UI.Toast / Error | final (ProSoundEffects) | |
| UI.Success / LevelUp | final (community, approved 2026-12-21) | |
| UI.Cash | final (ProSoundEffects) | |
| PC.* | chosen | M3 uses PowerButton (open/close PC), HardDrive and Startup (first boot); M6 adds PostBeep, PostBeepLong (same sound, slowed), Fan and ShortCircuit; ErrorBeeps is unused. Fan, HardDrive and ShortCircuit are community uploads, approved 2026-12-21 |
| Delivery.* | in use (M4) | Doorbell (3D at the door bell), BoxPickUp, BoxDrop, TapeRip (community, approved 2026-12-21), Trash |
| Build.PartSnap / PartRemove | chosen | used from M5 |
| Build.Handle / Screw / Lever / Clip / Plug / Paste / Panel | in use (M12 phase 3) | Pro Sound Effects clips, cut with `region` in SoundConfig. **Owner listen-check pending** |
| Phone.Vibrate | chosen (community, approved 2026-12-21) | used from U1 (phone) |
| Music.Bedroom / Garage | final (APM) | Garage used from M9 |

## Blender update · third contributor, when available

See [model and export brief](PLAN.md#blender-model-update). Use the existing models as size references. Record each accepted export, group asset ID and import check here.

| Set | Reference size | Source | Status | ID |
|---|---|---|---|---|
| All catalog parts including stock coolers, HDD and SSD variants | BuildLayout and generated templates | Original Blender files | Planned, generated parts in use | Pending |
| Fasteners, leads, clips, tools and paste | Match sockets and grips | Blender | Planned | Pending |
| Desk computer, peripherals, bench, stool and parcels | Bedroom and box templates | Blender | Planned | Pending |
| Garage props | Future garage layout | Blender | Deferred | Pending |

## Game pass pictures (M14)
Round pictures, 512×512, in `concepts/forgegui/passes/` (outside git): Pass_2xCash and Pass_VipSeller are made from the HUD icons, Pass_ExpressDelivery is a flat 2D truck drawn locally. No credits used. Uploaded with the passes. In the game the Store uses the HUD icons Cash, Star and Truck.

| Pass | Picture | Status | ID |
|---|---|---|---|
| 2x Cash | Pass_2xCash | final | 2129572420 (pass ID) |
| Express Delivery | Pass_ExpressDelivery | final | 2129850666 (pass ID) |
| VIP Seller | Pass_VipSeller | final | 2132334730 (pass ID) |

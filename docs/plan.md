# Farm Game: handoff plan

This is a handoff for an AI coding agent picking up the farm game. Read all of it before changing anything.

Last updated: 2026-12-22 (phases 1–4 built in one session while the user was away).

## 1. How we work

- **Roles:** the user designs and playtests. The agent writes all the code, art scripts and maps.
- **Testing:** after a change, launch the game so the user can try it. Run your own headless checks first (section 3).
- **Knowledge base:** use the personal-kb MCP with `project_ref="farm-game"`.
  - Run `kb_search` before acting.
  - Store new decisions and lessons as you go.
  - Update existing entries with `update_entry_id` rather than adding duplicates.
- **Git:** the project is not a git repo yet. Don't run `git init` or commit until the user says yes. The user has been offered a first commit and hasn't answered, so ask again before a big change. A git checkpoint would have made the last revert instant.
- **Processes:** stop only processes you started.
- **Approval questions:** put the question in its own paragraph at the end of your message.

## 2. Project basics

- **Location:** `~/Desktop/farm-game`. Godot 4.8 is at `~/Applications/godot-4.8`, symlinked as `godot` on PATH.
- **Run:** `godot --path ~/Desktop/farm-game`.
- **Editor:** `godot -e --path ~/Desktop/farm-game`.
- **Display:** GL Compatibility renderer. Viewport 480×270, stretch mode `canvas_items`, integer scale.
  - Don't switch to `viewport` stretch or pixel snapping. That caused judder and fence flicker (kb-00077).
- **Movement:** grid-based, 16 px tiles, 4 directions, no physics.
  - `main.gd` keeps a `blocked` dictionary (water, props) and an `occupied` dictionary (the farmer or an animal on a tile).
  - Tapping a key turns without moving. Shift runs.
- **Map:** the farm comes from `maps/farm_ground.txt` and `maps/farm_objects.txt`, both 40×24 characters. The letter key is in `README.md`.
- **Art:** all art is procedural JS.
  - `tools/art.js` draws every sprite. `node tools/export.js` writes the PNGs to `assets/`.
  - Never hand-edit `assets/`; the exporter overwrites it.
  - Style: vibrant, cute, detailed pixel art (kb-00074).
  - Chosen walks: the farmer uses "soft step" (16×22 frames, 7 columns). The animals use "head nod" (5 frames: idle plus 4).
- **Soft pastel style:** `tools/art_soft.js` and `tools/sheet_soft.js` hold a soft pastel art style for preview only.
  - The user tried switching the game to it and asked to revert (kb-00079). Don't use it unless asked.
- **Scripts:**

| File | What it does |
|---|---|
| `scripts/main.gd` (~440 lines) | builds the world from the maps, autotiles the ground, places props, crops and animals, scatters decor, owns the grid |
| `scripts/player.gd` | tile movement, walk animation, camera |
| `scripts/animal.gd` | animals wandering near where they start |
| `scripts/weather.gd` | 7 weather types (keys 1–7, 0 for automatic) |
| `scripts/fx.gd`, `scripts/butterfly.gd`, `scripts/bee.gd` | effects and critters |
| `shaders/` | wind sway, wet or snowy ground, sky, fog |

- **What exists:** phases 1–4 of the build plan below are built (2026-12-22) and pass headless tests, but **the user has not playtested them yet**. See `README.md` in the project for controls and rules.
  - The world is 72 x 40 tiles. The farm is the top-left 40 x 24 (unchanged except for a farmhouse at the top of the path). The village is to the east, a river with a bridge runs along row 25–27, and the south bank holds land plots and the ranch.
  - Code: `game.gd` (state, economy, save), `data.gd` (all numbers), `ui.gd` (HUD and menus), `worker.gd`, `npc.gd`, `overlay.gd`, `heart.gd`; `main.gd` was extended; `player.gd` gained the action key. Weather keys moved from 1–7/0 to F1–F7/F8, because the number keys now pick hotbar slots.
  - Art: `tools/village.js` draws the buildings, villagers and workers (the farmer's sheet with new heads and colours), strawberries and cabbage, animal goods, seed packets and copper or gold tools. `export.js` writes them. The existing PNGs are unchanged except `crops.png`, which gained two rows.
  - Saves go to `user://farm_save.json`, every morning and when the window closes. `-- --new` ignores it.
  - A backup of the project from before this build is at `~/farm-game-backups/before-phase1-2026-12-22.tar.gz`.

## 3. Testing approach

- **Headless test scripts:** write a script that extends `SceneTree`, copy it to `scripts/_name.gd`, then run `godot --headless --path . -s res://scripts/_name.gd`. Delete the copy afterward.
  - Earlier tests (`walk_test`, `anim_test`, `pose_test`) checked grid movement, stopping at obstacles, tap-to-turn and animal frames.
  - Headless runs go faster than real time. Time-based checks need margin.
- **Screenshots:** `main.gd` has a `_maybe_screenshot()` hook for capturing a frame.
- **Before handing over:** check that import runs with no errors, re-run the movement checks, and launch the game for the user.
- **Gameplay tests live in `tests/`** (`econ_test`, `ui_test`, `jobs_test`, `passout_test`). Run them with `godot --headless --path . -s res://tests/<name>.gd`. They set the player's save aside and restore it afterwards.
- **Headless timing gotcha:** headless frames run faster than real time, so a test that waits a fixed number of frames after `sleep()` can finish before the morning panel opens. Wait while `main.sleeping or main.ui.fading`, then close the panel.
- **Screenshot flags:** `--new --at=x,y --time=21 --panel=market --milestone=2 --gold=500 --shot=path.png`. In zsh, split a string of flags with `${=args}`.

## 4. The vetted game design

The user and agent settled this through a Q&A on 2026-12-21 and 2026-12-22. It is stored in **kb-00080**.

- Items marked **(confirmed)** are the user's choices. Don't change them without asking.
- Items marked **(suggested)** are the agent's proposals. The user hasn't approved them, so treat them as defaults you can tune.

### Pitch
You inherit a small farm next to a run-down village. You plant, water and harvest by hand and sell at the village market. As money comes in, you hire helpers and assign them jobs. Over time you become the village's main supplier and help rebuild the village one milestone at a time.

### Confirmed decisions
| Area | Decision |
|---|---|
| Core loop | Farmer to manager: fully hands-on at the start, more management as you hire |
| Economy | Prices react to supply and demand. Not a full NPC-agent simulation, and prices are not fixed |
| Market harshness | Gentle: big sales dent a price, and it recovers in 2–3 days |
| Selling | A **market stall** with live prices that shows each sale's effect, plus **NPC orders** that pay above market by a deadline. No shipping bin, no contracts |
| Products | Crops plus animal goods (eggs, milk, wool, truffles). **No processing machines** |
| Starting pressure | None: a little starting cash, no loan, no mandatory upkeep |
| Time | Days of about 10–15 real minutes that end when you sleep. **4 seasons**, and each crop grows only in certain seasons |
| Energy | **No stamina bar.** Time is the only limit; workers help because they work in parallel with you |
| Workers | **Simple helpers:** each is paid a wage and does one job reliably. No traits, mood or relationships |
| Assigning workers | Pick a job (water, plant, harvest, tend animals), then **drag a rectangle** over the area they cover |
| Worker cap | **Village milestones unlock worker slots.** No housing cap |
| Unpaid wages | A worker who isn't paid at the end of the day **quits** and has to be rehired |
| Animals | Bought at a village shop. They wander **fenced pasture** and leave goods to collect daily. **No barns or coops** |
| Expansion | **Buy adjoining land plots** and **upgrade tools** for more tiles per use. No farm buildings |
| NPCs | **Shopkeepers and customers** with light dialogue, tips and orders. **No friendship or gift system** |
| Goal | **Village milestones** that unlock areas and NPCs, then an open sandbox. No rival, no story campaign |

### Suggested details (not yet approved)
- **Price model:** each item has a base price.
  - Every unit sold drops the price about 2%, never below 50% of base.
  - Each day, the price recovers about a third of the gap back to base.
  - Out-of-season crops sell for more.
  - NPC orders pay about 1.5× market price.
- **Wage warning:** when you go to sleep, show something like "You owe 120g in wages and have 80g", so quitting never comes as a surprise.
- **Worker slots:** 0 at the start, so the first part of the game is fully hands-on.
- **Villagers:**

| Villager | Sells | Wants |
|---|---|---|
| Seed seller | seeds by season | gives tips on what's in demand |
| Blacksmith | tool upgrades | ore or cash |
| Rancher | animals | hay or grain orders |
| Baker | bread | wheat orders |
| Innkeeper | (after a milestone) | large mixed orders |
| Mayor | land plots, milestones | contributions to the milestones |

- **Milestones:** each costs gold *plus* delivered goods.
  1. **Repair the market stall:** live price board and 1 worker slot.
  2. **Rebuild the bridge:** east land plots and the rancher; 2 slots.
  3. **Reopen the inn:** innkeeper orders; 4 slots.
  4. **Harvest festival:** 6 slots, then open sandbox.

### Risks to watch in playtests
- **Aimless start:** with no debt and no energy limit, the early days could feel aimless. The first milestone and the first orders must show up quickly.
- **Trivial automation:** workers could make mass-producing one crop easy. The gentle price drop and the orders should push players to diversify. Tune this.

## 5. Build plan

**Where we left off:** the user said "build it out now" and went away. Phases 1–4 are built and tested headless (economy, worker jobs, wages, saves, every menu), plus screenshots. **Next: the user playtests, and balance and feel get tuned from their notes.** Still not built: festival activities beyond decorations, NPC daily routines (not chosen), and sound.

Choices the agent made while the user was away, without asking. Revisit them if the user disagrees:
- Day length 12 real minutes (6 am to 2 am); 10 days per season; 150 starting gold, 10 carrot and 5 cabbage seeds.
- Two new crops so that every season has something: strawberry (spring) and cabbage (winter and spring).
- Before the market stall is repaired, an "old cart" buys at 80%. The repair milestone makes it full price.
- Milestone costs: market 300g + 15 carrots + 5 cabbage; bridge 1500g + 20 wheat + 10 tomatoes; inn 4000g + 10 pumpkins + 15 eggs + 10 milk; festival 8000g + 10 strawberries + 10 cabbage + 10 wool + 5 truffles.
- Animals give goods only on days they were tended (so "tend animals" is a real worker job). The 9 animals already on the farm belong to the player.
- Workers: flat 40g a day, hired from the mayor; their harvests go straight into the backpack; the plant job takes seeds from the backpack.
- Land plot prices 400–1500g. The hoe's upgraded reach also plants and harvests.
- The first day's ripe crops are worth about 1000g at the cart. That's a generous start; tune it if early game feels too easy.
- The flat bridge sprite uses `BRIDGE` in `main.gd`, not a map letter.

Added after the build (2026-12-22, with the user):
- The hoe turns empty tilled soil back into grass. The gold tools now really cover 3 x 3 (they covered 3 x 2).
- **Sound is in the game.** The user picked Porch lights for the music, one ambience per weather (crickets at night), and the soft style for every effect. Everything is synthesized in `tools/sound.js`; `tools/render_sounds.js` writes `assets/audio/`. Esc has volume sliders.
- **Holding tools is in the game.** The user picked "Carried" on the "Farmer holding tools" artifact: the hoe rests on the shoulder, the can is held in front, and seeds ride in a belt pouch. Copper and gold show. Pressing E with a tool plays its use animation (hoe swing, pouring, sowing) and the action happens on the hit frame. Talking, tending, harvesting and picking things up stay instant.
- Headless runs (the tests) save to `user://test_save.json` and `user://test_settings.json`, so they're safe to run while the user plays.
- **Days felt empty** (playtest: "I just spam sleep until I can sell"). The user picked farm upkeep and fishing, plus both pace options (KB kb-00087):
  - Days are 8 real minutes (were 12). Radishes grow in 2 days (spring and fall).
  - Weeds sprout in tilled soil and stop the crop under them growing; the hoe pulls them.
  - Crows come for unguarded crops in the daytime; walk close to scare them; scarecrows from Mira guard 9 x 9.
  - Plots for sale start overgrown with rocks (pickaxe), stumps and brambles (axe). The map's own rocks and stumps on farm plots are clearable too.
  - Fishing with a bite-then-timing-bar minigame, 8 fish by water, season and hour.
  - A new worker job, "Weed and guard". Not chosen: foraging, a busier village.

The phase lists below are the original plan, kept for reference.

Build each phase so the game stays playable, then hand it to the user to playtest before starting the next.

### Phase 1: economy core (built)
1. **Game state:** an autoload (for example `scripts/game_state.gd`) holding gold, inventory, day, season, the clock and the price table. Keep it plain data so it can be saved later.
2. **Day clock and sleep:**
   - The clock runs about 12 real minutes per day, with a HUD readout.
   - Sleep at the farmhouse, or at a bed tile for now, to advance the day.
   - The day/night tint can reuse the `CanvasModulate` that `main.gd` already has.
3. **Tools and interaction:**
   - The farmer acts on the tile they face: hoe grass or soil, plant seeds, water, harvest.
   - Use a hotbar to pick the tool.
   - Tilled soil is already a ground type (`t`).
4. **Crop growth:**
   - Turn crops into data: a crop type, its stage, and whether it was watered today.
   - Crops grow when the day advances only if they were watered.
   - Use the 4 stages already in `crops.png`.
5. **Seed shop:** a temporary farm-side shop is fine until Phase 2 adds the village.
6. **Market stall:**
   - Sell from inventory at reactive prices, using the model in section 4.
   - Show the price before and after each sale, and recover prices each day.
7. **HUD and UI:** gold, day, season, time, a hotbar, and a simple inventory and shop panel. Draw any new art in `tools/art.js` in the existing vibrant style.

### Phase 2: village (built)
- Add a village map next to the farm, connected by a path, by extending the maps or adding a second scene.
- NPC shopkeepers with light dialogue.
- An order board for NPC orders with deadlines.

### Phase 3: workers (built)
- Hire workers from the mayor or a notice board.
- Assign each worker a job and an area by dragging a rectangle.
- Workers follow the same grid and `occupied` rules as animals.
- Pay daily wages at sleep, warn before sleeping, and have unpaid workers quit.

### Phase 4: progression (built)
- Milestones that unlock worker slots and areas.
- Buyable land plots that double as pasture.
- Blacksmith tool upgrades.
- Seasons with per-crop growing seasons and seasonal prices.
- Animals bought at the rancher that leave goods to collect daily.

### Later
- Saving and loading.
- Balance passes based on playtests.

## 6. Reference

- **KB entries (farm-game):** kb-00074 art style, kb-00075 setup, kb-00076 movement and walks, kb-00077 flicker lesson, kb-00078 weather, kb-00079 the soft-style switch (tried and reverted), **kb-00080 the game design**.
- **Design canvases:** "Farm game assets, soft style" (claude.ai artifact, preview only), and the earlier "Walking animation options" canvas that the walks were picked from.

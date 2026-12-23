# Farm Game

A cozy top-down 2D pixel-art farming game made with Godot 4.8. You start out farming by hand, sell at the
village market, help the village with its projects, and hire workers to run the farm for you.

## Play it

You need [Godot 4.8](https://godotengine.org/download) (the standard build, not .NET). Then:

```
git clone git@github.com:SteveStef/Farming.git farm-game
godot --path farm-game
```

To open it in the Godot editor instead: `godot -e --path farm-game`, then press F5. The first launch
imports the art, which takes a few seconds.

The farm saves itself every morning and when you close the window, and the next launch carries on from
that morning. To start over, press Esc and choose **New farm**, or launch with `-- --new`.

The save lives outside the project, in Godot's user folder:

| System | Save file |
| --- | --- |
| Linux | `~/.local/share/godot/app_userdata/Farm Game/farm_save.json` |
| Windows | `%APPDATA%\Godot\app_userdata\Farm Game\farm_save.json` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Farm Game/farm_save.json` |

`save/farm_save.json` is a copy of a save to carry a farm to another computer: copy it to that path
(make the folder if it isn't there) before the first launch.

The art and sounds are already exported into `assets/`. To change and regenerate them you also need
Node.js: `cd tools && npm install`, then `node export.js` (art) or `node render_sounds.js` (sound),
then `godot --headless --path . --import`.

The original design and build plan is in `docs/plan.md`.

## Controls

| Key | What it does |
| --- | --- |
| WASD / arrows | walk one tile at a time (tap to turn), Shift to run |
| E or Space | use what's in hand on the tile in front; harvest, talk, tend an animal, open a shop |
| 1–9, 0, -, =, Q / R, mouse wheel | pick from the hotbar: hoe, watering can, shovel, axe, pickaxe, fishing rod, scarecrow, seeds |
| Tab or I | backpack |
| J | workers (give them a job and drag an area with the mouse) |
| H | controls and tips |
| M | mute or unmute all sound (also in the Esc menu; remembered, and the sliders keep their levels) |
| Esc | the menu sign (resume, save, controls, sound, new farm, quit; W/S or arrows and E work), or close a window |
| F1–F7, F8 | pick the weather (sunny, cloudy, rain, storm, snow, fog, windy); F8 goes back to automatic |

## How it plays

- **A day** runs from 6 am to 2 am, which takes 8 real minutes. Sleep at the farmhouse door to end it.
  If you're still up at 2 am, you fall asleep and wake up at home (no penalty). Menus pause the clock.
- **Seasons** last 10 days each. Every crop grows in certain seasons, and when the season changes, crops
  that can't grow in the new one wilt. The morning of a season's last day, and the bedtime prompt that night, say which ones. Snow only falls in winter.
- **Crops** go in tilled soil on land you own. They grow one step each night they were watered, and rain
  waters them for you. Fill the watering can at the pond or the river. Hoeing tilled soil with nothing
  growing in it turns it back into grass.
- **The market** in the village buys everything. Each sale lowers that item's price by 2% (never below half),
  and prices recover a third of the way each morning. Crops that can't grow this season sell for 25% more,
  and one item a day is in demand (+20%). Until the stall is repaired, the old cart pays 80%.
- **Orders** on the notice board pay 1.5 times the usual price, by a deadline. A villager with an order
  has a "!" over their head.
- **Animals** need tending once a day (face one and press E). The next morning they leave something for
  you: eggs every day, milk every day, truffles every 2 days, wool every 3 days. Walk over it to pick it up.
- **The village** is a pinwheel: the square in the middle, your farm just west of it (about 20 tiles from
  your door to the market stall), and three more farms north, east and south. Those farmhouses stand empty,
  kept for friends in a shared village later. Each farm's land for sale runs clockwise from it, so yours is to the
  north. The woods (north-west), the big pond (north-east), the quarry (south-west) and the river (all
  along the south) are shared. You have your own small pond by the pasture for the can and the rod.
- **Land:** you start with the home field and the pasture. For Sale signs mark the other plots: Lane, Hill
  and Ridge fields up the lane north of your farm (400, 600, 900), then Ford field and Willow bend across
  the river (1200, 1500).
- **Animals:** a new farm has two chickens. Animals on your land are yours; Juniper's animals in her paddock
  and the ducks aren't. Buy more from Juniper once the bridge is rebuilt.
- **Village projects** (the mayor): each one takes gold plus goods from your farm, and you can give a little
  at a time (goods, 100 gold, or all your spare gold; it always keeps tonight's wages back). Repair the market stall, rebuild the bridge (opens the far bank and Juniper's ranch), reopen the
  inn, then hold the harvest festival. Each project adds worker slots: 1, 2, 4, then 6.
- **Workers** cost 40 gold a day each, paid when you sleep. One you can't pay quits. Each does one job
  (water, harvest, plant, tend animals) inside the area you drag out for them. They come at 7 am and go
  home at 6 pm. Their harvests and animal goods go straight into your backpack.
- **A second job** (Workers window, J) costs 100 gold a day instead of 40. The worker does their first job
  while there's work for it and the second when it runs out, for example harvest, then fish. A worker
  fishing as their second job checks every few seconds and goes back to the first job as soon as it has work.
- **Facing a crop** shows what it is and how many more watered nights it needs ("Carrot: ready in 2 days,
  needs water"). Ripe crops near you sparkle now and then.
- **Savings** (in the Workers window, J): put gold aside. Wages come out of savings first, and the mayor and
  the shops never touch it, so you can give the mayor everything you carry and your workers still get paid.
- **Radishes** are the quick crop: 2 days, spring and fall, cheap seeds, low price. A new farm starts with 10.
- **Weeds** come up in your tilled soil some mornings (6% of tiles). A crop with a weed on it doesn't grow
  until you pull the weed with the hoe.
- **Crows** come in the daytime (not in rain) for crops that have sprouted, once you have a few. One lands,
  caws and pecks for 25 seconds, then eats the crop. Walk within a couple of tiles to chase it off. A
  scarecrow (Mira, 150 gold) guards 4 tiles each way; face it and press E to pick it back up.
- **New land is overgrown.** The plots for sale start with rocks (2 pickaxe hits), stumps (3 axe hits) and
  brambles (1 axe hit). They block the way and the hoe until cleared, and you can only clear land you own.
- **Fishing:** face the pond or the river with the rod and press E. Wait for the bobber to dip and the
  "!", then press E within a second. A bar appears: press again while the marker is in the green. Harder
  fish move faster and have less green. Eight fish, by water (pond or river), season and hour; rain brings
  out catfish and trout. Fish sell at the market and show up in orders (Bram, Tobias). Walking reels in.
- **Workers** can also **weed and guard**: they pull weeds in their area and walk over to chase crows off.
- **Shovel:** comes with the farm. It digs up a plant you don't want: a seed that hasn't sprouted goes back in
  the backpack, a growing plant is thrown away, a ripe one is harvested. The soil stays tilled.
- **Planters** with no seed that grows this season do their second job; the Workers window (J) says why in red.
- **Buying tools:** the hoe and the can come with the farm. Bram sells the axe (100), the pickaxe (120) and
  the fishing rod (60), and upgrades all five to copper and gold. A copper or gold axe or pickaxe clears a
  row of 3 or a 3 x 3 square with each swing. A better rod gets bites sooner, has more green on the catch bar,
  and lands the valuable fish (60 gold and up) more often.
- **Clear land** and **Fish** are worker jobs too. They use your own tools, so buy them first. A clearing
  worker breaks the rubble in their area (harder hits with better tools). A fishing worker needs an area
  that touches the pond or the river; they sit on the bank and land a fish every 15-30 seconds, quicker
  with a better rod, straight into your backpack. They fish like you do: the same rod cast and pose
  (drawn in their own look, `people/worker_*_fish.png`), a bobber that dips with a "!" when a fish bites.
- **Tools:** Bram the smith upgrades the hoe and the can to copper (a row of 3 tiles) and gold (a 3 x 3
  square). The hoe's reach also plants and harvests.

All the numbers are in `scripts/data.gd`, so they're easy to tune.

## Sound

Music, weather sounds and sound effects are all synthesized: nothing is recorded. The sound code is
`tools/sound.js`, the same code the "Farm game sounds" artifact plays in the browser.
`tools/render_sounds.js` turns the chosen ones into `assets/audio/*.ogg`:

```
cd tools && npm install && cd ..      # once: the offline audio renderer
node tools/render_sounds.js           # needs ffmpeg
```

The picks are at the top of `render_sounds.js`: the "Porch lights" track, one ambience per weather (crickets at
night), and the soft style for every effect. Change a pick there and run it again. In the game, Esc has
volume sliders for music, weather and sounds, saved in `user://settings.json`.

## Change the world

The world is drawn from two text files in `maps/`, 80 columns by 56 rows: the pinwheel village. They're
written by `node tools/make_map.js`, so change the layout there and run it again (or edit the text files by
hand). The plots, the villagers' tiles (`scripts/data.gd`), the bridge (`BRIDGE`) and the fishing workers'
spot by your pond (`FISH_SPOT`, both in `scripts/main.gd`) are set separately: keep them in step.

**Old saves:** a farm saved on the first map (72 x 40) moves over the first time it loads (`_move_farm` in
`main.gd`). It keeps gold, savings, the backpack, tools, workers and their jobs, the day, village projects,
orders and fish. The land starts again: you get a seed back for each crop that was in the ground, the price
of each plot you bought, any animal goods and scarecrows, and the animals you bought. The first map's own
animals stay behind, and you get the two chickens. Workers' areas go to the home field (fishers: your pond).

`farm_ground.txt`, one letter per 16 px tile:

| Letter | Ground |
| --- | --- |
| `g` | grass |
| `d` | dirt path |
| `t` | tilled soil |
| `w` | water (can't walk on it) |

Grass edges are worked out automatically, so you can draw any shape. Tall grass, flowers, lily pads and
puddles are scattered by the game itself; you don't place them.

`farm_objects.txt`, on the same grid; `.` is empty:

| Letter | Thing | Letter | Thing |
| --- | --- | --- | --- |
| `P` | farmer start | `T` | oak tree |
| `B` | autumn birch | `b` | bush |
| `e` | berry bush | `r` | rock |
| `s` | stump | `n` | crop sign |
| `o` | barrel | `f` | picket fence |
| `F` | wood fence | `L` | street lamp |
| `c` | chicken | `p` | pig |
| `S` | sheep | `C` | cow |
| `D` | duck (place on water) | | |
| `1`–`4` | ripe wheat, carrot, pumpkin, tomato | | |
| `5`–`6` | growing carrot, tomato | `7`, `8` | sprout, seeds |

Buildings: the letter marks the bottom-left tile of the building's footprint.

| Letter | Building | Footprint |
| --- | --- | --- |
| `H` | farmhouse (sleep here) | 4 x 2 |
| `K` | Mira's seed shop | 4 x 2 |
| `M` | the mayor's hall | 5 x 2 |
| `Q` | Hollis's bakery | 4 x 2 |
| `I` | the inn (boarded up until its project) | 5 x 2 |
| `A` | Bram's smithy | 4 x 2 |
| `R` | Juniper's ranch barn | 5 x 2 |
| `X` | market stall | 3 x 1 |
| `N` | notice board | 2 x 1 |
| `G` | an empty farmhouse (kept for a friend) | 4 x 2 |

Animals placed on your starting land (the home field and the pasture) are yours, except the ducks; animals
elsewhere belong to the ranch. The bridge, villagers' spots, land plots and their prices are set in `scripts/main.gd`
(`BRIDGE`) and `scripts/data.gd`.

## Change the art

Every sprite is drawn by code: `tools/art.js` (the farm, animals, crops, the farmer) and `tools/village.js`
(buildings, villagers and workers, new crops, animal goods, seed packets, upgraded tools). After changing
them, rebuild the PNGs in `assets/`:

```
node tools/export.js
```

Godot reimports the new images the next time the project opens.

## Layout

- `scripts/main.gd`: builds the world from the maps, keeps the grid (which tiles are blocked, who stands
  where), draws the farm's state, and answers actions: till, water, plant, harvest, tend, collect, buy land
  and animals, sleep
- `scripts/game.gd`: the farm's state and the economy rules (gold, backpack, clock, prices, orders,
  milestones, workers, saving to `user://farm_save.json`)
- `scripts/data.gd`: every number and name: crops, goods, prices, plots, milestones, villagers
- `scripts/ui.gd`: HUD, hotbar, and all the menus (shops, market, notice board, mayor, workers, backpack)
- `scripts/menu_sign.gd`: the Esc menu, a wooden sign on ropes with plank buttons and a pinned note of
  sound sliders, drawn in the Pixelify Sans font (`assets/fonts`, SIL Open Font License in `OFL.txt`)
- `scripts/player.gd`: tile-by-tile farmer movement, walk animation, camera, the action key, carrying the
  selected tool and playing its use animation (the tool takes effect on the hit frame)
- `scripts/worker.gd`: hired helpers: pathfinding, doing their job, going home
- `scripts/crow.gd`: a crow flying in, pecking a crop, eating it or being scared off
- `scripts/fishing.gd`: casting, the bite, the catch bar, which fish bite where and when
- `scripts/npc.gd`: villagers who stand by their shops
- `scripts/animal.gd`: animals stepping around near where they live
- `scripts/overlay.gd`: the tile cursor, owned-land outlines and worker areas
- `scripts/audio.gd`: music, the ambience for the weather and time of day, sound effects, animal noises, volume
- `scripts/weather.gd`: weather types, blending between them, rain, snow, leaves, lightning, puddles, snow cover
- `scripts/fx.gd`, `scripts/heart.gd`: small pixel effects
- `scripts/butterfly.gd`, `scripts/bee.gd`: butterflies and bees; they hide in bad weather
- `shaders/`: wind sway and snow caps (`sway`), wet and snowy ground (`ground`), cloud shadows, sunbeams and fog (`sky`)
- `tools/`: art and sound source, the PNG exporter (`export.js`) and the sound renderer (`render_sounds.js`).
  `held.js` draws the farmer carrying and using tools (`farmer_carry.png`, `farmer_use.png`, written by `export.js`).
  `upkeep.js` draws the rubble, weeds, crow, scarecrow, fish, bobber and the axe, pickaxe and rod icons.
  After `node tools/export.js`, run `godot --headless --path . --import` so the game picks up the new PNGs.
  Godot ignores this folder (`.gdignore`).
- `assets/`: generated images; don't hand-edit, they are overwritten by the exporter

## Checks for an agent

`godot --path . -- --new --shot=/tmp/shot.png` saves a screenshot after 2 seconds and quits. Extra flags:
`--weather=rain`, `--time=21` (9 pm), `--at=52,12` (start tile), `--gold=500`, `--milestone=2`, and
`--panel=market` (or orders, seeds, mayor, smith, ranch, backpack, workers, help, menu, sleep, or a
villager id) to open a menu.

Headless tests, which put any saved farm aside and restore it afterwards:
`godot --headless --path . -s res://tests/econ_test.gd` (also `ui_test`, `jobs_test`, `passout_test`, `untill_test`, `audio_test`, `upkeep_test`, `map_test`, `shovel_test`, `reroute_test`).
`map_test` checks the village can be walked round, the plots, and moving an old save to the new map.
Screenshot set-ups: `--stage=upkeep` (weeds, a scarecrow, a crow), `--stage=fish` (the catch bar), `--stage=bite`,
`--stage=workers` (the Workers window, one worker with a second job), `--stage=workerfish` (two workers fishing next to you).
Each prints PASS/FAIL lines; `econ_test` and `jobs_test` take about a minute because workers really walk.

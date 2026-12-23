extends RefCounted
## Every number and name for the economy, in one place so it is easy to tune.
## Load it with `const D := preload("res://scripts/data.gd")` and read D.CROPS and so on.

# ---------- time ----------
const SEASONS := ["spring", "summer", "fall", "winter"]
const SEASON_NAMES := {"spring": "Spring", "summer": "Summer", "fall": "Fall", "winter": "Winter"}
const DAYS_PER_SEASON := 10
const DAY_START := 6 * 60  # minutes after midnight
const DAY_END := 26 * 60  # 2 am: the farmer falls asleep wherever they are
const REAL_SECONDS_PER_DAY := 480.0  # 6 am to 2 am takes 8 real minutes
const WORK_START := 7 * 60  # workers arrive
const WORK_END := 18 * 60  # and go home
const START_GOLD := 150

# ---------- crops: row in crops.png, seed price, base sell price, days to grow, seasons it grows in ----------
const CROPS := {
	"carrot": {"name": "Carrot", "row": 0, "seed": 10, "price": 28, "days": 4, "seasons": ["spring", "fall"]},
	"tomato": {"name": "Tomato", "row": 1, "seed": 22, "price": 55, "days": 6, "seasons": ["summer"]},
	"wheat": {"name": "Wheat", "row": 2, "seed": 6, "price": 20, "days": 4, "seasons": ["summer", "fall"]},
	"pumpkin": {"name": "Pumpkin", "row": 3, "seed": 45, "price": 130, "days": 8, "seasons": ["fall"]},
	"strawberry": {"name": "Strawberry", "row": 4, "seed": 30, "price": 80, "days": 6, "seasons": ["spring"]},
	"cabbage": {"name": "Cabbage", "row": 5, "seed": 16, "price": 42, "days": 5, "seasons": ["winter", "spring"]},
	"radish": {"name": "Radish", "row": 6, "seed": 5, "price": 14, "days": 2, "seasons": ["spring", "fall"]},
}
const CROP_ORDER := ["radish", "carrot", "cabbage", "strawberry", "tomato", "wheat", "pumpkin"]
# the digits in farm_objects.txt: [crop, growth stage 0-3]
const MAP_CROPS := {
	"1": ["wheat", 3], "2": ["carrot", 3], "3": ["pumpkin", 3], "4": ["tomato", 3],
	"5": ["carrot", 2], "6": ["tomato", 2], "7": ["carrot", 1], "8": ["carrot", 0],
}

# ---------- animal goods: icon in goods.png, base price, which animal, every how many days ----------
const GOODS := {
	"egg": {"name": "Egg", "icon": 0, "price": 18, "animal": "chicken", "every": 1},
	"milk": {"name": "Milk", "icon": 1, "price": 32, "animal": "cow", "every": 1},
	"wool": {"name": "Wool", "icon": 2, "price": 70, "animal": "sheep", "every": 3},
	"truffle": {"name": "Truffle", "icon": 3, "price": 60, "animal": "pig", "every": 2},
}
const ANIMAL_GOOD := {"chicken": "egg", "cow": "milk", "sheep": "wool", "pig": "truffle"}
const ANIMAL_PRICES := {"chicken": 120, "pig": 350, "sheep": 400, "cow": 600}
const ANIMAL_NAMES := {"chicken": "Chicken", "pig": "Pig", "sheep": "Sheep", "cow": "Cow", "duck": "Duck"}

# ---------- fish: icon in fish.png, base price, where (pond, river or any), seasons, hours (from, to; 24 = midnight),
# how common (higher bites more often), and how hard the catch is: marker speed in bar widths per second, catch zone size ----------
const FISH := {
	"minnow": {"name": "Minnow", "icon": 0, "price": 12, "where": "any", "seasons": ["spring", "summer", "fall", "winter"],
		"hours": [6, 26], "weight": 10, "speed": 0.7, "zone": 0.34},
	"carp": {"name": "Carp", "icon": 1, "price": 30, "where": "pond", "seasons": ["spring", "summer", "fall"],
		"hours": [6, 20], "weight": 6, "speed": 0.9, "zone": 0.28},
	"sunfish": {"name": "Sunfish", "icon": 2, "price": 40, "where": "pond", "seasons": ["summer"],
		"hours": [8, 18], "weight": 5, "speed": 1.0, "zone": 0.26},
	"catfish": {"name": "Catfish", "icon": 3, "price": 65, "where": "river", "seasons": ["spring", "summer", "fall", "winter"],
		"hours": [18, 26], "weight": 4, "speed": 1.2, "zone": 0.22},
	"trout": {"name": "Trout", "icon": 4, "price": 50, "where": "river", "seasons": ["spring", "fall"],
		"hours": [6, 12], "weight": 5, "speed": 1.1, "zone": 0.24},
	"salmon": {"name": "Salmon", "icon": 5, "price": 90, "where": "river", "seasons": ["fall"],
		"hours": [6, 26], "weight": 3, "speed": 1.45, "zone": 0.19},
	"pike": {"name": "Pike", "icon": 6, "price": 75, "where": "pond", "seasons": ["fall", "winter"],
		"hours": [6, 26], "weight": 3, "speed": 1.35, "zone": 0.2},
	"eel": {"name": "Eel", "icon": 7, "price": 110, "where": "river", "seasons": ["summer", "winter"],
		"hours": [20, 26], "weight": 2, "speed": 1.6, "zone": 0.17},
}
const RIVER_FROM_Y := 45  # water at or below this row is the river; above it, the ponds
const BITE_WAIT := [2.5, 7.0]  # seconds before a fish bites
const BITE_WINDOW := 1.0  # seconds to press after the bite
const REEL_TIME := 5.0  # seconds to press while the marker sweeps, or it gets away

# ---------- farm upkeep ----------
const WEED_CHANCE := 0.06  # each morning, for each tilled tile on your land
const WILD_CHANCE := 0.3  # how much of a plot for sale starts covered in rocks, stumps and brambles
const WILD := {  # tool, hits to clear, sprite column in props/wild.png
	"rock": {"name": "rock", "tool": "pick", "hits": 2, "col": 0},
	"stump": {"name": "stump", "tool": "axe", "hits": 3, "col": 1},
	"bramble": {"name": "bramble", "tool": "axe", "hits": 1, "col": 2},
}
const CROW_EVERY := [45.0, 90.0]  # real seconds between crows
const CROW_EAT := 25.0  # real seconds a crow pecks before it eats the crop
const CROW_SCARE := 2.5  # tiles: the farmer or a weeding worker this close scares it off
const SCARECROW_PRICE := 150
const SCARECROW_RANGE := 4  # tiles each way: a scarecrow guards a 9 x 9 square

# ---------- market ----------
const DROP_PER_SALE := 0.02  # each unit sold lowers that item's price by 2%
const PRICE_FLOOR := 0.5  # never below half of the base price
const RECOVER_PER_DAY := 0.35  # each morning a price moves a third of the way back to its base
const OFF_SEASON := 1.25  # crops that can't grow this season sell for more
const CART_RATE := 0.8  # before the stall is repaired, the old cart pays 80%
const ORDER_BONUS := 1.5  # villager orders pay 1.5 times the base price
const HOT_BONUS := 1.2  # one item a day is in demand

# ---------- tools ----------
const TOOL_NAMES := {"hoe": ["Hoe", "Copper hoe", "Gold hoe"], "can": ["Watering can", "Copper can", "Gold can"],
	"axe": ["Axe", "Copper axe", "Gold axe"], "pick": ["Pickaxe", "Copper pickaxe", "Gold pickaxe"],
	"rod": ["Fishing rod", "Copper rod", "Gold rod"], "shovel": ["Shovel"]}
## the axe, the pickaxe and the rod are bought from Bram first (the hoe and the can come with the farm)
const TOOL_BUY := {"axe": 100, "pick": 120, "rod": 60}
const TOOL_UPGRADES := {"hoe": [0, 250, 900], "can": [0, 250, 900], "axe": [0, 250, 900], "pick": [0, 250, 900],
	"rod": [0, 200, 700]}
const TOOL_ORDER := ["hoe", "can", "axe", "pick", "rod"]
const TOOL_ICON_ROW := {"hoe": 0, "can": 1, "axe": 2, "pick": 3, "rod": 4, "shovel": 5}
## the shovel comes with the farm like the hoe and the can, has no upgrades and isn't sold by Bram (not in TOOL_ORDER)
## the rod by level: how long bites take (times BITE_WAIT), extra catch zone, how much likelier the
## valuable fish (60 gold and up) are, and seconds between catches for a fishing worker
const ROD_WAIT := [1.0, 0.7, 0.5]
const ROD_ZONE := [0.0, 0.05, 0.1]
const ROD_RARE := [1.0, 1.6, 2.4]
const ROD_WORKER_EVERY := [30.0, 22.0, 15.0]
const WORKER_CATCH := 0.75  # a fishing worker lands three fish in four
const UPGRADE_PRICES := [0, 250, 900]
const CAN_CAPACITY := [20, 40, 80]
# what each level covers: 1 tile, a row of 3 in front, or a 3 x 3 block in front
const TOOL_REACH := ["one tile", "a row of 3 tiles", "a 3 x 3 square"]

# ---------- workers ----------
const WAGE := 40  # gold per worker per day, paid when you sleep
const WAGE_TWO_JOBS := 100  # with a second job, done whenever the first one has nothing left to do
const WORKER_NAMES := ["Pip", "Wren", "Moss", "Fern", "Rook", "Sage"]
const WORKER_SKINS := ["worker_green", "worker_blue", "worker_orange", "worker_pink", "worker_purple", "worker_white"]
const JOBS := ["water", "harvest", "plant", "tend", "weed", "clear", "fish"]
const JOB_NAMES := {"water": "Water", "harvest": "Harvest", "plant": "Plant", "tend": "Tend animals", "weed": "Weed and guard", "clear": "Clear land", "fish": "Fish",
	"": "No job"}

# ---------- land: rect = Rect2i(x, y, width, height) in tiles; sign = where the For Sale sign stands ----------
const PLOTS := [
	{"id": "home", "name": "Home field", "rect": Rect2i(3, 20, 12, 6), "price": 0, "sign": Vector2i(-1, -1)},
	{"id": "pasture", "name": "Pasture", "rect": Rect2i(3, 31, 11, 5), "price": 0, "sign": Vector2i(-1, -1)},
	{"id": "lane", "name": "Lane field", "rect": Rect2i(3, 13, 17, 5), "price": 400, "sign": Vector2i(4, 13)},
	{"id": "hill", "name": "Hill field", "rect": Rect2i(3, 7, 17, 5), "price": 600, "sign": Vector2i(4, 7)},
	{"id": "ridge", "name": "Ridge field", "rect": Rect2i(3, 1, 17, 5), "price": 900, "sign": Vector2i(4, 1)},
	{"id": "ford", "name": "Ford field", "rect": Rect2i(40, 49, 15, 5), "price": 1200, "sign": Vector2i(53, 49)},
	{"id": "bend", "name": "Willow bend", "rect": Rect2i(20, 49, 17, 5), "price": 1500, "sign": Vector2i(35, 49)},
]
## plots of the first map (72 x 40), refunded when an old farm moves to the pinwheel village
const OLD_PLOT_PRICES := {"loop": 400, "pond": 500, "lower": 600, "west_bank": 900, "river_field": 1200, "east_bank": 1500}

# ---------- village milestones, in order ----------
const MILESTONES := [
	{"id": "market", "name": "Repair the market stall", "gold": 300, "items": {"carrot": 15, "cabbage": 5}, "slots": 1,
		"reward": "The stall pays full price, and you can hire your first worker."},
	{"id": "bridge", "name": "Rebuild the bridge", "gold": 1500, "items": {"wheat": 20, "tomato": 10}, "slots": 2,
		"reward": "The far bank opens: Juniper's ranch sells animals and two more plots go on sale. 2 worker slots."},
	{"id": "inn", "name": "Reopen the inn", "gold": 4000, "items": {"pumpkin": 10, "egg": 15, "milk": 10}, "slots": 4,
		"reward": "Tobias reopens the inn and posts big orders. 4 worker slots."},
	{"id": "festival", "name": "Hold the harvest festival", "gold": 8000,
		"items": {"strawberry": 10, "cabbage": 10, "wool": 10, "truffle": 5}, "slots": 6,
		"reward": "A festival for the whole village. 6 worker slots, and the farm is yours to grow as you like."},
]

# ---------- villagers ----------
# tile: where they stand; role: what talking to them opens; wants: what they order; after: milestone that brings them
const NPCS := {
	"mayor": {"name": "Mayor Odette", "sprite": "mayor", "tile": Vector2i(46, 22), "role": "mayor", "wants": [], "after": "",
		"hello": ["The village has seen better days. Help me fix it up, one project at a time.",
			"Every project needs gold and goods from your farm.", "Need help on the farm? I can find you workers."]},
	"mira": {"name": "Mira", "sprite": "mira", "tile": Vector2i(32, 22), "role": "seeds", "wants": ["radish", "carrot", "tomato", "cabbage", "strawberry"],
		"after": "", "hello": ["Seeds for the season! Plant them on tilled soil and water every day.",
			"Radishes are ready in two days. Good for a quick bit of gold.", "Crows after your crops? A scarecrow keeps them off.",
			"Rain waters your crops for you.", "Crops that don't grow this season sell for more."]},
	"hollis": {"name": "Hollis", "sprite": "hollis", "tile": Vector2i(32, 31), "role": "baker", "wants": ["wheat", "egg", "milk", "pumpkin", "strawberry"],
		"after": "", "hello": ["Fresh bread, if I ever get enough wheat!", "Check the notice board. I post orders there.",
			"Good eggs make good cake."]},
	"bram": {"name": "Bram", "sprite": "bram", "tile": Vector2i(46, 31), "role": "smith", "wants": ["carrot", "cabbage", "tomato", "truffle", "carp", "trout", "pike"],
		"after": "", "hello": ["A better tool covers more ground with each swing.", "Bring gold, and I'll make your hoe sing.",
			"Rocks need the pickaxe; stumps and brambles need the axe.", "Trout bite in the river in the mornings. Best supper there is."]},
	"juniper": {"name": "Juniper", "sprite": "juniper", "tile": Vector2i(66, 53), "role": "ranch", "wants": ["wheat", "carrot", "cabbage"],
		"after": "", "hello": ["Animals need a little care each day. Tend them and they'll give you something back.",
			"Chickens lay every day. Sheep take their time with wool."]},
	"tobias": {"name": "Tobias", "sprite": "tobias", "tile": Vector2i(40, 22), "role": "inn", "wants": ["pumpkin", "tomato", "wheat", "milk", "egg", "cabbage", "salmon", "catfish", "eel", "sunfish"],
		"after": "inn", "hello": ["The inn is open again, thanks to you!", "Travellers are hungry. I post big orders on the board.",
			"Eels come out in the river late at night. Travellers pay well for them."]},
}

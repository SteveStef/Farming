extends Node
## The state of a farm and the rules of the economy: gold, the backpack, the clock and seasons, market
## prices, villager orders, land, milestones, tools and workers. Everything here is plain data, so it
## can be saved to JSON. main.gd draws the world from it; ui.gd shows it.

signal changed  # something the HUD shows changed
signal message(text: String)  # a short note for the player

const D := preload("res://scripts/data.gd")
## Headless runs (the tests) keep their own save, so they never touch the player's farm.
static func save_path() -> String:
	return "user://test_save.json" if DisplayServer.get_name() == "headless" else "user://farm_save.json"

var gold := D.START_GOLD
var savings := 0  # gold put aside: wages are paid from it first, and nothing else (the mayor, shops) touches it
var day := 1  # counts from 1; the season and the day of the season come from it
var minutes := float(D.DAY_START)
var paused := false  # menus stop the clock
var inv := {}  # item id -> count; seeds are "seed:carrot"
var prices := {}  # item id -> today's market price
var hot := ""  # the item in demand today
var soil := {}  # Vector2i -> true when watered today; a key means the tile is tilled
var crops := {}  # Vector2i -> {"id": crop id, "age": days grown}
var products := {}  # Vector2i -> good id lying on the ground, waiting to be picked up
var animals: Array = []  # {"kind", "home": Vector2i, "owned", "tended", "last"}
var owned := {"home": true, "pasture": true}  # plot ids
var map := 2  # which world map this farm was saved on (main.gd MAP_VERSION)
var milestone := 0  # index of the next milestone in D.MILESTONES
var given := {}  # what has gone into the current milestone so far: "gold" and item ids
var orders: Array = []  # {"from", "item", "qty", "reward", "due"}
var tools := {"hoe": 0, "can": 0, "axe": -1, "pick": -1, "rod": -1, "shovel": 0}  # level 0-2; -1 not bought yet
var water := 20  # in the watering can
var workers: Array = []  # {"name", "skin", "job", "job2" (second job, or ""), "area": Rect2i, "seed"}
var next_worker := 0
var weeds := {}  # Vector2i -> look (0 or 1): a weed on tilled soil; the crop under it doesn't grow
var wild := {}  # Vector2i -> "rock", "stump" or "bramble" on land you haven't cleared
var wild_made := false  # the rubble is put on the plots for sale once, the first time the farm loads
var scarecrows: Array = []  # Vector2i where each scarecrow stands
var fish_caught := {}  # fish id -> how many caught, ever
var sold_today := 0
var earned_today := 0


func _ready() -> void:
	for id: String in all_items():
		prices[id] = base_price(id)
	inv = {"seed:radish": 10, "seed:carrot": 10, "seed:cabbage": 5}


# ---------- items ----------

func all_items() -> Array:
	return D.CROP_ORDER + D.GOODS.keys() + D.FISH.keys()


func item_name(id: String) -> String:
	if id.begins_with("seed:"):
		return D.CROPS[id.trim_prefix("seed:")].name + " seeds"
	if D.CROPS.has(id):
		return D.CROPS[id].name
	if D.GOODS.has(id):
		return D.GOODS[id].name
	if D.FISH.has(id):
		return D.FISH[id].name
	return id.capitalize()


## "3 carrots", "1 egg", "5 wheat": for sentences.
func amount(id: String, n: int) -> String:
	var name := item_name(id).to_lower()
	if n != 1 and not id in ["wheat", "milk", "wool"] and not id.begins_with("seed:"):
		name = {"tomato": "tomatoes", "strawberry": "strawberries"}.get(id, name + "s")
	if id == "milk":
		name = "bottle%s of milk" % ("" if n == 1 else "s")
	return "%d %s" % [n, name]


func count(id: String) -> int:
	return inv.get(id, 0)


func add(id: String, n := 1) -> void:
	inv[id] = count(id) + n
	if inv[id] <= 0:
		inv.erase(id)
	changed.emit()


func seeds_owned() -> Array:
	var out := []
	for id: String in D.CROP_ORDER:
		if count("seed:" + id) > 0:
			out.append(id)
	return out


# ---------- time ----------

func season() -> String:
	return D.SEASONS[((day - 1) / D.DAYS_PER_SEASON) % 4]


func season_day() -> int:
	return (day - 1) % D.DAYS_PER_SEASON + 1


func year() -> int:
	return (day - 1) / (D.DAYS_PER_SEASON * 4) + 1


func clock_text() -> String:
	var m := int(minutes) / 10 * 10
	var h := (m / 60) % 24
	var suffix := "am" if h < 12 else "pm"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m % 60, suffix]


func date_text() -> String:
	return "%s %d" % [D.SEASON_NAMES[season()], season_day()] + ("" if year() == 1 else ", year %d" % year())


func tick(delta: float) -> void:
	if paused:
		return
	minutes += delta * (D.DAY_END - D.DAY_START) / D.REAL_SECONDS_PER_DAY


func in_season(crop: String, s := "") -> bool:
	return (s if s != "" else season()) in D.CROPS[crop].seasons


# ---------- market ----------

func base_price(id: String) -> float:
	if D.CROPS.has(id):
		return D.CROPS[id].price * (1.0 if in_season(id) else D.OFF_SEASON)
	if D.FISH.has(id):
		return D.FISH[id].price
	return D.GOODS[id].price


func market_open() -> bool:
	return milestone > 0


## What the next unit of an item sells for at the stall.
func sell_price(id: String) -> int:
	var p: float = prices.get(id, base_price(id))
	if id == hot:
		p *= D.HOT_BONUS
	if not market_open():
		p *= D.CART_RATE
	return maxi(1, roundi(p))


func sell(id: String, n := 1) -> int:
	var total := 0
	for i in mini(n, count(id)):
		total += sell_price(id)
		prices[id] = maxf(prices.get(id, base_price(id)) * (1.0 - D.DROP_PER_SALE), base_price(id) * D.PRICE_FLOOR)
		inv[id] -= 1
	if count(id) <= 0:
		inv.erase(id)
	gold += total
	earned_today += total
	sold_today += n
	changed.emit()
	return total


## How the price compares with normal: below 1 means flooded, above means in demand.
func price_ratio(id: String) -> float:
	return float(sell_price(id)) / maxf(1.0, base_price(id))


func _recover_prices() -> void:
	for id: String in all_items():
		var base := base_price(id)
		var p: float = prices.get(id, base)
		prices[id] = p + (base - p) * D.RECOVER_PER_DAY
	# something is in demand today, preferably a crop that grows now
	var choices := []
	for id: String in D.CROP_ORDER:
		if in_season(id):
			choices.append(id)
	choices += ["egg", "milk"]
	hot = choices[randi() % choices.size()]


func buy(cost: int) -> bool:
	if gold < cost:
		message.emit("You need %d more gold." % (cost - gold))
		return false
	gold -= cost
	changed.emit()
	return true


# ---------- orders on the notice board ----------

func _new_orders(npcs: Array) -> void:
	orders = orders.filter(func(o): return o.due >= day)
	var tries := 0
	while orders.size() < (4 if milestone >= 3 else 3) and tries < 20:
		tries += 1
		var who: String = npcs[randi() % npcs.size()]
		var wants: Array = D.NPCS[who].wants.filter(func(i): return _can_get(i))
		if wants.is_empty() or orders.any(func(o): return o.from == who):
			continue
		var item: String = wants[randi() % wants.size()]
		var big := who == "tobias"
		var qty := randi_range(10, 20) if big else randi_range(3, 8)
		if D.GOODS.has(item):
			qty = maxi(2, qty / 2)
		orders.append({"from": who, "item": item, "qty": qty, "reward": roundi(qty * base_price(item) * D.ORDER_BONUS),
			"due": day + randi_range(3, 5)})


## Whether the player could get this item now: a crop in season, or a good from an animal they own.
func _can_get(item: String) -> bool:
	if D.CROPS.has(item):
		return in_season(item)
	if D.FISH.has(item):
		return season() in D.FISH[item].seasons
	var kind: String = D.GOODS[item].animal
	return animals.any(func(a): return a.owned and a.kind == kind)


func deliver(i: int) -> bool:
	var o: Dictionary = orders[i]
	if count(o.item) < o.qty:
		return false
	add(o.item, -o.qty)
	gold += o.reward
	earned_today += o.reward
	orders.remove_at(i)
	message.emit("%s paid you %d gold. Thank you!" % [D.NPCS[o.from].name, o.reward])
	changed.emit()
	return true


# ---------- land ----------

func plot_at(c: Vector2i) -> Dictionary:
	for p: Dictionary in D.PLOTS:
		if (p.rect as Rect2i).has_point(c):
			return p
	return {}


func owns(c: Vector2i) -> bool:
	var p := plot_at(c)
	return not p.is_empty() and owned.has(p.id)


# ---------- milestones ----------

func current_milestone() -> Dictionary:
	return D.MILESTONES[milestone] if milestone < D.MILESTONES.size() else {}


func done(id: String) -> bool:
	for i in milestone:
		if D.MILESTONES[i].id == id:
			return true
	return false


func worker_slots() -> int:
	return 0 if milestone == 0 else D.MILESTONES[milestone - 1].slots


## Puts in as much gold and as many goods as the player has toward the current milestone.
## Returns true when that completes it.
## Gives to the current project: up to max_gold gold (never the gold kept back for tonight's wages),
## and, if goods is true, the goods it still needs. Returns true when that finishes the project.
func contribute(max_gold := -1, goods := true) -> bool:
	var m := current_milestone()
	if m.is_empty():
		return false
	var g := mini(spare_gold(), m.gold - given.get("gold", 0))
	if max_gold >= 0:
		g = mini(g, max_gold)
	g = maxi(g, 0)
	gold -= g
	given["gold"] = given.get("gold", 0) + g
	for id: String in (m.items if goods else {}):
		var n := mini(count(id), m.items[id] - given.get(id, 0))
		if n > 0:
			add(id, -n)
			given[id] = given.get(id, 0) + n
	changed.emit()
	if given.get("gold", 0) < m.gold:
		return false
	for id: String in m.items:
		if given.get(id, 0) < m.items[id]:
			return false
	milestone += 1
	given = {}
	changed.emit()
	return true


# ---------- workers ----------

func hire() -> Dictionary:
	if workers.size() >= worker_slots():
		return {}
	var i := next_worker % D.WORKER_NAMES.size()
	next_worker += 1
	var w := {"name": D.WORKER_NAMES[i], "skin": D.WORKER_SKINS[i], "job": "", "job2": "", "area": Rect2i(), "seed": ""}
	workers.append(w)
	changed.emit()
	return w


func wages_due() -> int:
	var n := 0
	for w: Dictionary in workers:
		n += wage(w)
	return n


## A worker's daily wage: more than double with a second job.
func wage(w: Dictionary) -> int:
	return D.WAGE_TWO_JOBS if str(w.get("job2", "")) != "" else D.WAGE


## Gold you can give away and still pay tonight's wages.
func has_tool(id: String) -> bool:
	return int(tools.get(id, -1)) >= 0


func spare_gold() -> int:
	return maxi(gold - maxi(wages_due() - savings, 0), 0)


## Moves gold into savings (n < 0: all of it). Returns how much moved.
func deposit(n: int) -> int:
	n = gold if n < 0 else mini(n, gold)
	gold -= n
	savings += n
	changed.emit()
	return n


## Takes gold back out of savings (n < 0: all of it). Returns how much moved.
func withdraw(n: int) -> int:
	n = savings if n < 0 else mini(n, savings)
	savings -= n
	gold += n
	changed.emit()
	return n


## On the last day of a season: the crops in the ground that will wilt tonight, crop id -> how many.
func wilting_tonight() -> Dictionary:
	var out := {}
	if season_day() != D.DAYS_PER_SEASON:
		return out
	var next: String = D.SEASONS[(D.SEASONS.find(season()) + 1) % 4]
	for c: Vector2i in crops:
		var id: String = crops[c].id
		if not in_season(id, next):
			out[id] = int(out.get(id, 0)) + 1
	return out


## "12 carrots and 5 cabbages"
func list_amounts(counts: Dictionary) -> String:
	var parts: Array = counts.keys().map(func(id): return amount(id, counts[id]))
	if parts.size() <= 1:
		return "".join(parts)
	return ", ".join(parts.slice(0, -1)) + " and " + parts[-1]


## How many workers tonight's gold and savings can't pay, in the order pay_wages() goes.
func unpaid_tonight() -> int:
	var have := savings + gold
	var unpaid := 0
	for w: Dictionary in workers:
		if have >= wage(w):
			have -= wage(w)
		else:
			unpaid += 1
	return unpaid


## Pays everyone it can. Workers who can't be paid quit; returns their names.
func pay_wages() -> Array:
	var quit := []
	var kept := []
	for w: Dictionary in workers:
		var pay := wage(w)
		if savings + gold >= pay:
			var from_savings := mini(savings, pay)
			savings -= from_savings
			gold -= pay - from_savings
			kept.append(w)
		else:
			quit.append(w.name)
	workers = kept
	return quit


# ---------- the night: everything that happens between sleeping and waking ----------

## Returns notes for the morning report.
func new_day(npcs: Array) -> Array:
	var notes := []
	var old_season := season()
	var quit := pay_wages()
	if workers.size() > 0:
		notes.append("Paid %d gold in wages." % wages_due())
	for n: String in quit:
		notes.append("%s wasn't paid and quit." % n)
	day += 1
	minutes = D.DAY_START
	# crops grow if they were watered and no weed is choking them
	for c: Vector2i in crops.keys():
		if soil.get(c, false) and not weeds.has(c):
			crops[c].age += 1
	if season() != old_season:
		notes.append("%s has begun!" % D.SEASON_NAMES[season()])
		var died := {}
		for c: Vector2i in crops.keys():
			if not in_season(crops[c].id):
				died[crops[c].id] = int(died.get(crops[c].id, 0)) + 1
				crops.erase(c)
				weeds.erase(c)
		if died.size() > 0:
			notes.append("These couldn't grow in %s and wilted: %s. The soil is still tilled, ready for %s seeds from Mira."
				% [D.SEASON_NAMES[season()].to_lower(), list_amounts(died), D.SEASON_NAMES[season()].to_lower()])
	for c: Vector2i in soil.keys():
		soil[c] = false
	var sprouted := 0
	for c: Vector2i in soil.keys():
		if not weeds.has(c) and owns(c) and randf() < D.WEED_CHANCE:
			weeds[c] = randi() % 2
			sprouted += 1
	if sprouted > 0:
		notes.append("%d weed%s came up in your fields. Pull them with the hoe, or crops under them won't grow."
			% [sprouted, "" if sprouted == 1 else "s"])
	var soon := wilting_tonight()
	if soon.size() > 0:
		notes.append("Last day of %s! Tonight these wilt, because they can't grow in %s: %s. Harvest what's ready today."
			% [D.SEASON_NAMES[season()].to_lower(), D.SEASON_NAMES[D.SEASONS[(D.SEASONS.find(season()) + 1) % 4]].to_lower(),
			list_amounts(soon)])
	_recover_prices()
	_new_orders(npcs)
	sold_today = 0
	earned_today = 0
	changed.emit()
	return notes


func crop_stage(c: Vector2i) -> int:
	var cr: Dictionary = crops[c]
	var days: int = D.CROPS[cr.id].days
	if cr.age >= days:
		return 3
	if cr.age * 3 >= days * 2:
		return 2
	if cr.age >= 1:
		return 1
	return 0


func age_for_stage(crop: String, stage: int) -> int:
	var days: int = D.CROPS[crop].days
	return [0, 1, ceili(days * 2.0 / 3.0), days][stage]


# ---------- saving ----------

static func _key(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


static func _cell(s: String) -> Vector2i:
	var p := s.split(",")
	return Vector2i(int(p[0]), int(p[1]))


func to_dict() -> Dictionary:
	var s := {}
	for c: Vector2i in soil:
		s[_key(c)] = soil[c]
	var cr := {}
	for c: Vector2i in crops:
		cr[_key(c)] = crops[c]
	var pr := {}
	for c: Vector2i in products:
		pr[_key(c)] = products[c]
	var an := []
	for a: Dictionary in animals:
		an.append({"kind": a.kind, "home": _key(a.home), "owned": a.owned, "tended": a.tended, "last": a.last})
	var wk := []
	for w: Dictionary in workers:
		var r: Rect2i = w.area
		wk.append({"name": w.name, "skin": w.skin, "job": w.job, "job2": w.get("job2", ""), "seed": w.seed, "area": [r.position.x, r.position.y, r.size.x, r.size.y]})
	var wd := {}
	for c: Vector2i in weeds:
		wd[_key(c)] = weeds[c]
	var wl := {}
	for c: Vector2i in wild:
		wl[_key(c)] = wild[c]
	return {"version": 1, "map": map, "weeds": wd, "wild": wl, "wild_made": wild_made, "scarecrows": scarecrows.map(_key),
		"fish_caught": fish_caught, "savings": savings, "gold": gold, "day": day, "inv": inv, "prices": prices, "hot": hot, "soil": s, "crops": cr,
		"products": pr, "animals": an, "owned": owned.keys(), "milestone": milestone, "given": given, "orders": orders,
		"tools": tools, "water": water, "workers": wk, "next_worker": next_worker}


func from_dict(d: Dictionary) -> void:
	gold = int(d.gold)
	map = int(d.get("map", 1))
	savings = int(d.get("savings", 0))
	day = int(d.day)
	minutes = D.DAY_START
	inv = {}
	for k: String in d.inv:
		inv[k] = int(d.inv[k])
	prices = {}
	for k: String in d.prices:
		prices[k] = float(d.prices[k])
	for id: String in all_items():
		if not prices.has(id):
			prices[id] = base_price(id)
	hot = d.hot
	soil = {}
	for k: String in d.soil:
		soil[_cell(k)] = bool(d.soil[k])
	crops = {}
	for k: String in d.crops:
		crops[_cell(k)] = {"id": d.crops[k].id, "age": int(d.crops[k].age)}
	products = {}
	for k: String in d.products:
		products[_cell(k)] = d.products[k]
	animals = []
	for a: Dictionary in d.animals:
		animals.append({"kind": a.kind, "home": _cell(a.home), "owned": bool(a.owned), "tended": bool(a.tended), "last": int(a.last)})
	owned = {}
	for k: String in d.owned:
		owned[k] = true
	milestone = int(d.milestone)
	given = {}
	for k: String in d.given:
		given[k] = int(d.given[k])
	orders = []
	for o: Dictionary in d.orders:
		orders.append({"from": o.from, "item": o.item, "qty": int(o.qty), "reward": int(o.reward), "due": int(o.due)})
	tools = {"hoe": int(d.tools.hoe), "can": int(d.tools.can), "axe": int(d.tools.get("axe", -1)),
		"pick": int(d.tools.get("pick", -1)), "rod": int(d.tools.get("rod", -1)), "shovel": 0}
	water = int(d.water)
	workers = []
	for w: Dictionary in d.workers:
		var a: Array = w.area
		workers.append({"name": w.name, "skin": w.skin, "job": w.job, "job2": str(w.get("job2", "")), "seed": w.seed,
			"area": Rect2i(int(a[0]), int(a[1]), int(a[2]), int(a[3]))})
	next_worker = int(d.next_worker)
	weeds = {}
	for k: String in d.get("weeds", {}):
		weeds[_cell(k)] = int(d.weeds[k])
	wild = {}
	for k: String in d.get("wild", {}):
		wild[_cell(k)] = String(d.wild[k])
	wild_made = bool(d.get("wild_made", false))
	scarecrows = []
	for k: String in d.get("scarecrows", []):
		scarecrows.append(_cell(k))
	fish_caught = {}
	for k: String in d.get("fish_caught", {}):
		fish_caught[k] = int(d.fish_caught[k])
	changed.emit()


func save() -> void:
	var f := FileAccess.open(save_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(to_dict(), "\t"))


static func load_save() -> Dictionary:
	if not FileAccess.file_exists(save_path()):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(save_path()))
	return parsed if parsed is Dictionary else {}


static func delete_save() -> void:
	if FileAccess.file_exists(save_path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path()))

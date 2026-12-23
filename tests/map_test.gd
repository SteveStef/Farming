extends SceneTree
## The pinwheel village map, and moving a farm saved on the first map over to it.
## Run: godot --headless --path . -s res://tests/map_test.gd

const D := preload("res://scripts/data.gd")
const G := preload("res://scripts/game.gd")
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


## Tiles reachable on foot from a tile (blocked tiles stop you; standing villagers and animals don't).
func walkable_from(main: Node, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var t := c + d
			if main.in_map(t) and not main.blocked.has(t) and not seen.has(t):
				seen[t] = true
				todo.append(t)
	return seen


func _initialize() -> void:
	# ---------- a new farm on the new map ----------
	G.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main.ui.close()
	var g = main.game
	check(main.map_size == Vector2i(80, 56), "the map is 80 x 56 (%s)" % main.map_size)
	check(g.map == main.MAP_VERSION, "a new farm is on map %d" % g.map)
	var mine: Array = g.animals.filter(func(a): return a.owned)
	check(mine.size() == 2 and mine.all(func(a): return a.kind == "chicken"), "a new farm owns just two chickens (%d)" % mine.size())
	check(g.animals.filter(func(a): return not a.owned and a.kind != "duck").size() >= 4, "Juniper's animals aren't yours")
	check(mine.all(func(a): return g.owns(a.home)), "your chickens live on your land")
	# the farmhouse door is close to the village
	var stall: Vector2i = main.buildings.keys().filter(func(c): return main.buildings[c] == "X")[0]
	var walk: int = absi(main.home_door.x - stall.x) + absi(main.home_door.y - stall.y)
	check(walk <= 26, "the market stall is %d tiles from your door" % walk)
	check(main.buildings.values().count("G") == 3 * 8, "three empty farmhouses for friends")
	# everywhere that matters can be walked to from your door (the bridge once it's rebuilt)
	g.milestone = 2
	main._apply_milestones(false)
	var reach: Dictionary = walkable_from(main, main.home_door)
	for id: String in D.NPCS:
		var t: Vector2i = D.NPCS[id].tile
		check(not main.blocked.has(t) and reach.has(t), "%s's spot %s can be reached" % [id, t])
	for p: Dictionary in D.PLOTS:
		var r: Rect2i = p.rect
		check(Rect2i(Vector2i.ZERO, main.map_size).encloses(r), "%s is on the map" % p.name)
		for q: Dictionary in D.PLOTS:
			if q.id != p.id:
				check(not r.intersects(q.rect), "%s and %s don't overlap" % [p.name, q.name]) if p.id < q.id else null
		if p.price > 0:
			var beside: bool = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(d): return reach.has(p.sign + d))
			check(r.has_point(p.sign) and beside,
				"%s: its sign %s is on it, and you can walk up to it" % [p.name, p.sign])
		var land := 0
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				land += 1 if main.terrain_at(Vector2i(x, y)) in ["g", "t"] and not main.buildings.has(Vector2i(x, y)) else 0
		check(land >= r.get_area() * 0.9, "%s is nearly all farmland (%d of %d)" % [p.name, land, r.get_area()])
	var spot: Rect2i = main.FISH_SPOT
	var bank := 0
	for y in range(spot.position.y, spot.end.y):
		for x in range(spot.position.x, spot.end.x):
			bank += 1 if main.can_fish(Vector2i(x, y)) else 0
	check(bank >= 6, "your own pond is in the fishing workers' spot (%d water tiles)" % bank)
	check(main.fishing.pick_fish(Vector2i(17, 32)) != "" and D.FISH[main.fishing.pick_fish(Vector2i(10, 46))].where != "pond",
		"your pond has pond fish, the river river fish")
	root.remove_child(main)
	main.free()

	# ---------- a farm saved on the first map moves over ----------
	var old := {"version": 1, "gold": 700, "savings": 50, "day": 28, "milestone": 2, "given": {"milk": 1},
		"inv": {"carp": 3, "seed:wheat": 6}, "prices": {}, "hot": "radish", "orders": [], "water": 40,
		"tools": {"hoe": 1, "can": 1, "axe": -1, "pick": -1, "rod": 2}, "next_worker": 5,
		"soil": {"4,4": false, "5,4": true, "6,5": false}, "crops": {"4,4": {"id": "carrot", "age": 2},
			"5,4": {"id": "carrot", "age": 1}, "6,5": {"id": "wheat", "age": 3}},
		"products": {"8,16": "egg"}, "scarecrows": ["3,7"], "weeds": {"4,4": 1}, "wild": {"20,14": "rock"}, "wild_made": true,
		"owned": ["home", "pasture", "pond"], "fish_caught": {"carp": 4},
		"animals": [{"kind": "chicken", "home": "23,4", "owned": true, "tended": false, "last": 0},
			{"kind": "cow", "home": "6,17", "owned": true, "tended": false, "last": 0},
			{"kind": "pig", "home": "7,18", "owned": true, "tended": true, "last": 20},
			{"kind": "duck", "home": "33,5", "owned": false, "tended": false, "last": 0}],
		"workers": [{"name": "Moss", "skin": "worker_orange", "job": "fish", "job2": "", "seed": "", "area": [26, 6, 1, 1]},
			{"name": "Rook", "skin": "worker_purple", "job": "weed", "job2": "harvest", "seed": "", "area": [4, 3, 10, 8]}]}
	var f := FileAccess.open(G.save_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	g = main.game
	check(g.map == main.MAP_VERSION, "the old farm is on the new map now")
	check(main.ui.panel.visible, "a note says what happened")
	check(g.gold == 700 + 500 and g.savings == 50 and g.day == 28 and g.milestone == 2, "gold (+500 for the pond meadow), savings, day and projects kept (%d)" % g.gold)
	check(g.count("seed:carrot") == 2 and g.count("seed:wheat") == 7, "a seed back for each crop in the ground")
	check(g.count("egg") == 1 and g.count("scarecrow") == 1 and g.count("carp") == 3, "goods and scarecrows back in the backpack")
	check(g.tools.rod == 2 and g.fish_caught.carp == 4, "tools and fish kept")
	check(g.owned.keys() == ["home", "pasture"] and g.crops.is_empty() and g.weeds.is_empty() and g.scarecrows.is_empty(),
		"the land starts again from the map")
	check(g.soil.size() == 60 and g.soil.keys().all(func(c): return g.owns(c)), "the home field's soil (%d tiles)" % g.soil.size())
	check(not g.wild.has(Vector2i(20, 14)) and g.wild.size() > 30, "the new plots for sale are overgrown (%d)" % g.wild.size())
	mine = g.animals.filter(func(a): return a.owned)
	var kinds: Array = mine.map(func(a): return a.kind)
	kinds.sort()
	check(kinds == ["chicken", "chicken", "pig"], "two chickens, plus the pig you bought (%s)" % str(kinds))
	check(mine.all(func(a): return g.owns(a.home)), "they all live in your pasture")
	check(g.workers.size() == 2 and g.workers[0].area == main.FISH_SPOT and g.workers[1].area == D.PLOTS[0].rect
		and g.workers[1].job2 == "harvest", "workers keep their jobs; the fisher goes to your pond")
	var saved: Dictionary = G.load_save()
	check(int(saved.get("map", 0)) == main.MAP_VERSION, "the moved farm is saved straight away")
	root.remove_child(main)
	main.free()
	# loading it again doesn't move it twice
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	check(main.game.gold == 1200 and not main.ui.panel.visible, "loading again changes nothing")
	root.remove_child(main)
	main.free()
	G.delete_save()
	print("FAILS %d" % fails)
	quit()

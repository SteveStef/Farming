extends SceneTree
## Farm upkeep and fishing: the quicker pace and the radish, rubble on land for sale, weeds that stop crops
## growing, crows that eat crops unless chased off or kept away by a scarecrow, the weed-and-guard worker,
## and fishing from the cast to the catch. Run: godot --headless --path . -s res://tests/upkeep_test.gd

const D := preload("res://scripts/data.gd")
var main: Node
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func seconds(s: float) -> void:
	await create_timer(s).timeout


func _initialize() -> void:
	preload("res://scripts/game.gd").delete_save()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main.ui.close()
	var g = main.game
	var p = main.player

	# ---------- pace ----------
	check(D.REAL_SECONDS_PER_DAY == 480.0, "a day is 8 real minutes")
	check(D.CROPS.radish.days == 2 and g.in_season("radish"), "radish grows in 2 days, in spring")
	check(g.count("seed:radish") == 10, "a new farm starts with 10 radish seeds")

	# ---------- buying tools from Bram ----------
	check(not g.has_tool("axe") and not ("rod" in main.ui.hotbar_items), "the axe, pickaxe and rod aren't owned at the start")
	g.gold = 500
	for t in ["axe", "pick", "rod"]:
		main.ui._upgrade(t)
	await frames(1)
	check(g.has_tool("axe") and g.has_tool("pick") and g.has_tool("rod") and g.gold == 500 - 100 - 120 - 60,
		"Bram sells them (%d gold left)" % g.gold)
	check(main.ui.hotbar_items.slice(0, 6) == ["hoe", "can", "shovel", "axe", "pick", "rod"], "and they go in the hotbar")
	main.ui._upgrade("pick")
	check(g.tools.pick == 0 and g.gold == 220, "can't upgrade without the gold")
	g.gold = 250
	main.ui._upgrade("pick")
	check(g.tools.pick == 1 and g.gold == 0, "the copper pickaxe costs 250")

	# ---------- rubble ----------
	check(g.wild.size() > 40, "plots for sale are overgrown (%d things)" % g.wild.size())
	var on_owned := 0
	var unblocked := 0
	for c: Vector2i in g.wild:
		on_owned += 1 if g.owns(c) else 0
		unblocked += 0 if main.blocked.has(c) else 1
	check(on_owned == 0 and unblocked == 0, "none on owned land (%d), all block the way (%d free)" % [on_owned, unblocked])
	var loop: Rect2i = D.PLOTS.filter(func(q): return q.id == "lane")[0].rect
	var edge := 0
	for c: Vector2i in g.wild:
		if loop.has_point(c) and (c.x == loop.position.x or c.y == loop.position.y or c.x == loop.end.x - 1 or c.y == loop.end.y - 1):
			edge += 1
	check(edge == 0, "the edge of a plot stays clear")
	# the first plot for sale with both a rock and a stump on it
	var plot: Dictionary = {}
	var rock := Vector2i(-1, -1)
	var stump := Vector2i(-1, -1)
	for q: Dictionary in D.PLOTS:
		if q.price > 0 and plot.is_empty() and _find_wild(g, "rock", q.rect).x >= 0 and _find_wild(g, "stump", q.rect).x >= 0:
			plot = q
			rock = _find_wild(g, "rock", q.rect)
			stump = _find_wild(g, "stump", q.rect)
	check(not plot.is_empty(), "%s has a rock %s and a stump %s" % [plot.get("name", "?"), rock, stump])
	main._swing_at_wild(rock, "pick")
	check(g.wild.has(rock), "can't break rocks on land you don't own")
	g.gold += 2000
	main.buy_plot(plot.id)
	check(g.owns(rock), "bought the %s" % plot.name)
	main._swing_at_wild(rock, "axe")
	check(g.wild.has(rock) and not main.wild_hits.has(rock), "the axe doesn't work on a rock")
	main._swing_at_wild(rock, "pick")
	check(g.wild.has(rock), "a rock takes more than one hit")
	main._swing_at_wild(rock, "pick")
	check(not g.wild.has(rock) and not main.blocked.has(rock) and not main.wild_sprites.has(rock), "two hits break the rock")
	for i in 3:
		main._swing_at_wild(stump, "axe")
	check(not g.wild.has(stump), "three axe hits clear a stump")
	check(main.can_till(rock), "the cleared tile can be tilled")

	# ---------- weeds ----------
	var a := Vector2i(5, 21)
	var b := Vector2i(6, 21)
	for c in [a, b]:
		if not g.soil.has(c):
			main.till(c)
		g.crops[c] = {"id": "radish", "age": 0}
		main._update_crop(c)
	g.weeds[a] = 0
	main._update_weed(a)
	g.soil[a] = true
	g.soil[b] = true
	g.new_day(main._order_givers())
	check(g.crops[a].age == 0 and g.crops[b].age == 1, "a weed stops the crop under it growing (%d, %d)" % [g.crops[a].age, g.crops[b].age])
	g.weeds[a] = 0
	main._update_weed(a)
	main.use(a, Vector2i.RIGHT, "hoe")
	check(not g.weeds.has(a) and g.crops.has(a) and not main.weed_sprites.has(a), "the hoe pulls the weed and leaves the crop")
	var before: int = g.weeds.size()
	for i in 4:
		g.new_day(main._order_givers())
	check(g.weeds.size() > before, "weeds come up over a few days (%d)" % g.weeds.size())
	var stray := 0
	for c: Vector2i in g.weeds:
		stray += 0 if g.soil.has(c) and g.owns(c) else 1
	check(stray == 0, "weeds only grow in your tilled soil")

	# ---------- crows and the scarecrow ----------
	for c: Vector2i in g.weeds.keys():
		main.pull_weed(c)
	var field: Array[Vector2i] = []
	for c: Vector2i in g.crops:
		if g.owns(c):
			field.append(c)
	var far: Vector2i = field[0]
	for c in field:
		if c.distance_to(Vector2i(40, 27)) < far.distance_to(Vector2i(40, 27)):
			far = c
	main.release(p.tile, p)
	p.place(Vector2i(40, 27))  # far from the field
	var crow: Node2D = main.spawn_crow(far)
	while crow.state == "in":
		await frames(1)
	check(crow.state == "peck" and crow.position.distance_to(main.tile_to_feet(far)) < 4.0, "a crow lands on the crop")
	crow.t = D.CROW_EAT
	await frames(2)
	check(not g.crops.has(far) and crow.state == "out", "left alone, it eats the crop and flies off")
	var near: Vector2i = field.filter(func(c): return g.crops.has(c))[0]
	var crow2: Node2D = main.spawn_crow(near)
	while crow2.state == "in":
		await frames(1)
	main.release(p.tile, p)
	p.place(near + Vector2i(1, 0) if main.is_free(near + Vector2i(1, 0)) else near)
	await frames(2)
	check(crow2.state == "out" and g.crops.has(near), "walking close scares it off before it eats")
	while is_instance_valid(crow2) and not crow2.is_queued_for_deletion():
		await frames(1)
	check(main.crows.is_empty(), "crows that fly away are gone")
	var spot := Vector2i(-1, -1)
	var home: Rect2i = D.PLOTS[0].rect
	for y in range(home.position.y, home.end.y):
		for x in range(home.position.x, home.end.x):
			if spot.x < 0 and main.can_place_scarecrow(Vector2i(x, y)):
				spot = Vector2i(x, y)
	g.add("scarecrow")
	main.ui._refresh_hotbar()
	check("scarecrow" in main.ui.hotbar_items, "a scarecrow shows in the hotbar")
	main.place_scarecrow(spot)
	check(g.scarecrows.has(spot) and main.blocked.has(spot) and g.count("scarecrow") == 0, "the scarecrow goes up at %s" % spot)
	check(main.guarded(spot + Vector2i(4, -4)) and not main.guarded(spot + Vector2i(5, 0)), "it guards 4 tiles each way")

	# ---------- the weed-and-guard worker ----------
	var w_tile := Vector2i(8, 21)
	if not g.soil.has(w_tile):
		main.till(w_tile)
	g.weeds[w_tile] = 1
	main._update_weed(w_tile)
	g.milestone = 1
	var w: Dictionary = main.hire_worker()
	w.job = "weed"
	w.area = Rect2i(4, 20, 10, 6)
	g.minutes = 8 * 60
	var waited := 0.0
	while g.weeds.has(w_tile) and waited < 25.0:
		await seconds(0.25)
		waited += 0.25
	check(not g.weeds.has(w_tile), "a weed-and-guard worker pulls weeds in their area (%.1f s)" % waited)
	# the same worker clears land with your axe and pickaxe
	var wild_spot := Vector2i(-1, -1)
	for c: Vector2i in g.wild:
		if g.owns(c):
			wild_spot = c
	w.job = "clear"
	w.area = Rect2i(wild_spot - Vector2i(2, 2), Vector2i(5, 5))
	g.minutes = 8 * 60
	waited = 0.0
	while g.wild.has(wild_spot) and waited < 25.0:
		await seconds(0.25)
		waited += 0.25
	check(wild_spot.x >= 0 and not g.wild.has(wild_spot), "a clear-land worker clears rubble at %s (%.1f s)" % [wild_spot, waited])
	# and fishes with your rod when their area touches the pond
	w.job = "fish"
	w.area = main.FISH_SPOT  # the bank round your pond
	var fish_before := 0
	for f: String in D.FISH:
		fish_before += g.count(f)
	var fish_now := fish_before
	waited = 0.0
	var node: Node2D = main.worker_nodes.get(w.name)
	while fish_now == fish_before and waited < 40.0:
		await seconds(0.25)
		waited += 0.25
		if node and node.fish_spot != Vector2i(-1, -1) and node.wait > 1.0:
			node.wait = 0.05  # don't wait the full half minute for a bite
		fish_now = 0
		for f: String in D.FISH:
			fish_now += g.count(f)
	check(fish_now > fish_before, "a fishing worker catches fish into the backpack (%.1f s)" % waited)
	# after a catch they cast again; let the swing finish
	waited = 0.0
	while not (node.bobber.visible and node.sprite.texture == node.fish_tex) and waited < 3.0:
		await seconds(0.1)
		waited += 0.1
	check(node.fish_spot != Vector2i(-1, -1) and node.sprite.texture == node.fish_tex and node.bobber.visible and node.line.visible,
		"they fish like the farmer: the rod pose, line and bobber (%s %s %s %s)" % [node.fish_spot, node.sprite.texture.resource_path, node.bobber.visible, node.line.visible])

	# someone steps in front of a worker walking to the water: they wait, and never fish from where they stand
	node._stop_fishing()
	main.release(node.tile, node)
	node.place(Vector2i(24, 32))
	var blocker := Node2D.new()
	main.occupy(Vector2i(23, 32), blocker)
	var walk: Array[Vector2i] = [Vector2i(23, 32), Vector2i(22, 32), Vector2i(21, 32), Vector2i(20, 32)]
	node.path = walk
	node.target = Vector2i(19, 32)
	node.doing = "fish"
	for i in 4:
		node._think()
	check(node.fish_spot == Vector2i(-1, -1), "a worker blocked on the way to the water doesn't fish from afar")
	node._work()
	check(node.fish_spot == Vector2i(-1, -1), "and a job is never done from more than a tile away")
	main.release(Vector2i(23, 32), blocker)
	blocker.free()

	# ---------- a second job, for more than double the wage ----------
	w.job = "harvest"
	w.job2 = "fish"
	check(g.wage(w) == D.WAGE_TWO_JOBS and D.WAGE_TWO_JOBS > 2 * D.WAGE, "a second job costs %d gold a day" % g.wage(w))
	check(node.jobs() == ["harvest", "fish"], "first job first: %s" % str(node.jobs()))
	waited = 0.0
	while node.fish_spot == Vector2i(-1, -1) and waited < 20.0:
		await seconds(0.25)
		waited += 0.25
	check(node.fish_spot != Vector2i(-1, -1), "with nothing to harvest, they fish (%.1f s)" % waited)
	var ripe := Vector2i(-1, -1)
	for y in range(w.area.position.y, w.area.end.y):
		for x in range(w.area.position.x, w.area.end.x):
			var c := Vector2i(x, y)
			if ripe.x < 0 and main.is_free(c) and not main.can_fish(c) and not g.wild.has(c) and c != node.tile:
				ripe = c
	g.soil[ripe] = false
	g.crops[ripe] = {"id": "radish", "age": 5}
	main._update_crop(ripe)
	waited = 0.0
	while g.crops.has(ripe) and waited < 20.0:
		await seconds(0.25)
		waited += 0.25
	check(not g.crops.has(ripe), "a crop ripens at %s: they reel in and harvest it (%.1f s)" % [ripe, waited])
	var saved: Dictionary = g.to_dict()
	var g2 = preload("res://scripts/game.gd").new()
	g2.from_dict(saved)
	check(g2.workers[-1].job2 == "fish" and g2.wages_due() == g.wages_due(), "the second job saves")
	g2.free()
	w.job2 = ""
	check(g.wage(w) == D.WAGE, "back to one job: %d gold a day" % g.wage(w))
	main.fire_worker(w.name)

	# ---------- fishing ----------
	g.minutes = 7 * 60
	var pond := Vector2i(17, 32)
	var river := Vector2i(10, 46)
	var pond_fish := {}
	var river_fish := {}
	for i in 200:
		pond_fish[main.fishing.pick_fish(pond)] = true
		river_fish[main.fishing.pick_fish(river)] = true
	check(pond_fish.keys().all(func(f): return D.FISH[f].where != "river"), "pond fish in spring mornings: %s" % str(pond_fish.keys()))
	check(river_fish.has("trout") and not river_fish.has("carp"), "river fish: %s" % str(river_fish.keys()))
	g.minutes = 22 * 60
	var night := {}
	for i in 200:
		night[main.fishing.pick_fish(river)] = true
	check(night.has("catfish") and not night.has("trout"), "at night the river has catfish, no trout: %s" % str(night.keys()))
	g.minutes = 9 * 60
	# cast with the rod, from the bank by the pond, facing the water
	main.release(p.tile, p)
	p.place(Vector2i(14, 32))
	p.facing = Vector2i.RIGHT
	main.ui.select("rod")
	p._use()
	check(not p.acting.is_empty(), "the rod plays its cast")
	while not p.acting.is_empty():
		await frames(1)
	var f = main.fishing
	check(f.active() and f.state == "wait" and f.bobber.visible, "the bobber is in the water")
	f.press()
	check(not f.active(), "pressing before the bite loses it")
	f.cast(Vector2i(15, 32), Vector2i.RIGHT)
	f.wait = 0.0
	await frames(2)
	check(f.state == "bite", "a fish bites")
	f.t = D.BITE_WINDOW + 0.1
	await frames(2)
	check(not f.active(), "waiting too long after the bite loses it")
	f.cast(Vector2i(15, 32), Vector2i.RIGHT)
	f.wait = 0.0
	await frames(2)
	f.press()
	check(f.state == "reel", "pressing on the bite starts reeling in")
	var caught: String = f.fish
	var had: int = g.count(caught)
	f.marker = (f.zone.x + f.zone.y) / 2.0
	f.sweep = 0.0
	f.press()
	check(g.count(caught) == had + 1 and g.fish_caught.has(caught), "a press in the green zone lands a %s" % caught)
	f.cast(Vector2i(15, 32), Vector2i.RIGHT)
	f.wait = 0.0
	await frames(2)
	f.press()
	f.marker = f.zone.x - 0.05 if f.zone.x > 0.06 else f.zone.y + 0.05
	f.sweep = 0.0
	var count_before: int = g.count(f.fish)
	var which: String = f.fish
	f.press()
	check(g.count(which) == count_before and not f.active(), "a press outside the zone loses it")
	var gold: int = g.gold
	g.sell(caught)
	check(g.gold > gold, "fish sell at the market (%d gold)" % (g.gold - gold))
	main.ui.select("rod")
	p.facing = Vector2i.LEFT
	p._use()
	check(p.acting.is_empty() and not f.active(), "the rod does nothing facing land")

	# ---------- giving to the mayor keeps wage money; the last day of a season warns ----------
	g.milestone = 1
	g.given = {}
	g.workers = [{"name": "Pip", "skin": "worker_green", "job": "", "seed": "", "area": Rect2i()}]
	g.gold = 500
	g.contribute(-1, false)
	check(g.gold == D.WAGE and g.given.gold == 500 - D.WAGE, "giving gold keeps %d back for wages (left %d)" % [D.WAGE, g.gold])
	# savings: the mayor can't touch them, and wages come out of them first
	g.gold = 300
	g.savings = 0
	g.deposit(100)
	g.given = {}
	g.contribute(-1, false)
	check(g.gold == 0 and g.savings == 100 and g.given.gold == 200, "with savings covering wages, the mayor takes all you carry and no savings")
	var quit: Array = g.pay_wages()
	check(quit.is_empty() and g.savings == 60 and g.workers.size() == 1, "wages come out of savings (%d left)" % g.savings)
	g.savings = 25
	g.gold = 15
	check(g.pay_wages().is_empty() and g.savings == 0 and g.gold == 0, "savings and carried gold together pay a wage")
	g.gold = 70
	g.savings = 0
	check(g.deposit(-1) == 70 and g.withdraw(50) == 50 and g.gold == 50 and g.savings == 20, "put in and take out")
	g.workers = []
	g.day = D.DAYS_PER_SEASON  # spring 10
	g.crops[Vector2i(5, 21)] = {"id": "carrot", "age": 1}
	var soon: Dictionary = g.wilting_tonight()
	check(soon.get("carrot", 0) >= 1 and not soon.has("wheat"), "on spring 10, carrots will wilt and wheat won't: %s" % str(soon))
	g.day = 3
	check(g.wilting_tonight().is_empty(), "no warning mid-season")

	# ---------- it all saves ----------
	g.weeds[Vector2i(5, 21)] = 1
	var wild_left: int = g.wild.size()
	g.save()
	root.remove_child(main)
	main.free()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main.ui.close()
	g = main.game
	check(g.wild.size() == wild_left and g.wild_made, "rubble left: %d after loading" % g.wild.size())
	check(g.weeds.has(Vector2i(5, 21)) and main.weed_sprites.has(Vector2i(5, 21)), "weeds still there after loading")
	check(g.scarecrows.has(spot) and main.blocked.has(spot), "the scarecrow still stands after loading")
	check(g.fish_caught.has(caught), "the fish log is kept")
	check(g.savings == 20, "savings are kept (%d)" % g.savings)
	print("FAILS: %d" % fails)
	preload("res://scripts/game.gd").delete_save()
	quit()


func _find_wild(g, kind: String, r: Rect2i) -> Vector2i:
	for c: Vector2i in g.wild:
		if g.wild[c] == kind and r.has_point(c):
			return c
	return Vector2i(-1, -1)

extends SceneTree
## Plays the economy without a window: harvest, sell, till, plant, water, sleep, grow, orders,
## milestones, a worker doing their job, wages, and saving and loading.

var main: Node
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func night() -> void:
	main.sleep()
	await process_frame
	while main.sleeping or main.ui.fading:
		await process_frame
	await frames(3)
	main.ui.close()

func _initialize() -> void:
	var D = preload("res://scripts/data.gd")
	stash()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main.ui.close()
	var g = main.game
	check(g.gold == D.START_GOLD, "starting gold %d" % g.gold)
	check(g.crops.size() > 30, "map crops loaded: %d" % g.crops.size())
	check(g.animals.filter(func(a): return a.owned).size() == 2, "owned animals (the two chickens): %d" % g.animals.filter(func(a): return a.owned).size())
	# harvest the ripe wheat row (y=20, x=4..13)
	var p = main.player
	var harvested := 0
	for x in range(4, 14):
		if main.harvest(Vector2i(x, 20)):
			harvested += 1
	check(harvested == 10 and g.count("wheat") == 10, "harvested 10 wheat")
	# sell and watch the price fall
	var before: int = g.sell_price("wheat")
	var got: int = g.sell("wheat", 5)
	check(got > 0 and g.sell_price("wheat") < before, "selling lowers price: %d -> %d, got %d" % [before, g.sell_price("wheat"), got])
	check(g.gold == D.START_GOLD + got, "gold went up")
	# till outside owned land fails, inside works
	check(not main.till(Vector2i(21, 18)), "can't till land you don't own")
	var spot := Vector2i(3, 22)
	check(main.terrain_at(spot) == "g", "spot is grass")
	check(main.till(spot), "till owned grass")
	check(main.terrain_at(spot) == "t" and g.soil.has(spot), "tile is now soil")
	check(main.plant(spot, "carrot"), "plant carrot")
	check(g.count("seed:carrot") == 9, "seed used")
	check(not main.plant(spot, "carrot"), "can't plant twice")
	check(not main.plant(Vector2i(4, 25), "tomato"), "tomato not in spring / not tilled")
	check(main.water(spot), "water it")
	# use() through the player with the hoe on the tile in front
	main.release(p.tile, p)
	p.place(Vector2i(3, 24))
	p.facing = Vector2i.UP
	main.use(Vector2i(3, 23), Vector2i.UP, "hoe")
	check(g.soil.has(Vector2i(3, 23)), "use() with the hoe tills")
	# sleep: crops grow
	await night()
	check(g.day == 2, "day advanced to %d" % g.day)
	check(g.crops[spot].age == 1, "watered carrot grew a day")
	check(not g.soil[spot], "soil dried overnight")
	check(g.orders.size() >= 1, "orders posted: %d" % g.orders.size())
	# animal goods: tend all, sleep, products appear
	for a in main.animal_nodes:
		main.tend(a)
	await night()
	check(g.products.size() >= 2, "animals left goods: %d" % g.products.size())
	var pc: Vector2i = g.products.keys()[0]
	var good: String = g.products[pc]
	check(main.collect(pc) and g.count(good) == 1, "picked up %s" % good)
	# a carrot grows to ready after 4 watered days
	for i in 4:
		main.water(spot)
		main.pull_weed(spot)  # weeds sprout at random and stop a crop growing
		await night()
	check(main.ready_to_harvest(spot), "carrot ready after watering (age %d)" % g.crops[spot].age)
	# milestone 1
	g.gold = 1000
	g.add("carrot", 20)
	g.add("cabbage", 5)
	check(g.contribute(), "market milestone completes")
	main.complete_milestone()
	check(g.market_open() and g.worker_slots() == 1, "market open, 1 worker slot")
	# hire a worker to water the home field
	var w: Dictionary = main.hire_worker()
	check(not w.is_empty(), "hired %s" % w.get("name", "?"))
	w.job = "water"
	w.area = Rect2i(3, 20, 12, 6)
	g.minutes = D.WORK_START + 10
	await frames(5)
	check(main.worker_nodes.has(w.name), "worker came to the farm")
	var dry := 0
	for c in g.soil:
		if g.crops.has(c) and Rect2i(3, 20, 12, 6).has_point(c) and not g.soil[c]:
			dry += 1
	print("dry crops before: ", dry)
	# let them work for a while (real time ~40 s at 60 fps)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await process_frame
		g.minutes = D.WORK_START + 30  # keep it daytime
	var still := 0
	for c in g.soil:
		if g.crops.has(c) and Rect2i(3, 20, 12, 6).has_point(c) and not g.soil[c]:
			still += 1
	check(still < dry, "worker watered crops: %d dry -> %d dry" % [dry, still])
	# wages: with no gold the worker quits
	g.gold = 10
	await night()
	check(g.workers.is_empty(), "unpaid worker quit")
	# save and load round trip
	g.save()
	var saved = g.to_dict()
	var g2 = preload("res://scripts/game.gd").new()
	root.add_child(g2)
	g2.from_dict(preload("res://scripts/game.gd").load_save())
	check(JSON.stringify(g2.to_dict()) == JSON.stringify(saved), "save and load give the same farm")
	unstash()
	print("FAILS: ", fails)
	quit()

## Headless runs use their own save file (game.gd save_path), so the player's farm is never touched.
func stash() -> void:
	preload("res://scripts/game.gd").delete_save()

func unstash() -> void:
	preload("res://scripts/game.gd").delete_save()

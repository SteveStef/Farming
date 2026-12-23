extends SceneTree
## The shovel digs up plants: a seed that hasn't sprouted comes back, a growing plant is thrown away,
## a ripe one is harvested, and the soil stays tilled. Every farm has one, old saves too.

var main: Node
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	stash()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main.ui.close()
	var g = main.game
	check(g.has_tool("shovel") and "shovel" in main.ui.hotbar_items, "a new farm has a shovel in the hotbar")
	check(main.player._item_row("shovel", false) == 16 and main.player._item_row("shovel", true) == 22, "the farmer has rows to hold and use it")
	# a seed that hasn't sprouted goes back in the backpack
	var spot := Vector2i(4, 25)
	check(g.soil.has(spot) and not g.crops.has(spot), "an empty tilled tile to plant in")
	var seeds: int = g.count("seed:carrot")
	main.plant(spot, "carrot")
	check(g.count("seed:carrot") == seeds - 1 and g.crops.has(spot), "planted a carrot")
	check(main.tool_action(spot, "shovel"), "the shovel swings at a plant")
	main.use(spot, Vector2i.DOWN, "shovel")
	check(not g.crops.has(spot) and g.soil.has(spot) and g.count("seed:carrot") == seeds, "digging up a seed gives it back and keeps the soil")
	check(not main.tool_action(spot, "shovel"), "no swing with nothing to dig")
	check(not main.dig_up(spot), "nothing to dig up on empty soil")
	# a growing plant is thrown away
	main.plant(spot, "carrot")
	g.crops[spot].age = 2
	check(g.crop_stage(spot) in [1, 2], "the carrot is growing")
	main.use(spot, Vector2i.DOWN, "shovel")
	check(not g.crops.has(spot) and g.count("seed:carrot") == seeds - 1, "a growing plant is dug up and gone")
	# a ripe one is harvested
	var ripe := Vector2i(-1, -1)
	for c: Vector2i in g.crops:
		if g.crop_stage(c) == 3:
			ripe = c
			break
	check(ripe.x >= 0, "the new farm has a ripe crop")
	var id: String = g.crops[ripe].id
	var had: int = g.count(id)
	main.use(ripe, Vector2i.DOWN, "shovel")
	check(not g.crops.has(ripe) and g.count(id) == had + 1, "a ripe crop is harvested")
	# a save from before the shovel still gets one
	var d: Dictionary = g.to_dict()
	d.tools.erase("shovel")
	g.from_dict(d)
	check(g.has_tool("shovel"), "old saves get a shovel")
	# a planter whose seeds don't grow this season says so in the Workers window
	g.day = 31
	for s: String in g.seeds_owned():
		g.add("seed:" + s, -g.count("seed:" + s))
	g.add("seed:carrot", 5)
	var w := {"name": "Moss", "job": "plant", "job2": "fish", "seed": "", "area": Rect2i(3, 20, 12, 6)}
	var why: String = main.ui._planting_problem(w)
	check("none of your seeds grow in winter" in why and "fishing instead" in why and "cabbage" in why, "the planter explains: " + why)
	g.add("seed:cabbage", 3)
	check(main.ui._planting_problem(w) == "", "with cabbage seeds there's no problem")
	print("FAILS: %d" % fails)
	unstash()
	quit()

## Headless runs use their own save file (game.gd save_path), so the player's farm is never touched.
func stash() -> void:
	preload("res://scripts/game.gd").delete_save()

func unstash() -> void:
	preload("res://scripts/game.gd").delete_save()

extends SceneTree
## The hoe turns empty tilled soil back into grass, never soil with a crop in it, and it lasts through a save.

var main: Node
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func hoe(at: Vector2i, facing: Vector2i) -> void:
	main.use(at, facing, "hoe")

func _initialize() -> void:
	stash()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main.ui.close()
	var g = main.game
	var spot := Vector2i(3, 22)
	check(main.terrain_at(spot) == "g", "spot starts as grass")
	hoe(spot, Vector2i.DOWN)
	check(main.terrain_at(spot) == "t" and g.soil.has(spot), "hoe tills it")
	hoe(spot, Vector2i.DOWN)
	check(main.terrain_at(spot) == "g" and not g.soil.has(spot), "hoe again: back to grass")
	# soil with a crop in it stays
	hoe(spot, Vector2i.DOWN)
	main.plant(spot, "carrot")
	hoe(spot, Vector2i.DOWN)
	check(main.terrain_at(spot) == "t" and g.crops.has(spot), "planted soil is not filled in")
	# the map's own tilled soil can be filled in, and stays grass after saving and loading
	var map_soil := Vector2i(-1, -1)
	for c: Vector2i in g.soil:
		if not g.crops.has(c) and g.owns(c):
			map_soil = c
			break
	check(map_soil.x >= 0, "found empty soil from the map: %s" % map_soil)
	hoe(map_soil, Vector2i.DOWN)
	check(main.terrain_at(map_soil) == "g", "map soil filled in")
	# a gold hoe on empty soil fills in its whole reach but leaves planted soil alone
	g.tools.hoe = 2
	check(main.reach(Vector2i(14, 22), Vector2i.LEFT, 2).size() == 9, "gold reach is 3 x 3")
	for y in [21, 22, 23]:
		main.till(Vector2i(14, y))
	hoe(Vector2i(14, 22), Vector2i.LEFT)
	var grass := 0
	var kept := 0
	for y in [21, 22, 23]:
		grass += 1 if main.terrain_at(Vector2i(14, y)) == "g" else 0
		for x in [12, 13]:
			kept += 1 if g.crops.has(Vector2i(x, y)) and g.soil.has(Vector2i(x, y)) else 0
	check(grass == 3 and kept == 6, "gold hoe filled 3 empty tiles (%d), kept 6 planted (%d)" % [grass, kept])
	g.save()
	root.remove_child(main)
	main.free()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main.ui.close()
	check(main.terrain_at(map_soil) == "g" and not main.game.soil.has(map_soil), "still grass after loading")
	check(main.terrain_at(spot) == "t", "planted soil still soil after loading")
	print("FAILS: %d" % fails)
	unstash()
	quit()

## Headless runs use their own save file (game.gd save_path), so the player's farm is never touched.
func stash() -> void:
	preload("res://scripts/game.gd").delete_save()

func unstash() -> void:
	preload("res://scripts/game.gd").delete_save()

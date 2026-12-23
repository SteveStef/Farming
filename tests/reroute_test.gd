extends SceneTree
## Workers walk around someone standing in their way (the farmer, an animal or another worker) instead of
## waiting behind them forever, and two workers meeting head-on make way for each other.
## Run: godot --headless --path . -s res://tests/reroute_test.gd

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
	print("map ", main.map_size)
	g.milestone = 3
	g.gold = 5000
	g.minutes = 7 * 60 + 5
	g.add("seed:radish", 10)
	# park the farmer out of the way
	main.release(main.player.tile, main.player)
	main.player.tile = Vector2i(1, 1)
	main.occupy(Vector2i(1, 1), main.player)

	# one tilled tile to plant, with someone standing still on the straight way there
	var w: Dictionary = main.hire_worker()
	w.job = "plant"
	w.job2 = ""
	w.seed = "radish"
	var spot := Vector2i(10, 25)
	w.area = Rect2i(spot, Vector2i.ONE)
	for c in g.soil.keys():
		if (w.area as Rect2i).has_point(c):
			g.soil.erase(c)
	g.crops.erase(spot)
	g.soil[spot] = {"watered": false}
	var node: Node2D = main.worker_nodes[w.name]
	main.release(node.tile, node)
	node.place(Vector2i(5, 25))
	node.path.clear()
	node.target = Vector2i(-1, -1)
	var blocker := Node2D.new()
	var block_at := Vector2i(7, 25)
	main.occupy(block_at, blocker)
	print("free around: ", main.is_free(Vector2i(6, 24)), main.is_free(Vector2i(7, 24)), main.is_free(Vector2i(8, 24)),
		main.is_free(Vector2i(6, 26)), main.is_free(Vector2i(7, 26)), main.is_free(Vector2i(8, 26)))
	var waited := 0.0
	while not g.crops.has(spot) and waited < 15.0:
		await seconds(0.1)
		waited += 0.1
		g.minutes = 7 * 60 + 30
	check(g.crops.has(spot), "the worker walked round someone standing in the way and planted (%.1f s)" % waited)
	main.release(block_at, blocker)
	blocker.free()

	# two workers meet head-on in a one-tile gap: one steps aside and both get through
	var a: Dictionary = w
	var b: Dictionary = main.hire_worker()
	var an: Node2D = main.worker_nodes[a.name]
	var bn: Node2D = main.worker_nodes[b.name]
	# planters with nothing to plant just head for their area, which is across the gate
	a.job = "plant"
	b.job = "plant"
	a.job2 = ""
	b.job2 = ""
	# a fence across the way with a one-tile gate at (9, 25)
	var walls := []
	for x in range(9, 10):
		for y in range(22, 29):
			var c := Vector2i(x, y)
			if y != 25 and not main.blocked.has(c):
				main.blocked[c] = true
				walls.append(c)
	for n in [an, bn]:
		main.release(n.tile, n)
		main.release(n.from_tile, n)
		n.moving = false
		n.path.clear()
		n.target = Vector2i(-1, -1)
		n.wait = 0.0
	g.crops.erase(spot)
	g.soil.erase(spot)
	an.place(Vector2i(5, 25))
	bn.place(Vector2i(13, 25))
	an.path = an._route(func(c): return c == Vector2i(14, 25))
	bn.path = bn._route(func(c): return c == Vector2i(4, 25))
	print("routes ", an.path.size(), " ", bn.path.size())
	a.area = Rect2i(14, 25, 1, 1)
	b.area = Rect2i(4, 25, 1, 1)
	waited = 0.0
	while not (an.tile.x >= 13 and bn.tile.x <= 5) and waited < 30.0:
		await seconds(0.1)
		waited += 0.1
		g.minutes = 7 * 60 + 30
	check(an.tile.x >= 13 and bn.tile.x <= 5, "two workers meeting in a gap both got through (%.1f s; at %s and %s)" % [waited, an.tile, bn.tile])
	for c in walls:
		main.blocked.erase(c)

	print("DONE fails=%d" % fails)
	print("FAILS %d" % fails)
	preload("res://scripts/game.gd").delete_save()
	quit(1 if fails > 0 else 0)

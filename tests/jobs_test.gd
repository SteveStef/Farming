extends SceneTree
## Key presses reach the farm, and the plant, harvest and tend jobs get done. Also: passing out at 2 am.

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
	var p = main.player
	# a real key press: stand on (3, 20) facing right, at the ripe wheat on (4, 20)
	main.release(p.tile, p)
	p.place(Vector2i(3, 20))
	p.facing = Vector2i.RIGHT
	Input.action_press("interact")
	await frames(2)
	Input.action_release("interact")
	await frames(2)
	check(g.count("wheat") == 1, "pressing E harvests the wheat in front")
	# number key selects seeds; then E plants on empty soil (4, 25) from (3, 25)
	var ev := InputEventKey.new()
	# hotbar: hoe, can, shovel, then radish, carrot and cabbage seeds (the axe, pickaxe and rod are bought later)
	ev.physical_keycode = KEY_5
	ev.pressed = true
	main.ui._unhandled_input(ev)
	check(main.ui.selected_item() == "seed:carrot", "key 5 picks carrot seeds (%s)" % main.ui.selected_item())
	main.release(p.tile, p)
	p.place(Vector2i(3, 25))
	p.facing = Vector2i.RIGHT
	Input.action_press("interact")
	await frames(2)
	Input.action_release("interact")
	check(not p.acting.is_empty(), "pressing E with seeds plays the sowing animation")
	while not p.acting.is_empty():
		await process_frame
	check(g.crops.has(Vector2i(4, 25)), "pressing E plants a seed")
	# the hoe swings, then tills the tile in front
	main.ui.select("hoe")
	main.release(p.tile, p)
	p.place(Vector2i(2, 22))
	p.facing = Vector2i.RIGHT
	Input.action_press("interact")
	await frames(2)
	Input.action_release("interact")
	check(not p.acting.is_empty() and not g.soil.has(Vector2i(3, 22)), "the hoe is mid-swing, nothing tilled yet")
	while not p.acting.is_empty():
		check(p.sprite.texture == p.use_tex, "drawn from the use sheet while swinging") if p.acting.step == 0 and p.acting.t < 0.02 else null
		await process_frame
	check(g.soil.has(Vector2i(3, 22)), "the swing tilled the tile")
	await frames(2)
	check(p.sprite.texture == p.carry_tex, "back to carrying the hoe")
	# workers for plant, harvest and tend
	g.milestone = 3
	g.gold = 5000
	g.add("seed:cabbage", 10)
	var jobs := {"plant": Rect2i(4, 25, 10, 1), "harvest": Rect2i(4, 20, 10, 3), "tend": Rect2i(3, 31, 11, 5)}
	for job in jobs:
		var w: Dictionary = main.hire_worker()
		w.job = job
		w.area = jobs[job]
		w.seed = "cabbage" if job == "plant" else ""
	g.minutes = 7 * 60 + 5
	var ripe_before := 0
	for c in g.crops:
		if jobs.harvest.has_point(c) and g.crop_stage(c) == 3:
			ripe_before += 1
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 45000:
		await process_frame
		g.minutes = 7 * 60 + 30
	var planted := 0
	for x in range(4, 14):
		if g.crops.has(Vector2i(x, 25)):
			planted += 1
	var ripe_after := 0
	for c in g.crops:
		if jobs.harvest.has_point(c) and g.crop_stage(c) == 3:
			ripe_after += 1
	var tended := 0
	for a in main.animal_nodes:
		if a.data.owned and a.data.tended and jobs.tend.has_point(a.tile):
			tended += 1
	check(planted >= 8, "planter filled the row: %d of 10" % planted)
	check(ripe_after < ripe_before, "harvester picked crops: %d ripe -> %d" % [ripe_before, ripe_after])
	check(tended >= 2, "tender tended pasture animals: %d" % tended)
	# evening: workers walk home
	g.minutes = 18 * 60 + 1
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000 and main.worker_nodes.size() > 0:
		await process_frame
		g.minutes = 18 * 60 + 5
	check(main.worker_nodes.is_empty(), "workers went home (%d still out)" % main.worker_nodes.size())
	# 2 am: pass out
	g.minutes = 26 * 60
	await frames(3)
	while main.sleeping or main.ui.fading:
		await process_frame
	check(g.day == 2, "passing out at 2 am starts day 2")
	unstash()
	print("FAILS: ", fails)
	quit()

## Headless runs use their own save file (game.gd save_path), so the player's farm is never touched.
func stash() -> void:
	preload("res://scripts/game.gd").delete_save()

func unstash() -> void:
	preload("res://scripts/game.gd").delete_save()

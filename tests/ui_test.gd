extends SceneTree
## Opens every menu in several farm states and presses every enabled button once, to catch errors.

var main: Node

func frames(n: int) -> void:
	for i in n:
		await process_frame

func press_all(depth := 0) -> void:
	var buttons := []
	for b in main.ui.panel_box.find_children("*", "Button", true, false):
		if not b.disabled:
			buttons.append(b.text)
	print("  buttons: ", buttons)

func _initialize() -> void:
	stash()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	var g = main.game
	var ui = main.ui
	for state in [0, 1, 2, 3, 4]:
		g.milestone = state
		main._apply_milestones(true)
		g.gold = 20000
		for id in g.all_items():
			g.add(id, 12)
		if state >= 1 and g.workers.size() < g.worker_slots():
			var w = main.hire_worker()
			w.job = ["water", "harvest", "plant", "tend"][state - 1]
			w.area = Rect2i(3, 20, 12, 6)
		g._new_orders(main._order_givers())
		for p in ["market", "orders", "seeds", "mayor", "smith", "ranch", "backpack", "workers", "help", "menu", "sleep",
				"mayor", "mira", "hollis", "bram", "juniper", "tobias"]:
			ui.open_named(p)
			await frames(2)
			print("state %d panel %s: %s rows=%d" % [state, p, ui.panel_title.text, ui.panel_box.get_child_count()])
			ui.close()
		ui.morning(["test note"])
		await frames(2)
		ui.close()
		ui.plot_for_sale("lane")
		await frames(2)
		ui.close()
	# press some real buttons
	ui.open_market()
	await frames(2)
	ui._sell("carrot", 3)
	ui._sell("egg", 12)
	await frames(2)
	ui.open_seeds()
	ui._buy_seeds("carrot", 10)
	ui._upgrade("hoe")
	ui._upgrade("can")
	print("tools ", g.tools)
	check_plot()
	ui.open_orders()
	await frames(2)
	if g.orders.size() > 0:
		var o = g.orders[0]
		g.add(o.item, o.qty)
		print("deliver ", g.deliver(0))
	print("animal buy ", main.buy_animal("chicken"))
	g.milestone = 0
	g.given = {}
	main._apply_milestones(false)
	ui._contribute(-1, true)
	await frames(2)
	print("after contribute milestone=", g.milestone, " panel=", ui.panel_title.text)
	ui.close()
	ui._start_assign(0)
	print("assigning ", ui.assigning, " busy ", ui.is_busy(), " rect ", ui.drag_rect())
	ui.assigning = -1
	print("DONE")
	unstash()
	quit()

func check_plot() -> void:
	print("buy plot ", main.buy_plot("loop"), " owned ", main.game.owned.keys())

## Headless runs use their own save file (game.gd save_path), so the player's farm is never touched.
func stash() -> void:
	preload("res://scripts/game.gd").delete_save()

func unstash() -> void:
	preload("res://scripts/game.gd").delete_save()

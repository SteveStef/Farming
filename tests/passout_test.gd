extends SceneTree
func _initialize() -> void:
	stash()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	main.ui.close()
	main.game.minutes = 26 * 60
	for i in 3: await process_frame
	while main.sleeping or main.ui.fading:
		await process_frame
	print("PASS" if main.game.day == 2 and main.ui.panel_title.text.begins_with("Good morning") else "FAIL", " pass out -> day ", main.game.day, " / ", main.ui.panel_title.text)
	unstash()
	quit()

## Headless runs use their own save file (game.gd save_path), so the player's farm is never touched.
func stash() -> void:
	preload("res://scripts/game.gd").delete_save()

func unstash() -> void:
	preload("res://scripts/game.gd").delete_save()

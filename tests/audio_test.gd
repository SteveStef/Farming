extends SceneTree
## Every sound loads, the right ambience plays for the weather and the time of day, money makes coin sounds,
## and the volume settings are saved.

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
	var au = main.audio
	var dir := DirAccess.open("res://assets/audio")
	var n := 0
	var bad := []
	for f in dir.get_files():
		if f.ends_with(".ogg"):
			n += 1
			if load("res://assets/audio/" + f) == null:
				bad.append(f)
	check(n >= 29 and bad.is_empty(), "%d sounds load %s" % [n, bad])
	check(au.music.stream != null and au.music.playing, "music playing")
	main.weather.set_weather("sunny")
	main.game.minutes = 10 * 60
	await frames(3)
	check(au.amb_now == "sunny", "sunny day ambience: %s" % au.amb_now)
	main.game.minutes = 21 * 60
	await frames(3)
	check(au.amb_now == "night", "clear night has crickets: %s" % au.amb_now)
	main.weather.set_weather("rain")
	await frames(3)
	check(au.amb_now == "rain", "rain at night is still rain: %s" % au.amb_now)
	# actions run their sounds without errors
	main.use(Vector2i(3, 22), Vector2i.DOWN, "hoe")
	main.use(Vector2i(3, 22), Vector2i.DOWN, "seed:carrot")
	main.use(Vector2i(3, 22), Vector2i.DOWN, "can")
	main.use(Vector2i(4, 20), Vector2i.DOWN, "hoe")
	main.ui.select("can")
	main.ui.open_menu()
	await frames(2)
	var playing := 0
	for p in au.pool:
		playing += 1 if p.playing else 0
	check(playing >= 3, "effects played: %d at once" % playing)
	au.set_volume("music", 0.25)
	var saved = JSON.parse_string(FileAccess.get_file_as_string("user://test_settings.json"))
	check(saved is Dictionary and is_equal_approx(float(saved.music), 0.25), "volume saved")
	# M mutes everything and says so; pressing it again brings the sound back
	var master := AudioServer.get_bus_index("Master")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_M
	ev.pressed = true
	main.ui.close()
	main.ui._unhandled_input(ev)
	saved = JSON.parse_string(FileAccess.get_file_as_string("user://test_settings.json"))
	check(AudioServer.is_bus_mute(master) and main.ui.hud_mute.visible and bool(saved.muted), "M mutes all sound and it's saved")
	main.ui.open_menu()
	main.ui._unhandled_input(ev)
	check(not AudioServer.is_bus_mute(master) and not main.ui.hud_mute.visible and is_equal_approx(au.volume.music, 0.25),
		"M again unmutes, even with the menu open, and the sliders keep their levels")
	main.ui.close()
	print("FAILS: %d" % fails)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_settings.json"))
	unstash()
	quit()

## Headless runs use their own save file (game.gd save_path), so the player's farm is never touched.
func stash() -> void:
	preload("res://scripts/game.gd").delete_save()

func unstash() -> void:
	preload("res://scripts/game.gd").delete_save()

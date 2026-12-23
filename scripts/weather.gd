extends Node2D
## Weather: picks a weather type (or follows keys 1-7, 0 for automatic), blends smoothly into it,
## and drives everything that depends on it: rain, snow, blowing leaves, lightning, the colour of the
## light, wet ground and puddles, snow cover, wind in the plants, cloud shadows, sunbeams and fog.
## Rain and snow are drawn by this node, which sits above everything else in the world.

const KINDS := ["sunny", "cloudy", "rain", "storm", "snow", "fog", "windy"]
const NAMES := {"sunny": "Sunny", "cloudy": "Cloudy", "rain": "Rain", "storm": "Thunderstorm",
	"snow": "Snow", "fog": "Fog", "windy": "Windy"}
# what each weather blends towards
const LOOK := {
	"sunny": {"rain": 0.0, "snow": 0.0, "wind": 0.12, "clouds": 0.25, "sun": 1.0, "fog": 0.0, "leaves": 0.0,
		"tint": Color(1.0, 0.98, 0.93)},
	"cloudy": {"rain": 0.0, "snow": 0.0, "wind": 0.3, "clouds": 0.75, "sun": 0.0, "fog": 0.0, "leaves": 0.05,
		"tint": Color(0.84, 0.86, 0.92)},
	"rain": {"rain": 0.55, "snow": 0.0, "wind": 0.3, "clouds": 0.6, "sun": 0.0, "fog": 0.05, "leaves": 0.0,
		"tint": Color(0.70, 0.74, 0.86)},
	"storm": {"rain": 1.0, "snow": 0.0, "wind": 0.95, "clouds": 0.9, "sun": 0.0, "fog": 0.1, "leaves": 0.5,
		"tint": Color(0.50, 0.54, 0.70)},
	"snow": {"rain": 0.0, "snow": 0.75, "wind": 0.18, "clouds": 0.15, "sun": 0.0, "fog": 0.1, "leaves": 0.0,
		"tint": Color(0.88, 0.92, 1.0)},
	"fog": {"rain": 0.0, "snow": 0.0, "wind": 0.06, "clouds": 0.0, "sun": 0.0, "fog": 1.0, "leaves": 0.0,
		"tint": Color(0.86, 0.88, 0.92)},
	"windy": {"rain": 0.0, "snow": 0.0, "wind": 1.0, "clouds": 0.5, "sun": 0.5, "fog": 0.0, "leaves": 1.0,
		"tint": Color(0.97, 0.96, 0.93)},
}
# in automatic mode, what can come next
const NEXT := {
	"sunny": ["sunny", "cloudy", "cloudy", "windy", "fog"], "cloudy": ["sunny", "rain", "rain", "snow", "windy"],
	"rain": ["cloudy", "storm", "rain", "sunny"], "storm": ["rain", "rain", "cloudy"],
	"snow": ["snow", "cloudy", "sunny"], "fog": ["sunny", "cloudy"], "windy": ["sunny", "cloudy", "storm"],
}

var farm: Node  # main.gd
var kind := "sunny"
var auto := true
var auto_timer := 60.0
var cur := {}  # the blended values right now
var wet := 0.0  # how wet the ground is
var snow_cover := 0.0
var wind_time := 0.0
var wind_dir := 1.0
var cloud_shift := Vector2.ZERO
var fog_shift := Vector2.ZERO
var drops: Array[Dictionary] = []
var flakes: Array[Dictionary] = []
var rain_debt := 0.0
var snow_debt := 0.0
var leaf_debt := 0.0
var sparkle_timer := 0.0
var fish_timer := 3.0
var lightning_timer := 6.0
var flash: ColorRect
var label: Label
var label_tween: Tween


func _ready() -> void:
	z_index = 20
	for key: String in LOOK.sunny:
		cur[key] = LOOK.sunny[key]
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	flash = ColorRect.new()
	flash.color = Color(0.95, 0.97, 1.0)
	flash.modulate.a = 0.0
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(flash)
	label = Label.new()
	label.position = Vector2(8, 6)
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_outline_color", Color("2b1d1e"))
	label.add_theme_constant_override("outline_size", 3)
	layer.add_child(label)
	_show_label()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k >= KEY_F1 and k <= KEY_F7:
			auto = false
			set_weather(KINDS[k - KEY_F1])
		elif k == KEY_F8:
			auto = true
			auto_timer = randf_range(30.0, 60.0)
			_show_label()


## Snow only falls in winter, and winter rain turns to snow.
func _fit_season(k: String) -> String:
	var season: String = farm.game.season() if farm and farm.get("game") else "spring"
	if season == "winter" and (k == "rain" or k == "storm"):
		return "snow"
	if season != "winter" and k == "snow":
		return "rain" if randf() < 0.5 else "cloudy"
	return k


func set_weather(new_kind: String) -> void:
	kind = new_kind
	wind_dir = 1.0 if randf() < 0.65 else -1.0
	lightning_timer = randf_range(2.0, 5.0)
	_show_label()


## Skip the blend: look exactly like the current weather right away (used by automated screenshots).
func jump() -> void:
	for key: String in LOOK[kind]:
		cur[key] = LOOK[kind][key]
	wet = 1.0 if cur.rain > 0.2 else 0.0
	snow_cover = 0.85 if cur.snow > 0.2 else 0.0


func _show_label() -> void:
	label.text = "%s  ·  %s" % [NAMES[kind], "automatic (F1-F7 to choose)" if auto else "F1-F7, F8 for automatic"]
	if label_tween:
		label_tween.kill()
	label.modulate.a = 1.0
	label_tween = create_tween()
	label_tween.tween_interval(3.5)
	label_tween.tween_property(label, "modulate:a", 0.0, 1.0)


func _process(delta: float) -> void:
	if auto:
		auto_timer -= delta
		if auto_timer <= 0.0:
			auto_timer = randf_range(45.0, 100.0)
			var options: Array = NEXT[kind]
			set_weather(_fit_season(options[randi() % options.size()]))
	_blend(delta)
	_update_ground(delta)
	_push_to_shaders(delta)
	var view := _view_rect()
	_update_rain(delta, view)
	_update_snow(delta, view)
	_update_leaves(delta, view)
	_update_pond(delta, view)
	_update_lightning(delta)
	_update_critters(delta)
	queue_redraw()


func _blend(delta: float) -> void:
	var target: Dictionary = LOOK[kind]
	var k := 1.0 - exp(-delta * 0.55)
	for key: String in target:
		if key == "tint":
			cur.tint = (cur.tint as Color).lerp(target.tint, k)
		else:
			cur[key] = lerpf(cur[key], target[key], k)


func _update_ground(delta: float) -> void:
	if cur.rain > 0.2:
		wet = minf(1.0, wet + delta * 0.07 * cur.rain)
	else:
		wet = maxf(0.0, wet - delta * 0.015)
	if cur.snow > 0.25:
		snow_cover = minf(1.0, snow_cover + delta * 0.022 * cur.snow)
	else:
		snow_cover = maxf(0.0, snow_cover - delta * (0.05 if cur.rain > 0.2 else 0.012))
	farm.puddles.modulate.a = smoothstep(0.35, 0.9, wet) * (1.0 - snow_cover)


func _push_to_shaders(delta: float) -> void:
	wind_time += delta * (1.2 + cur.wind * 3.8)
	cloud_shift += Vector2(wind_dir * (5.0 + cur.wind * 45.0), 3.0) * delta
	fog_shift += Vector2(wind_dir * (3.0 + cur.wind * 25.0), 1.5) * delta
	for m: ShaderMaterial in farm.sway_materials:
		m.set_shader_parameter("wind", cur.wind)
		m.set_shader_parameter("wind_time", wind_time)
		m.set_shader_parameter("wind_dir", wind_dir)
		m.set_shader_parameter("snow", snow_cover)
	farm.ground_material.set_shader_parameter("wet", wet * (1.0 - snow_cover))
	farm.ground_material.set_shader_parameter("snow", snow_cover)
	var sky: ShaderMaterial = farm.sky_material
	sky.set_shader_parameter("clouds", cur.clouds)
	sky.set_shader_parameter("sun", cur.sun)
	sky.set_shader_parameter("fog", cur.fog)
	sky.set_shader_parameter("cloud_shift", cloud_shift.round())
	sky.set_shader_parameter("fog_shift", fog_shift.round())
	sky.set_shader_parameter("t", Time.get_ticks_msec() / 1000.0)
	farm.tint.color = (cur.tint * farm.daylight).lerp(Color(1.4, 1.4, 1.5), flash.modulate.a * 0.6)


func _view_rect() -> Rect2:
	var cam := get_viewport().get_camera_2d()
	var center := cam.get_screen_center_position() if cam else Vector2(240, 135)
	var size := get_viewport_rect().size
	return Rect2(center - size / 2.0, size)


# ---------- rain ----------
# Each drop knows the ground spot it will land on and its height above it; it is drawn up and to the
# side of that spot by its height, so drops fall at a slant and land exactly where they splash.

func _slant() -> float:
	return wind_dir * (0.12 + cur.wind * 0.55)


func _update_rain(delta: float, view: Rect2) -> void:
	var area := view.grow(24.0)
	rain_debt += delta * cur.rain * 900.0
	while rain_debt >= 1.0:
		rain_debt -= 1.0
		var g := Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y + 60.0))
		drops.append({"g": g, "h": randf_range(90.0, 230.0), "v": randf_range(300.0, 380.0) * (1.0 + cur.wind * 0.3),
			"len": 3 + randi() % 3 + int(cur.rain > 0.8) * 2})
	var i := drops.size() - 1
	while i >= 0:
		var d := drops[i]
		d.h -= d.v * delta
		if d.h <= 0.0:
			_land_drop(d.g, view)
			drops.remove_at(i)
		i -= 1


func _land_drop(g: Vector2, view: Rect2) -> void:
	if not view.grow(8.0).has_point(g):
		return
	var cell := Vector2i(floori(g.x / 16.0), floori(g.y / 16.0))
	var t: String = farm.terrain_at(cell)
	if t == "w" or (farm.puddle_cells.has(cell) and wet > 0.5 and randf() < 0.7):
		farm.ground_fx.spawn("ripple", g.round())
	elif t != "" and randf() < 0.6:
		farm.ground_fx.spawn("splash", g.round())


# ---------- snow ----------

func _update_snow(delta: float, view: Rect2) -> void:
	var area := view.grow(24.0)
	snow_debt += delta * cur.snow * 260.0
	while snow_debt >= 1.0:
		snow_debt -= 1.0
		var g := Vector2(randf_range(area.position.x - 40.0, area.end.x + 40.0), randf_range(area.position.y, area.end.y + 80.0))
		var r := randf()
		flakes.append({"g": g, "h": randf_range(80.0, 220.0), "v": randf_range(16.0, 30.0) * (1.4 if r < 0.6 else 1.0),
			"size": 0 if r < 0.6 else (1 if r < 0.9 else 2), "ph": randf() * TAU, "sw": randf_range(2.0, 6.0)})
	var i := flakes.size() - 1
	while i >= 0:
		var f := flakes[i]
		f.h -= f.v * delta
		f.g.x += wind_dir * cur.wind * 30.0 * delta
		f.ph += delta * 1.7
		if f.h <= 0.0:
			flakes.remove_at(i)
		i -= 1


# ---------- leaves ----------

func _update_leaves(delta: float, view: Rect2) -> void:
	leaf_debt += delta * cur.leaves * 16.0
	while leaf_debt >= 1.0:
		leaf_debt -= 1.0
		var speed: float = (55.0 + cur.wind * 90.0) * randf_range(0.8, 1.25)
		if randf() < 0.45 and farm.trees.size() > 0:
			var tree: Array = farm.trees[randi() % farm.trees.size()]
			if not view.grow(32.0).has_point(tree[0]):
				continue
			var from: Vector2 = tree[0] + Vector2(randf_range(-10, 10), randf_range(-30, -14))
			farm.sky_fx.spawn("autumn_leaf" if tree[1] else "leaf", from,
				Vector2(wind_dir * speed * 0.7, randf_range(8, 20)), randf_range(2.0, 4.0), 3.0)
		else:
			var x := view.position.x - 10.0 if wind_dir > 0.0 else view.end.x + 10.0
			var y := randf_range(view.position.y, view.end.y)
			farm.sky_fx.spawn("autumn_leaf" if randf() < 0.4 else "leaf", Vector2(x, y),
				Vector2(wind_dir * speed, randf_range(-6, 14)), (view.size.x + 30.0) / speed, randf_range(2.0, 5.0))


# ---------- pond: sparkles in the sun, a fish now and then ----------

func _update_pond(delta: float, view: Rect2) -> void:
	var visible_water: Array[Vector2i] = []
	for c: Vector2i in farm.water_cells:
		if view.grow(16.0).has_point(Vector2(c * 16)):
			visible_water.append(c)
	if visible_water.is_empty():
		return
	if cur.sun > 0.2 and snow_cover < 0.5:
		sparkle_timer -= delta * cur.sun
		if sparkle_timer <= 0.0:
			sparkle_timer = randf_range(0.05, 0.25)
			var c := visible_water[randi() % visible_water.size()]
			farm.ground_fx.spawn("sparkle", Vector2(c * 16) + Vector2(randi_range(2, 14), randi_range(2, 14)))
	fish_timer -= delta
	if fish_timer <= 0.0:
		fish_timer = randf_range(2.5, 7.0)
		var c := visible_water[randi() % visible_water.size()]
		if farm.is_open_water(c):
			farm.ground_fx.spawn("big_ripple", Vector2(c * 16) + Vector2(8, 8))


# ---------- lightning ----------

func _update_lightning(delta: float) -> void:
	if kind != "storm" or cur.rain < 0.6:
		return
	lightning_timer -= delta
	if lightning_timer > 0.0:
		return
	lightning_timer = randf_range(4.0, 12.0)
	var tw := create_tween()
	tw.tween_property(flash, "modulate:a", 0.75, 0.03)
	tw.tween_property(flash, "modulate:a", 0.0, 0.08)
	tw.tween_interval(0.07)
	tw.tween_property(flash, "modulate:a", 0.45, 0.03)
	tw.tween_property(flash, "modulate:a", 0.0, 0.45)


# ---------- bees and butterflies hide when the weather turns ----------

func _update_critters(delta: float) -> void:
	var fair: bool = cur.rain < 0.15 and cur.snow < 0.15 and cur.fog < 0.5 and cur.wind < 0.7
	for n: CanvasItem in get_tree().get_nodes_in_group("fair_weather"):
		n.modulate.a = move_toward(n.modulate.a, 1.0 if fair else 0.0, delta * 0.8)
		n.visible = n.modulate.a > 0.01


# ---------- drawing rain and snow ----------

func _draw() -> void:
	var slant := _slant()
	var head := Color(0.86, 0.94, 1.0, 0.9)
	var tail := Color(0.70, 0.84, 0.98, 0.6)
	for d in drops:
		var x: float = d.g.x - slant * d.h
		var y: float = roundf(d.g.y - d.h)
		for j in int(d.len):
			draw_rect(Rect2(roundf(x - slant * j), y - j, 1, 1), head if j == 0 else tail)
	var white := Color(1.0, 1.0, 1.0, 0.95)
	var soft := Color(0.86, 0.91, 1.0, 0.85)
	for f in flakes:
		var p := Vector2(f.g.x + sin(f.ph) * f.sw, f.g.y - f.h).round()
		match int(f.size):
			0:
				draw_rect(Rect2(p, Vector2.ONE), white)
			1:
				draw_rect(Rect2(p, Vector2(2, 2)), soft)
				draw_rect(Rect2(p, Vector2.ONE), white)
			_:
				draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), soft)
				draw_rect(Rect2(p + Vector2(0, -1), Vector2(1, 3)), soft)
				draw_rect(Rect2(p, Vector2.ONE), white)

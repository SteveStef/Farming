extends Control
## The Esc menu: a wooden sign hanging on two ropes over the dimmed farm, with plank buttons on the left
## and the sound sliders on a paper note pinned to the right (design A from the menu canvas).
## ui.gd opens and closes it and passes it the keys while it's open: W/S or the arrows pick, E/Space/Enter choose.

const INK := Color("2b1d1e")
const EDGE := Color("4a2814")
const WOOD := Color("a8693c")
const GRAIN := Color("7d4626")
const LIGHT := Color("c98a55")
const PLATE := Color("5a3220")
const SIGN := Rect2(95, 31, 290, 198)
const ROPES := [159.0, 317.0]
const COL_X := 16.0  # the plank buttons, from the sign's left edge
const COL_W := 118.0

var ui: Node  # ui.gd
var buttons: Array[Button] = []
var actions: Array[Callable] = []
var styles: Array = []  # per button: [normal, picked]
var pick := 0
var carrot: TextureRect
var subtitle: Label
var save_button: Button
var mute_button: Button
var sliders := {}
var hens: Array[TextureRect] = []
var t := 0.0
var vignette: GradientTexture2D


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # clicks on the dimmed farm don't reach the world
	visible = false
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.3, 1.0])
	g.colors = PackedColorArray([Color(0.16, 0.09, 0.04, 0.35), Color(0.1, 0.055, 0.03, 0.78)])
	vignette = GradientTexture2D.new()
	vignette.gradient = g
	vignette.fill = GradientTexture2D.FILL_RADIAL
	vignette.fill_from = Vector2(0.5, 0.45)
	vignette.fill_to = Vector2(1.05, 1.0)
	vignette.width = 96
	vignette.height = 54
	_build_title()
	_build_buttons()
	_build_note()
	_build_critters()
	var foot := _label(self, "Esc to go back  ·  W/S or arrows to pick, E to choose", 8, Color("f6e8cc"))
	foot.add_theme_color_override("font_shadow_color", Color("1a0e08"))
	foot.add_theme_constant_override("shadow_offset_y", 1)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.position = Vector2(0, 251)
	foot.size = Vector2(480, 12)


func font(weight: int) -> FontVariation:
	return ui.sign_font(weight)


func _label(parent: Control, text: String, size: int, color := INK, weight := 500) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _box(bg: Color, border: Color, width := 2, bottom := -1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	if bottom >= 0:
		s.border_width_bottom = bottom
	return s


# ---------- building ----------

func _build_title() -> void:
	# a dark plank across the top of the sign, centred by a full-width row
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.position = Vector2(SIGN.position.x, SIGN.position.y - 15)
	row.size = Vector2(SIGN.size.x, 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var plate := PanelContainer.new()
	var s := _box(PLATE, Color("2b1a10"))
	s.content_margin_left = 17
	s.content_margin_right = 17
	s.content_margin_top = 3
	s.content_margin_bottom = 4
	s.shadow_color = Color(0.08, 0.04, 0.02, 0.5)
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 2)
	plate.add_theme_stylebox_override("panel", s)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(plate)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	plate.add_child(v)
	var title := _label(v, "Take a breather", 17, Color("ffe9b8"), 700)
	title.add_theme_color_override("font_shadow_color", Color("2b1a10"))
	title.add_theme_constant_override("shadow_offset_y", 2)
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle = _label(v, "", 8, Color("e8c890"))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_buttons() -> void:
	var rows := [
		["Resume", ui._atlas("res://assets/ui/icons.png", 7, 0), Color("ffe9b8"), 11, 600, func(): ui.close()],
		["Save now", ui.item_icon("star"), Color("f6e8cc"), 11, 500, _save],
		["Controls", ui._atlas("res://assets/ui/extra.png", 0, 0), Color("f6e8cc"), 11, 500, func():
			ui.open_help()
			ui.menu_return = true],
		null,
		["New farm", ui._atlas("res://assets/ui/icons.png", 4, 0), Color("e9d3ad"), 10, 500, func():
			ui._confirm_restart()
			ui.menu_return = true],
		["Save and quit", ui.item_icon("heart"), Color("e9d3ad"), 10, 500, func():
			ui.game.save()
			get_tree().quit()],
	]
	var y := SIGN.position.y + 32
	for r in rows:
		if r == null:
			y += 2
			var line := ColorRect.new()
			line.color = GRAIN
			line.position = Vector2(SIGN.position.x + COL_X + 2, y)
			line.size = Vector2(COL_W - 4, 2)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(line)
			var hi := ColorRect.new()
			hi.color = LIGHT
			hi.position = line.position + Vector2(0, 2)
			hi.size = Vector2(line.size.x, 1)
			hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(hi)
			y += 7
			continue
		var b := Button.new()
		b.clip_text = true
		b.text = r[0]
		b.icon = r[1]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(SIGN.position.x + COL_X, y)
		b.custom_minimum_size = Vector2(COL_W, 24)
		b.size = b.custom_minimum_size
		b.add_theme_font_override("font", font(r[4]))
		b.add_theme_font_size_override("font_size", r[3])
		b.add_theme_constant_override("h_separation", 5)
		var ink := INK if r[3] > 10 else Color("4a3328")
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, ink)
		var normal := _box(r[2], PLATE, 2, 4)
		var picked := _box(Color("fff4da"), PLATE, 2, 4)
		var pressed := _box(Color("e8cfa4"), PLATE, 2, 2)
		for sb: StyleBoxFlat in [normal, picked, pressed]:
			sb.content_margin_left = 6
			sb.content_margin_right = 6
		pressed.content_margin_top = 2
		b.add_theme_stylebox_override("hover", picked)
		b.add_theme_stylebox_override("pressed", pressed)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var i := buttons.size()
		b.mouse_entered.connect(func(): _pick(i))
		b.pressed.connect(func(): _choose(i))
		add_child(b)
		b.size = b.custom_minimum_size
		buttons.append(b)
		actions.append(r[5])
		styles.append([normal, picked])
		if r[0] == "Save now":
			save_button = b
		y += 29
	carrot = TextureRect.new()
	carrot.texture = ui._atlas("res://assets/sprites/crops.png", 4, 0)
	carrot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(carrot)


func _build_note() -> void:
	var wrap := Control.new()
	wrap.position = Vector2(SIGN.position.x + 145, SIGN.position.y + 34)
	wrap.size = Vector2(129, 150)
	wrap.pivot_offset = wrap.size / 2
	wrap.rotation_degrees = 1.2
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wrap)
	var note := PanelContainer.new()
	var s := _box(Color("f6e8cc"), Color("b89868"), 1)
	s.content_margin_left = 9
	s.content_margin_right = 9
	s.content_margin_top = 9
	s.content_margin_bottom = 8
	s.shadow_color = Color(0.17, 0.1, 0.06, 0.45)
	s.shadow_size = 1
	s.shadow_offset = Vector2(2, 2.5)
	note.add_theme_stylebox_override("panel", s)
	note.custom_minimum_size = Vector2(129, 0)
	wrap.add_child(note)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	note.add_child(v)
	_label(v, "Sounds", 10, PLATE, 600)
	for pair in [["Music", "music"], ["Weather", "weather"], ["Effects", "sfx"]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		v.add_child(h)
		var l := _label(h, pair[0], 8)
		l.custom_minimum_size = Vector2(37, 0)
		var sl := _slider(pair[1])
		h.add_child(sl)
		sliders[pair[1]] = sl
	mute_button = Button.new()
	mute_button.focus_mode = Control.FOCUS_NONE
	mute_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mute_button.add_theme_font_override("font", font(500))
	mute_button.add_theme_font_size_override("font_size", 8)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		mute_button.add_theme_color_override(c, INK)
	for st in [["normal", Color("e0a466"), 3], ["hover", Color("f0c28a"), 3], ["pressed", Color("c98a55"), 1]]:
		var sb := _box(st[1], PLATE, 1, st[2])
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 1 if st[2] == 3 else 3
		mute_button.add_theme_stylebox_override(st[0], sb)
	mute_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	mute_button.pressed.connect(func(): ui.toggle_mute())
	v.add_child(mute_button)
	var line := ColorRect.new()
	line.color = Color("d8c09a")
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	var saves := _label(v, "Your farm saves itself every morning.", 7, Color("6a5a4e"))
	saves.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# a red pin holding the note to the sign
	for p in [[Vector2(61, -4), Vector2(7, 7), Color("6e1a26")], [Vector2(61, -4), Vector2(5, 5), Color("a82c3c")]]:
		var pin := ColorRect.new()
		pin.position = p[0]
		pin.size = p[1]
		pin.color = p[2]
		pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(pin)


func _slider(key: String) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.focus_mode = Control.FOCUS_NONE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(0, 11)
	var track := _box(Color("d9b98a"), PLATE, 1)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	s.add_theme_stylebox_override("slider", track)
	var fill := _box(LIGHT, PLATE, 1)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.add_theme_icon_override("grabber", _knob(Color("e0a466")))
	s.add_theme_icon_override("grabber_highlight", _knob(Color("f2b33d")))
	s.value_changed.connect(func(v: float):
		if ui.farm and ui.farm.audio:
			ui.farm.audio.set_volume(key, v)
			if key == "sfx":
				ui.farm.audio.sfx("click"))
	return s


## A small wooden slider knob, drawn pixel by pixel so it stays crisp.
func _knob(color: Color) -> ImageTexture:
	var img := Image.create(7, 11, false, Image.FORMAT_RGBA8)
	img.fill(PLATE)
	img.fill_rect(Rect2i(1, 1, 5, 9), color)
	img.fill_rect(Rect2i(1, 1, 5, 1), color.lightened(0.3))
	return ImageTexture.create_from_image(img)


func _build_critters() -> void:
	var farmer := TextureRect.new()
	var a := AtlasTexture.new()
	a.atlas = load("res://assets/sprites/farmer.png")
	a.region = Rect2(0, 0, 16, 22)
	farmer.texture = a
	farmer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	farmer.position = Vector2(58, 189)
	farmer.size = Vector2(32, 44)
	farmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(farmer)
	for p in [Vector2(396, 206), Vector2(420, 212)]:
		var hen := TextureRect.new()
		var h := AtlasTexture.new()
		h.atlas = load("res://assets/sprites/chicken.png")
		h.region = Rect2(0, 0, 16, 16)
		hen.texture = h
		hen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hen.position = p
		hen.size = Vector2(32, 32)
		hen.flip_h = hens.size() == 1
		hen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hen)
		hens.append(hen)


# ---------- drawing the sign ----------

func _draw() -> void:
	draw_texture_rect(vignette, Rect2(0, 0, 480, 270), false)
	for x: float in ROPES:
		var y := 0.0
		while y < SIGN.position.y + 4:
			draw_rect(Rect2(x, y, 4, 3), Color("d8b47a"))
			draw_rect(Rect2(x, y + 3, 4, 2), Color("a98250"))
			y += 5
	draw_rect(Rect2(SIGN.position + Vector2(0, 5), SIGN.size), Color(0.08, 0.04, 0.016, 0.55))
	draw_rect(SIGN, EDGE)
	var inner := SIGN.grow(-3)
	draw_rect(inner, WOOD)
	var py := 31.0
	while py < inner.size.y - 4:
		draw_rect(Rect2(inner.position.x, inner.position.y + py, inner.size.x, 2), GRAIN)
		py += 33
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 2)), LIGHT)
	draw_rect(Rect2(inner.position.x, inner.end.y - 2, inner.size.x, 2), GRAIN)
	for x: float in ROPES:
		draw_rect(Rect2(x - 0.5, SIGN.position.y + 3, 5, 5), Color("3a1f12"))
		draw_rect(Rect2(x - 0.5, SIGN.position.y + 3, 2, 2), Color("8a6a4a"))


# ---------- behaviour ----------

func open() -> void:
	refresh()
	_pick(0)
	if save_button:
		save_button.text = "Save now"
	visible = true
	queue_redraw()
	ui.hotbar.visible = false


func hide_menu() -> void:
	if visible:
		visible = false
		ui.hotbar.visible = true


## Brings the date, the mute button and the sliders up to date.
func refresh() -> void:
	subtitle.text = "%s  ·  %s" % [ui.game.date_text(), ui.game.clock_text()]
	if ui.farm and ui.farm.audio:
		mute_button.text = "Unmute (M)" if ui.farm.audio.muted else "Mute all (M)"
		for key: String in sliders:
			sliders[key].set_value_no_signal(ui.farm.audio.volume[key])


func key(event: InputEvent) -> void:
	if event.is_action_pressed("move_up"):
		_pick((pick - 1 + buttons.size()) % buttons.size())
		ui._sound("click")
	elif event.is_action_pressed("move_down"):
		_pick((pick + 1) % buttons.size())
		ui._sound("click")
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		_choose(pick)


func _pick(i: int) -> void:
	pick = i
	for n in buttons.size():
		buttons[n].add_theme_stylebox_override("normal", styles[n][1] if n == i else styles[n][0])


func _choose(i: int) -> void:
	ui._sound("click")
	actions[i].call()


func _save() -> void:
	ui.game.save()
	save_button.text = "Saved!"
	get_tree().create_timer(1.5, true).timeout.connect(func():
		if is_instance_valid(save_button):
			save_button.text = "Save now")


func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	var b := buttons[pick]
	carrot.position = Vector2(b.position.x - 20 + roundf(sin(t * 5.0)), b.position.y + 4)
	# the hens peck now and then
	for n in hens.size():
		var frame := 1 if fmod(t + n * 0.7, 2.2) > 1.8 else 0
		(hens[n].texture as AtlasTexture).region = Rect2(frame * 16, 0, 16, 16)

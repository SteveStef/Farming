extends CanvasLayer
## Everything on screen that isn't the world: gold, date and clock (top right), the hotbar (bottom),
## short notes, and the menus for shops, the market, the notice board, the mayor, workers and so on.
## Menus are built from code each time they open, and rebuilt whenever the farm's state changes.

const D := preload("res://scripts/data.gd")
const INK := Color("2b1d1e")
const PAPER := Color("f6e8cc")
const WOOD := Color("5a3220")
const GOOD := Color("3d7a34")
const BAD := Color("a82c3c")
## the wooden sign look (same as the Esc menu in menu_sign.gd): every window is a plank board with a paper sheet
const EDGE := Color("4a2814")
const BOARD := Color("a8693c")
const GRAIN := Color("7d4626")
const LIGHT := Color("c98a55")
const PLATE := Color("5a3220")
const SHEET := Color("f6e8cc")
const HOTBAR_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]
const HOTBAR_LABELS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]

var farm: Node  # main.gd
var game: Node
var root: Control
var hud_gold: Label
var hud_date: Label
var hud_clock: Label
var hud_water: Label
var hud_mute: Label  # "Sound off" while muted
var crop_tag: Label  # over the crop the farmer faces: what it is and when it will be ready
var hud_goal: Label
var hotbar: HBoxContainer
var hotbar_items: Array = []  # item ids in hotbar order
var selected := "hoe"
var toast_label: Label
var toast_tween: Tween
var banner: Label
var panel: PanelContainer
var panel_title: Label
var panel_box: VBoxContainer
var panel_scroll: ScrollContainer
var panel_fn := Callable()
var fader: ColorRect
var fading := false
var assigning := -1  # index of the worker whose area is being dragged, or -1
var drag_from := Vector2i(-1, -1)
var drag_to := Vector2i(-1, -1)
var icons := {}
var rebuild_queued := false
var sign: Control  # the Esc menu (menu_sign.gd)
var menu_return := false  # closing Controls or "Start a new farm?" goes back to the Esc menu


func _ready() -> void:
	layer = 10
	game = farm.game
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	_build_hud()
	_build_hotbar()
	_build_panel()
	sign = preload("res://scripts/menu_sign.gd").new()
	sign.ui = self
	root.add_child(sign)
	fader = ColorRect.new()
	fader.color = Color(0.05, 0.04, 0.1)
	fader.modulate.a = 0.0
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fader.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(fader)
	game.changed.connect(_on_changed)
	game.message.connect(toast)
	_on_changed()


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 8
	# a window: a wooden board with a dark edge and a drop shadow (the planks are drawn by _draw_planks)
	var sb := StyleBoxFlat.new()
	sb.bg_color = BOARD
	sb.border_color = EDGE
	sb.set_border_width_all(3)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 6
	sb.content_margin_bottom = 7
	sb.shadow_color = Color(0.08, 0.04, 0.02, 0.5)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0, 3)
	th.set_stylebox("panel", "PanelContainer", sb)
	# buttons are little planks: a darker bottom edge that flattens when pressed
	var states := {"normal": Color("e0a466"), "hover": Color("f0c28a"), "pressed": Color("c98a55"), "disabled": Color("d8c8a8")}
	for st: String in states:
		var b := StyleBoxFlat.new()
		b.bg_color = states[st]
		b.border_color = PLATE if st != "disabled" else Color("b0a080")
		b.set_border_width_all(1)
		b.border_width_bottom = 1 if st == "pressed" or st == "disabled" else 2
		b.content_margin_left = 5
		b.content_margin_right = 5
		b.content_margin_top = 2 if st == "pressed" else 1
		b.content_margin_bottom = 1
		th.set_stylebox(st, "Button", b)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", INK)
	th.set_color("font_hover_color", "Button", INK)
	th.set_color("font_pressed_color", "Button", INK)
	th.set_color("font_disabled_color", "Button", Color("a09070"))
	th.set_color("font_color", "Label", INK)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color("b8743f")
	grab.set_corner_radius_all(2)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("e8d4b0")
	track.set_corner_radius_all(2)
	track.content_margin_left = 3
	track.content_margin_right = 3
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		th.set_stylebox(st, "VScrollBar", grab)
	th.set_stylebox("scroll", "VScrollBar", track)
	var sep := StyleBoxLine.new()
	sep.color = Color("d0b890")
	sep.thickness = 1
	th.set_stylebox("separator", "HSeparator", sep)
	th.set_constant("separation", "HSeparator", 4)
	return th


# ---------- icons ----------

func _atlas(path: String, x: int, y: int) -> AtlasTexture:
	var key := "%s:%d:%d" % [path, x, y]
	if not icons.has(key):
		var a := AtlasTexture.new()
		a.atlas = load(path)
		a.region = Rect2(x * 16, y * 16, 16, 16)
		icons[key] = a
	return icons[key]


func item_icon(id: String) -> Texture2D:
	if id == "hoe":
		return _atlas("res://assets/ui/tools.png", game.tools.hoe, 0)
	if id == "can":
		return _atlas("res://assets/ui/tools.png", game.tools.can, 1)
	if id == "axe" or id == "pick" or id == "rod":
		return _atlas("res://assets/ui/tools.png", maxi(int(game.tools[id]), 0), D.TOOL_ICON_ROW[id])
	if id == "shovel":
		return _atlas("res://assets/ui/tools.png", 0, D.TOOL_ICON_ROW.shovel)
	if id == "scarecrow":
		if not icons.has("scarecrow"):
			var a := AtlasTexture.new()
			a.atlas = load("res://assets/props/scarecrow.png")
			a.region = Rect2(0, 1, 16, 16)
			icons["scarecrow"] = a
		return icons["scarecrow"]
	if D.FISH.has(id):
		return _atlas("res://assets/sprites/fish.png", D.FISH[id].icon, 0)
	if id.begins_with("seed:"):
		return _atlas("res://assets/ui/seeds.png", D.CROPS[id.trim_prefix("seed:")].row, 0)
	if D.CROPS.has(id):
		return _atlas("res://assets/sprites/crops.png", 4, D.CROPS[id].row)
	if D.GOODS.has(id):
		return _atlas("res://assets/sprites/goods.png", D.GOODS[id].icon, 0)
	if id == "gold":
		return _atlas("res://assets/ui/icons.png", 6, 0)
	if id == "heart":
		return _atlas("res://assets/ui/icons.png", 5, 0)
	if id == "worker":
		return _atlas("res://assets/ui/extra.png", 2, 0)
	if id == "star":
		return _atlas("res://assets/ui/extra.png", 3, 0)
	if id == "backpack":
		return _atlas("res://assets/ui/extra.png", 1, 0)
	if D.ANIMAL_PRICES.has(id):
		var tex: Texture2D = load("res://assets/sprites/%s.png" % id)
		var a := AtlasTexture.new()
		a.atlas = tex
		var frame_w := tex.get_width() / 5
		a.region = Rect2(0, 0, frame_w, tex.get_height())
		return a
	return _atlas("res://assets/ui/extra.png", 0, 0)


# ---------- HUD ----------

func _hud_label(parent: Control, outline := true) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", Color.WHITE)
	if outline:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", 3)
	parent.add_child(l)
	return l


func _build_hud() -> void:
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.17, 0.11, 0.12, 0.72)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(4)
	box.add_theme_stylebox_override("panel", sb)
	box.position = Vector2(388, 4)
	box.custom_minimum_size = Vector2(88, 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	box.add_child(v)
	hud_date = _hud_label(v)
	hud_clock = _hud_label(v)
	var row := HBoxContainer.new()
	v.add_child(row)
	var coin := TextureRect.new()
	coin.texture = item_icon("gold")
	coin.custom_minimum_size = Vector2(10, 10)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(coin)
	hud_gold = _hud_label(row)
	hud_gold.add_theme_color_override("font_color", Color("ffd648"))
	hud_goal = _hud_label(v)
	hud_goal.add_theme_font_size_override("font_size", 6)
	hud_goal.add_theme_color_override("font_color", Color("e8d8b8"))
	hud_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud_goal.custom_minimum_size = Vector2(80, 0)
	toast_label = Label.new()
	toast_label.position = Vector2(40, 214)
	toast_label.size = Vector2(400, 20)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.add_theme_color_override("font_color", Color.WHITE)
	toast_label.add_theme_color_override("font_outline_color", INK)
	toast_label.add_theme_constant_override("outline_size", 3)
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label.modulate.a = 0.0
	root.add_child(toast_label)
	banner = Label.new()
	banner.position = Vector2(40, 20)
	banner.size = Vector2(400, 20)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_color_override("font_color", Color("fff2a0"))
	banner.add_theme_color_override("font_outline_color", INK)
	banner.add_theme_constant_override("outline_size", 3)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.visible = false
	root.add_child(banner)


func _build_hotbar() -> void:
	hotbar = HBoxContainer.new()
	hotbar.add_theme_constant_override("separation", 2)
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hotbar)
	hud_water = Label.new()
	hud_water.add_theme_font_size_override("font_size", 8)
	hud_water.add_theme_color_override("font_color", Color("a8dcfa"))
	hud_water.add_theme_color_override("font_outline_color", INK)
	hud_water.add_theme_constant_override("outline_size", 3)
	hud_water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_water)
	hud_mute = Label.new()
	hud_mute.text = "Sound off (M)"
	hud_mute.add_theme_font_size_override("font_size", 8)
	hud_mute.add_theme_color_override("font_color", Color("ffc8a0"))
	hud_mute.add_theme_color_override("font_outline_color", INK)
	hud_mute.add_theme_constant_override("outline_size", 3)
	hud_mute.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_mute.position = Vector2(8, 22)
	hud_mute.visible = farm != null and farm.audio != null and farm.audio.muted
	root.add_child(hud_mute)
	crop_tag = Label.new()
	crop_tag.add_theme_font_size_override("font_size", 8)
	crop_tag.add_theme_color_override("font_outline_color", INK)
	crop_tag.add_theme_constant_override("outline_size", 3)
	crop_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crop_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crop_tag.size = Vector2(160, 12)
	crop_tag.visible = false
	root.add_child(crop_tag)


func _refresh_hotbar() -> void:
	hotbar_items = ["hoe", "can", "shovel"]
	for t: String in ["axe", "pick", "rod"]:
		if game.has_tool(t):
			hotbar_items.append(t)
	if game.count("scarecrow") > 0:
		hotbar_items.append("scarecrow")
	for id: String in game.seeds_owned():
		hotbar_items.append("seed:" + id)
	hotbar_items = hotbar_items.slice(0, HOTBAR_KEYS.size())
	if not selected in hotbar_items:
		selected = "hoe"
	for c in hotbar.get_children():
		c.queue_free()
	for i in hotbar_items.size():
		var id: String = hotbar_items[i]
		var slot := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.96, 0.91, 0.8, 0.92) if id == selected else Color(0.17, 0.11, 0.12, 0.7)
		sb.border_color = Color("ffd648") if id == selected else Color(0.35, 0.2, 0.13)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		sb.set_content_margin_all(1)
		slot.add_theme_stylebox_override("panel", sb)
		slot.custom_minimum_size = Vector2(20, 20)
		slot.tooltip_text = _hotbar_name(id)
		slot.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				select(id))
		hotbar.add_child(slot)
		var tex := TextureRect.new()
		tex.texture = item_icon(id)
		tex.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(tex)
		var num := Label.new()
		num.text = HOTBAR_LABELS[i]
		num.add_theme_font_size_override("font_size", 6)
		num.add_theme_color_override("font_color", Color.WHITE)
		num.add_theme_color_override("font_outline_color", INK)
		num.add_theme_constant_override("outline_size", 2)
		num.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(num)
		if id.begins_with("seed:") or id == "scarecrow":
			var n := Label.new()
			n.text = str(game.count(id))
			n.add_theme_font_size_override("font_size", 6)
			n.add_theme_color_override("font_color", Color.WHITE)
			n.add_theme_color_override("font_outline_color", INK)
			n.add_theme_constant_override("outline_size", 2)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			n.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(n)
	var w := hotbar_items.size() * 22 - 2
	hotbar.position = Vector2(240 - w / 2.0, 246)
	hotbar.size = Vector2(w, 20)
	hud_water.position = Vector2(240 + w / 2.0 + 4, 252)


func _hotbar_name(id: String) -> String:
	if id == "hoe":
		return D.TOOL_NAMES.hoe[game.tools.hoe]
	if id == "can":
		return D.TOOL_NAMES.can[game.tools.can]
	if D.TOOL_NAMES.has(id):
		return D.TOOL_NAMES[id][maxi(int(game.tools[id]), 0)]
	return game.item_name(id)


func select(id: String) -> void:
	if selected != id:
		selected = id
		_sound("click")
		_refresh_hotbar()
		toast(_hotbar_name(id), 1.0)


func selected_item() -> String:
	return selected


func _on_changed() -> void:
	hud_gold.text = "%d" % game.gold if game.savings == 0 else "%d  (+%d saved)" % [game.gold, game.savings]
	var m: Dictionary = game.current_milestone()
	hud_goal.text = "Goal: %s" % m.name if not m.is_empty() else "Every village project is done!"
	_refresh_hotbar()
	if panel.visible and not rebuild_queued:
		rebuild_queued = true
		_rebuild.call_deferred()


func _process(_delta: float) -> void:
	hud_date.text = game.date_text()
	hud_clock.text = game.clock_text()
	hud_water.text = "%d/%d" % [game.water, D.CAN_CAPACITY[game.tools.can]] if selected == "can" else ""
	banner.visible = assigning >= 0
	_update_crop_tag()


## The crop in front of the farmer: "Carrot: ready in 2 days", "ready to harvest!", and whether it still
## needs water today or has a weed on it. Days count the watered nights it still needs.
func _update_crop_tag() -> void:
	var p = farm.player
	var t: Vector2i = p.tile + p.facing if p else Vector2i(-1, -1)
	if p == null or p.moving or is_busy() or not game.crops.has(t):
		crop_tag.visible = false
		return
	var c: Dictionary = game.crops[t]
	var left: int = maxi(int(D.CROPS[c.id].days) - int(c.age), 0)
	var text: String = D.CROPS[c.id].name + ": "
	var color := Color.WHITE
	if left == 0:
		text += "ready to harvest!"
		color = Color("b0e86a")
	else:
		text += "ready in %d day%s" % [left, "" if left == 1 else "s"]
		if game.weeds.has(t):
			text += ", pull the weed"
			color = Color("ffc87a")
		elif not game.soil.get(t, false):
			text += ", needs water"
			color = Color("a8dcfa")
		else:
			text += ", watered"
	crop_tag.text = text
	crop_tag.add_theme_color_override("font_color", color)
	# under the tile when facing down (so the farmer doesn't cover it), above it otherwise
	var at: Vector2 = farm.get_viewport().get_canvas_transform() * (farm.tile_to_feet(t) + (Vector2(0, 1) if p.facing.y > 0
		else Vector2(0, -28)))
	crop_tag.position = (at - Vector2(crop_tag.size.x / 2.0, 0)).round()
	crop_tag.visible = true


func toast(text: String, seconds := 2.6) -> void:
	toast_label.text = text
	if toast_tween:
		toast_tween.kill()
	toast_label.modulate.a = 1.0
	toast_tween = create_tween()
	toast_tween.tween_interval(seconds)
	toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.6)


func fade(to_dark: bool) -> void:
	fading = true
	var tw := create_tween()
	tw.tween_property(fader, "modulate:a", 1.0 if to_dark else 0.0, 0.6)
	await tw.finished
	fading = to_dark


func is_busy() -> bool:
	return panel.visible or sign.visible or assigning >= 0 or fading


# ---------- input ----------

func _unhandled_input(event: InputEvent) -> void:
	if assigning >= 0:
		_drag_input(event)
		return
	if event.is_action_pressed("menu"):
		if panel.visible or sign.visible:
			close()
		else:
			open_menu()
		get_viewport().set_input_as_handled()
		return
	if sign.visible:
		if event.is_action_pressed("mute") and farm and farm.audio:
			toggle_mute()
		else:
			sign.key(event)
		get_viewport().set_input_as_handled()
		return
	if fading or farm.sleeping:
		return
	if event.is_action_pressed("backpack"):
		if panel.visible:
			close()
		else:
			open_backpack()
	elif event.is_action_pressed("workers"):
		if panel.visible:
			close()
		else:
			open_workers()
	elif event.is_action_pressed("mute") and farm and farm.audio:
		toggle_mute()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("help"):
		if panel.visible:
			close()
		else:
			open_help()
	elif panel.visible:
		return
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		var slot := HOTBAR_KEYS.find(k)
		if slot >= 0 and slot < hotbar_items.size():
			select(hotbar_items[slot])
		elif k == KEY_Q or k == KEY_R:
			_cycle(-1 if k == KEY_Q else 1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle(1)


func _cycle(step: int) -> void:
	var i := hotbar_items.find(selected)
	select(hotbar_items[(i + step + hotbar_items.size()) % hotbar_items.size()])


func _mouse_tile() -> Vector2i:
	var p: Vector2 = farm.overlay.get_global_mouse_position()
	return Vector2i(floori(p.x / 16.0), floori(p.y / 16.0)).clamp(Vector2i.ZERO, farm.map_size - Vector2i.ONE)


func _drag_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		assigning = -1
		drag_from = Vector2i(-1, -1)
		open_workers()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag_from = _mouse_tile()
			drag_to = drag_from
		elif drag_from.x >= 0:
			drag_to = _mouse_tile()
			var w: Dictionary = game.workers[assigning]
			var a := Vector2i(mini(drag_from.x, drag_to.x), mini(drag_from.y, drag_to.y))
			var b := Vector2i(maxi(drag_from.x, drag_to.x), maxi(drag_from.y, drag_to.y))
			w.area = Rect2i(a, b - a + Vector2i.ONE)
			toast("%s will %s in that area." % [w.name, D.JOB_NAMES[w.job].to_lower() if w.job != "" else "work"])
			assigning = -1
			drag_from = Vector2i(-1, -1)
			game.changed.emit()
			open_workers()
	elif event is InputEventMouseMotion and drag_from.x >= 0:
		drag_to = _mouse_tile()


## The rectangle being dragged right now, for the overlay to draw.
func drag_rect() -> Rect2i:
	if assigning < 0:
		return Rect2i()
	var to := drag_to if drag_from.x >= 0 else _mouse_tile()
	var from := drag_from if drag_from.x >= 0 else to
	var a := Vector2i(mini(from.x, to.x), mini(from.y, to.y))
	var b := Vector2i(maxi(from.x, to.x), maxi(from.y, to.y))
	return Rect2i(a, b - a + Vector2i.ONE)


# ---------- the menu panel ----------

func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(48, 26)
	panel.size = Vector2(332, 212)
	panel.custom_minimum_size = Vector2(332, 212)
	panel.visible = false
	root.add_child(panel)
	# windows use the Esc menu's pixel font; the HUD keeps the plain one
	var th := _make_theme()
	th.default_font = sign_font(500)
	panel.theme = th
	panel.draw.connect(_draw_planks)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	# the title on a dark plank, like the sign's
	var plate := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = PLATE
	ps.border_color = Color("2b1a10")
	ps.set_border_width_all(1)
	ps.content_margin_left = 8
	ps.content_margin_right = 8
	ps.content_margin_top = 1
	ps.content_margin_bottom = 2
	plate.add_theme_stylebox_override("panel", ps)
	head.add_child(plate)
	panel_title = Label.new()
	panel_title.add_theme_font_override("font", sign_font(700))
	panel_title.add_theme_font_size_override("font_size", 10)
	panel_title.add_theme_color_override("font_color", Color("ffe9b8"))
	panel_title.add_theme_color_override("font_shadow_color", Color("2b1a10"))
	panel_title.add_theme_constant_override("shadow_offset_x", 0)
	panel_title.add_theme_constant_override("shadow_offset_y", 1)
	plate.add_child(panel_title)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	var x := _button("Close", close)
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(x)
	# the paper sheet the window's contents sit on
	var sheet := PanelContainer.new()
	var ss := StyleBoxFlat.new()
	ss.bg_color = SHEET
	ss.border_color = Color("b89868")
	ss.set_border_width_all(1)
	ss.content_margin_left = 6
	ss.content_margin_right = 4
	ss.content_margin_top = 4
	ss.content_margin_bottom = 4
	sheet.add_theme_stylebox_override("panel", ss)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sheet)
	panel_scroll = ScrollContainer.new()
	panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.add_child(panel_scroll)
	panel_box = VBoxContainer.new()
	panel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_box.add_theme_constant_override("separation", 3)
	panel_scroll.add_child(panel_box)


## The board's planks: a lit top edge and a groove every 14 pixels, under everything in the window.
func _draw_planks() -> void:
	var r := Rect2(Vector2.ZERO, panel.size).grow(-3)
	panel.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), LIGHT)
	var y := 14.0
	while y < r.size.y - 2:
		panel.draw_rect(Rect2(r.position.x, r.position.y + y, r.size.x, 1), GRAIN)
		y += 14.0
	panel.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), GRAIN)


var _fonts := {}

## Pixelify Sans at a weight (400-700), the font of the Esc menu and the windows.
func sign_font(weight: int) -> FontVariation:
	if not _fonts.has(weight):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/PixelifySans.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = f
	return _fonts[weight]


func _sound(id: String) -> void:
	if farm and farm.audio:
		farm.audio.sfx(id)


func _open(title: String, fn: Callable, compact := false) -> void:
	if not panel.visible and not sign.visible and not title.begins_with("Good morning"):
		_sound("open")
	sign.hide_menu()
	# short conversations sit low on the screen like a dialogue box; menus fill the middle
	panel.custom_minimum_size = Vector2(332, 96 if compact else 212)
	panel.size = panel.custom_minimum_size
	panel.queue_redraw()
	panel.position = Vector2(74, 140) if compact else Vector2(48, 26)
	panel_title.text = title
	panel_fn = fn
	panel.visible = true
	panel_scroll.scroll_vertical = 0
	_rebuild()


func _rebuild() -> void:
	rebuild_queued = false
	if not panel.visible or not panel_fn.is_valid():
		return
	var scroll := panel_scroll.scroll_vertical
	for c in panel_box.get_children():
		panel_box.remove_child(c)
		c.queue_free()
	panel_fn.call(panel_box)
	await get_tree().process_frame
	panel_scroll.scroll_vertical = scroll


func close() -> void:
	panel.visible = false
	panel_fn = Callable()
	sign.hide_menu()
	if menu_return:
		menu_return = false
		open_menu()


func _button(text: String, cb: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not enabled
	b.pressed.connect(cb)
	return b


func _label(box: Control, text: String, color := INK, size := 8) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(60, 0)
	l.add_theme_color_override("font_color", color)
	if size != 8:
		l.add_theme_font_size_override("font_size", size)
	box.add_child(l)
	return l


func _heading(box: Control, text: String) -> void:
	_label(box, text, WOOD, 9)


## A row: icon, text that fills the middle, an optional note on the right, then buttons ([text, callable, enabled]).
func _row(box: Control, icon: Texture2D, text: String, note := "", buttons := [], note_color := INK) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	box.add_child(h)
	var t := TextureRect.new()
	t.texture = icon
	t.custom_minimum_size = Vector2(16, 16)
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	h.add_child(t)
	var l := _label(h, text)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if note != "":
		var n := Label.new()
		n.text = note
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		n.add_theme_color_override("font_color", note_color)
		h.add_child(n)
	for b: Array in buttons:
		var btn := _button(b[0], b[1], b[2] if b.size() > 2 else true)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(btn)
	return h


func _buttons(box: Control, buttons: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(h)
	for b: Array in buttons:
		h.add_child(_button(b[0], b[1], b[2] if b.size() > 2 else true))


## Opens a menu by name (used by automated screenshots).
func open_named(n: String) -> void:
	match n:
		"market": open_market()
		"orders": open_orders()
		"seeds": open_seeds()
		"mayor": open_mayor()
		"smith": open_smith()
		"ranch": open_ranch()
		"backpack": open_backpack()
		"workers": open_workers()
		"help": open_help()
		"menu": open_menu()
		"sleep": ask_sleep()
		_: talk(n)


# ---------- messages ----------

func welcome() -> void:
	_open("Welcome to your farm!", func(box):
		_label(box, "You've inherited a little farm next to a sleepy village. The fields came with a harvest " +
			"that's ready to pick, so that's a good place to start.")
		_heading(box, "Getting started")
		for line in ["Walk with WASD or the arrow keys. Face a ripe crop and press E (or Space) to harvest it.",
				"Sell your harvest at the market stall in the village, east along the road.",
				"Pick the hoe, the watering can or seeds with 1-9 (or the mouse wheel). Hoe your own land, plant " +
					"seeds, and water them every day. They grow overnight while you sleep.",
				"Go to bed at your farmhouse door to end the day. Press E facing a villager to talk or shop.",
				"Help the mayor with village projects. Once the stall is repaired you can hire workers (J)."]:
			_row(box, item_icon("star"), line)
		_label(box, "H shows the controls, Tab opens your backpack, and Esc opens the menu.", Color("6a5a4e"))
		_buttons(box, [["Let's farm!", close]]))


func morning(notes: Array) -> void:
	_open("Good morning! %s" % game.date_text(), func(box):
		for n: String in notes:
			_row(box, item_icon("star"), n)
		if notes.is_empty():
			_label(box, "A quiet night on the farm.")
		var ready := 0
		for c: Vector2i in game.crops:
			if game.crop_stage(c) == 3:
				ready += 1
		if ready > 0:
			_row(box, item_icon("heart"), "%d crops are ready to harvest." % ready)
		if game.products.size() > 0:
			_row(box, item_icon("egg"), "Your animals left %d things to pick up." % game.products.size())
		_row(box, item_icon(game.hot), "In demand at the market today: %s (+20%%)." % game.item_name(game.hot))
		_buttons(box, [["Start the day", close]]))


func open_help() -> void:
	_open("Controls", func(box):
		for pair in [["WASD / arrows", "walk (tap to turn), Shift to run"], ["E or Space", "use the tool, harvest, talk, tend animals"],
				["1-9, 0, Q / R, wheel", "choose a tool or seeds"], ["Tab or I", "backpack"], ["J", "workers"],
				["H", "this list"], ["M", "mute or unmute all sound"], ["Esc", "menu, or close a window"], ["F1-F7, F8", "pick the weather, F8 for automatic"]]:
			var h := HBoxContainer.new()
			box.add_child(h)
			var a := _label(h, pair[0], WOOD)
			a.custom_minimum_size = Vector2(110, 0)
			a.size_flags_horizontal = Control.SIZE_FILL
			_label(h, pair[1])
		_heading(box, "Tips")
		_label(box, "Hoe a tilled tile with nothing growing in it to turn it back into grass.")
		_label(box, "The shovel digs up a plant you don't want. A seed that hasn't sprouted yet goes back in your backpack.")
		_label(box, "Weeds come up in your fields. Hoe them out, or the crop under them stops growing.")
		_label(box, "Crows come for your crops in the daytime. Walk close to chase them off, or put up a scarecrow " +
			"from Mira.")
		_label(box, "Land you buy is overgrown: break rocks with the pickaxe, and chop stumps and brambles with the axe.")
		_label(box, "Fishing: face the pond or the river with the rod and press E. When the bobber dips, press E, then " +
			"press again while the marker is in the green. Different fish bite by season, time of day and water.")
		_label(box, "Crops only grow on days they were watered. Rain waters them for you. When the season changes, " +
			"crops that can't grow in the new season wilt.")
		_label(box, "Selling lots of one thing lowers its price for a few days. Mix your crops, and check the notice " +
			"board: villagers pay extra for orders."))


## Why a planter has nothing to plant right now (no seeds, or none that grow this season), or "".
func _planting_problem(w: Dictionary) -> String:
	var season: String = D.SEASON_NAMES[game.season()].to_lower()
	var grows: Array = D.CROP_ORDER.filter(func(id): return game.in_season(id))
	var sold := ", ".join(grows.map(func(id): return D.CROPS[id].name.to_lower()))
	var instead := ", so they're fishing instead" if w.get("job2", "") == "fish" else ""
	var seed: String = w.seed
	if seed != "":
		if game.count("seed:" + seed) == 0:
			return "%s is out of %s seeds%s. Buy more from Mira." % [w.name, D.CROPS[seed].name.to_lower(), instead]
		if not game.in_season(seed):
			return "%s can't plant %s in %s%s. Pick seeds that grow now: %s." % [w.name, D.CROPS[seed].name.to_lower(), season, instead, sold]
		return ""
	var owned: Array = game.seeds_owned()
	if owned.is_empty():
		return "%s has no seeds to plant%s. Buy some from Mira." % [w.name, instead]
	if not owned.any(func(id): return game.in_season(id)):
		return "%s has nothing to plant: none of your seeds grow in %s%s. Mira sells seeds that do: %s." % [w.name, season, instead, sold]
	return ""


## The Esc menu is a wooden sign of its own (menu_sign.gd), not one of the paper panels.
func open_menu() -> void:
	close()
	if not sign.visible:
		_sound("open")
	sign.open()


func toggle_mute() -> void:
	farm.audio.toggle_mute()
	hud_mute.visible = farm.audio.muted
	toast("Sound off. Press M to turn it back on." if farm.audio.muted else "Sound on.")
	if sign.visible:
		sign.refresh()


func _confirm_restart() -> void:
	_open("Start a new farm?", func(box):
		_label(box, "This deletes your farm, your gold and your workers, and starts again on Spring 1.")
		_buttons(box, [["Keep my farm", open_menu], ["Delete and start over", func():
			game.delete_save()
			get_tree().reload_current_scene()]]), true)


func ask_sleep() -> void:
	_open("Go to bed?", func(box):
		_label(box, "Sleeping ends the day. Crops you watered will grow overnight.")
		var due: int = game.wages_due()
		if due > 0:
			var have: int = game.gold + game.savings
			var where := "%d" % game.gold if game.savings == 0 else "%d with your savings" % have
			var quit: int = game.unpaid_tonight()
			if quit == 0:
				_row(box, item_icon("worker"), "Wages due tonight: %d gold. You have %s." % [due, where])
			else:
				_row(box, item_icon("worker"), "Wages due tonight: %d gold, but you only have %s. %d worker%s will quit." %
					[due, where, quit, "" if quit == 1 else "s"], "", [], BAD)
		var soon: Dictionary = game.wilting_tonight()
		if soon.size() > 0:
			_row(box, item_icon("heart"), "Last night of %s: %s will wilt." % [D.SEASON_NAMES[game.season()].to_lower(),
				game.list_amounts(soon)], "", [], BAD)
		_buttons(box, [["Not yet", close], ["Sleep", func():
			close()
			farm.sleep()]]), true)


# ---------- villagers ----------

func talk(id: String) -> void:
	var npc: Dictionary = D.NPCS[id]
	var lines: Array = npc.hello
	var line: String = lines[randi() % lines.size()]
	for o: Dictionary in game.orders:
		if o.from == id:
			line = "I posted an order on the notice board for %s. I'd pay well!" % game.amount(o.item, o.qty)
	if id == "mira" and randf() < 0.5:
		line = "Psst: the market wants %s today." % game.amount(game.hot, 2).trim_prefix("2 ")
	_open(npc.name, func(box):
		_label(box, "\"%s\"" % line)
		var buttons := []
		match npc.role:
			"seeds": buttons.append(["Buy seeds", open_seeds])
			"mayor":
				buttons.append(["Village projects", open_mayor])
				buttons.append(["Workers", open_mayor_workers])
			"smith": buttons.append(["Buy and upgrade tools", open_smith])
			"ranch": buttons.append(["Buy animals", open_ranch])
			_: buttons.append(["See the orders", open_orders])
		buttons.append(["Bye", close])
		_buttons(box, buttons), true)


func open_seeds() -> void:
	_open("Mira's seeds", func(box):
		_label(box, "It's %s. You have %d gold." % [D.SEASON_NAMES[game.season()].to_lower(), game.gold])
		for id: String in D.CROP_ORDER:
			var c: Dictionary = D.CROPS[id]
			var seasons: String = ", ".join(c.seasons.map(func(s): return D.SEASON_NAMES[s]))
			if game.in_season(id):
				_row(box, item_icon("seed:" + id), "%s seeds\n%d days to grow, sells for about %d" % [c.name, c.days, c.price],
					"%dg" % c.seed, [["Buy 1", func(): _buy_seeds(id, 1), game.gold >= c.seed],
					["Buy 10", func(): _buy_seeds(id, 10), game.gold >= c.seed * 10]])
			else:
				_row(box, item_icon("seed:" + id), "%s seeds\nGrows in %s" % [c.name, seasons], "not now", [], Color("a09070"))
		box.add_child(HSeparator.new())
		_row(box, item_icon("scarecrow"), "Scarecrow\nKeeps crows off crops %d tiles around it" % D.SCARECROW_RANGE,
			"%dg" % D.SCARECROW_PRICE, [["Buy", func():
				if game.buy(D.SCARECROW_PRICE):
					game.add("scarecrow")
					toast("Bought a scarecrow. Pick it in the hotbar and put it down near your crops."),
				game.gold >= D.SCARECROW_PRICE]]))


func _buy_seeds(id: String, n: int) -> void:
	if game.buy(D.CROPS[id].seed * n):
		game.add("seed:" + id, n)
		toast("Bought %d %s seeds." % [n, D.CROPS[id].name.to_lower()])


func open_smith() -> void:
	_open("Bram's smithy", func(box):
		_label(box, "Better tools cover more with each use. You have %d gold." % game.gold)
		for tool: String in D.TOOL_ORDER:
			var lv: int = game.tools[tool]
			var row: int = D.TOOL_ICON_ROW[tool]
			if lv < 0:
				var cost: int = D.TOOL_BUY[tool]
				_row(box, _atlas("res://assets/ui/tools.png", 0, row), "%s\n%s" % [D.TOOL_NAMES[tool][0], _tool_does(tool, 0)],
					"%dg" % cost, [["Buy", func(): _upgrade(tool), game.gold >= cost]])
			elif lv >= 2:
				_row(box, item_icon(tool), "%s\n%s. It can't get any better!" % [D.TOOL_NAMES[tool][lv], _tool_does(tool, lv)])
			else:
				var price: int = D.TOOL_UPGRADES[tool][lv + 1]
				_row(box, _atlas("res://assets/ui/tools.png", lv + 1, row), "%s\n%s" % [D.TOOL_NAMES[tool][lv + 1],
					_tool_does(tool, lv + 1)], "%dg" % price, [["Upgrade", func(): _upgrade(tool), game.gold >= price]])
		_label(box, "The hoe's reach also works for planting seeds and harvesting.", Color("6a5a4e")))


## What a tool does at a level, for the smithy.
func _tool_does(tool: String, lv: int) -> String:
	match tool:
		"hoe":
			return "Covers " + D.TOOL_REACH[lv]
		"can":
			return "Covers %s, holds %d water" % [D.TOOL_REACH[lv], D.CAN_CAPACITY[lv]]
		"axe":
			return "Chops stumps and brambles: " + D.TOOL_REACH[lv]
		"pick":
			return "Breaks rocks: " + D.TOOL_REACH[lv]
		"rod":
			return ["Fish at the pond and the river", "Quicker bites, more green, rarer fish",
				"Quickest bites, most green, rarest fish"][lv]
	return ""


func _upgrade(tool: String) -> void:
	var lv: int = game.tools[tool]
	var price: int = D.TOOL_BUY[tool] if lv < 0 else D.TOOL_UPGRADES[tool][lv + 1]
	if game.buy(price):
		game.tools[tool] = lv + 1
		if tool == "can":
			game.water = D.CAN_CAPACITY[lv + 1]
		game.changed.emit()
		toast("Bram hands you the %s." % D.TOOL_NAMES[tool][lv + 1].to_lower() + (" It's in your hotbar." if lv < 0 else ""))


func open_ranch() -> void:
	_open("Juniper's ranch", func(box):
		_label(box, "New animals go in your pasture. Tend each one every day (face it and press E), and it leaves " +
			"something for you the next morning. You have %d gold." % game.gold)
		for kind: String in ["chicken", "cow", "pig", "sheep"]:
			var good: String = D.ANIMAL_GOOD[kind]
			var every: int = D.GOODS[good].every
			_row(box, item_icon(kind), "%s\nGives %s every %s" % [D.ANIMAL_NAMES[kind], game.item_name(good).to_lower(),
				"day" if every == 1 else "%d days" % every], "%dg" % D.ANIMAL_PRICES[kind],
				[["Buy", func():
					if farm.buy_animal(kind):
						toast("Your new %s is in the pasture." % D.ANIMAL_NAMES[kind].to_lower()), game.gold >= D.ANIMAL_PRICES[kind]]]))


# ---------- the market and the notice board ----------

func open_market() -> void:
	var title := "Market stall" if game.market_open() else "The old market cart"
	_open(title, func(box):
		if not game.market_open():
			_label(box, "The stall is falling apart, so the old cart only pays 80%. The mayor wants to repair it.", BAD)
		var any := false
		for id: String in game.all_items():
			var n: int = game.count(id)
			if n <= 0:
				continue
			any = true
			var now: int = game.sell_price(id)
			var total := _sell_all_value(id, n)
			_row(box, item_icon(id), "%s  x%d" % [game.item_name(id), n], "%dg %s" % [now, _trend(id)],
				[["Sell 1", func(): _sell(id, 1)], ["All %dg" % total, func(): _sell(id, n)]], _trend_color(id))
		if not any:
			_label(box, "You have nothing to sell yet. Harvest crops or pick up what your animals leave.")
		if game.earned_today > 0:
			_label(box, "Earned today: %d gold." % game.earned_today, GOOD)
		box.add_child(HSeparator.new())
		_heading(box, "Today's prices")
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		box.add_child(grid)
		for id: String in game.all_items():
			var h := HBoxContainer.new()
			h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(h)
			var t := TextureRect.new()
			t.texture = item_icon(id)
			t.custom_minimum_size = Vector2(16, 16)
			h.add_child(t)
			var l := Label.new()
			l.text = "%s %dg %s%s" % [game.item_name(id), game.sell_price(id), _trend(id), "  in demand!" if id == game.hot else ""]
			l.add_theme_color_override("font_color", _trend_color(id))
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			h.add_child(l)
		_label(box, "Each sale lowers that price a little. Prices recover over a few days.", Color("6a5a4e")))


func _sell_all_value(id: String, n: int) -> int:
	var p: float = game.prices.get(id, game.base_price(id))
	var total := 0
	var mult := (D.HOT_BONUS if id == game.hot else 1.0) * (1.0 if game.market_open() else D.CART_RATE)
	for i in n:
		total += maxi(1, roundi(p * mult))
		p = maxf(p * (1.0 - D.DROP_PER_SALE), game.base_price(id) * D.PRICE_FLOOR)
	return total


func _trend(id: String) -> String:
	var r: float = game.prices.get(id, 1.0) / maxf(1.0, game.base_price(id))
	if r < 0.8:
		return "(low)"
	if r < 0.95:
		return "(down)"
	return ""


func _trend_color(id: String) -> Color:
	if id == game.hot:
		return GOOD
	var r: float = game.prices.get(id, 1.0) / maxf(1.0, game.base_price(id))
	return BAD if r < 0.95 else INK


func _sell(id: String, n: int) -> void:
	var got: int = game.sell(id, n)
	toast("Sold %s for %d gold." % [game.amount(id, n), got])


func open_orders() -> void:
	_open("Notice board", func(box):
		if game.orders.is_empty():
			_label(box, "No orders right now. Check again tomorrow.")
		for i in game.orders.size():
			var o: Dictionary = game.orders[i]
			var left: int = o.due - game.day
			var have: int = game.count(o.item)
			_row(box, item_icon(o.item), "%s wants %s (you have %d)\n%s" % [D.NPCS[o.from].name, game.amount(o.item, o.qty),
				have, "Due today" if left <= 0 else "Due in %d day%s" % [left, "" if left == 1 else "s"]],
				"%dg" % o.reward, [["Deliver", func(): game.deliver(i), have >= o.qty]], GOOD)
		_label(box, "Orders pay about half again the usual price. New ones go up each morning.", Color("6a5a4e")))


# ---------- the mayor: village projects and workers ----------

func open_mayor() -> void:
	_open("Village projects", func(box):
		var m: Dictionary = game.current_milestone()
		for i in game.milestone:
			_row(box, item_icon("star"), "Done: %s" % D.MILESTONES[i].name, "", [], GOOD)
		if m.is_empty():
			_label(box, "Every project is finished. The village is thriving, thanks to you!", GOOD)
			return
		_heading(box, "Now: %s" % m.name)
		_label(box, m.reward)
		var given_gold: int = game.given.get("gold", 0)
		_row(box, item_icon("gold"), "Gold: %d of %d" % [given_gold, m.gold], "you have %d" % game.gold, [],
			GOOD if given_gold >= m.gold else INK)
		for id: String in m.items:
			var g: int = game.given.get(id, 0)
			_row(box, item_icon(id), "%s: %d of %d" % [game.item_name(id), g, m.items[id]], "you have %d" % game.count(id), [],
				GOOD if g >= m.items[id] else INK)
		var need_gold: int = m.gold - given_gold
		var spare: int = game.spare_gold()
		var needs_goods: bool = m.items.keys().any(func(id): return game.given.get(id, 0) < m.items[id] and game.count(id) > 0)
		var b := []
		if needs_goods:
			b.append(["Give goods", func(): _contribute(0, true)])
		if need_gold > 0:
			b.append(["Give 100 gold", func(): _contribute(100, false), spare >= mini(100, need_gold) and spare > 0])
			b.append(["Give %d gold" % mini(spare, need_gold), func(): _contribute(-1, false), spare > 0])
		_buttons(box, b)
		if game.wages_due() > 0:
			var keep: int = maxi(game.wages_due() - game.savings, 0)
			_label(box, ("Keeps %d gold back for tonight's wages." % keep) if keep > 0
				else "Tonight's wages come out of your savings.", Color("6a5a4e"))
		_label(box, "You can give a little at a time. What you give is kept for the project. Keep some gold for seeds!",
			Color("6a5a4e")))


func _contribute(max_gold: int, goods: bool) -> void:
	var name: String = game.current_milestone().name
	if game.contribute(max_gold, goods):
		farm.complete_milestone()
		_open("Project complete!", func(box):
			_label(box, "%s: done! The whole village thanks you." % name, GOOD)
			_label(box, D.MILESTONES[game.milestone - 1].reward)
			_buttons(box, [["Wonderful", close]]), true)
	else:
		toast("Thank you! Every bit helps.")
		open_mayor()


func open_mayor_workers() -> void:
	_open("Hire workers", func(box):
		var slots: int = game.worker_slots()
		_label(box, "Workers come to the farm at 7 am and go home at 6 pm. Each one does one job in an area you choose. " +
			"Wages are %d gold a day each, paid when you sleep. A worker you can't pay quits. " % D.WAGE +
			"For %d gold a day, a worker also takes a second job for when the first one runs out." % D.WAGE_TWO_JOBS)
		if slots == 0:
			_label(box, "Repair the market stall first, and I'll find you someone.", BAD)
		else:
			_label(box, "Workers: %d of %d" % [game.workers.size(), slots])
			_buttons(box, [["Hire a worker", func():
				var w: Dictionary = farm.hire_worker()
				if not w.is_empty():
					toast("%s joins your farm! Press J to give them a job." % w.name), game.workers.size() < slots],
				["Manage workers (J)", open_workers]]))


func open_workers() -> void:
	_open("Workers", func(box):
		_savings(box)
		if game.workers.is_empty():
			_label(box, "You have no workers yet. The mayor can hire them once the market stall is repaired." if game.worker_slots() == 0
				else "You have no workers yet. Talk to the mayor to hire one.")
			return
		_label(box, "Wages: %d gold a day. Areas show on the map while this window is open." % game.wages_due())
		for i in game.workers.size():
			var w: Dictionary = game.workers[i]
			var r: Rect2i = w.area
			var area := "no area yet" if r.size == Vector2i.ZERO else "%d x %d tiles" % [r.size.x, r.size.y]
			var job: String = D.JOB_NAMES[w.job]
			var job2: String = str(w.get("job2", ""))
			if job2 != "":
				job += ", then %s when that's done" % D.JOB_NAMES[job2].to_lower()
			var extra := ""
			if w.job == "fish" or job2 == "fish":
				extra = ", with your %s (their area should touch the water)" % D.TOOL_NAMES.rod[maxi(int(game.tools.rod), 0)].to_lower()
			elif w.job == "clear" or job2 == "clear":
				extra = ", with your axe and pickaxe"
			if w.job == "plant" or job2 == "plant":
				extra = ", planting " + (game.item_name(w.seed).to_lower() if w.seed != "" else "any seeds you have")
			_row(box, _atlas("res://assets/ui/extra.png", 2, 0), "%s: %s, %s%s. %d gold a day." % [w.name, job, area, extra, game.wage(w)], "", [])
			if w.job == "plant" or job2 == "plant":
				var why := _planting_problem(w)
				if why != "":
					var warn := _row(box, _atlas("res://assets/ui/icons.png", 4, 0), why)
					(warn.get_child(1) as Label).add_theme_color_override("font_color", BAD)
			var h := HFlowContainer.new()
			h.alignment = FlowContainer.ALIGNMENT_END
			h.add_theme_constant_override("h_separation", 3)
			h.add_theme_constant_override("v_separation", 3)
			box.add_child(h)
			for j: String in D.JOBS:
				# clearing land and fishing use your own tools, so buy them from Bram first
				var usable: bool = (j != "clear" or game.has_tool("axe") or game.has_tool("pick")) and (j != "fish" or game.has_tool("rod"))
				var b := _button(D.JOB_NAMES[j], func():
					w.job = j
					if w.get("job2", "") == j:
						w.job2 = ""
					game.changed.emit(), w.job != j and usable)
				if not usable:
					b.tooltip_text = "Needs your %s from Bram's smithy." % ("fishing rod" if j == "fish" else "axe or pickaxe")
				h.add_child(b)
			# a second job, for when the first one has nothing left to do: the wage goes up to WAGE_TWO_JOBS
			if w.job != "":
				var h3 := HFlowContainer.new()
				h3.alignment = FlowContainer.ALIGNMENT_END
				h3.add_theme_constant_override("h_separation", 3)
				h3.add_theme_constant_override("v_separation", 3)
				box.add_child(h3)
				var tip := Label.new()
				tip.text = "Second job (%d gold a day):" % D.WAGE_TWO_JOBS
				tip.add_theme_font_size_override("font_size", 8)
				tip.add_theme_color_override("font_color", Color("6a5a4e"))
				h3.add_child(tip)
				var none := _button("None", func():
					w.job2 = ""
					game.changed.emit(), str(w.get("job2", "")) != "")
				none.tooltip_text = "One job, %d gold a day." % D.WAGE
				h3.add_child(none)
				for j: String in D.JOBS:
					if j == w.job:
						continue
					var usable2: bool = (j != "clear" or game.has_tool("axe") or game.has_tool("pick")) and (j != "fish" or game.has_tool("rod"))
					var b2 := _button(D.JOB_NAMES[j], func():
						w.job2 = j
						game.changed.emit(), str(w.get("job2", "")) != j and usable2)
					b2.tooltip_text = ("When there's nothing left for their first job, they %s." % D.JOB_NAMES[j].to_lower()) if usable2 \
						else "Needs your %s from Bram's smithy." % ("fishing rod" if j == "fish" else "axe or pickaxe")
					h3.add_child(b2)
			var h2 := HBoxContainer.new()
			h2.alignment = BoxContainer.ALIGNMENT_END
			h2.add_theme_constant_override("separation", 3)
			box.add_child(h2)
			if w.job == "plant" or str(w.get("job2", "")) == "plant":
				h2.add_child(_button("Seeds: " + (D.CROPS[w.seed].name if w.seed != "" else "any"), func(): _cycle_seed(w)))
			h2.add_child(_button("Set area", func(): _start_assign(i)))
			h2.add_child(_button("Let go", func(): farm.fire_worker(w.name)))
			box.add_child(HSeparator.new()))


## Savings: gold put aside for wages. The mayor and the shops only use the gold you carry.
func _savings(box: Control) -> void:
	var days: int = game.savings / game.wages_due() if game.wages_due() > 0 else 0
	_row(box, item_icon("gold"), "Savings: %d gold\n%s" % [game.savings,
		"Wages come out of savings first. That's %d day%s of wages." % [days, "" if days == 1 else "s"] if game.wages_due() > 0
		else "Gold put aside. Wages come out of it first; the mayor and the shops never touch it."], "you carry %d" % game.gold)
	_buttons(box, [["Put in 50", func(): game.deposit(50), game.gold >= 50], ["Put in all", func(): game.deposit(-1), game.gold > 0],
		["Take out 50", func(): game.withdraw(50), game.savings >= 50], ["Take out all", func(): game.withdraw(-1), game.savings > 0]])
	box.add_child(HSeparator.new())


func _cycle_seed(w: Dictionary) -> void:
	var opts := [""] + D.CROP_ORDER
	w.seed = opts[(opts.find(w.seed) + 1) % opts.size()]
	game.changed.emit()


func _start_assign(i: int) -> void:
	close()
	assigning = i
	drag_from = Vector2i(-1, -1)
	banner.text = "Drag over the area for %s with the mouse. Right-click or Esc to cancel." % game.workers[i].name


# ---------- land ----------

func plot_for_sale(id: String) -> void:
	for p: Dictionary in D.PLOTS:
		if p.id != id:
			continue
		var r: Rect2i = p.rect
		_open("For sale: %s" % p.name, func(box):
			_label(box, "%d x %d tiles of land. Once it's yours, you can hoe and plant anywhere on it, and new animals " % [r.size.x, r.size.y] +
				"can graze there.")
			_row(box, item_icon("gold"), "Price: %d gold" % p.price, "you have %d" % game.gold)
			_buttons(box, [["Not now", close], ["Buy it", func():
				if farm.buy_plot(id):
					close()
					toast("The %s is yours!" % p.name.to_lower()), game.gold >= p.price]]), true)


# ---------- backpack ----------

func open_backpack() -> void:
	_open("Backpack", func(box):
		_row(box, item_icon("gold"), "%d gold" % game.gold + ("" if game.savings == 0 else ", plus %d in savings (J)" % game.savings))
		_row(box, item_icon("hoe"), "%s: covers %s" % [D.TOOL_NAMES.hoe[game.tools.hoe], D.TOOL_REACH[game.tools.hoe]])
		_row(box, item_icon("can"), "%s: %d of %d water" % [D.TOOL_NAMES.can[game.tools.can], game.water, D.CAN_CAPACITY[game.tools.can]])
		if game.fish_caught.size() > 0:
			_row(box, item_icon("rod"), "Fish caught: %d kinds of %d" % [game.fish_caught.size(), D.FISH.size()])
		var keys: Array = game.inv.keys()
		keys.sort()
		for id: String in keys:
			_row(box, item_icon(id), game.item_name(id), "x%d" % game.count(id))
		var owned_animals: int = game.animals.filter(func(a): return a.owned).size()
		box.add_child(HSeparator.new())
		_label(box, "Land: %d plots. Animals: %d. Workers: %d of %d." % [game.owned.size(), owned_animals,
			game.workers.size(), game.worker_slots()], Color("6a5a4e")))

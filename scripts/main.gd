extends Node2D
## Builds the world from the two text maps in res://maps/ and runs the farm on top of it:
##   farm_ground.txt   g grass, d dirt path, t tilled soil, w water
##   farm_objects.txt  see PROPS, BUILDINGS, ANIMALS and data.gd MAP_CROPS; P is where the farmer starts, . is empty
## The world is the pinwheel village, 80 x 56 tiles (drawn by tools/make_map.js): the village square in the
## middle, your farm to the west with its land for sale to the north, three empty farms kept for friends
## (north, east, south), shared woods, pond and quarry, and the river along the south with the bridge to
## the far bank. The state of the farm (soil, crops, money, workers...) lives in game.gd; this script
## draws it and answers the farmer's and workers' actions.

const D := preload("res://scripts/data.gd")
const TILE := 16
const GROUND_MAP := "res://maps/farm_ground.txt"
const OBJECT_MAP := "res://maps/farm_objects.txt"

# map letter -> image name; every prop blocks the tile it stands on
const PROPS := {
	"T": "oak", "B": "birch", "b": "bush", "e": "berry_bush", "r": "rock",
	"s": "stump", "n": "sign", "o": "barrel", "f": "picket_fence", "F": "wood_fence", "L": "lamp",
}
# map letter -> building: image, footprint in tiles (the letter marks its bottom-left tile), what it does
const BUILDINGS := {
	"H": {"image": "farmhouse", "size": Vector2i(4, 2), "use": "home"},
	"K": {"image": "seed_shop", "size": Vector2i(4, 2), "use": "mira"},
	"M": {"image": "mayor_hall", "size": Vector2i(5, 2), "use": "mayor"},
	"Q": {"image": "bakery", "size": Vector2i(4, 2), "use": "hollis"},
	"I": {"image": "inn", "size": Vector2i(5, 2), "use": "tobias"},
	"A": {"image": "blacksmith", "size": Vector2i(4, 2), "use": "bram"},
	"R": {"image": "barn", "size": Vector2i(5, 2), "use": "juniper"},
	"X": {"image": "market_stall", "size": Vector2i(3, 1), "use": "market"},
	"N": {"image": "notice_board", "size": Vector2i(2, 1), "use": "board"},
	"G": {"image": "farmhouse", "size": Vector2i(4, 2), "use": "vacant"},  # an empty farm, kept for a friend
}
const BRIDGE := Rect2i(57, 45, 2, 3)  # the water tiles the bridge spans
const MAP_VERSION := 2  # 1: the first map (72 x 40); 2: the pinwheel village. Older saves move over (_move_farm)
## where the first map's own animals lived: an owned animal living anywhere else was bought, and moves over
const OLD_MAP_ANIMALS := ["23,4", "22,7", "21,9", "24,9", "9,16", "11,18", "12,16", "5,19", "6,17"]
const FISH_SPOT := Rect2i(14, 30, 7, 5)  # the bank round your own pond, for a fishing worker
# map letter -> [image name, seconds per tile, swims, pixels walked per walk pose (0: no walk frames)]
const ANIMALS := {"c": ["chicken", 0.45, false, 3.0], "p": ["pig", 0.8, false, 4.0], "S": ["sheep", 0.9, false, 4.0],
	"C": ["cow", 1.1, false, 4.0], "D": ["duck", 0.9, true, 0.0]}
const ANIMAL_LETTER := {"chicken": "c", "pig": "p", "sheep": "S", "cow": "C", "duck": "D"}
# how much each kind of prop bends in the wind: [sway, stiff part at the bottom, extra width]
const SWAY := {"oak": [1.0, 0.42, 3.0], "birch": [1.1, 0.45, 3.0], "bush": [0.45, 0.25, 1.0],
	"berry_bush": [0.45, 0.25, 1.0]}

# neighbour order matches the atlas mask bits made by tools/export.js: N NE E SE S SW W NW
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]

var game: Node  # game.gd: the farm's state and the economy
var ui: CanvasLayer  # ui.gd
var player: Node2D
var cells: PackedStringArray
var map_size := Vector2i.ZERO
var ground: TileMapLayer
var world: Node2D
var decals: Node2D  # flat things on the ground, under everyone: the bridge
var sources := {}
var crop_texture: Texture2D
var goods_texture: Texture2D
var player_start := Vector2i(2, 2)
var home_door := Vector2i(19, 4)  # where the farmer wakes up and workers come and go
var blocked := {}  # Vector2i -> true for water, trees, fences, buildings and other props
var occupied := {}  # Vector2i -> the farmer, a villager, a worker or an animal on (or stepping into) that tile
var decor := {}  # Vector2i -> tall grass or flower sprite on that tile (you can walk through these)
var buildings := {}  # Vector2i -> building letter, for every tile a building covers
var building_sprites := {}  # letter -> Sprite2D
var signs := {}  # Vector2i -> plot id, for For Sale signs
var sign_sprites := {}  # plot id -> Sprite2D
var crop_sprites := {}  # Vector2i -> Sprite2D
var product_sprites := {}  # Vector2i -> Sprite2D
var npcs := {}  # villager id -> npc node
var animal_nodes: Array = []
var worker_nodes := {}  # worker name -> worker node
var bridge_sprite: Sprite2D
var festival: Node2D
var water_cells: Array[Vector2i] = []
var puddle_cells := {}
var trees: Array = []  # [feet position, is autumn birch]
var sway_materials: Array[ShaderMaterial] = []
var prop_materials := {}
var ground_material: ShaderMaterial
var sky_material: ShaderMaterial
var tint: CanvasModulate
var daylight := Color.WHITE
var puddles: Node2D
var ground_fx: Node2D
var sky_fx: Node2D
var weather: Node2D
var audio: Node  # audio.gd: music, weather sounds and effects
var overlay: Node2D  # tile cursor, plot outlines and worker areas
var building_lights := {}  # letter -> its window light
var lights: Array[PointLight2D] = []  # lamps and lit windows, brighter as night falls
var rain_timer := 0.0
var sleeping := false
var wild_sprites := {}  # Vector2i -> rock, stump or bramble sprite
var wild_hits := {}  # Vector2i -> how many times it has been hit
var map_wild := {}  # rocks and stumps drawn on the map inside the farm's plots
var weed_sprites := {}  # Vector2i -> weed sprite
var scarecrow_sprites := {}  # Vector2i -> scarecrow sprite
var crows: Array = []  # crow nodes flying in, pecking or flying off
var crow_timer := 40.0
var crow_warned := -1  # the day the farmer was last told about a crow
var fishing: Node2D  # fishing.gd: the line, the bobber and the catch bar


func _ready() -> void:
	_setup_input()
	game = preload("res://scripts/game.gd").new()
	game.name = "Game"
	add_child(game)
	audio = preload("res://scripts/audio.gd").new()
	audio.name = "Audio"
	audio.farm = self
	add_child(audio)
	var save: Dictionary = {} if "--new" in OS.get_cmdline_user_args() else game.load_save()
	cells = _read_lines(GROUND_MAP)
	map_size = Vector2i(cells[0].length(), cells.size())
	var objects := _read_lines(OBJECT_MAP)
	var moved: Array = []
	if save.is_empty():
		_new_farm(objects)
	else:
		game.from_dict(save)
		if game.map < MAP_VERSION:
			moved = _move_farm(objects)
		_apply_saved_soil()
	tint = CanvasModulate.new()
	add_child(tint)
	_build_ground()
	for y in map_size.y:
		for x in map_size.x:
			if terrain_at(Vector2i(x, y)) == "w":
				blocked[Vector2i(x, y)] = true
				water_cells.append(Vector2i(x, y))
	_add_pond_and_puddles()
	decals = Node2D.new()
	decals.name = "Decals"
	add_child(decals)
	ground_fx = preload("res://scripts/fx.gd").new()
	ground_fx.name = "GroundFx"
	add_child(ground_fx)
	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	add_child(world)
	crop_texture = load("res://assets/sprites/crops.png")
	goods_texture = load("res://assets/sprites/goods.png")
	_spawn_objects(objects)
	_make_wild()
	_spawn_upkeep()
	_scatter_decor(objects)
	_add_bridge()
	_add_signs()
	_add_npcs()
	_spawn_animals()
	for c: Vector2i in game.crops:
		_update_crop(c)
	for c: Vector2i in game.products:
		_update_product(c)
	player = preload("res://scripts/player.gd").new()
	player.farm = self
	world.add_child(player)
	player.place(player_start if save.is_empty() else home_door)
	player.set_camera_limits(Rect2i(Vector2i.ZERO, map_size * TILE))
	fishing = preload("res://scripts/fishing.gd").new()
	fishing.name = "Fishing"
	fishing.farm = self
	fishing.z_index = 6
	add_child(fishing)
	overlay = preload("res://scripts/overlay.gd").new()
	overlay.farm = self
	overlay.z_index = 3
	add_child(overlay)
	_add_bees()
	_add_butterflies()
	_add_sky()
	ui = preload("res://scripts/ui.gd").new()
	ui.farm = self
	add_child(ui)
	_apply_milestones(false)
	if game.orders.is_empty():
		game._new_orders(_order_givers())
	if game.hot == "":
		game._recover_prices()
	_update_daylight()
	if save.is_empty() and not Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shot=")):
		ui.welcome()
	elif not moved.is_empty():
		game.save()
		ui.morning(moved)
	_maybe_screenshot()


## For automated checks: `godot --path . -- --shot=/tmp/shot.png` saves a screenshot after 2 seconds and quits.
## Add --weather=rain (or any weather) to jump straight into it, --time=20 for 8 pm, --panel=market to open a menu,
## --at=50,12 to start the farmer on another tile, and --new to ignore the saved farm.
func _maybe_screenshot() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--weather="):
			weather.auto = false
			weather.set_weather(arg.trim_prefix("--weather="))
			weather.jump()
		elif arg.begins_with("--time="):
			game.minutes = float(arg.trim_prefix("--time=")) * 60.0
			_update_daylight()
		elif arg.begins_with("--at="):
			var p := arg.trim_prefix("--at=").split(",")
			release(player.tile, player)
			player.place(Vector2i(int(p[0]), int(p[1])))
		elif arg.begins_with("--gold="):
			game.gold = int(arg.trim_prefix("--gold="))
		elif arg.begins_with("--milestone="):
			game.milestone = int(arg.trim_prefix("--milestone="))
			_apply_milestones(false)
		elif arg.begins_with("--stage="):
			_stage(arg.trim_prefix("--stage="))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--panel="):
			ui.open_named(arg.trim_prefix("--panel="))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await get_tree().create_timer(2.0).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))
			get_tree().quit()


## For screenshots: sets up a scene to look at. upkeep: weeds, a scarecrow and a crow pecking in the home field;
## fish: casting at the pond with the catch bar up; bite: the bobber just dipped.
func _stage(what: String) -> void:
	if what == "upkeep":
		var n := 0
		for c: Vector2i in game.soil:
			if n < 5 and _hash(c, 7) % 6 == 0:
				game.weeds[c] = n % 2
				_update_weed(c)
				n += 1
		game.add("scarecrow")
		for c: Vector2i in [Vector2i(3, 23), Vector2i(3, 22), Vector2i(14, 23), Vector2i(14, 21)]:
			if can_place_scarecrow(c) and game.count("scarecrow") > 0:
				place_scarecrow(c)
		var crop: Vector2i = game.crops.keys().filter(func(c): return game.owns(c) and c.x < 9)[0]
		var crow := spawn_crow(crop)
		crow.position = crow.to
		crow.state = "peck"
		crow.z_index = 0
	elif what == "workers":
		game.milestone = 2
		game.tools.rod = 0
		var first: Dictionary = hire_worker()
		first.job = "harvest"
		first.job2 = "fish"
		hire_worker().job = "fish"
		ui.open_workers()
	elif what == "workerfish":
		# two workers fishing next to the farmer, to compare: one waiting, one with a bite
		game.milestone = 2
		game.tools.rod = 1
		release(player.tile, player)
		player.place(Vector2i(14, 32))
		player.facing = Vector2i.RIGHT
		ui.select("rod")
		fishing.cast(Vector2i(15, 32), Vector2i.RIGHT)
		fishing.t = -99.0
		for k in 2:
			var w: Dictionary = hire_worker()
			w.job = "fish"
			w.area = FISH_SPOT
			var node: Node2D = worker_nodes[w.name]
			release(node.tile, node)
			var at: Vector2i = [Vector2i(19, 32), Vector2i(17, 30)][k]
			node.place(at)
			node._start_fishing(at + [Vector2i.LEFT, Vector2i.DOWN][k])
			node.cast_t = 5.0
			node.wait = 999.0
			node.biting = k == 1
			node._fishing_frame(0.0)
	elif what == "fish" or what == "bite":
		release(player.tile, player)
		player.place(Vector2i(14, 32))
		player.facing = Vector2i.RIGHT
		ui.select("rod")
		fishing.cast(Vector2i(15, 32), Vector2i.RIGHT)
		fishing.fish = "carp"
		fishing.state = "bite"
		fishing.mark.visible = true
		if what == "fish":
			fishing.press()
		fishing.t = -99.0  # hold still for the picture


func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"run": [KEY_SHIFT], "interact": [KEY_E, KEY_SPACE], "backpack": [KEY_TAB, KEY_I],
		"workers": [KEY_J], "help": [KEY_H], "menu": [KEY_ESCAPE], "mute": [KEY_M],
	}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key: Key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


func _read_lines(path: String) -> PackedStringArray:
	var text := FileAccess.get_file_as_string(path).replace("\r", "")
	return text.split("\n", false)


# ---------- a new farm or a saved one ----------

## The map's soil, starting crops and animals. Animals that start on your land are yours (two chickens in
## the pasture); the rest are Juniper's, and the ducks are nobody's.
func _new_farm(objects: PackedStringArray, with_crops := true) -> void:
	game.map = MAP_VERSION
	for y in map_size.y:
		for x in map_size.x:
			var c := Vector2i(x, y)
			if terrain_at(c) == "t":
				game.soil[c] = false
			var ch := objects[y][x] if y < objects.size() and x < objects[y].length() else "."
			if D.MAP_CROPS.has(ch):
				if with_crops:
					var def: Array = D.MAP_CROPS[ch]
					game.crops[c] = {"id": def[0], "age": game.age_for_stage(def[0], def[1])}
			elif ANIMALS.has(ch):
				var kind: String = ANIMALS[ch][0]
				game.animals.append({"kind": kind, "home": c, "owned": game.owns(c) and kind != "duck",
					"tended": false, "last": 0})


## A farm saved on the first map moves to this one. Kept: gold, savings, the backpack, tools, workers and
## their jobs, the day, the village projects, orders, prices and fish. The land starts again from the map,
## and everything on the old land comes back to you: a seed for each crop in the ground, the animal goods
## lying about, scarecrows, and the price of each plot you bought. Animals you bought come along to the
## pasture; the first map's own animals stay behind, and you get the two chickens a new farm starts with.
## Returns the notes for the morning panel.
func _move_farm(objects: PackedStringArray) -> Array:
	var seeds := {}
	for c: Vector2i in game.crops:
		var id: String = game.crops[c].id
		seeds[id] = int(seeds.get(id, 0)) + 1
		game.add("seed:" + id)
	var goods: int = game.products.size()
	for c: Vector2i in game.products:
		game.add(game.products[c])
	var scarecrows: int = game.scarecrows.size()
	if scarecrows > 0:
		game.add("scarecrow", scarecrows)
	var refund := 0
	for id: String in game.owned:
		refund += int(D.OLD_PLOT_PRICES.get(id, 0))
	game.gold += refund
	var bought: Array = game.animals.filter(func(a): return a.owned and not game._key(a.home) in OLD_MAP_ANIMALS)
	game.soil = {}
	game.crops = {}
	game.products = {}
	game.weeds = {}
	game.wild = {}
	game.wild_made = false
	game.scarecrows = []
	game.owned = {"home": true, "pasture": true}
	game.animals = []
	_new_farm(objects, false)
	var pen: Rect2i = D.PLOTS[1].rect
	for i in bought.size():
		var k := i * 2
		bought[i].home = pen.position + Vector2i(1 + k % (pen.size.x - 2), 1 + (k / (pen.size.x - 2)) % (pen.size.y - 2))
		game.animals.append(bought[i])
	for w: Dictionary in game.workers:
		w.area = FISH_SPOT if w.job == "fish" else (D.PLOTS[1].rect if w.job == "tend" else D.PLOTS[0].rect)
	var notes := ["Your farm has moved to the new village. Your farmhouse is just west of the square now, with land for sale to the north. Your gold, tools, backpack and workers came with you."]
	var back: Array[String] = []
	if not seeds.is_empty():
		var parts: Array[String] = []
		for id: String in seeds:
			parts.append("%d %s" % [seeds[id], D.CROPS[id].name.to_lower()])
		back.append("seeds for the crops that were in the ground (%s)" % ", ".join(parts))
	if refund > 0:
		back.append("%d gold for the land you bought" % refund)
	if goods > 0:
		back.append("%d animal goods from the ground" % goods)
	if scarecrows > 0:
		back.append("%d scarecrows" % scarecrows)
	if not back.is_empty():
		notes.append("You got back " + ", and ".join(back) + ".")
	notes.append("You start with the two chickens in the pasture%s. Juniper sells more animals across the river." %
		("" if bought.is_empty() else ", plus the %d animals you bought" % bought.size()))
	if not game.workers.is_empty():
		notes.append("Your workers' areas were reset to the home field%s. Press J to change them." %
			(" (fishers: your pond by the pasture)" if game.workers.any(func(w): return w.job == "fish") else ""))
	return notes


## The map's tilled soil is replaced by the saved soil.
func _apply_saved_soil() -> void:
	for y in map_size.y:
		var row := cells[y]
		for x in map_size.x:
			var c := Vector2i(x, y)
			if row[x] == "t" and not game.soil.has(c):
				row[x] = "g"
			elif game.soil.has(c):
				row[x] = "t"
		cells[y] = row


func _order_givers() -> Array:
	var out := []
	for id: String in D.NPCS:
		var after: String = D.NPCS[id].after
		if D.NPCS[id].wants.size() > 0 and (after == "" or game.done(after)) and (id != "juniper" or game.done("bridge")):
			out.append(id)
	return out


# ---------- grid ----------

func tile_to_feet(c: Vector2i) -> Vector2:
	return Vector2(c.x * TILE + TILE / 2.0, (c.y + 1) * TILE)


func in_map(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < map_size.x and c.y < map_size.y


func is_free(c: Vector2i) -> bool:
	return in_map(c) and not blocked.has(c) and not occupied.has(c)


func is_free_water(c: Vector2i) -> bool:
	return terrain_at(c) == "w" and not occupied.has(c) and not BRIDGE.has_point(c)


## water on all four sides, so ripples don't spill onto the bank
func is_open_water(c: Vector2i) -> bool:
	if BRIDGE.grow(1).has_point(c):
		return false
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if terrain_at(c + d) != "w":
			return false
	return true


func occupy(c: Vector2i, who: Node) -> void:
	occupied[c] = who


func release(c: Vector2i, who: Node) -> void:
	if occupied.get(c) == who:
		occupied.erase(c)


func terrain_at(c: Vector2i) -> String:
	if c.x < 0 or c.y < 0 or c.y >= cells.size() or c.x >= cells[c.y].length():
		return ""
	return cells[c.y][c.x]


func set_terrain(c: Vector2i, t: String) -> void:
	var row := cells[c.y]
	row[c.x] = t
	cells[c.y] = row
	for d in [Vector2i.ZERO] + Array(DIRS):
		if in_map(c + d):
			paint_cell(c + d)


# ---------- ground ----------

func _atlas(tile_set: TileSet, path: String, cols: int, rows: int) -> int:
	var src := TileSetAtlasSource.new()
	src.texture = load(path)
	src.texture_region_size = Vector2i(TILE, TILE)
	for y in rows:
		for x in cols:
			src.create_tile(Vector2i(x, y))
	return tile_set.add_source(src)


func _build_ground() -> void:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	sources["g"] = _atlas(tile_set, "res://assets/tiles/grass.png", 4, 1)
	sources["d"] = _atlas(tile_set, "res://assets/tiles/dirt.png", 16, 17)
	sources["t"] = _atlas(tile_set, "res://assets/tiles/soil.png", 16, 17)
	sources["tw"] = _atlas(tile_set, "res://assets/tiles/soil_wet.png", 16, 17)
	sources["w"] = _atlas(tile_set, "res://assets/tiles/water.png", 16, 17)
	ground = TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = tile_set
	ground_material = ShaderMaterial.new()
	ground_material.shader = preload("res://shaders/ground.gdshader")
	ground.material = ground_material
	add_child(ground)
	for y in map_size.y:
		for x in map_size.x:
			paint_cell(Vector2i(x, y))


## Picks the right tile for a cell from its neighbours. set_terrain() calls it again for a cell and its
## 8 neighbours after the terrain changes (for example when the hoe tills grass).
func paint_cell(c: Vector2i) -> void:
	var t := terrain_at(c)
	var h := absi((c.x * 73856093) ^ (c.y * 19349663))
	if t == "g" or not sources.has(t):
		var roll := h % 20
		var variant := 0 if roll < 9 else (1 if roll < 15 else (2 if roll < 19 else 3))
		ground.set_cell(c, sources["g"], Vector2i(variant, 0))
		return
	var mask := 0
	for i in 8:
		if terrain_at(c + DIRS[i]) == "g":
			mask |= 1 << i
	var coords := Vector2i(mask % 16, mask >> 4)
	if mask == 0 and h % 3 > 0:
		coords = Vector2i(h % 4, 16)
	var src: int = sources[t]
	if t == "t" and game.soil.get(c, false):
		src = sources["tw"]
	ground.set_cell(c, src, coords)


# ---------- things on the ground ----------

func _spawn_objects(rows: PackedStringArray) -> void:
	for y in rows.size():
		var row := rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == ".":
				continue
			var c := Vector2i(x, y)
			if (ch == "r" or ch == "s") and D.PLOTS.any(func(p): return (p.rect as Rect2i).has_point(c)):
				map_wild[c] = "rock" if ch == "r" else "stump"  # farm land: game.wild draws it, and it can be cleared
			elif PROPS.has(ch):
				_add_prop(PROPS[ch], c)
			elif BUILDINGS.has(ch):
				_add_building(ch, c)
			elif ch == "P":
				player_start = c


func _bottom_sprite(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height())
	return s


func _sway_material(sway: float, stiff: float, margin: float, cell := Vector2.ZERO) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/sway.gdshader")
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("stiff", stiff)
	m.set_shader_parameter("margin", margin)
	m.set_shader_parameter("cell", cell)
	sway_materials.append(m)
	return m


func _add_prop(image: String, c: Vector2i) -> Sprite2D:
	var s := _bottom_sprite(load("res://assets/props/%s.png" % image))
	s.position = tile_to_feet(c)
	if not prop_materials.has(image):
		var def: Array = SWAY.get(image, [0.0, 1.0, 0.0])
		prop_materials[image] = _sway_material(def[0], def[1], def[2])
	s.material = prop_materials[image]
	world.add_child(s)
	blocked[c] = true
	if image == "oak" or image == "birch":
		trees.append([s.position, image == "birch"])
	if image == "lamp":
		_add_light(s.position + Vector2(0, -26), 1.2)
	return s


## A building stands on its footprint; the letter on the map marks the bottom-left tile.
func _add_building(letter: String, c: Vector2i) -> void:
	var def: Dictionary = BUILDINGS[letter]
	var size: Vector2i = def.size
	var s := Sprite2D.new()
	s.texture = load("res://assets/buildings/%s.png" % def.image)
	s.centered = false
	s.offset = Vector2(0, -s.texture.get_height())
	if letter == "X" or letter == "N":
		s.offset.x = -floorf((s.texture.get_width() - size.x * TILE) / 2.0)
	s.position = Vector2(c.x * TILE, (c.y + 1) * TILE)
	world.add_child(s)
	building_sprites[letter] = s
	for dy in size.y:
		for dx in size.x:
			var t := Vector2i(c.x + dx, c.y - dy)
			blocked[t] = true
			buildings[t] = letter
	if letter == "H":
		home_door = Vector2i(c.x + 1, c.y + 1)
	if letter != "X" and letter != "N" and letter != "G":  # nobody lives in the empty farms yet
		building_lights[letter] = _add_light(s.position + Vector2(size.x * TILE / 2.0, -16), 1.6)


## A warm glow that shows at night (see _update_daylight).
func _add_light(at: Vector2, scale: float) -> PointLight2D:
	var l := PointLight2D.new()
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.45, Color(1, 1, 1, 0.45))
	tex.gradient = grad
	l.texture = tex
	l.texture_scale = scale
	l.color = Color(1.0, 0.82, 0.5)
	l.energy = 0.0
	l.position = at
	add_child(l)
	lights.append(l)
	return l


func _add_bridge() -> void:
	bridge_sprite = Sprite2D.new()
	bridge_sprite.centered = false
	bridge_sprite.position = Vector2(BRIDGE.position.x * TILE, BRIDGE.position.y * TILE - 8)
	bridge_sprite.texture = load("res://assets/buildings/bridge_broken.png")
	decals.add_child(bridge_sprite)


func _add_signs() -> void:
	for p: Dictionary in D.PLOTS:
		if p.price > 0 and not game.owned.has(p.id):
			var s := _add_prop("for_sale", p.sign)
			signs[p.sign] = p.id
			sign_sprites[p.id] = s


func _add_npcs() -> void:
	for id: String in D.NPCS:
		var n := preload("res://scripts/npc.gd").new()
		n.farm = self
		n.id = id
		world.add_child(n)
		n.place(D.NPCS[id].tile)
		npcs[id] = n


func _add_crop_sprite(c: Vector2i) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = crop_texture
	s.region_enabled = true
	s.centered = false
	s.offset = Vector2(-8, -16)
	s.position = tile_to_feet(c) - Vector2(0, 0.5)
	if not prop_materials.has("crop"):
		prop_materials["crop"] = _sway_material(0.6, 0.2, 0.0, Vector2(TILE, TILE))
	s.material = prop_materials["crop"]
	world.add_child(s)
	return s


## Shows the crop on a tile as it is now (or removes its sprite when there is none).
func _update_crop(c: Vector2i) -> void:
	if not game.crops.has(c):
		if crop_sprites.has(c):
			crop_sprites[c].queue_free()
			crop_sprites.erase(c)
		return
	if not crop_sprites.has(c):
		crop_sprites[c] = _add_crop_sprite(c)
	var row: int = D.CROPS[game.crops[c].id].row
	crop_sprites[c].region_rect = Rect2(game.crop_stage(c) * TILE, row * TILE, TILE, TILE)


func _update_product(c: Vector2i) -> void:
	if not game.products.has(c):
		if product_sprites.has(c):
			product_sprites[c].queue_free()
			product_sprites.erase(c)
		return
	if not product_sprites.has(c):
		var s := Sprite2D.new()
		s.texture = goods_texture
		s.region_enabled = true
		s.centered = false
		s.offset = Vector2(-8, -15)
		s.position = tile_to_feet(c) - Vector2(0, 1)
		world.add_child(s)
		product_sprites[c] = s
	product_sprites[c].region_rect = Rect2(D.GOODS[game.products[c]].icon * TILE, 0, TILE, TILE)


func _spawn_animals() -> void:
	for a: Dictionary in game.animals:
		_add_animal(a)


func _add_animal(data: Dictionary) -> Node2D:
	var def: Array = ANIMALS[ANIMAL_LETTER[data.kind]]
	var animal := preload("res://scripts/animal.gd").new()
	animal.farm = self
	animal.data = data
	animal.setup(load("res://assets/sprites/%s.png" % def[0]), def[1], def[2], def[3])
	world.add_child(animal)
	var at: Vector2i = data.home
	if not (is_free(at) or (def[2] and is_free_water(at))):
		at = nearest_free(at)
	animal.place(at)
	animal_nodes.append(animal)
	return animal


## The closest free land tile to c (searching outward), or c itself if there is none.
func nearest_free(c: Vector2i, limit := 8) -> Vector2i:
	for r in range(0, limit + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var t := c + Vector2i(dx, dy)
				if is_free(t) and not game.products.has(t):
					return t
	return c


func _hash(c: Vector2i, salt := 0) -> int:
	return absi((c.x * 73856093) ^ (c.y * 19349663) ^ (salt * 83492791))


## Tall grass and flower patches in clumps on the open grass. They sway, and rustle when walked through.
func _scatter_decor(objects: PackedStringArray) -> void:
	var clumps := FastNoiseLite.new()
	clumps.seed = 11
	clumps.frequency = 0.16
	var meadow := FastNoiseLite.new()
	meadow.seed = 23
	meadow.frequency = 0.12
	var grass_mat := _sway_material(0.9, 0.1, 0.0, Vector2(TILE, TILE))
	var flower_mat := _sway_material(0.6, 0.15, 0.0, Vector2(TILE, TILE))
	var tex: Texture2D = preload("res://assets/props/decor.png")
	for y in map_size.y:
		for x in map_size.x:
			var c := Vector2i(x, y)
			if terrain_at(c) != "g" or c == player_start or blocked.has(c) or _near_npc(c) \
					or (y < objects.size() and x < objects[y].length() and objects[y][x] != "."):
				continue
			var h := _hash(c, 5) % 100
			var variant := -1
			if clumps.get_noise_2d(x, y) > 0.28 and h < 40:
				variant = h % 2
			elif meadow.get_noise_2d(x, y) > 0.3 and h < 38:
				variant = 2 + (_hash(Vector2i(x / 3, y / 3), 9) % 3)  # neighbours share a flower kind
			if variant < 0:
				continue
			var s := Sprite2D.new()
			s.texture = tex
			s.region_enabled = true
			s.region_rect = Rect2(variant * TILE, 0, TILE, TILE)
			s.centered = false
			s.offset = Vector2(-8, -15)
			s.position = tile_to_feet(c) - Vector2(0, 1)  # just behind whoever stands on the same tile
			s.material = grass_mat if variant < 2 else flower_mat
			world.add_child(s)
			decor[c] = s


func _near_npc(c: Vector2i) -> bool:
	for id: String in D.NPCS:
		if (D.NPCS[id].tile as Vector2i) == c:
			return true
	return false


## Lily pads on open water, and puddles on paths and soil that show when the ground gets wet.
func _add_pond_and_puddles() -> void:
	var pond := Node2D.new()
	pond.name = "LilyPads"
	add_child(pond)
	var lily: Texture2D = preload("res://assets/props/lily.png")
	for c in water_cells:
		var h := _hash(c, 3)
		if is_open_water(c) and h % 9 == 0:
			var s := Sprite2D.new()
			s.texture = lily
			s.region_enabled = true
			s.region_rect = Rect2((1 if h % 3 == 0 else 0) * TILE, 0, TILE, TILE)
			s.position = Vector2(c * TILE) + Vector2(8, 8)
			s.flip_h = h % 2 == 0
			pond.add_child(s)
	puddles = Node2D.new()
	puddles.name = "Puddles"
	puddles.modulate.a = 0.0
	add_child(puddles)
	var fx_tex: Texture2D = preload("res://assets/fx/fx.png")
	for y in map_size.y:
		for x in map_size.x:
			var c := Vector2i(x, y)
			var t := terrain_at(c)
			var h := _hash(c, 7)
			if (t == "d" and h % 5 == 0) or (t == "t" and h % 7 == 0):
				var s := Sprite2D.new()
				s.texture = fx_tex
				s.region_enabled = true
				s.region_rect = Rect2((h / 5) % 2 * 16, 80, 16, 8)
				s.position = Vector2(c * TILE) + Vector2(8, 6 + h % 5)
				puddles.add_child(s)
				puddle_cells[c] = true


## Called by the farmer each time they arrive on a tile.
func stepped_on(c: Vector2i, running: bool) -> void:
	var feet := tile_to_feet(c) - Vector2(0, 2)
	audio.sfx("step", -3.0 if running else -6.0, 0.12)
	if game.products.has(c) and collect(c):
		audio.sfx("collect")
	if decor.has(c):
		var s: Sprite2D = decor[c]
		var tw := create_tween()
		tw.tween_property(s, "offset:x", -7.0, 0.06)
		tw.tween_property(s, "offset:x", -9.0, 0.08)
		tw.tween_property(s, "offset:x", -8.0, 0.08)
		if s.region_rect.position.x < 2 * TILE:
			for i in 2:
				sky_fx.spawn("leaf", feet + Vector2(randf_range(-5, 5), -6),
					Vector2(randf_range(-14, 14), randf_range(-18, -8)), 0.45)
	elif weather.wet > 0.45 and weather.snow_cover < 0.3:
		ground_fx.spawn("splash", feet + Vector2(0, 1))
	elif running and terrain_at(c) != "w":
		ground_fx.spawn("dust", feet + Vector2(0, 1))


func _add_butterflies() -> void:
	var flowers: Array = decor.keys().filter(func(c): return decor[c].region_rect.position.x >= 2 * TILE)
	flowers.shuffle()
	for i in mini(10, flowers.size()):
		var b := preload("res://scripts/butterfly.gd").new()
		b.setup(7 + i % 3, tile_to_feet(flowers[i]) - Vector2(0, 10))
		b.z_index = 4
		add_child(b)


## Cloud shadows, sunbeams and fog over the whole map, then rain, snow and leaves above that.
func _add_sky() -> void:
	var sky := ColorRect.new()
	sky.name = "Sky"
	sky.size = Vector2(map_size * TILE)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_material = ShaderMaterial.new()
	sky_material.shader = preload("res://shaders/sky.gdshader")
	sky_material.set_shader_parameter("size", sky.size)
	sky.material = sky_material
	sky.z_index = 15
	add_child(sky)
	sky_fx = preload("res://scripts/fx.gd").new()
	sky_fx.name = "SkyFx"
	sky_fx.z_index = 18
	add_child(sky_fx)
	weather = preload("res://scripts/weather.gd").new()
	weather.name = "Weather"
	weather.farm = self
	add_child(weather)


func _add_bees() -> void:
	for c: Vector2i in [Vector2i(8, 17), Vector2i(24, 12), Vector2i(52, 14), Vector2i(66, 32), Vector2i(28, 40)]:
		var spot := Vector2(c * TILE)
		var bee := preload("res://scripts/bee.gd").new()
		bee.position = spot
		add_child(bee)


# ---------- the clock ----------

## Closing the window keeps the farm; it starts again the next morning.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and game:
		game.save()


func _process(delta: float) -> void:
	if sleeping:
		return
	game.paused = ui.is_busy()
	game.tick(delta)
	_update_daylight()
	if game.minutes >= D.DAY_END:
		sleep(true)
		return
	# rain waters every crop
	rain_timer -= delta
	if rain_timer <= 0.0:
		rain_timer = 1.0
		if weather.cur.rain > 0.3:
			for c: Vector2i in game.soil:
				if not game.soil[c]:
					game.soil[c] = true
					paint_cell(c)
	if not game.paused:
		_crow_tick(delta)
		_twinkle_ripe(delta)
	# workers come in the morning and go home in the evening
	if game.minutes >= D.WORK_START and game.minutes < D.WORK_END:
		for w: Dictionary in game.workers:
			if not worker_nodes.has(w.name):
				_spawn_worker(w)


## Dawn, day, dusk and night as a colour that multiplies the weather's light.
func _update_daylight() -> void:
	var h: float = game.minutes / 60.0
	var keys := [[0.0, Color(0.42, 0.46, 0.72)], [5.0, Color(0.42, 0.46, 0.72)], [6.5, Color(0.95, 0.85, 0.85)],
		[8.0, Color.WHITE], [17.0, Color.WHITE], [19.0, Color(1.0, 0.82, 0.68)], [20.5, Color(0.6, 0.58, 0.82)],
		[22.0, Color(0.42, 0.46, 0.72)], [26.0, Color(0.42, 0.46, 0.72)]]
	for i in keys.size() - 1:
		if h >= keys[i][0] and h <= keys[i + 1][0]:
			daylight = (keys[i][1] as Color).lerp(keys[i + 1][1], (h - keys[i][0]) / (keys[i + 1][0] - keys[i][0]))
			break
	var dark := clampf((1.0 - daylight.g) / 0.5, 0.0, 1.0)
	for l in lights:
		l.energy = dark * 0.9
		l.visible = dark > 0.01
	if building_lights.has("I") and not game.done("inn"):
		building_lights["I"].visible = false  # nobody lives in the boarded-up inn


## Ends the day: wages, crops grow, prices settle, animals leave their goods, then a new morning.
func sleep(passed_out := false) -> void:
	if sleeping:
		return
	sleeping = true
	audio.sfx("sleep")
	audio.night_fade(true)
	await ui.fade(true)
	for name: String in worker_nodes.keys():
		_remove_worker(name)
	fishing.stop()
	for crow: Node2D in crows:
		crow.queue_free()
	crows.clear()
	wild_hits.clear()
	var notes: Array = game.new_day(_order_givers())
	for c: Vector2i in game.weeds.keys() + weed_sprites.keys():
		_update_weed(c)
	if passed_out:
		notes.push_front("You fell asleep where you stood, and someone carried you home.")
	_animal_morning()
	for c: Vector2i in game.soil:
		paint_cell(c)
	for c: Vector2i in game.crops.keys() + crop_sprites.keys():
		_update_crop(c)
	release(player.tile, player)
	release(player.from_tile, player)
	player.moving = false
	player.place(nearest_free(home_door))
	player.facing = Vector2i.DOWN
	game.water = D.CAN_CAPACITY[game.tools.can]
	game.save()
	_update_daylight()
	sleeping = false
	audio.night_fade(false)
	audio.sfx("morning")
	await ui.fade(false)
	ui.morning(notes)


func _animal_morning() -> void:
	for a: Node2D in animal_nodes:
		var data: Dictionary = a.data
		if not data.owned or not D.ANIMAL_GOOD.has(data.kind):
			continue
		var good: String = D.ANIMAL_GOOD[data.kind]
		if data.tended and game.day - int(data.last) >= int(D.GOODS[good].every):
			var spot := _product_spot(a.tile)
			if spot != Vector2i(-1, -1):
				game.products[spot] = good
				_update_product(spot)
				data.last = game.day
		data.tended = false


func _product_spot(near: Vector2i) -> Vector2i:
	for r in range(1, 4):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := near + Vector2i(dx, dy)
				if in_map(t) and not blocked.has(t) and not game.products.has(t) and terrain_at(t) != "w" \
						and not game.crops.has(t) and not occupied.has(t):
					return t
	return Vector2i(-1, -1)


# ---------- what the farmer and the workers can do ----------

## The tiles a tool reaches: one tile, a row of 3 across the front, or a 3 x 3 square in front.
func reach(c: Vector2i, facing: Vector2i, level: int) -> Array[Vector2i]:
	var side := Vector2i(facing.y, facing.x)
	var out: Array[Vector2i] = [c]
	if level >= 1:
		out.append_array([c + side, c - side])
	if level >= 2:  # a 3 x 3 square reaching out ahead of the farmer
		for d in [facing, facing + side, facing - side, facing * 2, facing * 2 + side, facing * 2 - side]:
			out.append(c + d)
	return out


func can_till(c: Vector2i) -> bool:
	return in_map(c) and terrain_at(c) == "g" and not blocked.has(c) and game.owns(c) \
		and not game.products.has(c) and not (occupied.has(c) and occupied[c] != player)


func till(c: Vector2i) -> bool:
	if not can_till(c):
		return false
	if decor.has(c):
		decor[c].queue_free()
		decor.erase(c)
	game.soil[c] = false
	set_terrain(c, "t")
	ground_fx.spawn("dust", tile_to_feet(c) - Vector2(0, 3))
	return true


## Empty tilled soil goes back to grass (the hoe, used on soil with nothing growing in it).
func can_untill(c: Vector2i) -> bool:
	return game.soil.has(c) and not game.crops.has(c) and not game.products.has(c) \
		and not (occupied.has(c) and occupied[c] != player)


func untill(c: Vector2i) -> bool:
	if not can_untill(c):
		return false
	game.soil.erase(c)
	game.weeds.erase(c)
	_update_weed(c)
	set_terrain(c, "g")
	ground_fx.spawn("dust", tile_to_feet(c) - Vector2(0, 3))
	return true


func water(c: Vector2i) -> bool:
	if not game.soil.has(c) or game.soil[c]:
		return false
	game.soil[c] = true
	paint_cell(c)
	ground_fx.spawn("splash", tile_to_feet(c) - Vector2(0, 4))
	return true


func plant(c: Vector2i, crop: String, from_backpack := true) -> bool:
	if not game.soil.has(c) or game.crops.has(c) or not game.in_season(crop):
		return false
	if from_backpack:
		if game.count("seed:" + crop) <= 0:
			return false
		game.add("seed:" + crop, -1)
	game.crops[c] = {"id": crop, "age": 0}
	_update_crop(c)
	return true


func ready_to_harvest(c: Vector2i) -> bool:
	return game.crops.has(c) and game.crop_stage(c) == 3


func harvest(c: Vector2i) -> bool:
	if not ready_to_harvest(c):
		return false
	var id: String = game.crops[c].id
	game.crops.erase(c)
	_update_crop(c)
	game.add(id)
	_pop_item(crop_texture, Rect2(4 * TILE, D.CROPS[id].row * TILE, TILE, TILE), tile_to_feet(c))
	return true


func collect(c: Vector2i) -> bool:
	if not game.products.has(c):
		return false
	var good: String = game.products[c]
	game.products.erase(c)
	_update_product(c)
	game.add(good)
	_pop_item(goods_texture, Rect2(D.GOODS[good].icon * TILE, 0, TILE, TILE), tile_to_feet(c))
	return true


func tend(a: Node2D) -> bool:
	if a.data.tended or not a.data.owned:
		return false
	a.data.tended = true
	a.hearts()
	return true


## The harvested thing jumps up out of the ground and fades.
func _pop_item(tex: Texture2D, region: Rect2, at: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = tex
	s.region_enabled = true
	s.region_rect = region
	s.position = at - Vector2(0, 10)
	s.z_index = 6
	add_child(s)
	var tw := create_tween()
	tw.tween_property(s, "position:y", at.y - 24, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(s, "modulate:a", 0.0, 0.25).set_delay(0.3)
	tw.tween_callback(s.queue_free)


func animal_at(c: Vector2i) -> Node2D:
	var who = occupied.get(c)
	return who if who != null and who in animal_nodes else null


func npc_at(c: Vector2i) -> String:
	var who = occupied.get(c)
	for id: String in npcs:
		if npcs[id] == who and npcs[id].visible:
			return id
	return ""


## Whether pressing the action key on tile c with this item swings a tool (and plays its animation),
## rather than talking, tending, opening something, picking something up or harvesting.
func tool_action(c: Vector2i, item: String) -> bool:
	if npc_at(c) != "" or animal_at(c) or buildings.has(c) or signs.has(c) or game.products.has(c) or ready_to_harvest(c) \
			or game.scarecrows.has(c):
		return false
	if item == "can" and terrain_at(c) == "w" and not BRIDGE.has_point(c):
		return false
	if item == "rod":
		return can_fish(c)
	if item == "shovel":
		return game.crops.has(c)
	return item == "hoe" or item == "can" or item == "axe" or item == "pick" or item.begins_with("seed:")


## The farmer pressed the action key facing tile c, holding item (from the hotbar).
func use(c: Vector2i, facing: Vector2i, item: String) -> void:
	var who := npc_at(c)
	if who != "":
		npcs[who].face(player.tile)
		ui.talk(who)
		return
	var a := animal_at(c)
	if a:
		audio.animal(a.data.kind, null, -2.0)
		if not a.data.owned:
			ui.toast("That's one of Juniper's animals.")
		elif tend(a):
			audio.sfx("tend")
			ui.toast("You tended the %s. It will have something for you tomorrow." % D.ANIMAL_NAMES[a.data.kind].to_lower()
				if D.ANIMAL_GOOD.has(a.data.kind) else "The %s looks happy." % a.data.kind)
		else:
			ui.toast("You already tended this %s today." % D.ANIMAL_NAMES[a.data.kind].to_lower())
		return
	if game.scarecrows.has(c):
		take_scarecrow(c)
		return
	if buildings.has(c):
		_use_building(buildings[c])
		return
	if signs.has(c):
		ui.plot_for_sale(signs[c])
		return
	if collect(c):
		audio.sfx("collect")
		return
	if item == "axe" or item == "pick":
		_swing_at_wild(c, item, facing)
		return
	if item == "rod":
		if can_fish(c):
			fishing.cast(c, facing)
		elif not harvest(c):
			_complain("Face the pond or the river to fish.")
		return
	if item == "scarecrow":
		if not harvest(c):
			place_scarecrow(c)
		return
	if item == "shovel":
		dig_up(c)
		return
	if item == "hoe" or item == "can" or item.begins_with("seed:"):
		var level: int = game.tools.can if item == "can" else game.tools.hoe
		var done := 0
		if item == "can" and terrain_at(c) == "w" and not BRIDGE.has_point(c):
			game.water = D.CAN_CAPACITY[game.tools.can]
			game.changed.emit()
			ground_fx.spawn("big_ripple", tile_to_feet(c) - Vector2(0, 8))
			audio.sfx("refill")
			ui.toast("Watering can filled.")
			return
		# the hoe pulls weeds first; then hoeing empty soil fills it back in. The tile in front decides,
		# so a wide hoe never does two things at once
		var weeding: bool = item == "hoe" and game.weeds.has(c)
		var filling: bool = item == "hoe" and not weeding and can_untill(c)
		var picked := 0
		var pulled := 0
		for t in reach(c, facing, level):
			if weeding:
				pulled += 1 if pull_weed(t) else 0
			elif filling:
				done += 1 if untill(t) else 0
			elif ready_to_harvest(t):
				picked += 1 if harvest(t) else 0
			elif item == "hoe":
				done += 1 if till(t) else 0
			elif item == "can":
				if game.water <= 0:
					break
				if water(t):
					game.water -= 1
					done += 1
			else:
				done += 1 if plant(t, item.trim_prefix("seed:")) else 0
		game.changed.emit()
		if pulled > 0:
			audio.sfx("pull")
			return
		if picked > 0:
			audio.sfx("harvest")
		if done > 0:
			audio.sfx("till" if item == "hoe" else "water" if item == "can" else "plant")
		elif picked == 0:
			_explain(c, item)
		return
	if harvest(c):
		audio.sfx("harvest")
		return


## The shovel digs up whatever is growing on tile c. A ripe crop is harvested; a seed that hasn't sprouted
## goes back in the backpack; a growing plant is thrown away. The soil stays tilled, ready to plant again.
func dig_up(c: Vector2i) -> bool:
	if not game.crops.has(c):
		_complain("There's nothing growing here to dig up.")
		return false
	if ready_to_harvest(c):
		harvest(c)
		audio.sfx("harvest")
		game.changed.emit()
		return true
	var id: String = game.crops[c].id
	var seed_left: bool = game.crop_stage(c) == 0
	game.crops.erase(c)
	_update_crop(c)
	if seed_left:
		game.add("seed:" + id)
		ui.toast("You dug the %s seed back up. It's in your backpack." % D.CROPS[id].name.to_lower())
	else:
		ui.toast("You dug up the %s plant." % D.CROPS[id].name.to_lower())
	audio.sfx("till")
	game.changed.emit()
	return true


## Tells the farmer why nothing happened.
func _explain(c: Vector2i, item: String) -> void:
	if item == "hoe":
		if terrain_at(c) == "g" and not game.owns(c):
			_complain("You don't own this land. Look for a For Sale sign.")
		elif game.soil.has(c) and game.crops.has(c):
			_complain("That crop isn't ready yet.")
	elif item == "can":
		if game.water <= 0:
			_complain("The can is empty. Fill it at the pond or the river.")
	else:
		var crop := item.trim_prefix("seed:")
		if not game.soil.has(c):
			_complain("Seeds go in tilled soil. Use the hoe first.")
		elif not game.in_season(crop):
			_complain("%s doesn't grow in %s." % [D.CROPS[crop].name, D.SEASON_NAMES[game.season()].to_lower()])


## A toast for something that didn't work, with a soft bonk.
func _complain(text: String) -> void:
	ui.toast(text)
	audio.sfx("error")


# ---------- farm upkeep: rubble on land for sale, weeds, crows and scarecrows ----------

## The plots for sale start covered in rocks, stumps and brambles (once, the first time the farm loads).
## The edge of each plot stays clear so there is always a way round.
func _make_wild() -> void:
	if game.wild_made:
		return
	game.wild_made = true
	for c: Vector2i in map_wild:
		game.wild[c] = map_wild[c]
	for p: Dictionary in D.PLOTS:
		if p.price == 0 or game.owned.has(p.id):
			continue
		var r: Rect2i = p.rect
		for y in range(r.position.y + 1, r.end.y - 1):
			for x in range(r.position.x + 1, r.end.x - 1):
				var c := Vector2i(x, y)
				if terrain_at(c) != "g" or blocked.has(c) or game.soil.has(c) or game.crops.has(c) \
						or Vector2(c - p.sign).length() < 2.0 or _hash(c, 41) % 1000 >= int(D.WILD_CHANCE * 1000):
					continue
				var k := _hash(c, 43) % 10
				game.wild[c] = "rock" if k < 3 else ("stump" if k < 5 else "bramble")


func _spawn_upkeep() -> void:
	for c: Vector2i in game.wild:
		_add_wild(c)
	for c: Vector2i in game.weeds:
		_update_weed(c)
	for c: Vector2i in game.scarecrows:
		_add_scarecrow(c)


func _add_wild(c: Vector2i) -> void:
	var s := Sprite2D.new()
	s.texture = preload("res://assets/props/wild.png")
	s.region_enabled = true
	s.region_rect = Rect2(int(D.WILD[game.wild[c]].col) * TILE, 0, TILE, TILE)
	s.centered = false
	s.offset = Vector2(-8, -16)
	s.position = tile_to_feet(c)
	world.add_child(s)
	wild_sprites[c] = s
	blocked[c] = true


## The axe or the pickaxe hits whatever is in front, and with an upgraded tool, the tiles beside it too
## (a row of 3, or a 3 x 3 square, like the hoe). Each thing takes a few hits.
func _swing_at_wild(c: Vector2i, item: String, facing := Vector2i.DOWN) -> void:
	if not game.wild.has(c):
		return  # a swing at nothing
	var w: Dictionary = D.WILD[game.wild[c]]
	if w.tool != item:
		_complain("That %s needs the %s." % [w.name, "pickaxe" if w.tool == "pick" else "axe"])
		return
	if not game.owns(c):
		_complain("You don't own this land yet. Look for its For Sale sign.")
		return
	var cleared := 0
	for t in reach(c, facing, maxi(int(game.tools.get(item, 0)), 0)):
		cleared += 1 if hit_wild(t, item) == 2 else 0
	audio.sfx("crack" if item == "pick" else "chop")
	if cleared > 0:
		audio.sfx("cleared", -2.0)


## One hit on rubble at t with the axe or the pickaxe: 0 nothing there for this tool, 1 a hit, 2 cleared it.
## Used by the farmer and by workers clearing land.
func hit_wild(t: Vector2i, item: String) -> int:
	if not game.wild.has(t) or D.WILD[game.wild[t]].tool != item or not game.owns(t):
		return 0
	wild_hits[t] = int(wild_hits.get(t, 0)) + 1
	var s: Sprite2D = wild_sprites[t]
	var x := tile_to_feet(t).x
	var tw := create_tween()
	tw.tween_property(s, "position:x", x + 1.0, 0.04)
	tw.tween_property(s, "position:x", x - 1.0, 0.05)
	tw.tween_property(s, "position:x", x, 0.04)
	ground_fx.spawn("dust", tile_to_feet(t) - Vector2(0, 3))
	if wild_hits[t] >= int(D.WILD[game.wild[t]].hits):
		clear_wild(t)
		return 2
	return 1


func clear_wild(c: Vector2i) -> void:
	if not game.wild.has(c):
		return
	game.wild.erase(c)
	wild_hits.erase(c)
	blocked.erase(c)
	if wild_sprites.has(c):
		wild_sprites[c].queue_free()
		wild_sprites.erase(c)
	ground_fx.spawn("dust", tile_to_feet(c) - Vector2(0, 5))
	ground_fx.spawn("sparkle", tile_to_feet(c) - Vector2(0, 8))
	game.changed.emit()


func _update_weed(c: Vector2i) -> void:
	if not game.weeds.has(c):
		if weed_sprites.has(c):
			weed_sprites[c].queue_free()
			weed_sprites.erase(c)
		return
	if not weed_sprites.has(c):
		var s := Sprite2D.new()
		s.texture = preload("res://assets/sprites/weeds.png")
		s.region_enabled = true
		s.centered = false
		s.offset = Vector2(-8, -16)
		s.position = tile_to_feet(c)  # just in front of the crop on the same tile
		if not prop_materials.has("crop"):
			prop_materials["crop"] = _sway_material(0.6, 0.2, 0.0, Vector2(TILE, TILE))
		s.material = prop_materials["crop"]
		world.add_child(s)
		weed_sprites[c] = s
	weed_sprites[c].region_rect = Rect2(int(game.weeds[c]) * TILE, 0, TILE, TILE)


func pull_weed(c: Vector2i) -> bool:
	if not game.weeds.has(c):
		return false
	game.weeds.erase(c)
	_update_weed(c)
	ground_fx.spawn("dust", tile_to_feet(c) - Vector2(0, 3))
	return true


## Whether a crop on tile c is inside a scarecrow's square.
func guarded(c: Vector2i) -> bool:
	for s: Vector2i in game.scarecrows:
		if absi(s.x - c.x) <= D.SCARECROW_RANGE and absi(s.y - c.y) <= D.SCARECROW_RANGE:
			return true
	return false


func can_place_scarecrow(c: Vector2i) -> bool:
	return in_map(c) and game.owns(c) and terrain_at(c) == "g" and not blocked.has(c) and not occupied.has(c) \
		and not game.products.has(c)


func place_scarecrow(c: Vector2i) -> void:
	if game.count("scarecrow") <= 0:
		return
	if not can_place_scarecrow(c):
		_complain("A scarecrow needs an empty patch of grass on your land.")
		return
	if decor.has(c):
		decor[c].queue_free()
		decor.erase(c)
	game.add("scarecrow", -1)
	game.scarecrows.append(c)
	_add_scarecrow(c)
	audio.sfx("plant")
	ground_fx.spawn("dust", tile_to_feet(c) - Vector2(0, 3))
	ui.toast("The scarecrow keeps crows off the crops %d tiles around it." % D.SCARECROW_RANGE)
	game.changed.emit()


func take_scarecrow(c: Vector2i) -> void:
	game.scarecrows.erase(c)
	blocked.erase(c)
	if scarecrow_sprites.has(c):
		scarecrow_sprites[c].queue_free()
		scarecrow_sprites.erase(c)
	game.add("scarecrow")
	audio.sfx("collect")
	ui.toast("You picked up the scarecrow. Put it down somewhere else.")
	game.changed.emit()


func _add_scarecrow(c: Vector2i) -> void:
	var s := _bottom_sprite(preload("res://assets/props/scarecrow.png"))
	s.position = tile_to_feet(c)
	if not prop_materials.has("scarecrow"):
		prop_materials["scarecrow"] = _sway_material(0.35, 0.55, 1.0)
	s.material = prop_materials["scarecrow"]
	world.add_child(s)
	scarecrow_sprites[c] = s
	blocked[c] = true


## Now and then in the daytime a crow comes for an unguarded crop.
func _crow_tick(delta: float) -> void:
	crow_timer -= delta
	if crow_timer > 0.0:
		return
	crow_timer = randf_range(D.CROW_EVERY[0], D.CROW_EVERY[1])
	if game.minutes < 7 * 60 or game.minutes > 19 * 60 or weather.cur.rain > 0.3:
		return
	if crows.size() >= clampi(1 + game.crops.size() / 30, 1, 3):
		return
	var spots: Array[Vector2i] = []
	for c: Vector2i in game.crops:
		if game.owns(c) and game.crop_stage(c) >= 1 and not guarded(c) and not crows.any(func(k): return k.target == c):
			spots.append(c)
	if spots.size() < 3:
		return  # a tiny garden isn't worth a crow's trip
	spawn_crow(spots.pick_random())


var twinkle_timer := 0.0


## Every so often a ripe crop near the farmer gives a little sparkle, so ready ones are easy to spot.
func _twinkle_ripe(delta: float) -> void:
	twinkle_timer -= delta
	if twinkle_timer > 0.0:
		return
	twinkle_timer = 0.35
	var near: Array[Vector2i] = []
	for c: Vector2i in game.crops:
		if absi(c.x - player.tile.x) <= 16 and absi(c.y - player.tile.y) <= 10 and ready_to_harvest(c):
			near.append(c)
	if not near.is_empty():
		ground_fx.spawn("sparkle", tile_to_feet(near.pick_random()) - Vector2(randf_range(-4, 4), randf_range(9, 14)))


func spawn_crow(c: Vector2i) -> Node2D:
	var crow: Node2D = preload("res://scripts/crow.gd").new()
	crow.farm = self
	crow.target = c
	world.add_child(crow)
	crows.append(crow)
	return crow


## The farmer, or a worker on weed-and-guard duty, close enough to scare a crow at this spot.
func scares_crow(at: Vector2) -> bool:
	if player.position.distance_to(at) <= D.CROW_SCARE * TILE:
		return true
	for w: Node2D in worker_nodes.values():
		if "weed" in w.jobs() and w.position.distance_to(at) <= D.CROW_SCARE * TILE:
			return true
	return false


func crow_landed(crow: Node2D) -> void:
	audio.sfx_at("caw", crow)
	if crow_warned != game.day:
		crow_warned = game.day
		ui.toast("A crow landed on your crops! Walk over to chase it off.")


func crow_ate(crow: Node2D) -> void:
	var c: Vector2i = crow.target
	if not game.crops.has(c):
		return
	var name: String = D.CROPS[game.crops[c].id].name.to_lower()
	game.crops.erase(c)
	_update_crop(c)
	ui.toast("A crow ate one of your %s plants. A scarecrow from Mira keeps them away." % name)
	game.changed.emit()


func crow_gone(crow: Node2D) -> void:
	crows.erase(crow)


## Fishing: facing open water (the pond or the river, not the bridge).
func can_fish(c: Vector2i) -> bool:
	return terrain_at(c) == "w" and not BRIDGE.has_point(c)


func _use_building(letter: String) -> void:
	var use: String = BUILDINGS[letter].use
	if use == "home":
		ui.ask_sleep()
	elif use == "market":
		ui.open_market()
	elif use == "board":
		ui.open_orders()
	elif npcs.has(use) and npcs[use].visible:
		ui.talk(use)
	elif use == "tobias":
		ui.toast("The inn is boarded up. The mayor wants to reopen it.")
	elif use == "juniper":
		ui.talk("juniper")
	elif use == "vacant":
		ui.toast("Nobody lives here yet. In a shared village, a friend's farm would go here.")


func buy_plot(id: String) -> bool:
	for p: Dictionary in D.PLOTS:
		if p.id == id and not game.owned.has(id) and game.buy(p.price):
			game.owned[id] = true
			blocked.erase(p.sign)
			signs.erase(p.sign)
			sign_sprites[id].queue_free()
			sign_sprites.erase(id)
			ground_fx.spawn("sparkle", tile_to_feet(p.sign) - Vector2(0, 8))
			game.changed.emit()
			return true
	return false


## Puts a bought animal in the pasture, or on other land the farmer owns if the pasture is full.
func buy_animal(kind: String) -> bool:
	if not game.buy(D.ANIMAL_PRICES[kind]):
		return false
	var spots: Array[Vector2i] = []
	for id in ["pasture"] + game.owned.keys():
		for p: Dictionary in D.PLOTS:
			if p.id == id:
				var r: Rect2i = p.rect
				for y in range(r.position.y, r.end.y):
					for x in range(r.position.x, r.end.x):
						var t := Vector2i(x, y)
						if is_free(t) and not game.soil.has(t) and terrain_at(t) == "g":
							spots.append(t)
		if spots.size() > 0:
			break
	if spots.is_empty():
		game.gold += D.ANIMAL_PRICES[kind]
		ui.toast("There's no room for it. Clear some space on your land.")
		return false
	var data := {"kind": kind, "home": spots[randi() % spots.size()], "owned": true, "tended": false, "last": game.day}
	game.animals.append(data)
	_add_animal(data)
	game.changed.emit()
	return true


# ---------- milestones change the village ----------

func complete_milestone() -> void:
	audio.sfx("milestone")
	_apply_milestones(true)
	game.save()


func _apply_milestones(celebrate: bool) -> void:
	building_sprites["X"].texture = load("res://assets/buildings/market_stall%s.png" % ("" if game.done("market") else "_broken"))
	var fixed: bool = game.done("bridge")
	bridge_sprite.texture = load("res://assets/buildings/bridge%s.png" % ("" if fixed else "_broken"))
	for y in range(BRIDGE.position.y, BRIDGE.end.y):
		for x in range(BRIDGE.position.x, BRIDGE.end.x):
			if fixed:
				blocked.erase(Vector2i(x, y))
			else:
				blocked[Vector2i(x, y)] = true
	building_sprites["I"].texture = load("res://assets/buildings/inn%s.png" % ("" if game.done("inn") else "_boarded"))
	npcs["tobias"].set_present(game.done("inn"))
	if game.done("festival") and not festival:
		festival = Node2D.new()
		festival.name = "Festival"
		world.add_child(festival)
		for spot: Vector2 in [Vector2(31 * TILE, 23 * TILE + 4), Vector2(45 * TILE, 23 * TILE + 4),
				Vector2(32 * TILE, 27 * TILE + 2), Vector2(44 * TILE, 27 * TILE + 2)]:
			var b := Sprite2D.new()
			b.texture = load("res://assets/props/bunting.png")
			b.centered = false
			b.position = spot
			b.z_index = 2
			festival.add_child(b)
	if celebrate:
		var at := tile_to_feet(player.tile)
		for i in 24:
			sky_fx.spawn("sparkle", at + Vector2(randf_range(-80, 80), randf_range(-60, 10)))


# ---------- workers ----------

func _spawn_worker(w: Dictionary) -> void:
	var node := preload("res://scripts/worker.gd").new()
	node.farm = self
	node.data = w
	world.add_child(node)
	node.place(nearest_free(home_door))
	worker_nodes[w.name] = node


func _remove_worker(name: String) -> void:
	if worker_nodes.has(name):
		var node: Node2D = worker_nodes[name]
		release(node.tile, node)
		release(node.from_tile, node)
		node.queue_free()
		worker_nodes.erase(name)


func hire_worker() -> Dictionary:
	var w: Dictionary = game.hire()
	if not w.is_empty() and game.minutes >= D.WORK_START and game.minutes < D.WORK_END:
		_spawn_worker(w)
	return w


func fire_worker(name: String) -> void:
	_remove_worker(name)
	game.workers = game.workers.filter(func(w): return w.name != name)
	game.changed.emit()


## Called by a worker who finished their day at the farmhouse door.
func worker_went_home(name: String) -> void:
	_remove_worker(name)

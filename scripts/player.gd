extends Node2D
## The farmer moves tile by tile in four directions.
## farmer.png has 7 columns (idle, then a 6-pose "soft step" cycle: reach, settle, pass, for each foot)
## and 3 rows (down, up, side facing right); each frame is 16 x 22 with the feet on row 20.
## With something in hand the farmer is drawn from farmer_carry.png (same columns, 40 x 40 frames with the
## farmer at 12, 10), and using it plays a row of farmer_use.png. Both are made by tools/held.js.

const D := preload("res://scripts/data.gd")
const WALK_STEP := 0.2  # seconds per tile
const RUN_STEP := 0.12
const TURN_DELAY := 0.08  # a quick tap only turns to face that way; hold to walk
const ROW := {"down": 0, "up": 1, "side": 2}
const COLUMNS := 7
const PIXELS_PER_POSE := 16.0 / 3.0  # 6 poses per 2 tiles: one stride per tile
const CARRY_ROW := {"hoe": 0, "can": 3, "seed": 6, "axe": 7, "pick": 10, "rod": 13, "shovel": 16}  # + tier for tools; then + down/up/side
const CARRY_ROWS := 51
## farmer_use.png: hoe x3, can x3, seeds for each crop (7), then the axe, the pickaxe and the rod x3 each, then the shovel
const USE_ROW := {"axe": 13, "pick": 16, "rod": 19, "shovel": 22}
const USE_ROWS := 69
const USE_COLUMNS := 4
## each use animation: seconds per frame (side, then toward/away), and the frame where it takes effect
const USE := {
	"hoe": {"side": [0.18, 0.08, 0.12, 0.2], "front": [0.18, 0.12, 0.2], "hit_side": 2, "hit_front": 1},
	"can": {"side": [0.13, 0.13, 0.13, 0.13, 0.13, 0.13], "front": [0.13, 0.13, 0.13, 0.13, 0.13, 0.13], "hit_side": 1, "hit_front": 1},
	"seed": {"side": [0.15, 0.12, 0.26], "front": [0.15, 0.12, 0.26], "hit_side": 1, "hit_front": 1},
	"axe": {"side": [0.18, 0.08, 0.12, 0.2], "front": [0.18, 0.12, 0.2], "hit_side": 2, "hit_front": 1},
	"pick": {"side": [0.18, 0.08, 0.12, 0.2], "front": [0.18, 0.12, 0.2], "hit_side": 2, "hit_front": 1},
	"shovel": {"side": [0.18, 0.08, 0.12, 0.2], "front": [0.18, 0.12, 0.2], "hit_side": 2, "hit_front": 1},
	"rod": {"side": [0.25, 0.1, 0.14, 0.05], "front": [0.25, 0.14, 0.05], "hit_side": 3, "hit_front": 2},
}
const DIRS := {
	"move_up": Vector2i.UP, "move_down": Vector2i.DOWN,
	"move_left": Vector2i.LEFT, "move_right": Vector2i.RIGHT,
}

var farm: Node  # main.gd: answers is_free() and keeps track of who stands where
var tile := Vector2i.ZERO
var from_tile := Vector2i.ZERO
var facing := Vector2i.DOWN
var moving := false
var progress := 0.0
var step_time := WALK_STEP
var turn_timer := 0.0
var walked := 0.0  # distance walked since the farmer last stood still; picks the pose
var held: Array[String] = []  # most recently pressed direction first
var sprite: Sprite2D
var camera: Camera2D
var plain_tex: Texture2D = preload("res://assets/sprites/farmer.png")
var carry_tex: Texture2D = preload("res://assets/sprites/farmer_carry.png")
var use_tex: Texture2D = preload("res://assets/sprites/farmer_use.png")
var acting := {}  # the use animation playing: row, times, step, t, hit, item, target, facing


func _init() -> void:
	name = "Farmer"
	process_priority = -10  # move before the camera updates, so the camera never lags a frame behind
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/sprites/farmer.png")
	sprite.hframes = COLUMNS
	sprite.vframes = 3
	sprite.centered = false
	sprite.offset = Vector2(-8, -21)
	add_child(sprite)
	camera = Camera2D.new()
	camera.position = Vector2(0, -8)
	add_child(camera)


func place(at: Vector2i) -> void:
	tile = at
	from_tile = at
	position = farm.tile_to_feet(at)
	farm.occupy(at, self)


func set_camera_limits(rect: Rect2i) -> void:
	camera.limit_left = rect.position.x
	camera.limit_top = rect.position.y
	camera.limit_right = rect.end.x
	camera.limit_bottom = rect.end.y


func _process(delta: float) -> void:
	var busy: bool = farm.sleeping or (farm.ui != null and farm.ui.is_busy())
	if busy:
		held.clear()
	else:
		_read_keys()
	var want := _wanted_direction()
	var fished := false
	if acting.is_empty() and farm.fishing and farm.fishing.active():
		# fishing: the action key plays the catch; walking reels the line in
		fished = true
		if not busy and Input.is_action_just_pressed("interact"):
			farm.fishing.press()
		elif not busy and want != Vector2i.ZERO:
			farm.fishing.stop()
		want = Vector2i.ZERO
	if not acting.is_empty():
		_act(delta)
		want = Vector2i.ZERO
	elif not busy and not moving and not fished and Input.is_action_just_pressed("interact"):
		_use()
	if moving:
		walked += 16.0 * delta / step_time
		progress += delta / step_time
		if progress >= 1.0:
			_arrive()
			# keep walking without a pause if a direction is still held
			if want != Vector2i.ZERO and _try_step(want):
				progress = minf(progress - 1.0, 0.99)
			else:
				progress = 0.0
	elif want != Vector2i.ZERO:
		if want != facing:
			facing = want
			turn_timer = TURN_DELAY
		else:
			turn_timer -= delta
			if turn_timer <= 0.0:
				_try_step(want)
	else:
		turn_timer = 0.0
	# not rounded: the camera rides on the farmer, and the screen is drawn 3x larger than the game's
	# pixels, so the view can glide in 1/3-pixel steps instead of jumping a whole pixel at a time
	position = farm.tile_to_feet(from_tile).lerp(farm.tile_to_feet(tile), progress if moving else 1.0)
	_animate()


## Use whatever is in hand on the tile in front. Tools play their animation and take effect on the hit;
## talking, tending, harvesting and the like happen right away, with a little lean towards the tile.
func _use() -> void:
	var item: String = farm.ui.selected_item()
	var target := tile + facing
	var kind := "seed" if item.begins_with("seed:") else item
	if USE.has(kind) and farm.tool_action(target, item):
		var side := facing.x != 0
		acting = {"row": _item_row(item, true) * 3 + _dir_index(), "times": USE[kind]["side" if side else "front"],
			"step": 0, "t": 0.0, "hit": USE[kind]["hit_side" if side else "hit_front"], "item": item,
			"target": target, "facing": facing}
		return
	farm.use(target, facing, item)
	var tw := create_tween()
	tw.tween_property(sprite, "position", Vector2(facing) * 1.5, 0.06)
	tw.tween_property(sprite, "position", Vector2.ZERO, 0.1)


func _act(delta: float) -> void:
	acting.t += delta
	while not acting.is_empty() and acting.t >= acting.times[acting.step]:
		acting.t -= acting.times[acting.step]
		acting.step += 1
		if acting.step == acting.hit:
			farm.use(acting.target, acting.facing, acting.item)
		if acting.step >= acting.times.size():
			acting = {}


func _dir_index() -> int:
	return 2 if facing.x != 0 else (0 if facing.y > 0 else 1)


## Which block of rows an item uses: in farmer_use.png seeds have a block per crop, in farmer_carry.png one.
func _item_row(item: String, for_use: bool) -> int:
	if item == "hoe" or item == "can":
		return CARRY_ROW[item] + int(farm.game.tools[item])
	if USE_ROW.has(item):
		return (USE_ROW[item] if for_use else CARRY_ROW[item]) + maxi(int(farm.game.tools[item]), 0)
	if item.begins_with("seed:"):
		return 6 + (int(D.CROPS[item.trim_prefix("seed:")].row) if for_use else 0)
	return -1


func _read_keys() -> void:
	for action: String in DIRS:
		if Input.is_action_just_pressed(action):
			held.erase(action)
			held.push_front(action)
		elif not Input.is_action_pressed(action):
			held.erase(action)


func _wanted_direction() -> Vector2i:
	return DIRS[held[0]] if held.size() > 0 else Vector2i.ZERO


func _try_step(dir: Vector2i) -> bool:
	facing = dir
	step_time = RUN_STEP if Input.is_action_pressed("run") else WALK_STEP
	var target := tile + dir
	if not farm.is_free(target):
		return false
	farm.occupy(target, self)
	from_tile = tile
	tile = target
	moving = true
	return true


func _arrive() -> void:
	farm.release(from_tile, self)
	from_tile = tile
	moving = false
	farm.stepped_on(tile, step_time < WALK_STEP)


func _animate() -> void:
	sprite.flip_h = facing.x < 0
	if not acting.is_empty():
		_show(use_tex, USE_COLUMNS, USE_ROWS, Vector2(-20, -31))
		# the can's three pouring frames repeat
		var col: int = acting.step % 3 if acting.item == "can" else mini(acting.step, USE_COLUMNS - 1)
		sprite.frame = acting.row * USE_COLUMNS + col
		return
	if farm.fishing and farm.fishing.active():
		# holding the rod out over the water: the cast's last frame
		_show(use_tex, USE_COLUMNS, USE_ROWS, Vector2(-20, -31))
		sprite.frame = ((USE_ROW.rod + maxi(int(farm.game.tools.rod), 0)) * 3 + _dir_index()) * USE_COLUMNS + (3 if facing.x != 0 else 2)
		return
	var item: String = farm.ui.selected_item() if farm.ui else ""
	var block := _item_row(item, false) if farm.game else -1
	if block >= 0:
		_show(carry_tex, COLUMNS, CARRY_ROWS, Vector2(-20, -31))
	else:
		_show(plain_tex, COLUMNS, 3, Vector2(-8, -21))
	var row := "side" if facing.x != 0 else ("down" if facing.y > 0 else "up")
	var col := 0
	if moving:
		col = 1 + int(walked / PIXELS_PER_POSE) % (COLUMNS - 1)
	else:
		walked = 0.0  # start the next walk on a fresh step
	sprite.frame = (maxi(block, 0) * 3 + ROW[row]) * COLUMNS + col


func _show(tex: Texture2D, h: int, v: int, off: Vector2) -> void:
	if sprite.texture != tex:
		sprite.texture = tex
		sprite.hframes = h
		sprite.vframes = v
		sprite.offset = off

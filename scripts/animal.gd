extends Node2D
## A farm animal that steps tile by tile near where it was placed. The sprites face left.
## Walkers have a sheet of 5 frames (standing, then a 4-pose walk with a head nod); the pose follows
## the distance walked so the feet keep pace. Swimmers (ducks) stay on the water, bob gently and leave a wake.

const ROAM := 3  # how many tiles it may wander from home

var farm: Node
var data: Dictionary  # this animal's entry in game.animals (kind, home, whether the farmer owns it, tended today)
var step_time := 0.6
var home := Vector2i.ZERO
var tile := Vector2i.ZERO
var from_tile := Vector2i.ZERO
var moving := false
var progress := 0.0
var wait := 0.0
var sprite: Sprite2D
var swims := false
var wake_timer := 0.0
var t := 0.0
var frames := 1
var pixels_per_pose := 4.0
var walked := 0.0


func setup(texture: Texture2D, seconds_per_tile: float, swimmer := false, ppp := 0.0) -> void:
	step_time = seconds_per_tile
	swims = swimmer
	frames = 5 if ppp > 0.0 else 1
	pixels_per_pose = ppp
	sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.hframes = frames
	sprite.centered = false
	var frame_w := texture.get_width() / frames
	sprite.offset = Vector2(-floorf(frame_w / 2.0), -texture.get_height() + (3 if swims else 0))
	add_child(sprite)


func place(at: Vector2i) -> void:
	home = at
	tile = at
	from_tile = at
	position = farm.tile_to_feet(at)
	farm.occupy(at, self)
	wait = randf_range(0.5, 4.0)


func _process(delta: float) -> void:
	t += delta
	if moving:
		progress += delta / step_time
		walked += 16.0 * delta / step_time
		if progress >= 1.0:
			farm.release(from_tile, self)
			from_tile = tile
			moving = false
			progress = 0.0
			wait = randf_range(0.4, 3.5) if randf() < 0.6 else 0.0
			if wait <= 0.0:
				_pick_step()  # keep walking without flashing the standing frame
			if not moving:
				walked = 0.0
	else:
		wait -= delta
		if wait <= 0.0:
			_pick_step()
	position = farm.tile_to_feet(from_tile).lerp(farm.tile_to_feet(tile), progress if moving else 1.0).round()
	if swims:
		sprite.position.y = roundf(sin(t * 2.2) * 0.6)
		wake_timer -= delta
		if moving and wake_timer <= 0.0:
			wake_timer = 0.35
			farm.ground_fx.spawn("wake", position + Vector2(0, -3))
	elif frames > 1:
		sprite.frame = 1 + int(walked / pixels_per_pose) % (frames - 1) if moving else 0


## Little hearts float up when the animal is tended.
func hearts() -> void:
	for i in 3:
		var h := Node2D.new()
		h.set_script(preload("res://scripts/heart.gd"))
		h.position = Vector2(randf_range(-5, 5), -sprite.texture.get_height() + 2.0)
		h.z_index = 5
		add_child(h)
		var tw := h.create_tween()
		tw.tween_interval(i * 0.15)
		tw.tween_property(h, "position:y", h.position.y - 12.0, 0.7)
		tw.parallel().tween_property(h, "modulate:a", 0.0, 0.7).set_delay(0.3)
		tw.tween_callback(h.queue_free)


func _pick_step() -> void:
	var dirs: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	dirs.shuffle()
	for d in dirs:
		var target := tile + d
		if absi(target.x - home.x) > ROAM or absi(target.y - home.y) > ROAM:
			continue
		if farm.is_free_water(target) if swims else farm.is_free(target):
			farm.occupy(target, self)
			from_tile = tile
			tile = target
			moving = true
			if d.x != 0:
				sprite.flip_h = d.x > 0
			return
	wait = randf_range(1.0, 3.0)

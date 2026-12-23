extends Sprite2D
## A butterfly that flutters between nearby flowers and rests on them for a moment.

var home := Vector2.ZERO
var target := Vector2.ZERO
var fpos := Vector2.ZERO
var resting := 0.0
var t := 0.0


func setup(colour_row: int, at: Vector2) -> void:
	texture = preload("res://assets/fx/fx.png")
	region_enabled = true
	region_rect = Rect2(0, colour_row * 8, 16, 8)
	add_to_group("fair_weather")
	home = at
	fpos = at
	position = at
	t = randf() * 10.0
	_new_target()


func _new_target() -> void:
	target = home + Vector2(randf_range(-40, 40), randf_range(-28, 28))


func _process(delta: float) -> void:
	t += delta
	var row := region_rect.position.y
	if resting > 0.0:
		resting -= delta
		# wings slowly open and close while resting
		region_rect = Rect2(0 if int(t * 1.5) % 2 == 0 else 16, row, 16, 8)
		if resting <= 0.0:
			_new_target()
		return
	var to := target - fpos
	if to.length() < 2.0:
		resting = randf_range(1.0, 3.5) if randf() < 0.5 else 0.0
		_new_target()
		return
	fpos += to.normalized() * 18.0 * delta
	region_rect = Rect2(0 if int(t * 10.0) % 2 == 0 else 16, row, 16, 8)
	flip_h = to.x < 0.0
	position = (fpos + Vector2(0, sin(t * 7.0) * 2.5 + sin(t * 2.3) * 2.0)).round()

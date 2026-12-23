extends Sprite2D
## A bee that loops lazily around one spot. It hides when the weather turns bad.

var origin := Vector2.ZERO
var t := 0.0


func _init() -> void:
	texture = load("res://assets/props/bee.png")
	add_to_group("fair_weather")


func _ready() -> void:
	origin = position
	t = randf() * TAU


func _process(delta: float) -> void:
	t += delta
	var target := origin + Vector2(cos(t * 0.9) * 22.0, sin(t * 1.7) * 9.0 + sin(t * 9.0) * 1.5)
	flip_h = target.x > position.x
	position = target.round()

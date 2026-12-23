extends Node2D
## A crow flies in from off screen, lands on a crop and pecks at it. If the farmer (or a worker on
## weed-and-guard duty) comes close, it caws and flies off; if nobody does, it eats the crop.
## crow.png: 4 frames of 16 x 16: standing, pecking, wings up, wings down. It faces right.

const D := preload("res://scripts/data.gd")
const FLY_TIME := 2.4

var farm: Node
var target := Vector2i.ZERO
var state := "in"  # in, peck, out
var t := 0.0
var anim := 0.0
var from := Vector2.ZERO
var to := Vector2.ZERO
var sprite: Sprite2D


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.texture = preload("res://assets/sprites/crow.png")
	sprite.hframes = 4
	sprite.centered = false
	sprite.offset = Vector2(-8, -15)
	add_child(sprite)
	to = farm.tile_to_feet(target) + Vector2(randf_range(-2.0, 2.0), 0.5)
	var side := -1.0 if randf() < 0.5 else 1.0
	from = to + Vector2(side * randf_range(180.0, 240.0), -randf_range(130.0, 170.0))
	sprite.flip_h = side > 0.0  # coming from the right, so facing left
	position = from
	z_index = 5


func _process(delta: float) -> void:
	if farm.game.paused or farm.sleeping:
		return
	t += delta
	anim += delta
	match state:
		"in":
			var k := minf(t / FLY_TIME, 1.0)
			var e := 1.0 - (1.0 - k) * (1.0 - k)  # slows down to land
			position = from.lerp(to, e) + Vector2(0, -sin(k * PI) * 18.0)
			sprite.frame = 2 + int(anim * 9.0) % 2 if k < 0.92 else 0
			if k >= 1.0:
				state = "peck"
				t = 0.0
				z_index = 0
				farm.crow_landed(self)
		"peck":
			sprite.frame = 1 if fmod(anim, 1.1) < 0.28 else 0
			if not farm.game.crops.has(target):
				fly_off(false)  # harvested or gone
			elif farm.scares_crow(position):
				fly_off(true)
			elif t >= D.CROW_EAT:
				farm.crow_ate(self)
				fly_off(false)
		"out":
			var k := minf(t / FLY_TIME, 1.0)
			position = from.lerp(to, k * k)
			sprite.frame = 2 + int(anim * 11.0) % 2
			modulate.a = 1.0 - maxf(0.0, k - 0.7) / 0.3
			if k >= 1.0:
				farm.crow_gone(self)
				queue_free()


func fly_off(scared: bool) -> void:
	state = "out"
	t = 0.0
	from = position
	var side := -1.0 if randf() < 0.5 else 1.0
	to = position + Vector2(side * randf_range(200.0, 260.0), -randf_range(150.0, 200.0))
	sprite.flip_h = side < 0.0
	z_index = 5
	if scared:
		farm.audio.sfx_at("caw", self, 2.0)
		farm.ground_fx.spawn("dust", position - Vector2(0, 2))

extends Node2D
## Small pixel effects drawn from assets/fx/fx.png (16 x 8 cells, one effect per row).
## There are two of these: one on the ground under everyone (splashes, ripples, dust) and one in the
## air above everything (blowing leaves).

const CELL := Vector2(16, 8)
# name -> [row, frames, frames per second, loops]
const KINDS := {
	"splash": [0, 4, 18.0, false],
	"ripple": [1, 4, 9.0, false],
	"big_ripple": [2, 6, 6.0, false],
	"dust": [3, 4, 12.0, false],
	"sparkle": [4, 4, 9.0, false],
	"leaf": [5, 4, 9.0, true],
	"autumn_leaf": [6, 4, 9.0, true],
	"wake": [11, 3, 6.0, false],
}

var texture: Texture2D = preload("res://assets/fx/fx.png")
var parts: Array[Dictionary] = []


## life < 0 means "play the frames once"; wobble makes it bob up and down (for leaves)
func spawn(kind: String, pos: Vector2, vel := Vector2.ZERO, life := -1.0, wobble := 0.0) -> void:
	var k: Array = KINDS[kind]
	if life < 0.0:
		life = k[1] / k[2]
	parts.append({"k": k, "pos": pos, "vel": vel, "age": randf() * 0.2 if k[3] else 0.0,
		"life": life, "wob": wobble, "seed": randf() * TAU})


func _process(delta: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var p := parts[i]
		p.age += delta
		if p.age >= p.life:
			parts.remove_at(i)
		else:
			p.pos += p.vel * delta
		i -= 1
	queue_redraw()


func _draw() -> void:
	for p in parts:
		var k: Array = p.k
		var frame := int(p.age * k[2])
		frame = frame % int(k[1]) if k[3] else mini(frame, k[1] - 1)
		var at: Vector2 = p.pos
		if p.wob > 0.0:
			at.y += sin(p.age * 5.0 + p.seed) * p.wob
		draw_texture_rect_region(texture, Rect2((at - CELL / 2.0).round(), CELL),
			Rect2(frame * CELL.x, k[0] * CELL.y, CELL.x, CELL.y))

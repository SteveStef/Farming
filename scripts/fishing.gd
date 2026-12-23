extends Node2D
## Fishing with the rod. Cast at the pond or the river, wait for the bobber to dip, press the action key
## to hook the fish, then press again while the sweeping marker is inside the green zone to land it.
## Harder fish sweep faster and have a smaller zone. Which fish bite depends on the water (pond or
## river), the season and the hour; the table is D.FISH. Moving away reels the line in.

const D := preload("res://scripts/data.gd")
const BAR := Vector2(44, 6)
const INK := Color("2b1d1e")

var farm: Node
var state := ""  # "" (not fishing), wait, bite, reel
var t := 0.0
var wait := 0.0
var spot := Vector2i.ZERO
var facing := Vector2i.DOWN
var fish := ""
var marker := 0.0  # 0 to 1 along the bar
var sweep := 1.0
var zone := Vector2(0.4, 0.6)  # where the catch zone starts and ends on the bar
var bobber: Sprite2D
var mark: Label  # the "!" when a fish bites


func _ready() -> void:
	bobber = Sprite2D.new()
	bobber.texture = preload("res://assets/sprites/bobber.png")
	bobber.visible = false
	add_child(bobber)
	mark = Label.new()
	mark.text = "!"
	mark.add_theme_font_size_override("font_size", 12)
	mark.add_theme_color_override("font_color", Color("ffd648"))
	mark.add_theme_color_override("font_outline_color", INK)
	mark.add_theme_constant_override("outline_size", 3)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.size = Vector2(16, 14)
	mark.visible = false
	add_child(mark)


func active() -> bool:
	return state != ""


## The rod's cast reached the water in front of the farmer (tile c). The bobber lands a tile further out
## if that is water too.
func cast(c: Vector2i, dir: Vector2i) -> void:
	facing = dir
	spot = c + dir if farm.can_fish(c + dir) else c
	fish = pick_fish(spot)
	state = "wait"
	t = 0.0
	wait = randf_range(D.BITE_WAIT[0], D.BITE_WAIT[1]) * D.ROD_WAIT[_level()]
	bobber.visible = true
	bobber.position = _bobber_home()
	farm.audio.sfx("cast")
	farm.ground_fx.spawn("ripple", _bobber_home() + Vector2(0, 3))


## Which fish is on the line, from the ones that live in this water at this season and hour.
func pick_fish(c: Vector2i) -> String:
	var where := "river" if c.y >= D.RIVER_FROM_Y else "pond"
	var hour: float = farm.game.minutes / 60.0
	var raining: bool = farm.weather != null and farm.weather.cur.rain > 0.3
	var pool := {}
	var total := 0.0
	for id: String in D.FISH:
		var f: Dictionary = D.FISH[id]
		if (f.where == "any" or f.where == where) and farm.game.season() in f.seasons \
				and hour >= f.hours[0] and hour < f.hours[1]:
			var w: float = f.weight * (2.0 if raining and id in ["catfish", "trout"] else 1.0) \
				* (D.ROD_RARE[_level()] if f.price >= 60 else 1.0)
			pool[id] = w
			total += w
	var roll := randf() * total
	for id: String in pool:
		roll -= pool[id]
		if roll <= 0.0:
			return id
	return "minnow"


## The action key while fishing.
func press() -> void:
	match state:
		"wait":
			_end("Too soon! Wait for the bobber to dip.")
		"bite":
			state = "reel"
			t = 0.0
			marker = 0.0
			sweep = 1.0
			var size: float = D.FISH[fish].zone + D.ROD_ZONE[_level()]
			var at := randf_range(0.3, 0.95 - size)
			zone = Vector2(at, at + size)
			mark.visible = false
			farm.audio.sfx("click", 2.0)
		"reel":
			if marker >= zone.x and marker <= zone.y:
				_catch()
			else:
				_end("It slipped off the hook.")


## Reel in without catching anything (walking away, a menu, bedtime).
func stop() -> void:
	state = ""
	bobber.visible = false
	mark.visible = false
	queue_redraw()


func _process(delta: float) -> void:
	if state == "" or farm.game.paused or farm.sleeping:
		return
	t += delta
	match state:
		"wait":
			bobber.position = _bobber_home() + Vector2(0, roundf(sin(t * 3.0) * 0.6))
			if t >= wait:
				state = "bite"
				t = 0.0
				farm.audio.sfx("bite")
				farm.ground_fx.spawn("splash", _bobber_home() + Vector2(0, 2))
				mark.visible = true
		"bite":
			bobber.position = _bobber_home() + Vector2(0, 2.0 + roundf(sin(t * 30.0)))
			mark.position = farm.player.position + Vector2(-8, -44 + roundf(sin(t * 12.0)))
			if t >= D.BITE_WINDOW:
				_end("The fish got away. Press as soon as the bobber dips.")
		"reel":
			bobber.position = _bobber_home() + Vector2(roundf(sin(t * 17.0)), 1.0)
			marker += sweep * float(D.FISH[fish].speed) * delta
			if marker >= 1.0:
				marker = 2.0 - marker
				sweep = -1.0
			elif marker <= 0.0:
				marker = -marker
				sweep = 1.0
			if t >= D.REEL_TIME:
				_end("It got away.")
	queue_redraw()


func _catch() -> void:
	var g = farm.game
	var first: bool = not g.fish_caught.has(fish)
	g.fish_caught[fish] = int(g.fish_caught.get(fish, 0)) + 1
	g.add(fish)
	g.changed.emit()
	farm.audio.sfx("catch")
	farm._pop_item(preload("res://assets/sprites/fish.png"), Rect2(int(D.FISH[fish].icon) * 16, 0, 16, 16), farm.player.position)
	farm.ground_fx.spawn("splash", _bobber_home() + Vector2(0, 2))
	farm.ui.toast(("New fish! " if first else "") + "You caught a %s. It sells for about %d gold." % [
		D.FISH[fish].name.to_lower(), g.sell_price(fish)])
	stop()


func _end(text: String) -> void:
	farm.audio.sfx("lost")
	farm.ui.toast(text)
	stop()


func _level() -> int:
	return clampi(int(farm.game.tools.get("rod", 0)), 0, 2)


func _bobber_home() -> Vector2:
	return farm.tile_to_feet(spot) - Vector2(0, 7)


## Where the rod's tip is, from the last frame of the cast in farmer_use.png.
func _rod_tip() -> Vector2:
	var p: Vector2 = farm.player.position
	if facing.x != 0:
		return p + Vector2(13.0 * facing.x, 2)
	return p + (Vector2(0, 6) if facing.y > 0 else Vector2(0, -28))


func _draw() -> void:
	if state == "":
		return
	# the line, sagging a little
	var a := _rod_tip()
	var b := bobber.position - Vector2(0, 2)
	var mid := (a + b) / 2.0 + Vector2(0, 6 if state == "wait" else 2)
	var pts := PackedVector2Array()
	for i in 9:
		var k := i / 8.0
		pts.append(a.lerp(mid, k).lerp(mid.lerp(b, k), k))
	draw_polyline(pts, Color(1, 1, 1, 0.75), 1.0)
	if state != "reel":
		return
	# the catch bar over the farmer's head
	var at: Vector2 = farm.player.position + Vector2(-BAR.x / 2.0, -46)
	at = at.round()
	draw_rect(Rect2(at - Vector2(1, 1), BAR + Vector2(2, 2)), INK)
	draw_rect(Rect2(at, BAR), Color("6e3c22"))
	draw_rect(Rect2(at + Vector2(roundf(zone.x * BAR.x), 0), Vector2(roundf((zone.y - zone.x) * BAR.x), BAR.y)), Color("7ccc52"))
	var mx := roundf(at.x + marker * (BAR.x - 1))
	draw_rect(Rect2(Vector2(mx - 1, at.y - 2), Vector2(3, BAR.y + 4)), INK)
	draw_rect(Rect2(Vector2(mx, at.y - 1), Vector2(1, BAR.y + 2)), Color("fff2a0"))

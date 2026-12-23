extends Node2D
## A villager who stands by their shop, turns to look at the farmer when they come close, and shows
## their name. Their sheet has the farmer's layout: 7 columns, rows down, up and side (facing right).

const COLUMNS := 7
const D := preload("res://scripts/data.gd")

var farm: Node
var id := ""
var tile := Vector2i.ZERO
var sprite: Sprite2D
var tag: Label
var bubble: Label  # a "!" when they have an order on the notice board
var look_timer := 0.0


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/people/%s.png" % D.NPCS[id].sprite)
	sprite.hframes = COLUMNS
	sprite.vframes = 3
	sprite.centered = false
	sprite.offset = Vector2(-8, -21)
	add_child(sprite)
	tag = Label.new()
	tag.text = D.NPCS[id].name
	tag.add_theme_font_size_override("font_size", 6)
	tag.add_theme_color_override("font_color", Color.WHITE)
	tag.add_theme_color_override("font_outline_color", Color("2b1d1e"))
	tag.add_theme_constant_override("outline_size", 2)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.size = Vector2(60, 8)
	tag.position = Vector2(-30, -30)
	tag.visible = false
	add_child(tag)
	bubble = Label.new()
	bubble.text = "!"
	bubble.add_theme_font_size_override("font_size", 10)
	bubble.add_theme_color_override("font_color", Color("ffd648"))
	bubble.add_theme_color_override("font_outline_color", Color("2b1d1e"))
	bubble.add_theme_constant_override("outline_size", 3)
	bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble.size = Vector2(10, 12)
	bubble.position = Vector2(-5, -46)
	bubble.visible = false
	add_child(bubble)


func place(c: Vector2i) -> void:
	tile = c
	position = farm.tile_to_feet(c)
	farm.occupy(c, self)


func set_present(on: bool) -> void:
	visible = on
	if on:
		farm.occupy(tile, self)
	else:
		farm.release(tile, self)


func face(c: Vector2i) -> void:
	var d := c - tile
	if absi(d.x) > absi(d.y):
		sprite.frame = 2 * COLUMNS
		sprite.flip_h = d.x < 0
	else:
		sprite.frame = 0 if d.y >= 0 else COLUMNS
		sprite.flip_h = false


func _process(delta: float) -> void:
	if not visible or farm.player == null:
		return
	look_timer -= delta
	if look_timer > 0.0:
		return
	look_timer = 0.3
	var p: Vector2i = farm.player.tile
	var near := absi(p.x - tile.x) + absi(p.y - tile.y) <= 3
	tag.visible = near
	bubble.visible = farm.game.orders.any(func(o): return o.from == id)
	face(p if near else tile + Vector2i.DOWN)

extends Node2D
## Drawn over the ground: the tile the farmer is facing, the edges of owned land while the hoe or seeds
## are in hand, and workers' areas while the workers window is open or an area is being dragged.

const D := preload("res://scripts/data.gd")
const AREA_COLORS := [Color("8fd060"), Color("8eb0f4"), Color("ffc87a"), Color("ffb8c8"), Color("ccb0f6"), Color("eef0f8")]

var farm: Node


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var ui = farm.ui
	if ui == null or farm.player == null:
		return
	var game = farm.game
	var item: String = ui.selected_item()
	# owned land
	if (item == "hoe" or item == "axe" or item == "pick" or item == "scarecrow" or item.begins_with("seed:")) and not ui.is_busy():
		for p: Dictionary in D.PLOTS:
			if game.owned.has(p.id):
				_outline(p.rect, Color(1, 1, 1, 0.22))
	# workers' areas
	var show_areas: bool = ui.assigning >= 0 or (ui.panel.visible and ui.panel_title.text == "Workers")
	if show_areas:
		for i in game.workers.size():
			var r: Rect2i = game.workers[i].area
			if r.size != Vector2i.ZERO and i != ui.assigning:
				var c: Color = AREA_COLORS[i % AREA_COLORS.size()]
				draw_rect(Rect2(r.position * 16, r.size * 16), Color(c, 0.18))
				_outline(r, Color(c, 0.8))
		if ui.assigning >= 0:
			var r: Rect2i = ui.drag_rect()
			var c: Color = AREA_COLORS[ui.assigning % AREA_COLORS.size()]
			draw_rect(Rect2(r.position * 16, r.size * 16), Color(c, 0.3))
			_outline(r, c)
	# the tile in front of the farmer
	if not ui.is_busy() and not farm.player.moving:
		var t: Vector2i = farm.player.tile + farm.player.facing
		var level: int = maxi(int(game.tools.get(item, game.tools.hoe)), 0)
		var wide: bool = item == "hoe" or item == "can" or item == "axe" or item == "pick" or item.begins_with("seed:")
		var tiles: Array = farm.reach(t, farm.player.facing, level) if wide else [t]
		if item == "scarecrow":
			var r := D.SCARECROW_RANGE
			draw_rect(Rect2(Vector2(t - Vector2i(r, r)) * 16, Vector2(r * 2 + 1, r * 2 + 1) * 16), Color(1, 0.84, 0.28, 0.12))
			_outline(Rect2i(t - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1)), Color(1, 0.84, 0.28, 0.5))
		for c: Vector2i in tiles:
			draw_rect(Rect2(Vector2(c * 16) + Vector2(0.5, 0.5), Vector2(15, 15)), Color(1, 1, 1, 0.5 if c == t else 0.25), false, 1.0)


func _outline(r: Rect2i, c: Color) -> void:
	draw_rect(Rect2(Vector2(r.position * 16) + Vector2(0.5, 0.5), Vector2(r.size * 16) - Vector2.ONE), c, false, 1.0)

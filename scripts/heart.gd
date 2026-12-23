extends Node2D
## A tiny pixel heart (5 x 4) for when an animal is tended.

const ROWS := [".X.X.", "XXXXX", ".XXX.", "..X.."]


func _draw() -> void:
	for y in ROWS.size():
		for x in ROWS[y].length():
			if ROWS[y][x] == "X":
				draw_rect(Rect2(x - 2, y - 2, 1, 1), Color("f06a70") if y > 0 or x % 2 == 1 else Color("ffa8a8"))

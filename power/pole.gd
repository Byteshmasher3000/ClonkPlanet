extends Node2D

func _draw():
	draw_rect(Rect2(-2, -36, 4, 36), Color("#815432"))
	draw_rect(Rect2(-2, -36, 1, 36), Color("#d69a58"))
	draw_rect(Rect2(-8, -33, 16, 3), Color("#405367"))
	for x in [-6, 6]:
		draw_rect(Rect2(x - 1, -37, 3, 4), Color("#9fe4df"))
	draw_circle(Vector2(0, -34), 3, Color("#ffc05a"))

extends Node2D

func _draw():
	draw_post(self, Vector2(0, -34), 34)

static func draw_post(canvas: Node2D, top: Vector2, height: int):
	canvas.draw_rect(Rect2(top + Vector2(-2, 2), Vector2(5, height - 2)), Color("#523329"))
	canvas.draw_rect(Rect2(top + Vector2(-1, 3), Vector2(2, height - 3)), Color("#b77842"))
	canvas.draw_rect(Rect2(top + Vector2(-4, height - 5), Vector2(9, 5)), Color("#666672"))
	for side in [-1, 1]:
		canvas.draw_line(top + Vector2(0, 13), top + Vector2(side*8, 5), Color("#70452b"), 2)
		canvas.draw_rect(Rect2(top + Vector2(side*8 - 2, 0), Vector2(4, 5)), Color("#b5e3db"))
	canvas.draw_rect(Rect2(top + Vector2(-11, 4), Vector2(22, 3)), Color("#94592e"))
	canvas.draw_circle(top, 2.5, Color("#ffe39a"))

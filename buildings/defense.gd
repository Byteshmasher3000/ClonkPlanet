extends Node2D

enum { TOWER, WALL, TRAP }
const WIDTHS := [18,9,13]
const HEIGHTS := [62,35,8]
var model := TOWER
var cooldown := 0.0

func _ready():
	add_to_group("buildings")
	add_to_group("defenses")

func _draw():
	var dark := Color("#392c32")
	var oak := Color("#91532d")
	var light := Color("#dba264")
	var steel := Color("#c1d9e3")
	if model == TRAP:
		draw_rect(Rect2(-13,-3,26,3),dark)
		for x in range(-12,13,5):
			draw_colored_polygon([Vector2(x,-2),Vector2(x+2,-9 if cooldown <= 0 else -3),Vector2(x+4,-2)],steel)
		return
	if model == WALL:
		draw_rect(Rect2(-9,-32,18,32),dark)
		for row in 6:
			for col in 2:
				var x := -9 + col*9
				draw_rect(Rect2(x,-30+row*5,8,4),Color("#8c8790") if (col+row)%2 else Color("#646473"))
		for x in [-9,3]:
			draw_rect(Rect2(x,-36,6,6),Color("#aba4a0"))
		return
	for x in [-13,9]:
		draw_rect(Rect2(x,-44,5,44),oak)
		draw_rect(Rect2(x,-42,1,42),light)
	for side in [-1,1]:
		draw_line(Vector2(-11*side,-4),Vector2(11*side,-35),oak,3)
		draw_line(Vector2(-12*side,-38),Vector2(-12*side,-55),dark,3)
	draw_rect(Rect2(-18,-40,36,7),oak)
	draw_rect(Rect2(-18,-41,36,2),light)
	draw_rect(Rect2(-5,-52,10,11),Color("#466795"))
	draw_rect(Rect2(-5,-54,10,5),steel)
	draw_rect(Rect2(-3,-49,7,3),dark)
	draw_arc(Vector2(5,-46),7,-1.5,1.5,10,light,2)
	draw_colored_polygon([Vector2(-20,-53),Vector2(0,-65),Vector2(20,-53)],Color("#9c4331"))
	draw_rect(Rect2(-19,-55,38,3),dark)
	draw_circle(Vector2(0,-36),2,Color("#ffcf62"))

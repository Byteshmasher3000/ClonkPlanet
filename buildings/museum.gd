extends Node2D

const Treasure = preload("res://environment/treasures.gd")
var featured := []
@onready var caves = $"../Nature".caves

func _ready():
	add_to_group("buildings")
	add_to_group("museums")

func toggle_exhibit(point: Vector2i):
	if featured.has(point):
		featured.erase(point)
	elif featured.size() < 3 and caves.collection.has(point):
		featured.append(point)
	queue_redraw()

func _draw():
	var gold := Color("#ffc46a")
	var ivory := Color("#e6cca2")
	draw_rect(Rect2(-37,-39,74,39),Color("#49404b"))
	for i in 3:
		var x := (i-1)*23
		draw_rect(Rect2(x-10,-30,20,26),Color("#173349"))
		draw_rect(Rect2(x-9,-29,18,24),Color("#285369"))
		draw_line(Vector2(x-7,-23),Vector2(x-3,-27),Color("#8ac8c7"),1)
		draw_rect(Rect2(x-7,-10,14,5),Color("#9c6245"))
		draw_rect(Rect2(x-8,-11,16,2),gold)
		if i < featured.size():
			var kind: int = caves.find_kind(featured[i])
			draw_set_transform(Vector2(x,-18))
			draw_circle(Vector2.ZERO,9,Color(Treasure.COLORS[kind],0.25))
			Treasure.icon(self,kind,hash(featured[i])%2 == 0)
			draw_set_transform(Vector2.ZERO)
	for x in [-34,-11,11,34]:
		draw_rect(Rect2(x-2,-34,5,32),ivory)
		draw_rect(Rect2(x+1,-34,2,32),Color("#ad805f"))
		for y in [-34,-6]:
			draw_rect(Rect2(x-3,y,7,3),gold)
	draw_rect(Rect2(-39,-4,78,4),Color("#95868a"))
	draw_rect(Rect2(-40,-2,80,2),ivory)
	draw_colored_polygon([Vector2(-40,-43),Vector2(0,-60),Vector2(40,-43)],Color("#286071"))
	for side in [-1,1]:
		draw_line(Vector2(0,-60),Vector2(side*40,-43),gold,2)
	draw_circle(Vector2(0,-50),5,gold)
	draw_circle(Vector2(0,-50),3,Color("#42b9ba"))
	draw_rect(Rect2(-39,-44,78,11),Color("#693e36"))
	draw_rect(Rect2(-39,-44,78,1),gold)
	draw_string(ThemeDB.fallback_font,Vector2(-36,-35),"M U S E U M",HORIZONTAL_ALIGNMENT_CENTER,72,8,ivory)

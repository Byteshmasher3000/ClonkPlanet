extends Node2D

func _ready():
	add_to_group("buildings")
	add_to_group("markets")

func _draw():
	var oak := Color("#774331")
	var trim := Color("#e5a65f")
	var gold := Color("#ffd066")
	draw_rect(Rect2(-36,-41,72,41),oak)
	for i in 8:
		draw_rect(Rect2(-34,-38+i*5,68,4),Color("#995735"))
	draw_rect(Rect2(-32,-32,64,22),Color("#2a2531"))
	draw_rect(Rect2(-38,-4,76,4),Color("#716069"))
	for x in [-34,31]:
		draw_rect(Rect2(x,-43,4,39),trim)
	for i in 10:
		var x := -40+i*8
		var c := Color("#138c89") if i%2 else Color("#ffedc3")
		draw_rect(Rect2(x,-44,8,11),c)
		draw_circle(Vector2(x+4,-33),4,c.darkened(0.12))
	draw_rect(Rect2(-39,-46,78,3),oak)
	draw_rect(Rect2(-36,-14,72,4),trim)
	for i in 3:
		for j in 3-i:
			draw_rect(Rect2(-28+6*j+3*i,-17-3*i,5,3),gold)
	for i in 3:
		draw_rect(Rect2(10+i*6,-20,5,6),[Color("#f47642"),Color("#7fa8aa"),Color("#94bf56")][i])
	draw_rect(Rect2(-24,-58,48,13),oak)
	draw_rect(Rect2(-24,-58,48,13),gold,false,1)
	draw_string(ThemeDB.fallback_font,Vector2(-24,-49),"HANDEL",HORIZONTAL_ALIGNMENT_CENTER,48,8,gold)
	draw_circle(Vector2(0,-21),7,gold)
	draw_circle(Vector2(0,-21),5,Color("#c8812e"))
	draw_rect(Rect2(-1,-24,2,6),gold)

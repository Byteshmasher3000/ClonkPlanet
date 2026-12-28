extends RefCounted

const INK := Color("#172a34")
const BRASS := Color("#edb963")
const STEEL := Color("#99b1bc")
const GLASS := Color("#65e1ed")

static func facade(node: Node2D, profile: int, workshop: bool):
	var width := 36 if workshop else 32
	if workshop:
		node.draw_rect(Rect2(19,-64,9,36),INK)
		node.draw_rect(Rect2(17,-65,13,4),STEEL)
	wall(node,profile,width)
	node.draw_rect(Rect2(-10,-25,20,25),INK)
	for side in [-1,1]:
		var p := Vector2(side*21,-16)
		if profile == Worlds.OCEAN:
			porthole(node,p,7)
		else:
			node.draw_rect(Rect2(p-Vector2(5,7),Vector2(10,14)),INK)
			for dx in [-3,1]:
				node.draw_rect(Rect2(p+Vector2(dx,-5),Vector2(2,10)),BRASS)
	if workshop:
		node.draw_rect(Rect2(-9,-12,18,4),BRASS)
		node.draw_rect(Rect2(-6,-19,12,4),STEEL)
		node.draw_rect(Rect2(-3,-15,6,3),STEEL)
	else:
		for x in [-8,1]:
			node.draw_rect(Rect2(x,-11,7,10),Color("#ae7440"))
			node.draw_line(Vector2(x,-11),Vector2(x+7,-1),BRASS,1)
	var label := "WERKSTATT" if workshop else "LAGER"
	node.draw_rect(Rect2(-24,-36,48,10),INK)
	node.draw_string(ThemeDB.fallback_font,Vector2(-24,-28),label,HORIZONTAL_ALIGNMENT_CENTER,48,7,GLASS if profile == Worlds.OCEAN else BRASS)

static func wall(node: Node2D, profile: int, w: int):
	match profile:
		Worlds.KNIGHTS:
			node.draw_rect(Rect2(-w,-43,w*2,43),Color("#788194"))
			for y in range(-42,0,6):
				node.draw_line(Vector2(-w,y),Vector2(w,y),Color("#515b71"))
				for x in range(-w+posmod(y,12),w,12):
					node.draw_line(Vector2(x,y),Vector2(x,y+6),Color("#515b71"))
			for side in [-1,1]:
				var x: int = side*(w-5)
				node.draw_rect(Rect2(x-7,-50,14,50),Color("#555f73"))
				for offset in [-7,2]:
					node.draw_rect(Rect2(x+offset,-56,5,7),STEEL)
				node.draw_rect(Rect2(x-7,-49,14,3),STEEL)
				node.draw_rect(Rect2(x-4,-44,8,14),Color("#b62f41"))
				node.draw_rect(Rect2(x-1,-42,2,9),BRASS)
				node.draw_rect(Rect2(x-3,-40,6,2),BRASS)
			node.draw_rect(Rect2(-w+11,-45,2*w-22,4),STEEL)
		Worlds.WEST:
			node.draw_rect(Rect2(-w,-43,2*w,43),Color("#ad6438"))
			for x in range(-w,w,6):
				node.draw_rect(Rect2(x,-43,1,43),Color("#754126"))
			node.draw_rect(Rect2(-w-2,-45,2*w+4,4),Color("#572f25"))
			node.draw_rect(Rect2(-19,-54,38,12),Color("#c2854e"))
			node.draw_rect(Rect2(-21,-55,42,3),BRASS)
			for x in [-10,0,10]:
				node.draw_circle(Vector2(x,-48),2,Color("#6c3925"))
			for x in [-w,w-4]:
				node.draw_rect(Rect2(x,-30,4,30),Color("#663622"))
			node.draw_rect(Rect2(-w-5,-31,2*w+10,5),Color("#492c25"))
			node.draw_rect(Rect2(-w-5,-32,2*w+10,2),BRASS)
		Worlds.OCEAN:
			node.draw_circle(Vector2(0,-29),26,INK)
			node.draw_circle(Vector2(0,-29),23,Color("#257589"))
			node.draw_arc(Vector2(0,-29),20,PI+0.3,1.5*PI,12,GLASS,2)
			node.draw_rect(Rect2(-w,-37,w*2,37),Color("#204d65"))
			for y in [-39,-6]:
				node.draw_rect(Rect2(-w-3,y,w*2+6,5),STEEL)
				for x in range(-w,w+1,8):
					node.draw_circle(Vector2(x,y+2),1,INK)
			for x in [-w,w-3]:
				node.draw_rect(Rect2(x,-34,3,28),GLASS)

static func porthole(node: Node2D, p: Vector2, radius: float):
	node.draw_circle(p,radius,BRASS)
	node.draw_circle(p,radius-1,INK)
	node.draw_circle(p,radius-3,GLASS)
	node.draw_circle(p-Vector2(1,1),1,Color.WHITE)

static func cart(node: Node2D, profile: int):
	match profile:
		Worlds.KNIGHTS:
			node.draw_rect(Rect2(-16,-23,32,14),Color("#4b5267"))
			node.draw_colored_polygon(PackedVector2Array([Vector2(-7,-23),Vector2(7,-23),Vector2(6,-14),Vector2(0,-9),Vector2(-6,-14)]),Color("#b62f41"))
			node.draw_rect(Rect2(-1,-22,2,10),BRASS)
			node.draw_rect(Rect2(-4,-19,8,2),BRASS)
		Worlds.WEST:
			node.draw_rect(Rect2(-16,-22,32,12),Color("#8b4926"))
			for x in [-14,12]:
				node.draw_rect(Rect2(x,-23,3,14),BRASS)
			node.draw_line(Vector2(-10,-12),Vector2(10,-21),Color("#db9756"),2)
			node.draw_line(Vector2(-10,-21),Vector2(10,-12),Color("#db9756"),2)
		Worlds.OCEAN:
			node.draw_rect(Rect2(-16,-23,32,13),Color("#204d65"))
			node.draw_rect(Rect2(-19,-24,38,3),STEEL)
			for x in [-9,0,9]:
				porthole(node,Vector2(x,-16),4)

extends RefCounted

const COATS := ["b79370","c58446","795039","778698","704127","dd5e29","ede4ce","fff3d6","ffe6b5","58c5c6","527794","674a78","ba7064","59ddd7"]
const SIZES := [0.74,1.14,1.02,1.1,1.42,0.87,0.94,1.3,0.64,0.75,1.55,0.75,0.85,0.68]
const INK := Color("#281e29")
const CREAM := Color("#fff1cc")

static func paint(c,a: Dictionary,p: Vector2,time: float,asleep: bool):
	var k: int = a.kind
	var coat := Color(COATS[k])
	var shadow := coat.darkened(0.43)
	var scale: float = SIZES[k]*(0.63 if a.adult>time else 1.0)
	var beat := sin(time*11+a.home.x)
	var walk := beat if a.previous != a.pos else 0.0
	c.draw_set_transform(p,0,Vector2(scale*a.dir,scale))
	if k == c.BAT and c.world.journey.current == 2:
		# Tropischer Segelfalter
		for side in [-1,1]:
			var tip := Vector2(side*16,-6+beat*6)
			c.draw_colored_polygon([Vector2.ZERO,tip,tip+Vector2(-side*4,11),Vector2(side*3,6)],Color("#0bb9b4"))
			c.draw_circle(tip*0.68,3,Color("#fac650"))
			c.draw_circle(tip*0.68,1.3,INK)
			c.draw_line(Vector2.ZERO,Vector2(side*3,-6),INK,1)
		c.draw_line(Vector2(0,-2),Vector2(0,5),INK,3)
	elif k == c.BEETLE and c.world.journey.current == 10:
		var head := Vector2(0,-10+beat*2)
		for i in range(-2,3):
			c.draw_line(head,Vector2(i*4+beat*2,0),Color("#70f6ec"),1.5)
		c.draw_circle(head,9,Color("#ad60ff"))
		for i in [-1,0,1]:
			c.draw_circle(head+Vector2(i*5,-1),2,CREAM)
			c.draw_circle(head+Vector2(i*5+1,-1),1,INK)
	elif asleep:
		c.draw_circle(Vector2(-2,-6),8,coat)
		c.draw_circle(Vector2(6,-4),5,shadow)
		c.draw_string(ThemeDB.fallback_font,Vector2(-1,-16),"z",HORIZONTAL_ALIGNMENT_LEFT,-1,10,CREAM)
	elif k == c.SHARK:
		var dark := Color("#172939")
		var tail := Vector2(-14,beat*1.6)
		c.draw_colored_polygon([tail+Vector2(-9,-10),tail+Vector2(-4,0),tail+Vector2(-7,7),tail+Vector2(4,0)],dark)
		c.draw_colored_polygon([Vector2(-7,-3),Vector2(-8,-13),Vector2(2,-4)],dark)
		c.draw_colored_polygon([tail,Vector2(-5,-5),Vector2(5,-6),Vector2(13,-4),Vector2(18,-1),Vector2(12,4),Vector2(2,6),Vector2(-7,3)],Color("#45677a"))
		c.draw_colored_polygon([tail,Vector2(-5,-5),Vector2(5,-6),Vector2(13,-4),Vector2(2,-3)],dark)
		c.draw_colored_polygon([tail,Vector2(3,1),Vector2(17,-1),Vector2(12,4),Vector2(2,6),Vector2(-7,3)],Color("#c1dada"))
		c.draw_colored_polygon([Vector2(-1,1),Vector2(-9,10),Vector2(4,2)],dark)
		for x in [3,5,7]:
			c.draw_line(Vector2(x,-2),Vector2(x-1,1),dark,0.85)
		c.draw_colored_polygon([Vector2(8,0),Vector2(17,-1),Vector2(13,3),Vector2(10,3)],Color("#491827"))
		for x in [9,11,13,15]:
			c.draw_colored_polygon([Vector2(x,-0.4),Vector2(x+1,1.5),Vector2(x+1.8,-0.6)],Color.WHITE)
		c.draw_circle(Vector2(11,-2.5),1.6,dark)
		c.draw_circle(Vector2(11.4,-2.4),0.85,Color("#ff6537"))
	elif k == c.FISH:
		c.draw_colored_polygon([Vector2(-6,0),Vector2(-14,-5+beat),Vector2(-13,5+beat)],shadow)
		c.draw_colored_polygon([Vector2(-9,0),Vector2(-2,-5),Vector2(7,-3),Vector2(12,0),Vector2(4,4),Vector2(-2,4)],coat)
		c.draw_line(Vector2(-4,2),Vector2(7,2),CREAM,2)
		c.draw_circle(Vector2(6,-1),1.3,INK)
	elif k == c.BAT:
		for s in [-1,1]:
			c.draw_colored_polygon([Vector2.ZERO,Vector2(s*8,-5),Vector2(s*16,beat*8),Vector2(s*8,2),Vector2(s*4,5)],coat)
			c.draw_line(Vector2(s*2,0),Vector2(s*3,-7),shadow,2)
		c.draw_circle(Vector2.ZERO,4,INK)
		c.draw_circle(Vector2(2,-1),1,Color.YELLOW)
	elif k in [c.WORM,c.BEETLE]:
		for i in (6 if k == c.WORM else 3):
			var q := Vector2(6-i*3,-4+sin(time*6-i))
			c.draw_circle(q,4.2,shadow)
			c.draw_circle(q-Vector2.UP,3,coat)
		if k == c.BEETLE:
			c.draw_colored_polygon([Vector2(-4,-5),Vector2(0,-14),Vector2(6,-6)],Color("#bf98ff"))
		c.draw_circle(Vector2(7,-5),1,INK)
	else:
		var tall := k in [c.DEER,c.COW]
		var y := -13 if tall else -9
		for i in 4:
			var x := [-7,-4,4,7][i] as int
			c.draw_line(Vector2(x,y),Vector2(x+walk*(2 if i%2 else -2),0),shadow if i%2 else INK,2.4)
		var tail := Vector2(-14,y-3+walk)
		c.draw_line(Vector2(-6,y),tail,coat,6 if k in [c.FOX,c.WOLF] else 2)
		if k in [c.HARE,c.DEER,c.FOX]:
			c.draw_circle(tail,2.8,CREAM)
		c.draw_rect(Rect2(-8,y-5,16,10),coat)
		for x in [-6,5]:
			c.draw_circle(Vector2(x,y),5,coat)
		if k == c.SHEEP:
			for i in 5:
				c.draw_circle(Vector2(-7+i*3,y-3),4.4,CREAM)
		if k == c.COW:
			c.draw_circle(Vector2(-4,y-2),4,INK)
			c.draw_circle(Vector2(4,y+2),3,INK)
		var h := Vector2(10,y-(8 if k in [c.DEER,c.HEN] else 3))
		c.draw_line(Vector2(6,y),h,coat,6)
		for s in [-1,1]:
			var ear := h+Vector2(s*2,-2)
			c.draw_line(ear,ear+Vector2(s*2,-10 if k == c.HARE else -5),Color.TOMATO if k == c.HEN else shadow,3)
			if k == c.DEER:
				c.draw_line(ear,ear+Vector2(-4,-9),CREAM,1.5)
				c.draw_line(ear+Vector2(-2,-4),ear+Vector2(-6,-5),CREAM,1.5)
		c.draw_circle(h,5,shadow if k == c.SHEEP else coat)
		c.draw_rect(Rect2(h+Vector2(3,0),Vector2(5,3)),Color.ORANGE if k == c.HEN else (Color.LIGHT_PINK if k in [c.COW,c.BOAR] else shadow))
		c.draw_circle(h+Vector2(2,-1),1.3,INK)
		if k == c.BOAR:
			c.draw_line(h+Vector2(4,4),h+Vector2(7,-1),CREAM,1.7)
	c.draw_set_transform(Vector2.ZERO)

extends RefCounted

const DARK = Color("#203040")
const BRASS = Color("#ffb940")
const STEEL = Color("#97afbc")
const GLASS = Color("#70d8dc")
const RED = Color("#cc5343")

static func paint(c):
	var kind = c.Model
	c.draw_set_transform(Vector2.ZERO,0,Vector2(c.heading,1))
	if c.model == kind.TRAIN:
		for i in 2:
			var x := -46*(i+1)
			c.draw_line(Vector2(x,-7),Vector2(x+46,-7),DARK,4)
			c.draw_rect(Rect2(x-19,-22,38,16),DARK)
			c.draw_rect(Rect2(x-17,-20,34,11),Color("#995232"))
			for j in clampi(ceili(c.get_total_cargo()*44.0/c.CAPACITY)-i*22,0,22):
				c.draw_rect(Rect2(x-16+j%11*3,-22-floori(j/11.0)*3,3,3),STEEL)
			for dx in [-12,12]:
				c.draw_wheel(Vector2(x+dx,-5))
		c.draw_rect(Rect2(-19,-20,39,14),DARK)
		c.draw_rect(Rect2(-18,-31,17,22),RED)
		c.draw_rect(Rect2(-15,-29,11,10),GLASS)
		c.draw_rect(Rect2(10,-32,7,14),DARK)
		c.draw_rect(Rect2(8,-33,11,3),BRASS)
		c.draw_line(Vector2(-20,-8),Vector2(21,-8),BRASS,3)
		for x in [-12,0,12]:
			c.draw_wheel(Vector2(x,-5))
	elif c.model == kind.SUB:
		c.draw_rect(Rect2(-22,-17,41,12),DARK)
		c.draw_circle(Vector2(13,-12),11,BRASS)
		c.draw_rect(Rect2(-15,-23,30,22),BRASS)
		c.draw_line(Vector2(0,-23),Vector2(0,-30),DARK,4)
		c.draw_line(Vector2(0,-30),Vector2(6,-30),DARK,4)
		for x in [-8,3,14]:
			c.draw_circle(Vector2(x,-12),5,DARK)
			c.draw_circle(Vector2(x,-12),3,GLASS)
		propeller(c,-23)
	elif c.model in [kind.BALLOON,kind.AIRSHIP]:
		var balloon: bool = c.model == kind.BALLOON
		for side in [-1,1]:
			c.draw_line(Vector2(side*12,-12),Vector2(side*17,-47),STEEL,2)
		for width in [21,15,7]:
			var shade := RED if balloon else Color("#388890")
			c.draw_set_transform(Vector2(0,-53),0,Vector2(width*(1.0 if balloon else 1.95),24 if balloon else 17))
			c.draw_circle(Vector2.ZERO,1.0,BRASS if width == 15 else shade)
		c.draw_set_transform(Vector2.ZERO,0,Vector2(c.heading,1))
		if not balloon:
			c.draw_colored_polygon(PackedVector2Array([Vector2(-32,-53),Vector2(-47,-66),Vector2(-47,-40)]),RED)
			c.draw_line(Vector2(-35,-48),Vector2(35,-48),DARK,1)
		c.draw_line(Vector2(-10,-65),Vector2(4,-66),Color("#fff6c190"),3)
		c.draw_rect(Rect2(-16,-14,32,14),DARK)
		c.draw_rect(Rect2(-15,-13,30,4),BRASS)
		for x in [-10,-3,4,11]:
			c.draw_rect(Rect2(x-2,-8,4,5),GLASS if not balloon else Color("#af6733"))
		if not balloon:
			propeller(c,-19)
		elif c.grabbed and c.fuel > 0:
			c.draw_circle(Vector2(0,-23),4,BRASS)
	else:
		var tip := Vector2(29,c.arm_height()) if c.model == kind.DIGGER else Vector2(27,-5)
		c.draw_rect(Rect2(-19,-16,38,11),BRASS)
		c.draw_rect(Rect2(-16,-31,19,16),DARK)
		c.draw_rect(Rect2(-13,-29,14,11),GLASS)
		if c.model != kind.LOADER:
			c.draw_rect(Rect2(-20,-10,40,10),DARK)
		for x in [-12,12]:
			c.draw_wheel(Vector2(x,-5))
		if c.model == kind.BORER:
			c.draw_rect(Rect2(13,-25,11,18),DARK)
			c.draw_colored_polygon(PackedVector2Array([Vector2(21,-36),Vector2(37,-18),Vector2(21,-1)]),STEEL)
			for i in 4:
				var y := -30+i*7 + (int(c.work_timer*40) if c.working else 0)
				c.draw_line(Vector2(21,y),Vector2(27,y-4),DARK,2)
		else:
			var joint := Vector2(15,tip.y-25 if c.model == kind.DIGGER else tip.y-8)
			c.draw_polyline(PackedVector2Array([Vector2(3,-14),joint,tip]),BRASS,5)
			c.draw_line(Vector2(5,-11),joint+Vector2(-2,4),STEEL,2)
			c.draw_circle(joint,3,DARK)
			c.draw_rect(Rect2(tip.x-3,tip.y-6,5,11),DARK)
			c.draw_line(tip+Vector2(-1,4),tip+Vector2(10,4),STEEL,3)
			if c.model == kind.LOADER:
				c.draw_colored_polygon(PackedVector2Array([tip+Vector2(-2,-8),tip+Vector2(12,4),tip+Vector2(-2,4)]),BRASS)
	c.draw_set_transform(Vector2.ZERO)

static func propeller(c,x):
	var blade := Vector2(0,8).rotated(c.wheel_rotation)
	c.draw_line(Vector2(x,-11)-blade,Vector2(x,-11)+blade,STEEL,3)

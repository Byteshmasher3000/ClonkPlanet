extends Node2D

const REGIONS := ["Kristallgrotte", "Pilzwald", "Fossilien", "Alter Stollen", "Tropfsteine"]
const GEMS := [Color("#52e6f4"), Color("#c59aff"), Color("#69eeba"), Color("#ffad69")]
@onready var nature = get_parent()
@onready var terrain = nature.terrain

func region_at(x: int, y: int) -> int:
	return hash(Vector3i(floori(x/245.0), floori(y/340.0), terrain.map_seed)) % REGIONS.size()

func _draw():
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	if view.end.y < 680:
		return
	var data: PackedByteArray = terrain.materials
	var width: int = terrain.WIDTH
	var first := maxi(680, floori((view.position.y-64)/16)*16)
	var last := mini(terrain.HEIGHT-17, ceili(view.end.y+64))
	# Sample only the visible area. Locate the exact edge between adjacent samples.
	for col in range(maxi(0, floori(view.position.x/21)-2), ceili(view.end.x/21)+2):
		var x := col*21 + hash(Vector2i(col, terrain.map_seed))%10
		if x >= width:
			break
		for row in range(first, last, 16):
			var index := row*width+x
			var floor_edge := data[index] == 0
			if floor_edge == (data[index+16*width] == 0):
				continue
			var y := row
			while (data[y*width+x] == 0) == floor_edge:
				y += 1
			var p := Vector2(x, y)
			var value := hash(Vector3i(x, y, terrain.map_seed))
			var region := region_at(x, y)
			var h := 7 + value%16
			if not floor_edge:
				if region == 4 or value%3 == 0:
					spire(p, Vector2(2, h), Color("#997866"))
					spire(p+Vector2.RIGHT*5, Vector2(1, h*0.55), Color("#695760"))
				continue
			if nature.water.has_water(x, y-3):
				for i in 3:
					var drift := 3*sin(nature.clock*1.6+i+x)
					draw_line(p, p+Vector2(drift+4*i-4, -h+i*2), Color("#47bfa8"), 2)
				continue
			match region:
				0:
					var tint: Color = GEMS[(value >> 5)%GEMS.size()]
					glow(p+Vector2.UP*h*0.5, tint, h)
					for i in range(-1, 2):
						spire(p+Vector2.RIGHT*i*3, Vector2(i*6, -h*(1-absf(i)*0.4)), tint)
				1:
					for i in 2:
						var cap := p+Vector2(i*7, -h*(0.62-i*0.23))
						var tint := Color("#88ffe2") if value%2 else Color("#ff9284")
						draw_line(p+Vector2.RIGHT*i*6, cap, Color("#d5b9ab"), 2)
						glow(cap, tint, 11)
						draw_arc(cap, 4-i, PI, TAU, 8, tint, 3, true)
						draw_circle(cap+Vector2(-1,-3+i), 1, Color.WHITE)
				2:
					if col%3 == 0:
						var bone := Color("#cfad83")
						draw_line(p+Vector2(-15,-3), p+Vector2(12,-5), bone, 2)
						for j in 5:
							draw_arc(p+Vector2(j*5-10,-3), 5+j, PI, PI*1.45, 7, bone, 1.6, true)
						draw_arc(p+Vector2(12,-7), 5, 0, TAU, 9, bone, 2)
				3:
					if col%3 == 0:
						var rise := 1
						while rise < 86 and not terrain.is_solid(x, y-rise):
							rise += 1
						if rise < 22 or rise >= 86:
							continue
						var beam := p-Vector2(0, rise-3)
						draw_line(p, beam, Color("#865336"), 5)
						draw_line(beam-Vector2(16,0), beam+Vector2(16,0), Color("#b27a47"), 4)
						draw_line(beam+Vector2(0,12), beam+Vector2(12,0), Color("#885a3c"), 3)
						draw_line(beam+Vector2(-9,0), beam+Vector2(-9,9), Color("#292633"), 1)
						glow(beam+Vector2(-9,10), Color("#ffac47"), 24)
						draw_rect(Rect2(beam+Vector2(-11,8),Vector2(4,5)),Color("#ffdd86"))
				4:
					spire(p, Vector2(-1, -h*0.7), Color("#b58d73"))

func spire(p: Vector2, axis: Vector2, tint: Color):
	var side := Vector2(3, 0)
	draw_colored_polygon([p-side, p+axis, p], tint)
	draw_colored_polygon([p, p+axis, p+side], tint.darkened(0.45))

func glow(p: Vector2, color: Color, radius: float):
	for i in 4:
		draw_circle(p, radius*(1.3-i*0.27), Color(color, 0.065+0.02*sin(nature.clock*2+p.x)))

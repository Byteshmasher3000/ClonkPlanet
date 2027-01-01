extends RefCounted

const NAMES := ["Fossil","Rubin","Saphir","Smaragd","Sonnenkrone","Sternkompass","Mondkelch"]
const COLORS := [Color("#edcf99"),Color("#ff365f"),Color("#488cff"),Color("#23e5a1"),Color("#ffbf42"),Color("#6ce6ff"),Color("#e2bcff")]
const GEM_CELL := Vector2i(180,120)
const CELL := Vector2i(500,600)
const HALF := Vector2i(40,23)
const CHEST := Vector2i(0,16)

static func gem_anchor(cell: Vector2i, seed_id: int) -> Vector2i:
	var code := hash(Vector3i(cell.x,cell.y,seed_id+41))
	# Bestehende Anker ausdünnen, damit bereits abgebaute Stellen keine neuen Funde erhalten.
	if (code >> 20) & 3:
		return Vector2i(-1,-1)
	return cell*GEM_CELL+Vector2i(5*(code%36), (code>>8)%120)

static func rarity(p: Vector2i, seed_id: int, kind: int) -> int:
	if kind >= 4:
		return 2
	var roll := hash(Vector3i(p.x,p.y,seed_id+87))%100
	return 2 if roll < (6 if p.y >= 3000 else 2) else (1 if roll < 23 else 0)

static func sites(terrain) -> Dictionary:
	var rng := Worlds.generator(terrain.map_seed,terrain.profile,17)
	var result := {}
	var data = terrain.materials
	for section in range(terrain.WIDTH/6000):
		for row in range(2,terrain.HEIGHT/CELL.y):
			if section == 0 and row >= 7 and row < 10:
				continue
			if row >= 7 and row%2 != section%2:
				continue
			var remaining := rng.randi_range(1,2) if section == 0 and row < 7 else 1
			var columns := range(section*12,section*12+12)
			while remaining > 0 and not columns.is_empty():
				var col: int = columns.pop_at(rng.randi_range(0,columns.size()-1))
				var cell := Vector2i(col,row)
				for attempt in 24:
					var center := cell*CELL+Vector2i(rng.randi_range(84,416),rng.randi_range(96,510))
					var clear := true
					for y in range(center.y-26,center.y+27):
						for x in range(center.x-43,center.x+44):
							if data.read(x,y) != terrain.MaterialType.ERDE:
								clear = false
								break
						if not clear:
							break
					if clear:
						result[cell] = center
						remaining -= 1
						break
	return result

static func carve(terrain, center: Vector2i):
	for dx in range(-HALF.x,HALF.x+1):
		var ceiling := -HALF.y+maxi(0,absi(dx)-26)
		for dy in range(ceiling,HALF.y+1):
			var p := center+Vector2i(dx,dy)
			if terrain.get_terrain_material(p.x,p.y) == terrain.MaterialType.ERDE:
				terrain.set_terrain_material(p.x,p.y,terrain.MaterialType.LUFT)

static func icon(canvas: CanvasItem, kind: int, fish := false):
	var c: Color = COLORS[kind]
	var gold := Color("#ffc858")
	match kind:
		0:
			if fish:
				canvas.draw_line(Vector2(-6,0),Vector2(4,0),c,1.3)
				for i in 4:
					var x := i*2-4
					canvas.draw_line(Vector2(x,-3),Vector2(x+1,3),c,1)
				canvas.draw_colored_polygon([Vector2(3,-3),Vector2(8,0),Vector2(3,3)],c)
				canvas.draw_circle(Vector2(5,-1),0.7,Color("#543e35"))
				for side in [-1,1]:
					canvas.draw_line(Vector2(-5,0),Vector2(-8,side*3),c,1.5)
				return
			canvas.draw_circle(Vector2.ZERO,6,Color("#875744"))
			var last := Vector2.ZERO
			for i in range(1,34):
				var next := Vector2.RIGHT.rotated(i*0.33)*i*0.16
				canvas.draw_line(last,next,c,1.3,true)
				last = next
		1,2,3:
			var a := Vector2(-7,-1)
			var b := Vector2(7,-1)
			var tip := Vector2(0,7)
			canvas.draw_colored_polygon([a,Vector2(-4,-5),Vector2(4,-5),b,tip],c.darkened(0.42))
			canvas.draw_colored_polygon([a,Vector2(-4,-5),Vector2(4,-5),b],c.lightened(0.4))
			canvas.draw_colored_polygon([Vector2(-3,-1),Vector2(3,-1),tip],c)
			canvas.draw_colored_polygon([Vector2(-3,-1),Vector2(0,-5),Vector2(3,-1)],Color.WHITE)
			canvas.draw_line(a,b,c,1)
		4:
			canvas.draw_colored_polygon([Vector2(-7,-4),Vector2(-3,0),Vector2(0,-6),Vector2(3,0),Vector2(7,-4),Vector2(5,5),Vector2(-5,5)],gold)
			canvas.draw_rect(Rect2(-5,3,10,1),Color("#ae592a"))
			canvas.draw_circle(Vector2(0,1),1.6,COLORS[1])
		5:
			canvas.draw_circle(Vector2.ZERO,7,gold)
			canvas.draw_circle(Vector2.ZERO,5,Color("#174362"))
			for i in 4:
				var ray := Vector2.UP.rotated(PI*i/2)
				canvas.draw_colored_polygon([ray*6,ray.orthogonal()*2,-ray.orthogonal()*2],c if i else Color.WHITE)
		6:
			canvas.draw_rect(Rect2(-1,0,2,6),gold)
			canvas.draw_rect(Rect2(-5,5,10,2),gold)
			canvas.draw_colored_polygon([Vector2(-6,-5),Vector2(6,-5),Vector2(3,1),Vector2(-3,1)],c)
			canvas.draw_line(Vector2(-6,-5),Vector2(6,-5),gold,2)
			canvas.draw_circle(Vector2(0,-2),1.6,COLORS[2])

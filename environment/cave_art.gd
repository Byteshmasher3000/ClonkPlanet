extends Node2D

const Deep = preload("res://environment/underworld.gd")
const Treasure = preload("res://environment/treasures.gd")
const GRADES := ["Klassisch","Selten","Legendär"]
const GRADE_COLORS := [Color("#8de0c1"),Color("#c6a5ff"),Color("#ffcc62")]
var vaults := {}
var chambers := {}
var chamber_index := preload("res://environment/spatial_index.gd").new()
var fossil_index := preload("res://environment/spatial_index.gd").new()
var hint_until := -1.0

const REGIONS := ["Kristallgrotte", "Pilzwald", "Schiefer", "Felskammer", "Tropfsteine"]
const GEMS := [Color("#52e6f4"), Color("#c59aff"), Color("#69eeba"), Color("#ffad69")]
@onready var nature = get_parent()
@onready var terrain = nature.terrain

var fossils := {}
var reveal_time := {}
var collection := {}
var plants := preload("res://environment/plant_sites.gd").new()

func fossil_anchor(cell: Vector2i) -> Vector2i:
	var code := hash(Vector3i(cell.x, cell.y, terrain.map_seed))
	return cell * Vector2i(384,144) + Vector2i(12*((code >> 8)%32), code%144)

func find_kind(point: Vector2i) -> int:
	var value = collection.get(point,fossils.get(point,true))
	return value if value is int else 0

func grade(point: Vector2i) -> int:
	if terrain.depths.at(point.x,point.y) == Deep.BONE:
		return 2
	return Treasure.rarity(point,terrain.map_seed,find_kind(point))

func clue(origin: Vector2) -> String:
	var best := INF
	var delta := Vector2.ZERO
	for center in vaults.values():
		var offset := Vector2(center)-origin
		if offset.length_squared() < best:
			delta = offset
			best = delta.length_squared()
	if is_inf(best):
		return "Alle Schatzkammern sind entdeckt."
	var east := "östlich" if delta.x > 0 else "westlich"
	var down := "tiefer" if delta.y > 0 else "höher"
	var horizontal := "gleiche Länge" if absf(delta.x)<50 else "ca. %d px %s" % [roundi(absf(delta.x)/50)*50,east]
	var vertical := "gleiche Höhe" if absf(delta.y)<50 else "ca. %d px %s" % [roundi(absf(delta.y)/50)*50,down]
	return "Kammerspur · %s, %s" % [horizontal,vertical]

func is_ruin(center: Vector2i) -> bool:
	return hash(Vector3i(center.x,center.y,terrain.map_seed)) % 5 == 0

func description(point: Vector2i) -> String:
	var kind := find_kind(point)
	if kind >= 4:
		return Treasure.NAMES[kind] + (" · Ruinenrelikt" if is_ruin(point-Treasure.CHEST) else " · Kammerrelikt")
	if kind > 0:
		var weight := 10+hash(Vector3i(point.x,point.y,terrain.map_seed))%111
		return "%s  ·  %.1f Karat" % [Treasure.NAMES[kind],weight/10.0]
	# Local RNG keeps each find's name and estimate stable across reloads.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(point.x,point.y,terrain.map_seed))
	var prefixes := ["Bernstein", "Mond", "Kupfer", "Nebel", "Stern", "Korallen", "Sonnen", "Silber", "Tiefsee", "Schatten"]
	var prefix: String = prefixes[rng.randi_range(0,prefixes.size()-1)]
	var names := ["ammonit", "spirale", "horn", "nautilus"] if hash(point)%2 else ["flosser", "hecht", "barsch", "hai"]
	var years := rng.randi_range(68, 245) if hash(point)%2 else rng.randi_range(55, 390)
	return "%s%s  ·  ca. %d Mio. Jahre" % [prefix,names[rng.randi_range(0,3)],years]

func rebuild_details():
	chamber_index.cells.clear()
	fossil_index.cells.clear()
	for center in chambers:
		chamber_index.add(center)
	for p in fossils:
		fossil_index.add(p)

func add_find(p: Vector2i, value):
	fossils[p] = value
	fossil_index.add(p)

func nearest_find(origin: Vector2) -> Vector2i:
	var best := Vector2i(-1,-1)
	var distance := 26.0
	for p: Vector2i in fossil_index.query(Rect2(origin-Vector2(26,26),Vector2(52,52))):
		var d := origin.distance_to(Vector2(p))
		if d < distance and not terrain.is_solid(p.x,p.y):
			distance = d
			best = p
	return best

func collect(origin: Vector2) -> String:
	var p := nearest_find(origin)
	if p.x < 0:
		return ""
	collection[p] = fossils[p]
	fossils.erase(p)
	fossil_index.erase(p)
	reveal_time.erase(p)
	get_tree().call_group("museums","queue_redraw")
	if find_kind(p) >= 4 and is_ruin(p-Treasure.CHEST):
		nature.get_parent().market.coins += 25
		return description(p) + " · +25 Münzen"
	return description(p)

func seed_plants(data):
	plants.clear()
	var width: int = terrain.WIDTH
	for col in ceili(6000/21.0):
		var x := col*21 + hash(Vector2i(col,terrain.map_seed))%10
		if x >= width:
			continue
		for row in range(672,6144-17,16):
			var index := row*width+x
			if data.read(x,row) != 0 or data.read(x,row+16) == 0:
				continue
			var y := row
			while data.read(x,y) == 0:
				y += 1
			var region := region_at(x,y)
			var value := hash(Vector3i(x,y,terrain.map_seed))
			var height := 7+value%16 if region == 0 else 18
			if region in [0,1] and (value%3 == 0) == (region == 0) and data.read(x,y-height) == 0 and not nature.water.has_water(x,y-3):
				plants.add(Vector2i(x,y))
	seed_outer_plants(data)

func seed_outer_plants(data):
	# Direkt an möglichen Höhlenböden suchen, ohne die ganze Karte zu laden.
	for col in ceili(terrain.WIDTH/21.0):
		var x := col*21 + hash(Vector2i(col,terrain.map_seed))%10
		if x >= terrain.WIDTH:
			continue
		for band in range(12 if x < 6016 else 2,terrain.HEIGHT/512):
			var y: int = data.gallery(x,band).y
			var region := region_at(x,y)
			var value := hash(Vector3i(x,y,terrain.map_seed))
			if region not in [0,1] or (value%3 == 0) != (region == 0):
				continue
			if data.sample(x,y) != 0 and data.sample(x,y-1) == 0 and data.sample(x,y-18) == 0 and not nature.water.has_water(x,y-3):
				plants.add(Vector2i(x,y))

func seed_legacy_plants():
	# For older saves reconstruct natural galleries, excluding player-cut tunnels.
	var original = preload("res://environment/terrain.gd").new()
	original.materials.reset(terrain.map_seed)
	var generator = preload("res://environment/water_generator.gd").new()
	generator.terrain = original
	generator.rng = Worlds.generator(terrain.map_seed,terrain.profile,2)
	generator.generate_caves()
	seed_plants(original.materials)
	generator.free()
	original.free()


func uncover(point: Vector2i):
	var room = terrain.depths.grid.get(Vector2i(point.x/1000,point.y/256))
	if room != null:
		var offset: Vector2i = point-room.p
		if room.k == Deep.MINE and offset == Vector2i(95,-13):
			map_until = nature.clock+12
		if room.k == Deep.BONE and offset == Vector2i(0,5) and not collection.has(point):
			add_find(point,true)
			reveal_time[point] = nature.clock
	var key := point/Treasure.CELL
	if vaults.has(key):
		var center: Vector2i = vaults[key]
		var gap := (point-center).abs()
		if gap.x <= 40 and gap.y <= 23-maxi(0,gap.x-26):
			vaults.erase(key)
			chamber_index.add(center)
			chambers[center] = true
			Treasure.carve(terrain,center)
			var chest := center+Treasure.CHEST
			add_find(chest,4+hash(center)%3)
			reveal_time[chest] = nature.clock
			hint_until = -1
		elif gap.x < 73 and gap.y < 55:
			hint_until = nature.clock+2.0
	if point.y >= 1250 and point.x%5 == 0 and not collection.has(point) and not fossils.has(point):
		var tile := point/Treasure.GEM_CELL
		if point == Treasure.gem_anchor(tile,terrain.map_seed):
			add_find(point,1+hash(point)%3)
			reveal_time[point] = nature.clock
			return
	# A buried find is tied to one pixel in its stratum, never to exposed cave walls.
	if point.y < 1250 or point.x % 12 != 0:
		return
	var cell := Vector2i(point.x / 384, point.y / 144)
	if point != fossil_anchor(cell) or collection.has(point) or fossils.has(point):
		return
	add_find(point,true)
	reveal_time[point] = nature.clock

func draw_fossil(point: Vector2i):
	if terrain.is_solid(point.x,point.y):
		return
	var p := Vector2(point)
	var age: float = nature.clock - reveal_time.get(point, -10.0)
	if age < 1.6:
		for i in 8:
			var ray := Vector2.RIGHT.rotated(TAU*i/8)
			draw_line(p + ray*(7+age*7), p + ray*(12+age*7), Color(1,0.87,0.51,1-age/1.6),1.2)
	else:
		reveal_time.erase(point)
	var kind := find_kind(point)
	if kind >= 4:
		return
	var level := grade(point)
	if kind or level:
		var light: Color = Treasure.COLORS[kind] if kind else GRADE_COLORS[level]
		nature.request_light(p,light)
		glow(p,light,12)
		var star := p+Vector2(7,-7+sin(nature.clock*3))
		draw_line(star-Vector2(3,0),star+Vector2(3,0),light,1)
		draw_line(star-Vector2(0,3),star+Vector2(0,3),Color.WHITE,1)
	if kind:
		draw_set_transform(p)
		Treasure.icon(self,kind)
		draw_set_transform(Vector2.ZERO)
		return
	var bone: Color = GRADE_COLORS[level] if level else Color("#ebcc93")
	var shadow := Color("#70523f")
	if hash(point)%2:
		# Ammonite with a ribbed, tapering spiral.
		draw_circle(p, 9, shadow)
		var prev := p
		for i in range(1, 49):
			var axis := Vector2.RIGHT.rotated(i*0.28)
			var q := p + axis*i*0.18
			draw_line(prev,q,bone,1.3,true)
			if i > 22 and i%2 == 0:
				draw_line(q, q-axis.rotated(0.35)*3, Color("#c49562"),1)
			prev = q
	else:
		draw_line(p+Vector2(-12,1),p+Vector2(7,-1),bone,1.5)
		for j in 6:
			var root := p+Vector2(5-j*2.7,-1+j*0.3)
			for side in [-1,1]:
				draw_line(root, root+Vector2(-3,side*(6-j*0.6)),bone,1,true)
		draw_colored_polygon([p+Vector2(6,-5),p+Vector2(14,0),p+Vector2(6,3)],bone)
		draw_circle(p+Vector2(8,-2),1.3,shadow)
		for side in [-1,1]:
			draw_line(p+Vector2(-10,1),p+Vector2(-15,side*4),bone,2)

func region_at(x: int, y: int) -> int:
	var kind: int = terrain.depths.at(x,y)
	if kind >= 0:
		return [0,1,3,4,1,2,2,3,4,4,0,3][kind]
	return hash(Vector3i(floori(x/245.0), floori(y/340.0), terrain.map_seed)) % REGIONS.size()

# Zwölf Spalten pro Abschnitt. Nur die Gesteinskanten bleiben im Cache.
# Wasser, Ernte, Bauwerke und Licht werden beim Zeichnen neu geprüft.
const EDGE_TILE := Vector2i(252,256)
var edges := {}
var distant := false

func invalidate_edge(p: Vector2i):
	if p.y >= 672:
		edges.erase(p/EDGE_TILE)
		if p.y%EDGE_TILE.y == 0:
			edges.erase(p/EDGE_TILE + Vector2i.UP)

func scan_edges(key: Vector2i) -> Array:
	var result := []
	var data = terrain.materials
	var first := maxi(672,key.y*EDGE_TILE.y)
	var last := mini(terrain.HEIGHT-16,(key.y+1)*EDGE_TILE.y)
	for col in range(key.x*12,key.x*12+12):
		var x := col*21 + hash(Vector2i(col,terrain.map_seed))%10
		if x < 0 or x >= terrain.WIDTH:
			continue
		for row in range(first,last,16):
			var floor_edge: bool = data.read(x,row) == 0
			if floor_edge == (data.read(x,row+16) == 0):
				continue
			var y := row+1
			while (data.read(x,y) == 0) == floor_edge:
				y += 1
			result.append({x=x,y=y,floor_edge=floor_edge,value=hash(Vector3i(x,y,terrain.map_seed)),region=region_at(x,y)})
	return result

func visible_edges(area: Rect2) -> Array:
	var first := Vector2i((area.position/Vector2(EDGE_TILE)).floor()).max(Vector2i.ZERO)
	var last := Vector2i((area.end/Vector2(EDGE_TILE)).floor())
	var result := []
	for cx in range(first.x,last.x+1):
		for cy in range(first.y,last.y+1):
			var key := Vector2i(cx,cy)
			if not edges.has(key):
				if edges.size() >= 192:
					edges.erase(edges.keys()[0])
				edges[key] = scan_edges(key)
			result.append_array(edges[key])
	return result

# Godot behält die Zeichenbefehle der sichtbaren, unbewegten Formen.
# Alles, was dieser Durchgang nicht mehr zeichnet, verschwindet sofort.
var retained := {}
var visible_shapes := {}

func keep_shape(key: Vector3i, variant, paint: Callable):
	if visible_shapes.has(key):
		return
	var node: Node2D = retained.get(key)
	if node == null or node.get_meta("variant") != variant:
		node = Node2D.new()
		node.set_meta("variant",variant)
		node.draw.connect(paint.bind(node))
		add_child(node)
	else:
		retained.erase(key)
	visible_shapes[key] = node

func _draw():
	draw_visible()
	for node in retained.values():
		node.hide()
		node.queue_free()
	retained = visible_shapes
	visible_shapes = {}

func draw_visible():
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	if view.end.y < 680:
		return
	distant = nature.detail_level == 0 or get_canvas_transform().x.length() < 0.9
	draw_motes()
	for room in terrain.depths.nearby(view.grow(440)):
		if not terrain.is_solid(room.p.x,room.p.y-10):
			draw_biome(room)
	var built: Array[Rect2] = []
	for center: Vector2i in chamber_index.query(view.grow(50)):
		draw_chamber(center)
		built.append(Rect2(Vector2(center)-Vector2(41,24),Vector2(83,49)))
	for rig in get_tree().get_nodes_in_group("transport"):
		if view.grow(65).has_point(rig.global_position):
			var height := 65 if rig.mode == 0 else 28
			built.append(Rect2(rig.global_position-Vector2(29,height), Vector2(58,height+6)))
	for point: Vector2i in fossil_index.query(view.grow(20)):
		draw_fossil(point)
	# In der Ferne die bekannten Standorte nutzen, statt alle Höhlenkanten
	# erneut zu suchen. Die Umgebung der Spielfigur bleibt detailliert.
	if distant:
		var radius := Vector2(340,200)*float([0.65,1.0,1.6][nature.detail_level])
		var detail := Rect2(nature.player.position-radius,radius*2)
		draw_distant_plants(view,detail.grow(64),built)
		view = view.intersection(detail)
		if not view.has_area() or view.end.y < 680:
			return
	var bounds := view.grow(64)
	for edge in visible_edges(bounds):
		var x: int = edge.x
		var y: int = edge.y
		var p := Vector2(x,y)
		if not bounds.has_point(p) or built.any(func(area): return area.has_point(p)):
			continue
		var floor_edge: bool = edge.floor_edge
		var value: int = edge.value
		var region: int = edge.region
		var h := 7 + value%16
		if not floor_edge:
			if distant and value%3 != 0:
				continue
			if value % (4 if region == 4 else 19) == 0:
				dripstone(p, 1, h, value)
			elif value%7 == 2 and draw_cascade(x,y,value):
				continue
			elif value%9 == 1:
				drip(p, value)
			continue
		if nature.water.has_water(x, y-3):
			for i in 3:
				var drift := 3*sin(nature.clock*1.6+i+x)
				draw_line(p, p+Vector2(drift+4*i-4, -h+i*2), Color("#47bfa8"), 2)
			continue
		if region in [0,1] and (not plants.has(Vector2i(x,y)) or not nature.forage.ready_at(Vector2i(x,y),nature.clock)):
			continue
		match region:
			0:
				if value%3 != 0 or terrain.is_solid(x,y-h):
					continue
				var tint: Color = GEMS[(value >> 5)%GEMS.size()]
				if nature.forage.rare(Vector2i(x,y),terrain.map_seed):
					tint = Color("#d198ff")
					var star := p-Vector2(0,h+5)
					for ray in 3:
						var v := Vector2.UP.rotated(ray*PI/3)*4
						draw_line(star-v,star+v,Color("#ffe783"),1.5)
				nature.request_light(p+Vector2.UP*h*0.5,tint)
				glow(p+Vector2.UP*h*0.5, tint, h)
				for i in range(-1, 2):
					var length := h if i == 0 else 4+(value >> (4+i))%8
					crystal(p+Vector2.RIGHT*i*3, Vector2(i*5, -length), tint)
			1:
				if value%3 != 0 and not terrain.is_solid(x,y-18):
					mushroom(p, 0.8 + (value%7)*0.07, value)
			4:
				if value%5 == 0:
					dripstone(p, -1, h, value)

func draw_distant_plants(view: Rect2, detail: Rect2, built: Array[Rect2]):
	for cell: Vector2i in nature.forage.sites.query(view):
		if not plants.has(cell):
			continue
		if not nature.forage.ready_at(cell,nature.clock):
			continue
		var p := Vector2(cell)
		if not view.has_point(p) or detail.has_point(p) or built.any(func(area): return area.has_point(p)):
			continue
		if terrain.is_solid(cell.x,cell.y-1) or nature.water.has_water(cell.x,cell.y-3):
			continue
		var code := hash(Vector3i(cell.x,cell.y,terrain.map_seed))
		if region_at(cell.x,cell.y) == 0:
			var tint: Color = GEMS[(code >> 5)%GEMS.size()]
			var tip := p-Vector2(0,7+code%16)
			draw_line(p,tip,tint,4)
			draw_line(p,tip.lerp(p,0.3)+Vector2(5,0),tint.lightened(0.35),2)
		else:
			var cap: Color = [Color("#56f4e3"),Color("#ff8077"),Color("#bc91ff")][(code>>3)%3]
			draw_line(p,p+Vector2.UP*10,Color("#ffe7c0"),2)
			draw_texture_rect(nature.sky.cloud_disc,Rect2(p-Vector2(8,16),Vector2(16,8)),false,cap)

func draw_chamber(center: Vector2i):
	var chest := center+Treasure.CHEST
	var opened := collection.has(chest)
	var gold := Color("#ffd572")
	draw_set_transform(center)
	if is_ruin(center):
		gold = Color("#61f5ce")
		for row in 6:
			for col in range(-4,5):
				var tile := Vector2(col*8-4+(row%2)*4,17-row*6)
				if absf(tile.x) < 14 or row > 3 + hash(Vector2i(col,center.x))%3:
					continue
				draw_rect(Rect2(tile,Vector2(7,5)),Color("#375456") if (col+row)%2 else Color("#52686b"))
				draw_line(tile,tile+Vector2(6,0),Color("#75938b"))
		for side in [-1,1]:
			var base := Vector2(18*side,22)
			draw_rect(Rect2(base-Vector2(3,28),Vector2(6,28)),Color("#293d51"))
			for i in 3:
				var rune := base+Vector2(0,-23+i*7)
				draw_polyline([rune+Vector2(-2,-2),rune+Vector2(0,1),rune+Vector2(2,-2)],gold,1)
			glow(base-Vector2(0,23),gold,9)
	for side in [-1,1]:
		var x: int = side*31
		draw_rect(Rect2(x-3,-13,6,36),Color("#495062"))
		draw_rect(Rect2(x-2,-13,2,36),Color("#848aa0"))
		for y in [-15,18]:
			draw_rect(Rect2(x-5,y,10,5),Color("#92623e"))
			draw_rect(Rect2(x-5,y,10,1),gold)
		draw_line(Vector2(x,-15),Vector2(side*21,-21),Color("#b78550"),3)
		draw_circle(Vector2(side*23,2),2,gold)
	draw_line(Vector2(-21,-21),Vector2(21,-21),Color("#b78550"),3)
	draw_arc(Vector2(0,-5),11,0,TAU,32,Color("#b98851"),1)
	for i in 8:
		var axis := Vector2.RIGHT.rotated(i*TAU/8)
		draw_line(Vector2(0,-5)+axis*8,Vector2(0,-5)+axis*10,gold,1)
	draw_rect(Rect2(-13,12,26,11),Color("#643525"))
	draw_rect(Rect2(-12,13,24,7),Color("#b25c30"))
	draw_rect(Rect2(-13,10 if not opened else 6,26,4),gold.darkened(0.25))
	draw_rect(Rect2(-12,11,24,3),Color("#241a24") if opened else gold)
	for x in [-10,8]:
		draw_rect(Rect2(x,13,2,9),gold)
	if not opened:
		draw_rect(Rect2(-2,12,4,5),gold)
		glow(Vector2(0,-5),gold,14)
		nature.request_light(center,gold)
		draw_set_transform(Vector2(center)+Vector2(0,-5+sin(nature.clock*2)))
		Treasure.icon(self,find_kind(chest))
	draw_set_transform(Vector2.ZERO)

func mushroom(p: Vector2, scale_factor: float, code: int):
	var tint: Color = [Color("#56f4e3"), Color("#ff8077"), Color("#bc91ff")][(code>>3)%3]
	var pulse := 0.5+0.5*sin(nature.clock*1.7+p.x)
	draw_set_transform(p, 0, Vector2.ONE*scale_factor)
	var cap := Vector2(1,-10)
	nature.request_light(p+cap*scale_factor,tint)
	glow(cap,tint,12+pulse*2)
	keep_shape(Vector3i(int(p.x),int(p.y),1),Vector2(scale_factor,code%24),paint_cap.bind(p,scale_factor,tint))
	draw_spores(p,tint)
	draw_set_transform(Vector2.ZERO)

func paint_cap(item: Node2D, p: Vector2, scale_factor: float, tint: Color):
	var cap := Vector2(1,-10)
	item.draw_set_transform(p,0,Vector2.ONE*scale_factor)
	item.draw_colored_polygon([Vector2(-3,1),Vector2(-1,-5),Vector2(-2,-11),Vector2(3,-11),Vector2(2,-4),Vector2(3,1)], Color("#af8d96"))
	item.draw_line(Vector2(-1,0),Vector2(0,-9),Color("#ffe7c0"),2,true)
	item.draw_colored_polygon([Vector2(-3,-6),Vector2(4,-6),Vector2(1,-8)],Color("#f8be9f"))
	item.draw_colored_polygon([Vector2(-8,-10),Vector2(-5,-15),Vector2(-1,-18),Vector2(4,-17),Vector2(8,-13),Vector2(10,-10),Vector2(4,-8),Vector2(-4,-8)],tint.darkened(0.47))
	item.draw_colored_polygon([Vector2(-8,-10),Vector2(-4,-16),Vector2(0,-18),Vector2(4,-17),Vector2(7,-13),Vector2(9,-10),Vector2(1,-12)],tint)
	for i in range(-3,4):
		item.draw_line(Vector2(1,-9),cap+Vector2(i*2.6,-2+absf(i)*0.6),tint.lightened(0.52),0.7,true)
	for dot in [Vector2(-3,-14),Vector2(1,-16),Vector2(5,-13)]:
		item.draw_circle(dot,1.1,Color("#fff6dd"))
	item.draw_line(Vector2(-4,-15),Vector2(-1,-17),Color.WHITE,1,true)

func draw_spores(p: Vector2,tint: Color):
	for i in 3:
		var t := fposmod(nature.clock*0.18+i*0.37+p.x*0.03,1)
		draw_circle(Vector2(9*sin(i*7+p.x+t*3),-13-t*14),0.8,Color(tint,sin(t*PI)))

func dripstone(p: Vector2, side: int, height: int, code: int):
	# A wide root needs solid rock and enough room for the tip.
	for dx in [-4,0,4]:
		if not terrain.is_solid(int(p.x)+dx, int(p.y)-side*3):
			return
	var h := height + 5
	for dy in range(1,h+6):
		if terrain.is_solid(int(p.x), int(p.y)+side*dy):
			h = dy-6
			break
	if h < 10:
		return
	var tip := Vector2(code%5-2,h)
	keep_shape(Vector3i(int(p.x),int(p.y),side+4),tip,paint_stone.bind(p,side,tip))
	if side > 0:
		drip(p+tip,code)

func paint_stone(item: Node2D, p: Vector2, side: int, tip: Vector2):
	item.draw_set_transform(p,0,Vector2(1,side))
	var h := tip.y
	var ridge := Vector2(1,h*0.46)
	item.draw_colored_polygon([Vector2(-7,-3),Vector2(7,-3),Vector2(4,5),tip,Vector2(-3,7)],Color("#795748"))
	item.draw_colored_polygon([Vector2(-6,-2),Vector2(1,-2),ridge,tip,Vector2(-3,5)],Color("#bb926e"))
	item.draw_line(Vector2(-3,0),ridge-Vector2(2,0),Color("#e0c49b"),1.4,true)
	for i in 3:
		var w := 6-i*1.4
		item.draw_line(Vector2(-w,1+i*2),Vector2(w,2+i*2),Color("#987050"),1,true)

func draw_motes():
	var center: Vector2 = nature.player.position + Vector2.UP*17
	if center.y < 650:
		return
	var time: float = nature.clock
	var anchor := Vector2i((center/40).floor())
	for i in range(-3,4):
		for j in range(-2,3):
			var cell := anchor+Vector2i(i,j)
			var code := hash(cell)
			var p := Vector2(cell*40)+Vector2(code%40,(code>>8)%40)
			p += Vector2(sin(time*0.49+i+j)*8,cos(time*0.38+i-j)*6)
			var alpha := 1.0-smoothstep(28,108,p.distance_to(center))
			if alpha <= 0 or terrain.is_solid(int(p.x),int(p.y)) or nature.water.has_water(int(p.x),int(p.y)):
				continue
			alpha *= 0.47+0.28*sin(time*1.6+code%100)
			draw_circle(p,0.45+0.18*(code%3),Color(1,0.87,0.64,alpha),true,-1,true)

# Only draw a spring where an uninterrupted shaft ends in a pool.
func draw_cascade(x: int, y: int, code: int) -> bool:
	if x < 3 or x >= terrain.WIDTH-3:
		return false
	for bottom in range(y,mini(y+128,terrain.HEIGHT)):
		if nature.water.has_water(x,bottom):
			if bottom-y < 23 or not nature.water.has_water(x-2,bottom) or not nature.water.has_water(x+2,bottom):
				return false
			var pool := Vector2(x,bottom)
			var source := Vector2(x,y)
			var mist := Color("#a1efff")
			draw_line(source,pool,Color("#4cb1d64a"),4)
			for i in 9:
				var phase := fposmod(nature.clock*1.35+code%61+i*0.387,1)
				var pos := source.lerp(pool,phase*phase)
				pos.x += sin(i*4.3)*1.5
				mist.a = 0.32+0.38*phase
				draw_line(pos,pos+Vector2.UP*minf(pos.y-y,phase*8),mist,0.8,true)
				var spray := Vector2((i%5-2)*phase*4,-phase*(1-phase)*(9+i))
				draw_circle(pool+spray,1.3-phase,Color(0.75,0.94,1,1-phase))
			draw_line(pool-Vector2(6,0),pool+Vector2(6,0),Color("#c1f5ffad"),1)
			return true
		if terrain.is_solid(x,bottom) or nature.fluids.has(Vector2i(x,bottom)):
			return false
	return false

# Decorative drops never create water cells or wake a resting lake.
func drip(start: Vector2, code: int):
	var x := int(start.x)
	var y := int(start.y)
	if nature.water.has_water(x,y) or terrain.is_solid(x,y) or nature.fluids.has(Vector2i(x,y)):
		return
	var period := 2.4+(code%17)*0.14
	var t := fposmod(nature.clock+code%193*0.37,period)
	var blue := Color("#a0e5ff")
	if t < 0.8:
		draw_circle(start+Vector2.DOWN*t,1.4*t,blue)
		return
	t -= 0.8
	if t > 1.22:
		return
	var fall := 200*t*t
	for d in range(1,mini(161,ceili(fall)+1)):
		var wet: bool = nature.water.has_water(x,y+d)
		if not wet and not terrain.is_solid(x,y+d) and not nature.fluids.has(Vector2i(x,y+d)):
			continue
		var age := t-sqrt(d/200.0)
		if age < 0 or age > 0.32:
			return
		var hit := start+Vector2.DOWN*(d-1)
		blue.a = 1-age/0.32
		if wet:
			draw_line(hit-Vector2.RIGHT*age*22,hit+Vector2.RIGHT*age*22,blue,0.75)
		for side in [-1,1]:
			draw_circle(hit+Vector2(side*age*16,age*(age*108-32)),0.85,blue)
		return
	if fall < 160:
		var end := start+Vector2.DOWN*fall
		draw_line(end,end+Vector2.UP*(1+t*3),blue,1.2,true)

func crystal(p: Vector2, axis: Vector2, tint: Color):
	keep_shape(Vector3i(int(p.x),int(p.y),2),[axis,tint],paint_crystal.bind(p,axis,tint))

func paint_crystal(item: Node2D, p: Vector2, axis: Vector2, tint: Color):
	var side := axis.orthogonal().normalized()*2.6
	var ridge := p+axis*0.68
	item.draw_colored_polygon([p-side,ridge-side,ridge,p], tint)
	item.draw_colored_polygon([p,ridge,ridge+side,p+side],tint.darkened(0.42))
	item.draw_colored_polygon([ridge-side,p+axis,ridge+side,ridge],tint.lightened(0.55))
	item.draw_line(p-side,ridge-side,Color.WHITE,0.6,true)

func glow(p: Vector2, color: Color, radius: float):
	for i in 9:
		draw_circle(p, radius*(1.3-i*0.125), Color(color, 0.026+0.008*sin(nature.clock*2+p.x)))

var map_until := -1.0
var gas_timer := 0.0

func _physics_process(delta):
	var foot := Vector2i(nature.player.position)
	var r = terrain.depths.grid.get(Vector2i(foot.x/1000,foot.y/256))
	gas_timer = maxf(0,gas_timer-delta)
	if r == null:
		return
	var d: Vector2i = foot-r.p
	if r.k == Deep.GAS and abs(d.x)<125 and d.y in range(-32,3) and gas_timer <= 0:
		nature.player.take_damage(4)
		gas_timer = 1.0
	if r.k == Deep.RUIN and abs(d.x+106)<10 and abs(d.y)<4:
		var center: Vector2i = r.p+Vector2i(116,-23)
		if chambers.has(center):
			return
		chamber_index.add(center)
		chambers[center] = true
		var chest := center+Treasure.CHEST
		add_find(chest,4+hash(center)%3)
		reveal_time[chest] = nature.clock
		for x in range(r.p.x+78,r.p.x+85):
			for y in range(r.p.y-47,r.p.y):
				if terrain.get_terrain_material(x,y) == terrain.MaterialType.LEHM:
					terrain.set_terrain_material(x,y,terrain.MaterialType.LUFT)

func draw_biome(r):
	var p := Vector2(r.p)
	var gold := Color("#ffc76b")
	var bone := Color("#e2cd9b")
	match r.k:
		Deep.SPORE:
			for i in nature.forage.GIANT_OFFSETS:
				var base := Vector2i(r.p)+Vector2i(i,0)
				if nature.forage.open_site(nature,base) and nature.forage.ready_at(base,nature.clock):
					mushroom(p+Vector2(i,0),2.6+sin(i)*0.7,abs(i))
		Deep.GEM,Deep.POWER:
			var tint := Color("#85ecff") if r.k == Deep.GEM else Color("#bc88ff")
			for i in range(-3,4):
				var root := p+Vector2(-65+i*6,0)
				if terrain.is_solid(root.x,root.y):
					crystal(root,Vector2(i*6,-48+abs(i)*9),tint)
					glow(root+Vector2.UP*17,tint,24)
			nature.request_light(p+Vector2(-65,-25),tint)
		Deep.JUNGLE:
			for x in range(-110,111,17):
				var top := p+Vector2(x,-10)
				while top.y > p.y-140 and not terrain.is_solid(top.x,top.y):
					top.y -= 1
				if x == -8:
					draw_cascade(int(top.x),int(top.y)+1,37)
					continue
				for i in range(1,32+int(14*sin(x)),4):
					var leaf := top+Vector2(sin(i*0.2+x+nature.clock)*2,i)
					draw_line(leaf,leaf+Vector2.DOWN*5,Color("#43734a"),2)
					draw_line(leaf,leaf+Vector2(5 if i%8==1 else -5,3),Color("#8bce61"),3)
		Deep.GAS:
			for i in 55:
				var pos := p+Vector2((i*71)%250-125+4*sin(nature.clock+i),-4-fposmod(nature.clock*7+i*19,28))
				draw_circle(pos,6+i%7,Color("#b7ed462d"))
		Deep.MINE:
			for x in range(-126,80,10):
				draw_rect(Rect2(p+Vector2(x,-3),Vector2(6,3)),Color("#975534"))
			draw_line(p+Vector2(-126,-4),p+Vector2(80,-4),Color("#a8a6ac"),2)
			for x in [-111,-45,25]:
				draw_line(p+Vector2(x,0),p+Vector2(x,-52),Color("#814727"),5)
				draw_line(p+Vector2(x,-33),p+Vector2(x+16,-50),Color("#b88152"),3)
			draw_line(p+Vector2(-122,-51),p+Vector2(52,-51),Color("#a37047"),5)
			for x in [-78,-50]:
				var cart := p+Vector2(x,-8)
				for s in [-7,7]:
					draw_circle(cart+Vector2(s,0),3,Color("#9998a3"))
				draw_rect(Rect2(cart+Vector2(-11,-13),Vector2(22,11)),Color("#765453"))
				draw_line(cart+Vector2(-13,-14),cart+Vector2(13,-14),bone,2)
			if terrain.is_solid(p.x+95,p.y-13):
				draw_line(p+Vector2(91,-14),p+Vector2(98,-12),gold,4)
		Deep.BONE:
			for i in range(-14,15):
				var joint := p+Vector2(i*4,-19-8*cos(i*0.2))
				draw_circle(joint,2.4,bone)
				if abs(i)<7 and i%2==0:
					draw_arc(joint+Vector2(4,8),9,1.3,4.3,12,bone,2)
			draw_rect(Rect2(p+Vector2(52,-19),Vector2(19,10)),bone)
			draw_circle(p+Vector2(58,-16),2,Color("#463834"))
			for x in [-20,18]:
				draw_line(p+Vector2(x,-22),p+Vector2(x-8,-2),bone,4)
		Deep.RUIN:
			draw_line(p+Vector2(-115,-2),p+Vector2(-97,-2),gold,3)
			for x in [-125,-88,70]:
				for i in 6:
					draw_rect(Rect2(p+Vector2(x,-8*i-8),Vector2(12,7)),Color("#567375"))
				draw_line(p+Vector2(x-3,-48),p+Vector2(x+15,-48),gold,3)

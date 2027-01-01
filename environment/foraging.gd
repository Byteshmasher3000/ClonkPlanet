extends RefCounted

const G = preload("res://gameplay/item.gd").ItemType
const CROPS := [G.BEEREN,G.GETREIDE,G.HEILKRAUT]
const REGROW := {G.FROSTBLUME:210.0, G.BEEREN:90.0, G.GETREIDE:120.0, G.HEILKRAUT:150.0, G.LEUCHTPILZ:180.0}
const GIANT_OFFSETS := [-100,-36,50]
var giants := {}
var sites := preload("res://environment/spatial_index.gd").new()
var roots := {}
var picked := {}

func seed_surface(nature):
	roots.clear()
	var route = nature.get_parent().journey
	if route.current in [7,8,9]:
		return
	var rng := Worlds.generator(nature.terrain.map_seed,nature.terrain.profile,121)
	var index := 0
	for band in range(24,nature.terrain.WIDTH-50,48):
		var x := band + rng.randi_range(0,30)
		var y: int = nature.surface[x]
		if y > 780 or y < 16 or nature.water.has_water(x,y-1):
			continue
		var plant: int = CROPS[index%3]
		if route.current == 3 and index%2 == 0:
			plant = G.ELIXIER if index%10 == 0 else G.HEILKRAUT
		if route.current == 10:
			plant = G.LEUCHTPILZ
		roots[Vector2i(x,y)] = plant
		index += 1

func rebuild(caves):
	hint_frame = -1
	sites.cells.clear()
	giants.clear()
	for room in caves.terrain.depths.rooms:
		if room.k == caves.Deep.SPORE:
			for dx in GIANT_OFFSETS:
				var base: Vector2i = room.p + Vector2i(dx,0)
				giants[base] = true
				sites.add(base)
	for points in [roots,caves.plants]:
		for p in points:
			sites.add(p)

func crop(nature,p: Vector2i) -> int:
	if nature.season() == 3 and nature.temperature(p.x) < 0 and nature.terrain.biome(p.x) == 3 and hash(p)%4 == 0:
		return G.FROSTBLUME
	return roots[p]

func stage(p: Vector2i, clock: float) -> int:
	if ready_at(p,clock):
		return 3
	var left: float = picked[p]-clock
	return 0 if left > 70 else (1 if left > 35 else 2)

func ready_at(p: Vector2i, clock: float) -> bool:
	return not picked.has(p) or (picked[p] >= 0 and clock >= picked[p])

func rare(p: Vector2i, seed_id: int) -> bool:
	return hash(Vector3i(p.y,p.x,seed_id))%5 == 0

func open_site(nature,p: Vector2i) -> bool:
	return nature.terrain.is_solid(p.x,p.y) and not nature.terrain.is_solid(p.x,p.y-1) and not nature.water.has_water(p.x,p.y-3)

var hint_frame := -1
var hint_kind := -1

func nearby_kind(player) -> int:
	if Engine.get_process_frames() >= hint_frame:
		hint_frame = Engine.get_process_frames()+6
		hint_kind = nearest(player).kind
	return hint_kind

func nearest(player) -> Dictionary:
	var world = player.get_parent()
	var nature = world.get_node("Nature")
	var origin: Vector2 = nature.terrain.to_local(player.global_position)
	var distance := 25.0
	var point := Vector2i.ZERO
	var kind := -1
	for p: Vector2i in sites.query(Rect2(origin-Vector2(25,25),Vector2(50,50))):
		var d := origin.distance_to(Vector2(p))
		if d >= distance or not ready_at(p,nature.clock) or not open_site(nature,p):
			continue
		if roots.has(p):
			kind = crop(nature,p)
		elif giants.has(p) or nature.caves.region_at(p.x,p.y) == 1:
			kind = G.LEUCHTPILZ
		else:
			kind = G.STERNKRISTALL if rare(p,nature.terrain.map_seed) or nature.terrain.depths.at(p.x,p.y) == nature.caves.Deep.POWER else G.LICHTKRISTALL
		distance = d
		point = p
	return {kind=kind, point=point}

func gather(player) -> String:
	var world = player.get_parent()
	var nature = world.get_node("Nature")
	var site := nearest(player)
	var point: Vector2i = site.point
	var kind: int = site.kind
	if kind < 0:
		return ""
	hint_frame = -1
	if player.slot_for(kind) < 0:
		return "Inventar voll"
	var item = world.spawn_item(kind,player.global_position)
	if not player.store_item(item):
		item.queue_free()
		return "Inventar voll"
	if REGROW.has(kind):
		var seasonal: float = [1.0,0.8,1.25,2.5][nature.season()] if roots.has(point) and kind != G.FROSTBLUME else 1.0
		picked[point] = nature.clock + REGROW[kind] * seasonal * (0.5 if world.research.has("botany") else 1.0)
	else:
		picked[point] = -1.0
	return "+1 " + world.get_node("HUD").rooms.ITEMS[kind]

func draw(nature, view: Rect2):
	for p: Vector2i in sites.query(view):
		if not roots.has(p) or not open_site(nature,p):
			continue
		var base := Vector2(p)
		var ripe := ready_at(p,nature.clock)
		var h: int = [3,6,9,12][stage(p,nature.clock)]
		for i in [-1,0,1]:
			var tip := base + Vector2(i*5,-h+absi(i)*3)
			nature.draw_line(base,tip,Color("#376338"),2)
			nature.draw_circle(tip+Vector2.DOWN*2,2.4,Color("#82ba45"))
			if not ripe:
				continue
			match crop(nature,p):
				G.ELIXIER:
					for side in [-1,1]:
						nature.draw_circle(tip+Vector2(side*2,-2),3,Color("#ce6be7"))
					nature.draw_circle(tip,2,Color("#ffce60"))
				G.LEUCHTPILZ:
					nature.draw_circle(tip,6,Color(0.1,1,0.9,0.24))
					nature.draw_circle(tip,3,Color("#5fffe3"))
					nature.draw_circle(tip+Vector2.UP,1,Color.WHITE)
				G.FROSTBLUME:
					for j in 6:
						nature.draw_circle(tip+Vector2.RIGHT.rotated(j*TAU/6)*3,1.7,Color("#88e8ff"))
					nature.draw_circle(tip,2,Color.WHITE)
				G.BEEREN:
					nature.draw_circle(tip,3,Color("#8b2846"))
					nature.draw_circle(tip-Vector2.ONE,2,Color("#ff6269"))
				G.GETREIDE:
					nature.draw_line(tip,tip+Vector2(i,-6),Color("#f9bd40"),3)
					nature.draw_line(tip,tip+Vector2(-2,-4),Color("#fff08b"),1)
				G.HEILKRAUT:
					for side in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
						nature.draw_circle(tip+side*2,1.6,Color("#ecffeb"))
					nature.draw_circle(tip,1.3,Color("#ffbb47"))

func valid(data,terrain) -> bool:
	if not data is Dictionary:
		return false
	for p in data:
		if not p is Vector2i or not terrain.is_inside(p.x,p.y) or not data[p] is float or not is_finite(data[p]):
			return false
	return true

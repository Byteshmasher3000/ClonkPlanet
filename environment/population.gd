extends Node2D

const Walker = preload("res://environment/walker.gd")
const TOWNS := ["Weidenau","Hellergrund","Kupferhain","Falkenruh"]
const House = preload("res://environment/town_house.gd")
var villages := []
var houses := []
var relations := [0,0,0,0]

func build_houses():
	for house in houses:
		house.free()
	houses.clear()
	# Vor die Baumkronen, hinter den Spieler zeichnen.
	world.move_child(self,-1)
	for village in villages:
		for shop in [true,false]:
			var house := House.new()
			house.setup(self,village,shop)
			world.add_child(house)
			world.move_child(house,get_index())
			houses.append(house)

func doorway():
	for house in houses:
		if absf(player.position.x-house.position.x) <= 12 and dry(int(house.position.x)):
			house.align_ground()
			if absf(player.position.y-house.position.y) <= 12:
				return house
	return null

var next_visit := 0.0
var visit := 0
var elapsed := 0.0
@onready var world = get_parent()
@onready var nature = $"../Nature"
@onready var player = $"../Player"

func dry(x: int) -> bool:
	if x < 5 or x >= nature.surface.size()-5:
		return false
	var y: int = nature.surface[x]
	return y > 32 and y < 720 and not nature.water.has_water(x,y-1) and not nature.fluids.has(Vector2i(x,y-1))

func _ready():
	z_index = -1

func occupied_sites() -> PackedFloat32Array:
	var sites := PackedFloat32Array()
	for group in ["buildings","transport","carts","fluid_stations","power_poles"]:
		for object in get_tree().get_nodes_in_group(group):
			sites.append(object.position.x)
	return sites

func clear_site(x: int, margin: int, sites: PackedFloat32Array) -> bool:
	for site in sites:
		if absf(x-site) < margin:
			return false
	return true

func site_score(x: int, sites: PackedFloat32Array, trees: Array) -> float:
	if not clear_site(x,121,sites):
		return INF
	for mark in world.terrain.landmarks:
		if absf(x-mark) < 166:
			return INF
	var score := 0.0
	for dx in range(-59,60):
		if not dry(x+dx):
			return INF
		var slope := absi(nature.surface[x+dx]-nature.surface[x+dx-1])
		if slope > 3:
			return INF
		score += slope
	for tree in trees:
		if absf(x-tree.position.x)<62:
			score += 20
	return score

func spawn(role: int, x: int, code: int):
	var actor := Walker.new()
	actor.role = role
	actor.home = x
	actor.code = code
	actor.position = Vector2(x,nature.surface[x])
	add_child(actor)
	return actor

func generate():
	var rng := Worlds.generator(world.terrain.map_seed,world.terrain.profile,70)
	next_visit = nature.clock+rng.randf_range(70,115)
	visit = 0
	generate_villages(rng)
	seed_trader_and_animals(rng)

func generate_villages(rng: RandomNumberGenerator, first := 0):
	var sites := occupied_sites()
	var trees := get_tree().get_nodes_in_group("trees")
	for region in range(first,ceili(world.terrain.WIDTH/6000.0)):
		if villages.any(func(v): return v.x/6000 == region):
			continue
		var zone := region%4
		var best := INF
		var center := -1
		for x in range(940+region*6000,mini(5800+region*6000,world.terrain.WIDTH-70),2 if world.terrain.profile == Worlds.OCEAN else 12):
			var score := site_score(x,sites,trees)+rng.randf_range(0,14)
			if score < best:
				best = score
				center = x
		if center < 0:
			continue
		villages.append(Vector2i(center,zone))
		spawn(Walker.VILLAGER,center,zone*2+rng.randi_range(0,1))
	build_houses()

func near_village(x: int) -> bool:
	for village in villages:
		if absi(x-village.x) < 225:
			return true
	return false

func seed_trader_and_animals(rng: RandomNumberGenerator):
	# A trader also covers the starting area, including small starting islands.
	for x in range(120,50,-1):
		if dry(x):
			spawn(Walker.MERCHANT,x,0)
			break
	for start in range(370,world.terrain.WIDTH,ceili(world.terrain.WIDTH/5.0)):
		for attempt in 14:
			var x := start+rng.randi_range(0,170)
			if dry(x) and not near_village(x):
				spawn(Walker.HARE if rng.randf()<0.58 else Walker.FOX,x,rng.randi_range(0,9999))
				break

func encounter():
	if nature.weather == 2 or player.is_dead or player.inside or player.position.y > 720:
		return
	for npc in get_children():
		if npc.role == Walker.GUEST and not npc.is_queued_for_deletion():
			return
	var rng := Worlds.generator(world.terrain.map_seed,world.terrain.profile,500+visit)
	var sites := occupied_sites()
	# Beide Seiten ohne doppelte Versuche absuchen, auch auf schmalen Inseln.
	var start := rng.randi_range(0,151)
	var speakers := get_tree().get_nodes_in_group("speakers")
	for attempt in 152:
		var slot := (start+attempt*37)%152
		var x := roundi(player.position.x)+(55+slot%76)*(1 if slot<76 else -1)
		if dry(x) and absf(nature.surface[x]-player.position.y)<46 and clear_site(x,48,sites):
			if houses.any(func(h): return absf(h.position.x-x)<28) or speakers.any(func(n): return absf(n.position.x-x)<22):
				continue
			var guest = spawn(Walker.GUEST,x,rng.randi_range(0,9999))
			guest.departure = nature.clock+75
			visit += 1
			next_visit = nature.clock+rng.randf_range(210,330)
			return

func _process(delta):
	if nature.surface.is_empty() or world.get_node("Coop").joining:
		return
	elapsed += delta
	if elapsed < 0.05:
		return
	if nature.clock >= next_visit:
		next_visit = nature.clock+8
		encounter()
	var view := (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(96)
	for npc in get_children():
		npc.pending_time += minf(elapsed,0.15)
		# Keep conversations and timed guests responsive even off screen.
		if npc.role != Walker.GUEST and npc.pending_time < 0.25 and not view.has_point(npc.global_position) and npc.position.distance_squared_to(player.position) > 160*160:
			continue
		npc.advance(npc.pending_time)
		npc.pending_time = 0.0
	for house in houses:
		if view.has_point(house.position):
			house.align_ground()
	elapsed = 0
	queue_redraw()

func nearby():
	var result = null
	var reach := 26.0 * 26.0
	for npc in get_tree().get_nodes_in_group("speakers"):
		if npc.get_parent() != self or not npc.visible or npc.is_queued_for_deletion():
			continue
		var d: float = player.position.distance_squared_to(npc.position)
		if d < reach and absf(player.position.y-npc.position.y)<12:
			reach = d
			result = npc
	return result

func snapshot() -> Dictionary:
	var people := []
	for npc in get_children():
		if not npc.is_queued_for_deletion():
			people.append([npc.role,npc.home,npc.code,npc.position.x,npc.facing,npc.departure,npc.helped])
	return {relations=relations.duplicate(),villages=villages.duplicate(),people=people,visit=visit,next=next_visit}

func valid(data) -> bool:
	if not data is Dictionary or not data.get("villages") is Array or not data.get("people") is Array:
		return false
	if data.villages.size()>7 or data.people.size()>64 or not data.get("visit") is int or data.visit<0:
		return false
	if not data.get("next") is float or not is_finite(data.next) or data.next<0:
		return false
	var ranks = data.get("relations",[0,0,0,0])
	if not ranks is Array or ranks.size()!=4 or not ranks.all(func(r): return r is int and r in range(3)):
		return false
	for v in data.villages:
		if not v is Vector2i or v.x<70 or v.x>=world.terrain.WIDTH-70 or v.y not in range(4):
			return false
	for a in data.people:
		if not a is Array or a.size()!=7 or not a[0] is int or a[0] not in range(5):
			return false
		if not a[1] is int or a[1]<5 or a[1]>=world.terrain.WIDTH-5 or not a[2] is int or a[2]<0 or a[2]>9999:
			return false
		if not a[3] is float or not is_finite(a[3]) or a[3]<4 or a[3]>=world.terrain.WIDTH-4 or a[4] not in [-1,1]:
			return false
		if not a[5] is float or not is_finite(a[5]) or not a[6] is bool:
			return false
	return true

func sync(data: Dictionary):
	relations = data.get("relations",[0,0,0,0]).duplicate()
	if data.people.size() != get_child_count() or villages != data.villages:
		restore(data)
		return
	for i in data.people.size():
		var a = data.people[i]
		var npc = get_child(i)
		if npc.role != a[0] or npc.code != a[2]:
			restore(data)
			return
		npc.walking = npc.position.x != a[3]
		npc.stride += absf(npc.position.x-a[3])*0.35
		npc.position = Vector2(a[3],nature.surface[roundi(a[3])])
		npc.visible = npc.can_stand(roundi(a[3]))
		npc.facing = a[4]
		npc.helped = a[6]
		npc.queue_redraw()
	visit = data.visit
	next_visit = data.next
	queue_redraw()

func restore(data: Dictionary):
	for npc in get_children():
		npc.free()
	relations = data.get("relations",[0,0,0,0]).duplicate()
	villages.clear()
	if data.is_empty():
		generate()
	else:
		villages = data.villages.duplicate()
		build_houses()
		next_visit = data.next
		visit = data.visit
		var legacy := not data.has("relations")
		var animals := 0
		if legacy:
			for v in villages:
				spawn(Walker.VILLAGER,v.x,v.y*2)
		for a in data.people:
			if legacy:
				# Alte Hinweisgeber und Dorfhändler ziehen in die Häuser um.
				if a[0] == Walker.VILLAGER or (a[0] == Walker.MERCHANT and a[2] != 0):
					continue
				if a[0] >= Walker.HARE:
					animals += 1
					if animals%2 == 0:
						continue
			if a[0] >= Walker.HARE and get_children().filter(func(child): return child.role >= Walker.HARE).size() >= 5:
				continue
			var npc = spawn(a[0],a[1],a[2])
			npc.position.x = a[3]
			npc.position.y = nature.surface[roundi(a[3])]
			npc.facing = a[4]
			npc.departure = a[5]
			npc.helped = a[6]
	queue_redraw()

func _draw():
	var view := get_canvas_transform().affine_inverse()*get_viewport_rect()
	if view.position.y>800 or view.end.y<0 or nature.surface.is_empty():
		return
	for v in villages:
		if v.x<view.position.x-90 or v.x>view.end.x+90:
			continue
		if dry(v.x):
			var p := Vector2(v.x,nature.surface[v.x])
			draw_line(p,p+Vector2.UP*52,Color("#714128"),3)
			draw_rect(Rect2(p-Vector2(29,55),Vector2(58,14)),Color("#cf9654"))
			draw_rect(Rect2(p-Vector2(28,54),Vector2(56,12)),Color("#613722"))
			draw_string(ThemeDB.fallback_font,p-Vector2(28,45),TOWNS[v.y],HORIZONTAL_ALIGNMENT_CENTER,56,8,Color("#ffe498"))

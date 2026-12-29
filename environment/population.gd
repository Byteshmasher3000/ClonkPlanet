extends Node2D

const Walker = preload("res://environment/walker.gd")
const TOWNS := ["Weidenau","Hellergrund","Kupferhain","Falkenruh"]
var villages := []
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
	next_visit = nature.clock+rng.randf_range(24,44)
	visit = 0
	var sites := occupied_sites()
	var trees := get_tree().get_nodes_in_group("trees")
	for zone in 4:
		var best := INF
		var center := -1
		for x in range(940+zone*1250,2080+zone*1250,2 if world.terrain.profile == Worlds.OCEAN else 12):
			var score := site_score(x,sites,trees)+rng.randf_range(0,14)
			if score < best:
				best = score
				center = x
		if center < 0:
			continue
		villages.append(Vector2i(center,zone))
		spawn(Walker.VILLAGER,center-34,zone*2)
		spawn(Walker.VILLAGER,center+34,zone*2+1)
		spawn(Walker.MERCHANT,center,zone+1)
	# A trader also covers the starting area, including small starting islands.
	for x in range(120,50,-1):
		if dry(x):
			spawn(Walker.MERCHANT,x,0)
			break
	for start in range(90,5800,210):
		for attempt in 14:
			var x := start+rng.randi_range(0,170)
			if dry(x):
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
			if speakers.any(func(n): return absf(n.position.x-x)<22):
				continue
			var guest = spawn(Walker.GUEST,x,rng.randi_range(0,9999))
			guest.departure = nature.clock+75
			visit += 1
			next_visit = nature.clock+rng.randf_range(100,175)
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
	return {villages=villages.duplicate(),people=people,visit=visit,next=next_visit}

func valid(data) -> bool:
	if not data is Dictionary or not data.get("villages") is Array or not data.get("people") is Array:
		return false
	if data.villages.size()>4 or data.people.size()>64 or not data.get("visit") is int or data.visit<0:
		return false
	if not data.get("next") is float or not is_finite(data.next) or data.next<0:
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
	villages.clear()
	if data.is_empty():
		generate()
	else:
		villages = data.villages.duplicate()
		next_visit = data.next
		visit = data.visit
		for a in data.people:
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
		var snowy: bool = world.terrain.biome(v.x)==3
		for side in [-1,1]:
			var x: int = v.x+side*35
			if not dry(x):
				continue
			var y: int = nature.surface[x]
			for j in range(x-24,x+25):
				y = mini(y,nature.surface[j])
			draw_set_transform(Vector2(x,y))
			var roof: Color = [Color("#ac5033"),Color("#31747a"),Color("#8d4148"),Color("#42628a")][(v.y+int(side>0))%4]
			var h := 29 if side<0 else 37
			for j in range(-23,24):
				draw_line(Vector2(j,0),Vector2(j,clampi(nature.surface[x+j]-y,0,28)),Color("#584336"),1)
			draw_rect(Rect2(-23,-h,46,h),Color("#e7ba77"))
			for j in [-22,-7,5,20]:
				draw_rect(Rect2(j,-h,3,h),Color("#6c4335"))
			draw_rect(Rect2(-5,-19,10,19),Color("#493237"))
			draw_circle(Vector2(2,-9),1,Color.GOLD)
			for j in [-14,14]:
				draw_rect(Rect2(j-5,-21,10,12),Color("#573733"))
				draw_rect(Rect2(j-4,-20,8,9),Color("#ffce68") if nature.daylight<0.7 else Color("#6095a3"))
				draw_line(Vector2(j,-20),Vector2(j,-11),Color("#563531"),1)
			draw_rect(Rect2(10,-h-16,6,14),Color("#804b40"))
			for j in 4:
				var t := fposmod(nature.clock*0.28+j*0.25,1.0)
				draw_circle(Vector2(13-t*(8+nature.wind*12)+2*sin(t*8),-h-17-t*21),2+t*3,Color(0.82,0.86,0.91,0.45*(1-t)))
			draw_colored_polygon([Vector2(-28,-h),Vector2(0,-h-17),Vector2(28,-h)],roof)
			for edge in [-28,28]:
				draw_line(Vector2(edge,-h),Vector2(0,-h-17),Color("#ecfaff") if snowy else roof.lightened(0.24),3)
			draw_rect(Rect2(-27,-h,54,3),Color("#5e3931"))
			draw_set_transform(Vector2.ZERO)
		if dry(v.x):
			var p := Vector2(v.x,nature.surface[v.x])
			draw_line(p,p+Vector2.UP*44,Color("#714128"),3)
			draw_rect(Rect2(p-Vector2(28,46),Vector2(56,12)),Color("#613722"))
			draw_string(ThemeDB.fallback_font,p-Vector2(28,37),TOWNS[v.y],HORIZONTAL_ALIGNMENT_CENTER,56,8,Color("#ffe498"))

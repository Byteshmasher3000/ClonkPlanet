extends RefCounted

const Ground = preload("res://environment/terrain.gd").MaterialType
const SEASONS := ["Frühling","Sommer","Herbst","Winter"]
const EVENTS := ["","Starkregen","Schneesturm","Erdbeben"]
var nature
var terrain
var stumps := {}
var snow := {}
var survey := {}
var cracks := {}
var next_collapse := 0.0
var rubble := {}

func roof_span() -> int:
	return 32 if hazard == 3 else 52
var next_event := 210.0
var hazard := 0
var until := 0.0
var epicenter := Vector2i.ZERO
var next_seed := 42.0

func setup(owner):
	nature = owner
	terrain = owner.terrain
	terrain.excavated.connect(check_later)

func notify(message: String):
	var hud = nature.get_node("../HUD")
	hud.notification.text = message
	hud.notification_time = 4.0

func remember_tree(x: int):
	if x > 10 and x < terrain.WIDTH-10:
		stumps[x] = nature.clock + 90.0 + hash(x)%61

func sprout(x: int) -> bool:
	if x < 24 or x >= terrain.WIDTH-24 or nature.season() == 3:
		return false
	var y: int = nature.surface[x]
	if y < 70 or y > 740 or terrain.get_terrain_material(x,y) not in [Ground.GRAS,Ground.ERDE,Ground.SCHNEE]:
		return false
	if nature.water.has_water(x,y-1) or nature.fluids.has(Vector2i(x,y-1)):
		return false
	for group in ["trees","buildings","transport"]:
		for node in nature.get_tree().get_nodes_in_group(group):
			if absf(node.position.x-x) < (38 if group == "trees" else 54) and absf(node.position.y-y) < 70:
				return false
	var tree = nature.get_parent().spawn_tree(x,y)
	tree.growth = 0.08
	return true

func forest():
	if nature.season() == 3:
		return
	for x in stumps.keys():
		if nature.clock >= stumps[x]:
			stumps.erase(x)
			sprout(x)
			return
	if nature.clock < next_seed:
		return
	next_seed = nature.clock + (36 if nature.season() == 0 else 75)
	var trees: Array = nature.get_tree().get_nodes_in_group("trees")
	if trees.size() >= 112:
		return
	var x := randi_range(50,terrain.WIDTH-50)
	if not trees.is_empty():
		var mature := trees.filter(func(tree): return tree.growth >= 1.0 and not tree.is_falling and not tree.burning and not tree.is_cut)
		if mature.is_empty():
			return
		for attempt in 5:
			var parent = mature.pick_random()
			x = roundi(parent.position.x) + (randi_range(42,78) if randi()%2 else -randi_range(42,78))
			if sprout(x):
				return
		return
	sprout(x)

func snowfall(x: int):
	if snow.size() >= 12000:
		return
	var p := Vector2i(x,nature.surface[x]-1)
	if p.y < 1 or p.y > 700 or nature.occupied(p) or not nature.water.can_flow_to(p):
		return
	if nature.water.has_water(x,p.y-1) or snow.has(p+Vector2i.DOWN*5):
		return
	terrain.set_terrain_material(x,p.y,Ground.SCHNEE)
	snow[p] = true

func melt():
	var count := 0
	for p in snow.keys():
		if terrain.get_terrain_material(p.x,p.y) != Ground.SCHNEE:
			snow.erase(p)
			continue
		if nature.temperature(p.x) > 0 and not terrain.is_solid(p.x,p.y-1):
			nature.thaw(p)
			count += 1
			if count >= 32:
				break

# Coalesce many excavated pixels into one roof survey per section.
func check_later(p: Vector2i):
	if p.y >= 800 and survey.size() < 128:
		survey[Vector2i(p.x >> 4,p.y >> 4)] = p

func unsupported(p: Vector2i, span: int) -> bool:
	if p.y < 800 or p.x < span or p.x >= terrain.WIDTH-span:
		return false
	if terrain.get_terrain_material(p.x,p.y) not in [Ground.ERDE,Ground.STEIN]:
		return false
	for rig in nature.get_tree().get_nodes_in_group("mine_sections"):
		var delta := Vector2i(rig.position)-p
		if not rig.is_queued_for_deletion() and rig.mode == rig.Mode.LINING and absi(delta.x) <= 32 and delta.y in range(0,65):
			return false
	for center in nature.caves.chambers:
		if absi(center.x-p.x) <= 48 and absi(center.y-p.y) <= 36:
			return false
	for dx in range(-span,span+1):
		if terrain.is_solid(p.x+dx,p.y+9):
			return false
	return not terrain.is_solid(p.x,p.y+1)

func inspect_roof(origin: Vector2i):
	if nature.clock < next_collapse or not cracks.is_empty():
		return
	var p := origin
	for i in 56:
		if terrain.is_solid(p.x,p.y):
			if not unsupported(p, roof_span()):
				return
			cracks[p] = nature.clock + 7.0
			if Vector2(p).distance_to(nature.player.position) < 450:
				notify("Decke bricht! Stollenverkleidung setzen")
			return
		p.y -= 1

func collapse(p: Vector2i):
	if not unsupported(p,roof_span()):
		return
	next_collapse = nature.clock + 90.0
	for dx in range(-23,24):
		for dy in range(0,15-absi(dx)/2):
			var q := p+Vector2i(dx,-dy)
			if terrain.get_terrain_material(q.x,q.y) in [Ground.ERDE,Ground.STEIN]:
				terrain.set_terrain_material(q.x,q.y,Ground.SAND)
				rubble[q] = true

# Unterste Reihe zuerst bewegen, damit die Schicht im freien Fall zusammenbleibt.
func drop_rubble():
	if rubble.is_empty():
		return
	var cells := rubble.keys()
	cells.sort_custom(func(a,b): return a.y > b.y)
	rubble.clear()
	for p in cells:
		if terrain.get_terrain_material(p.x,p.y) != Ground.SAND:
			continue
		var dest: Vector2i = p
		for i in 6:
			var below := dest + Vector2i.DOWN
			if not nature.water.can_flow_to(below) or nature.occupied(below):
				break
			dest = below
		if dest == p:
			nature.loose[p] = true
			continue
		terrain.set_terrain_material(p.x,p.y,Ground.LUFT)
		terrain.set_terrain_material(dest.x,dest.y,Ground.SAND)
		rubble[dest] = true

func begin_event(kind: int, point: Vector2i):
	hazard = kind
	epicenter = point
	until = nature.clock + 18.0
	next_event = until + randf_range(190.0,310.0)
	notify("Warnung · " + EVENTS[kind] + " in 5 s")

func tick():
	if hazard == 0 and nature.clock >= next_event:
		var point := Vector2i(nature.player.position)
		var x := clampi(point.x,40,terrain.WIDTH-41)
		var kind := 3 if point.y >= 800 else (2 if nature.temperature(x) <= 0 else 1)
		begin_event(kind,Vector2i(x,clampi(point.y,0,terrain.HEIGHT-1)))
	if hazard and nature.clock >= until:
		hazard = 0
	if hazard and until-nature.clock <= 13:
		if hazard == 3:
			if nature.step % 8 == 0:
				for dx in range(-90,91,15):
					check_later(epicenter + Vector2i(dx,-12))
		else:
			if nature.weather != 2:
				nature.weather = 2
				nature.remaining = until-nature.clock
			for i in (14 if hazard == 2 else 1):
				var x := clampi(epicenter.x+randi_range(-100,100),1,terrain.WIDTH-2)
				if hazard == 2:
					snowfall(x)
				elif nature.water.water_pixels.size() < nature.water.MAX_WATER_PIXELS-1024:
					nature.water.rainfall(x,randi_range(4,32))
	for key in survey.keys().slice(0,4):
		inspect_roof(survey[key])
		survey.erase(key)
	for p in cracks.keys():
		if not unsupported(p,roof_span()):
			cracks.erase(p)
		elif nature.clock >= cracks[p]:
			cracks.erase(p)
			collapse(p)
	if nature.step % 8 == 0:
		forest()
		melt()

func draw_warning():
	for p in cracks:
		var start := Vector2(p)
		for i in range(-5,6):
			var fall := fposmod(nature.clock*22+i*11,24)
			var offset := Vector2(i*4,fall)
			var stone := i % 3 == 0
			var tint := Color("#d59359") if stone else Color("#edd4aa",1.0-fall/24)
			nature.draw_rect(Rect2(start+offset,Vector2.ONE*(2 if stone else 1)),tint)
		nature.draw_string(ThemeDB.fallback_font,start+Vector2(-6,11),"%ds" % ceili(cracks[p]-nature.clock),HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("#ffcf72"))

func snapshot() -> Dictionary:
	return {stumps=stumps.duplicate(),snow=snow.duplicate(),cracks=cracks.duplicate(),next=next_event,
		seed_at=next_seed,hazard=hazard,end_time=until,point=epicenter,
		next_collapse=next_collapse,rubble=rubble.duplicate()}

func valid(data) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	var cooldown = data.get("next_collapse",0.0)
	if not cooldown is float or not is_finite(cooldown) or cooldown < 0:
		return false
	var falling = data.get("rubble",{})
	if not falling is Dictionary or falling.size() > 9000:
		return false
	for p in falling:
		if not p is Vector2i or not terrain.is_inside(p.x,p.y) or falling[p] != true:
			return false
	for key in ["next","seed_at","end_time"]:
		if not data.get(key) is float or not is_finite(data[key]) or data[key] < 0:
			return false
	if not data.get("hazard") is int or data.hazard not in range(4) or not data.get("point") is Vector2i:
		return false
	if not terrain.is_inside(data.point.x,data.point.y):
		return false
	for key in ["snow","cracks","stumps"]:
		if not data.get(key) is Dictionary or data[key].size() > {"snow":12000,"cracks":12,"stumps":terrain.WIDTH}[key]:
			return false
		for p in data[key]:
			if key == "stumps":
				if not p is int or p < 0 or p >= terrain.WIDTH:
					return false
			elif not p is Vector2i or not terrain.is_inside(p.x,p.y):
				return false
			var value = data[key][p]
			if key == "snow":
				if value != true:
					return false
			elif not value is float or not is_finite(value):
				return false
	return true

func restore(data: Dictionary):
	next_collapse = data.get("next_collapse",0.0)
	rubble = data.get("rubble",{}).duplicate()
	survey.clear()
	stumps = data.get("stumps",{}).duplicate()
	snow = data.get("snow",{}).duplicate()
	cracks = data.get("cracks",{}).duplicate()
	next_event = data.get("next",nature.clock+210.0)
	next_seed = data.get("seed_at",nature.clock+42.0)
	hazard = data.get("hazard",0)
	until = data.get("end_time",0.0)
	epicenter = data.get("point",Vector2i.ZERO)

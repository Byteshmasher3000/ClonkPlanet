extends Node2D

const G = preload("res://data/goods.gd").ItemType
enum { HARE, DEER, BOAR, WOLF, BEAR, FOX, SHEEP, COW, HEN, FISH, SHARK, BAT, WORM, BEETLE }
const NAMES := ["Hase","Reh","Wildschwein","Wolf","Bär","Fuchs","Schaf","Kuh","Huhn","Fisch","Hai","Fledermaus","Höhlenwurm","Kristallkäfer"]
const PRODUCTS := {SHEEP:G.WOLLE,COW:G.MILCH,HEN:G.EI,FISH:G.FISCH,BEETLE:G.STERNKRISTALL}
const PREY := [HARE,DEER,SHEEP,HEN]
const LIMIT := 196
const WILD_LIMIT := 60

# Dormant wild populations use per-chunk records. Farm animals remain
# available to production. Save games and LAN keep the existing schema.
var cold := {}
var cold_count := 0
var cold_species := {}

func reset_cold():
	cold.clear()
	cold_count = 0
	cold_species.clear()

func all_animals() -> Array:
	var result := beasts.duplicate()
	for bytes in cold.values():
		result.append_array(bytes_to_var(bytes.decompress_dynamic(1048576,FileAccess.COMPRESSION_DEFLATE)))
	return result

func wake_chunk(key: Vector2i):
	if not cold.has(key):
		return
	var group: Array = bytes_to_var(cold[key].decompress_dynamic(1048576,FileAccess.COMPRESSION_DEFLATE))
	cold.erase(key)
	for a in group:
		cold_count -= 1
		cold_species[a.kind] -= 1
		if cold_species[a.kind] == 0:
			cold_species.erase(a.kind)
		beasts.append(a)

func stream_population():
	if world.get_node("Coop").joining:
		return
	var fishing := []
	for site in get_tree().get_nodes_in_group("factories"):
		if site.model == site.FISHERY:
			fishing.append(Vector2i(site.position)/128)
	var regions := {}
	for center in n.focus_chunks:
		regions[center] = 18
	for center in fishing:
		regions[center] = maxi(regions.get(center,0),2)
	for key in cold.keys():
		if active_chunk(key,regions):
			wake_chunk(key)
	var keep := []
	var groups := {}
	for a in beasts:
		var key := Vector2i(a.pos)/128
		if a.pen or active_chunk(key,regions):
			keep.append(a)
			continue
		groups.get_or_add(key,[]).append(a)
		cold_species[a.kind] = cold_species.get(a.kind,0)+1
		cold_count += 1
	for key in groups:
		var group: Array = groups[key]
		if cold.has(key):
			group.append_array(bytes_to_var(cold[key].decompress_dynamic(1048576,FileAccess.COMPRESSION_DEFLATE)))
		cold[key] = var_to_bytes(group).compress(FileAccess.COMPRESSION_DEFLATE)
	beasts = keep

func active_chunk(key: Vector2i, regions: Dictionary) -> bool:
	if ground.previous_window.has_point(key):
		return true
	for center: Vector2i in regions:
		var d := (center-key).abs()
		if maxi(d.x,d.y) <= regions[center]:
			return true
	return false

func wild_count() -> int:
	return cold_count + beasts.reduce(func(total,a): return total + int(not a.pen),0)

# Ältere, überfüllte Welten ausdünnen, ohne ganze Arten oder Hofbestände zu verlieren.
func thin_wildlife():
	var total := wild_count()
	if total <= WILD_LIMIT:
		return
	var groups := {}
	for a in beasts:
		if not a.pen:
			if not groups.has(a.kind):
				groups[a.kind] = []
			groups[a.kind].append(a)
	while total > WILD_LIMIT:
		var largest := []
		for group in groups.values():
			if group.size() > largest.size():
				largest = group
		largest.pop_back()
		total -= 1
	beasts = beasts.filter(func(a): return a.pen or groups[a.kind].any(func(b): return is_same(a,b)))

const STEP := 0.2
const M = preload("res://environment/terrain.gd").MaterialType
var beasts := []
var rng := RandomNumberGenerator.new()
var elapsed := 0.0
var next_meal := 0.0
var spring := 0
var hunt_time := 0.0
@onready var n = get_parent()
@onready var world = n.get_parent()
@onready var ground = n.terrain
@onready var player = n.player

func spawn(k: int, p: Vector2, pen := false, young := false) -> Dictionary:
	var a := {kind=k,pos=p,home=p,previous=p,dir=1 if rng.randi()%2 else -1,pen=pen,
		food=85.0,adult=n.clock+(65.0 if young else 0.0),birth=n.clock+rng.randf_range(100,190),
		yield_at=0.0,attack=0.0,angry=0.0,hp=2 if k in [WOLF,FOX] else 1}
	if k in [BOAR,BEAR,SHARK]:
		a.hp = 3
	if beasts.size()+cold_count < LIMIT:
		beasts.append(a)
	return a

func seed_world():
	reset_cold()
	next_call = 0.0
	beasts.clear()
	rng.seed = ground.map_seed + 538
	spring = floori(n.clock/(4*n.DAY))
	next_meal = n.clock+5.0
	hunt_time = 0.0
	if world.journey.current in [7,8,9]:
		return
	var counts := [0,0,0,0]
	for x in range(170,ground.WIDTH-50,615):
		var y: int = n.surface[x]
		if world.population.near_village(x) or y > 760 or y < 20 or n.water.has_water(x,y-2):
			continue
		if world.journey.current == 10 or (world.journey.current == 2 and x%2 == 0):
			spawn(BEETLE if world.journey.current == 10 else BAT,Vector2(x,y-10))
			continue
		var b: int = ground.biome(x)
		var fauna: Array = [[HARE,SHEEP,COW,HARE],[DEER,BOAR,FOX,WOLF],[HARE],[BEAR,WOLF]][b]
		if b == 2:
			continue
		var k: int = fauna[counts[b]%fauna.size()]
		counts[b] += 1
		spawn(k,Vector2(x,y))
	var caves := [0,0,0]
	var floors: Array = n.caves.plants.keys()
	for i in floors.size():
		if caves == [4,4,1]:
			break
		var j := rng.randi_range(i,floors.size()-1)
		var p: Vector2i = floors[j]
		floors[j] = floors[i]
		var region: int = n.caves.region_at(p.x,p.y)
		var type := 0 if region == 0 else (1 if caves[1] < 4 else 2)
		if caves[type] < [4,4,1][type] and rng.randf() < 0.24:
			spawn([BEETLE,BAT,BEAR][type],Vector2(p)-Vector2(0,12 if type == 1 else 0))
			caves[type] += 1
	for i in 2:
		for attempt in 50:
			var p := Vector2i(rng.randi_range(100,ground.WIDTH-100),rng.randi_range(1600,ground.HEIGHT-150))
			if ground.get_terrain_material(p.x,p.y) not in [M.ERDE,M.STEIN]:
				continue
			# Der erste Grabungsschritt muss in beiden Richtungen frei von Erz sein.
			var clear := true
			for dx in [-4,4]:
				for dy in range(-2,3):
					if ground.get_terrain_material(p.x+dx,p.y+dy) not in [M.ERDE,M.STEIN,M.LUFT]:
						clear = false
			if clear:
				spawn(WORM,p)
				break
	var fish := 0
	var sharks := 0
	# Die vier Kartenviertel abwechselnd prüfen, bevor das Fischlimit greift.
	var span: int = ground.WIDTH/4
	for i in range(ceili(span/89.0)*4):
		var x := 30+(i%4)*span+(i/4)*89
		if x >= ground.WIDTH-20:
			continue
		if not n.surface_water.has(x):
			continue
		var y: int = n.water_top(x)
		if fish < 13 and n.water.has_water(x,y+7):
			spawn(FISH,Vector2(x,y+7))
			fish += 1
		if sharks < 2 and (ground.profile == Worlds.OCEAN or n.generator.sea.has_point(Vector2i(x,y+70))) and n.water.has_water(x,y+70) and not beasts.any(func(a): return a.kind == SHARK and absf(a.pos.x-x)<350):
			spawn(SHARK,Vector2(x,y+70))
			sharks += 1
	thin_wildlife()

func snapshot() -> Dictionary:
	return {animals=all_animals().duplicate(true),state=rng.state,meal=next_meal}

func valid(data) -> bool:
	if not data is Dictionary or not data.get("animals") is Array or data.animals.size() > LIMIT or not data.get("state") is int or not data.get("meal") is float or not is_finite(data.meal):
		return false
	for a in data.animals:
		if not a is Dictionary or not a.get("kind") is int or a.kind not in range(NAMES.size()) or not a.get("pen") is bool or a.get("dir") not in [-1,1] or a.get("hp") not in [1,2,3]:
			return false
		for key in ["pos","previous","home"]:
			if not a.get(key) is Vector2 or not a[key].is_finite() or not ground.is_inside(int(a[key].x),int(a[key].y)):
				return false
		for key in ["food","adult","birth","yield_at","attack","angry"]:
			if not a.get(key) is float or not is_finite(a[key]):
				return false
	return true

func restore(data: Dictionary):
	reset_cold()
	next_call = 0.0
	beasts = data.animals.duplicate(true)
	thin_wildlife()
	rng.state = data.state
	next_meal = data.meal
	spring = floori(n.clock/(4*n.DAY))
	elapsed = 0.0
	hunt_time = 0.0

func sleeping(a: Dictionary) -> bool:
	return a.kind == BEAR and n.season() == 3 and a.angry <= n.clock

func closest(pos: Vector2, types: Array, radius: float, skip := {}, wild_only := false) -> Dictionary:
	var result := {}
	for a in beasts:
		if a.kind not in types or a.hp <= 0 or is_same(a,skip) or (wild_only and a.pen):
			continue
		var d := pos.distance_to(a.pos)
		if d < radius:
			radius = d
			result = a
	return result

func clear_path(p: Vector2, q: Vector2) -> bool:
	for i in range(1,ceili(p.distance_to(q)/3)):
		var v := p.move_toward(q,i*3)
		if ground.is_solid(int(v.x),int(v.y)):
			return false
	return true

func target(hunt: bool) -> Dictionary:
	var origin: Vector2 = player.position + Vector2.UP*10
	var best := {}
	var reach := 82.0 if hunt else 68.0
	for a in beasts:
		if hunt and (a.pen or a.kind in [WORM,BAT,FISH,BEETLE]):
			continue
		if a.kind == FISH and not n.water.has_water(int(a.pos.x),int(a.pos.y)):
			continue
		if not hunt and a.kind not in PRODUCTS:
			continue
		var d := origin.distance_to(a.pos)
		if d < reach and (hunt or a.kind == FISH or d < 31) and clear_path(origin,a.pos-Vector2(0,3)):
			reach = d
			best = a
	return best

func species(kind: int) -> String:
	if world.journey.current == 10 and kind == BEETLE:
		return "Dreiauge"
	if world.journey.current == 2 and kind == BAT:
		return "Segelfalter"
	return NAMES[kind]

func interact(hunt: bool) -> String:
	var a := target(hunt)
	if a.is_empty():
		return "Kein Wild in Reichweite" if hunt else ""
	if hunt:
		if n.clock < hunt_time:
			return "Jagd · kurz warten"
		hunt_time = n.clock+1.3
		a.hp -= 1
		a.angry = n.clock+8.0
		if a.hp > 0:
			return species(a.kind)+" wehrt sich!"
		world.spawn_item(G.FLEISCH,a.pos+Vector2.UP*8)
		if a.kind != HEN:
			world.spawn_item(G.HAUT,a.pos+Vector2.UP*9)
		beasts.erase(a)
		return "Jagd · "+species(a.kind)
	if a.food < 12.0:
		return species(a.kind)+" braucht Futter"
	if maxf(a.yield_at,a.adult) > n.clock:
		return "%s · noch %d s" % [species(a.kind),ceili(maxf(a.yield_at,a.adult)-n.clock)]
	var id: int = PRODUCTS[a.kind]
	if player.slot_for(id) < 0:
		return "Inventar voll"
	var item = world.spawn_item(id,player.global_position)
	if not player.store_item(item):
		item.queue_free()
		return "Inventar voll"
	harvest(a)
	return "+1 "+preload("res://data/goods.gd").NAMES[id]

func harvest(a: Dictionary):
	if a.kind == FISH:
		beasts.erase(a)
	else:
		a.yield_at = n.clock+(300.0 if a.kind == BEETLE else 40.0)
		a.food = maxf(1,a.food-8)

func ensure_farm(site, kinds: Array):
	for k in kinds:
		if beasts.any(func(a): return a.kind == k and a.pen and a.home.distance_to(site.position) < 8):
			continue
		var a := spawn(k,site.position,true)
		a.dir = -1 if k == SHEEP else 1

func hint() -> String:
	var a := target(false)
	var key := Bindings.caption(KEY_E)
	if a.is_empty():
		a = target(true)
		if a.is_empty():
			return ""
		return "Umschalt+"+key+" · "+species(a.kind)+" jagen"
	if a.kind == FISH:
		return key+" · Fisch angeln"
	var wait := ceili(maxf(a.adult,a.yield_at)-n.clock)
	if wait > 0:
		return "%s · noch %d s" % [species(a.kind),wait]
	var action: String = {SHEEP:"Schaf scheren",COW:"Kuh melken",HEN:"Ei holen",BEETLE:"Sternkristall bergen"}[a.kind]
	return key+" · "+action

func source(site, output: int) -> Dictionary:
	if output not in PRODUCTS.values():
		return {}
	var k: int = PRODUCTS.find_key(output)
	if k == FISH:
		var center := Vector2i(site.position)/128
		for key in cold.keys():
			if (key-center).length_squared() <= 8:
				wake_chunk(key)
		var fish := closest(site.position,[FISH],180)
		return fish if not fish.is_empty() and n.water.has_water(int(fish.pos.x),int(fish.pos.y)) else {}
	for a in beasts:
		if a.pen and a.kind == k and a.home.distance_to(site.position) < 8 and maxf(a.adult,a.yield_at) <= n.clock:
			return a
	return {}

func _process(delta):
	if world.get_node("Coop").joining:
		queue_redraw()
		return
	if n.surface.is_empty():
		return
	elapsed += delta
	if elapsed >= STEP:
		elapsed = fmod(elapsed,STEP)
		advance()
	queue_redraw()

# Aus benachbarten Revieren wandern im Frühling nur fehlende Arten zu.
func migrate():
	if world.journey.current in [7,8,9,10]:
		return
	var present := cold_species.duplicate()
	for a in beasts:
		present[a.kind] = true
	for x in range(60,ground.WIDTH-60,61):
		var y: int = n.surface[x]
		if world.population.near_village(x) or y > 740 or y < 15 or n.water.has_water(x,y-1):
			continue
		var habitat: Array = [[HARE,SHEEP,COW],[BOAR,FOX,DEER,WOLF],[],[BEAR,WOLF]][ground.biome(x)]
		for k in habitat:
			if not present.has(k) and wild_count() < WILD_LIMIT:
				spawn(k,Vector2(x,y))
				present[k] = true
				break

var movement_tick := 0
const MIDDLE_INTERVAL := 2
const DISTANT_INTERVAL := 5
const REMOTE_INTERVAL := 10

func movement_due(home: Vector2, pos: Vector2, focus: Array[Vector2]) -> bool:
	var distance := INF
	for center in focus:
		distance = minf(distance,pos.distance_squared_to(center))
	if distance <= 900*900 or ground.previous_window.has_point(Vector2i(pos)/128):
		return true
	var interval := MIDDLE_INTERVAL if distance <= 1800*1800 else (DISTANT_INTERVAL if distance <= 2400*2400 else REMOTE_INTERVAL)
	return (movement_tick+int(home.x)) % interval == 0

func advance():
	movement_tick += 1
	var focus: Array[Vector2] = n.simulation_focus()
	var year := floori(n.clock/(4*n.DAY))
	if year > spring:
		spring = year
		migrate()
	var meal: bool = n.clock >= next_meal
	if meal:
		next_meal = n.clock + 5.0
		for site in get_tree().get_nodes_in_group("factories"):
			if site.model == site.STABLE:
				ensure_farm(site,[SHEEP,COW])
			elif site.model == site.COOP:
				ensure_farm(site,[HEN])
		for site in get_tree().get_nodes_in_group("settlements"):
			if site.model == site.FARM:
				ensure_farm(site,[HEN])
	var sites: Array = get_tree().get_nodes_in_group("settlements") if meal else []
	for a in beasts.duplicate():
		a.previous = a.pos
		if a.hp <= 0 or sleeping(a):
			continue
		if meal:
			feed(a,sites)
		if movement_due(a.home,a.pos,focus):
			move(a)
	beasts = beasts.filter(func(a): return a.hp > 0 and a.food > 0)

func feed(a: Dictionary, sites: Array):
	a.food -= 0.75 if n.season() == 3 else 0.55
	if a.pen:
		if not (sites+get_tree().get_nodes_in_group("factories")).any(func(b): return b.position.distance_to(a.home)<8):
			a.pen = false
		else:
			a.food = maxf(a.food,5)
	if a.kind in [FISH,SHARK] and not n.water.has_water(int(a.pos.x),int(a.pos.y)):
		a.food -= 10.0
		return
	if a.kind in [FISH,BAT,BEETLE,WORM]:
		a.food = minf(100,a.food+2)
	elif a.kind in [HARE,DEER,BOAR,SHEEP,COW,HEN,BEAR] and a.food < 72 and n.season() != 3:
		for p in n.forage.sites.query(Rect2(a.pos-Vector2(42,30),Vector2(84,60))):
			if n.forage.roots.has(p) and n.forage.ready_at(p,n.clock) and n.forage.open_site(n,p):
				n.forage.picked[p] = n.clock+90.0
				a.food += 26.0
				break
	if a.kind in [FOX,BOAR]:
		for site in sites:
			if site.position.distance_to(a.pos) < 120 and ((a.kind == FOX and site.model == site.HOME and site.bread > 0) or (a.kind == BOAR and site.model == site.FIELD)):
				a.dir = 1 if site.position.x >= a.pos.x else -1
			if site.position.distance_to(a.pos) > 42:
				continue
			if a.kind == FOX and site.model == site.HOME and site.bread > 0 and a.food < 85:
				site.bread -= 1
				a.food += 15.0
			if a.kind == BOAR and site.model == site.FIELD and site.progress > 0:
				site.progress = maxf(0,site.progress-0.18)
				a.food = minf(100,a.food+10)
	if not a.pen and a.pos.y < 780 and world.population.near_village(int(a.pos.x)):
		return
	if n.season() in [0,1] and a.food >= 65 and n.clock >= maxf(a.adult,a.birth) and (beasts.size()+cold_count < 150 if a.pen else wild_count() < WILD_LIMIT):
		var cap := 18 if a.pen else (15 if a.kind == FISH else 7)
		if cold_species.get(a.kind,0)+beasts.filter(func(other): return other.kind == a.kind and (a.pen or not other.pen)).size() >= cap:
			a.birth = n.clock+120.0
			return
		var mate := closest(a.pos,[a.kind],165,a)
		if not mate.is_empty() and mate.adult <= n.clock and mate.birth <= n.clock and mate.food >= 55:
			a.birth = n.clock+(220.0 if a.pen else 440.0)
			mate.birth = a.birth
			a.food -= 18.0
			var child := spawn(a.kind,a.pos,a.pen,true)
			child.home = a.home

var voice: AudioStreamPlayer
var clips := {}
var next_call := 0.0
const PITCH := [930,320,104,235,77,470,365,136,640,180,62,1650,90,1200]

func animal_call(k: int, attack := false):
	if AudioServer.get_driver_name() == "Dummy" or (not attack and n.clock < next_call):
		return
	if voice == null:
		voice = AudioStreamPlayer.new()
		voice.bus = "Effects"
		add_child(voice)
	next_call = n.clock + (2.5 if attack else 5.0)
	var key := k + (32 if attack else 0)
	if not clips.has(key):
		clips[key] = make_call(k,attack)
	voice.stream = clips[key]
	voice.volume_db = -6 if attack else -15
	voice.play()

func make_call(k: int, attack: bool) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 16000
	var samples := 5600 if attack else (11520 if k in [WOLF,COW,SHEEP] else 4160)
	var bytes := PackedByteArray()
	bytes.resize(samples*2)
	var random := RandomNumberGenerator.new()
	random.seed = k+1
	var phase := 0.0
	var hiss := 0.0
	var rough := attack or k in [BEAR,BOAR]
	for i in samples:
		var t := float(i)/samples
		hiss = lerpf(hiss,random.randf_range(-1,1),0.32)
		var bend := 1.4-t*0.8 if rough else 0.85+0.32*sin(PI*t)+0.05*sin(31*t)
		phase += TAU*PITCH[k]*bend/clip.mix_rate
		var tone := sin(phase)+0.38*sin(2*phase)+0.2*sin(3*phase)
		if rough:
			tone = tone*(0.48+0.3*sin(87*t))+hiss*1.35
		if k in [FISH,SHARK]:
			tone = hiss*1.7+0.24*sin(phase)
		var env := smoothstep(0,0.06,t)*(1-smoothstep(0.38,1,t))
		bytes.encode_s16(i*2,roundi(tone*env*10500))
	clip.data = bytes
	return clip

func move(a: Dictionary):
	var k: int = a.kind
	var pos: Vector2 = a.pos
	var to_player: Vector2 = player.position-pos
	var active: bool = not player.is_dead and not is_instance_valid(player.inside)
	var danger: bool = (k == WOLF and n.daylight < 0.25) or (k == BEAR and player.position.distance_to(a.home)<92) or (k == BOAR and a.angry > n.clock) or (k == SHARK and player.swimming)
	if active and to_player.length_squared() < 60*60:
		if not a.get("heard",false) and n.clock >= next_call:
			animal_call(k)
			a.heard = true
	elif a.has("heard") and to_player.length_squared() > 90*90:
		a.erase("heard")
	var speed := 2.0
	var vertical := 0.0
	if rng.randf()<0.034:
		a.dir *= -1
	if absf(pos.x-a.home.x) > (26 if a.pen else 135):
		a.dir = signi(roundi(a.home.x-pos.x))
	if k == WORM:
		if pos.y < 1400 or n.clock < a.attack:
			return
		a.attack = n.clock+1.0
		var point := pos+Vector2(a.dir*4,rng.randi_range(-2,2))
		if point.x < 10 or point.x > ground.WIDTH-10 or point.y < 1410 or point.y > ground.HEIGHT-10 or ground.get_terrain_material(int(point.x),int(point.y)) not in [M.LUFT,M.ERDE,M.STEIN]:
			a.dir *= -1
			return
		ground.dig(point,5,[M.ERDE,M.STEIN])
		a.pos = point
		return
	if k == BAT:
		var light: Vector2 = n.lamps[0].position if n.lamps[0].enabled else Vector2(-500,-500)
		for torch in n.atmosphere.torches:
			if pos.distance_to(torch)<pos.distance_to(light):
				light = torch
		if pos.distance_to(light)<95:
			speed = 9
			a.dir = 1 if pos.x >= light.x else -1
		vertical = sin(n.clock*3+pos.x*0.02)*2
	elif k in [FISH,SHARK]:
		vertical = sin(n.clock*1.7+pos.x*0.03)*2
	if active and danger and to_player.length()<125 and clear_path(pos-Vector2(0,4),player.position-Vector2(0,8)):
		a.dir = 1 if to_player.x >= 0 else -1
		speed = 10
		vertical = clampf(to_player.y,-6,6)
		if to_player.length()<21 and a.attack <= n.clock:
			animal_call(k,true)
			player.take_damage(18 if k in [BEAR,SHARK] else 10)
			a.attack = n.clock+2.2
	elif k in [WOLF,FOX,SHARK] and a.food < 90:
		var prey := closest(pos,[FISH] if k == SHARK else PREY,128,{},true)
		if not prey.is_empty() and not prey.pen and clear_path(pos-Vector2(0,3),prey.pos-Vector2(0,3)):
			a.dir = 1 if prey.pos.x > pos.x else -1
			speed = 9
			vertical = clampf(prey.pos.y-pos.y,-4,4)
			if pos.distance_to(prey.pos)<13:
				prey.hp = 0
				a.food = 100.0
	elif k in PREY and not a.pen:
		var hunter := closest(pos,[FOX,WOLF],59)
		if active and to_player.length()<62 and k in [HARE,DEER]:
			a.dir = -1 if to_player.x > 0 else 1
			speed = 8
		elif not hunter.is_empty():
			a.dir = -1 if hunter.pos.x > pos.x else 1
			speed = 7
		elif k == DEER:
			var herd := closest(pos,[DEER],140,a)
			if not herd.is_empty() and pos.distance_to(herd.pos)>35:
				a.dir = 1 if herd.pos.x>pos.x else -1
	if n.season() == 3 and not danger:
		speed *= 0.6
	var next := pos+Vector2(a.dir*speed,vertical)
	if not ground.is_inside(int(next.x),int(next.y)) or next.x < 2 or next.x > ground.WIDTH-3:
		a.dir *= -1
		return
	if k in [BAT,FISH,SHARK]:
		if not ground.is_solid(int(next.x),int(next.y)) and (k == BAT or n.water.has_water(int(next.x),int(next.y))):
			a.pos = next
		else:
			a.dir *= -1
		return
	# Nach einem Erdrutsch oder Abbau unter den Füßen zum Boden fallen.
	if not ground.is_solid(int(pos.x),int(pos.y)):
		for i in range(1,13):
			if pos.y+i >= ground.HEIGHT or ground.is_solid(int(pos.x),int(pos.y)+i):
				break
			a.pos.y = pos.y+i
		if a.pos.y > pos.y:
			return
	var x := int(next.x)
	for y in range(int(pos.y)-5,int(pos.y)+8):
		if ground.is_solid(x,y) and not ground.is_solid(x,y-1) and not n.water.has_water(x,y-2) and clear_path(pos-Vector2(0,5),Vector2(x,y-5)):
			a.pos = Vector2(next.x,y)
			return
	a.dir *= -1

func _draw():
	var view := get_canvas_transform().affine_inverse()*get_viewport_rect()
	view = view.grow(40)
	for a in beasts:
		if view.has_point(a.pos):
			var p: Vector2 = a.previous.lerp(a.pos,elapsed/STEP)
			preload("res://environment/fauna_art.gd").paint(self,a,p,n.clock,sleeping(a))

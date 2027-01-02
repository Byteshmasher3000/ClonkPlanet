extends Node2D

signal map_reset
signal fluid_changed(p: Vector2i, kind: int)

const MAX_FLUIDS := 12000
const LAVA := 1
const OIL := 2
const DAY := 480.0
const WEATHER = ["Klar", "Regen", "Gewitter"]
var hour := 8.0
var weather := 0
var remaining := 150.0
var flash := 0.0
var next_bolt := 4.0
var wildlife := preload("res://environment/wildlife.gd").new()
var clock := 0.0
var tick := 0.0
var sand_batch: Array[Vector2i] = []
var trees_to_check := []
var climate_due := false
const NATURE_BUDGET_US := 1800
var step := 0
var fluids := {}
var moving := {}
# Acht Physiktakte pro Naturschritt bei 60 Hz. Neue Bewegungen gehören
# immer zum nächsten Durchgang, auch wenn der aktuelle mehrere Takte dauert.
const FLUID_BUDGET_USEC := 4000
const FLUID_BATCH_SIZE := 32
var pending_fluids := {}
var fluid_step := 0
var deferred_steps := 0
var fluid_batch: Array[Vector2i] = []
const NEIGHBORS := [
	Vector2i(-1,-1), Vector2i.LEFT, Vector2i(-1,1),
	Vector2i.UP, Vector2i.ZERO, Vector2i.DOWN,
	Vector2i(1,-1), Vector2i.RIGHT, Vector2i(1,1)
]
var frost_edges := {}
var thermal_edges := {}
var new_contacts := {}
var fluid_chunks := {}
var fluid_cells := {}
const FLOW := [Vector2i.DOWN, Vector2i(1,1), Vector2i(-1,1), Vector2i.RIGHT, Vector2i.LEFT]
const FLOW_LEFT := [Vector2i.DOWN, Vector2i(-1,1), Vector2i(1,1), Vector2i.LEFT, Vector2i.RIGHT]
const CONTACT := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
var loose := {}
var dormant := {}
var focus_chunks := []
var focus_window := Rect2i()
var ice := {}
const Ground = preload("res://environment/terrain.gd").MaterialType
var flowers: Array[Vector2i] = []
var flower_index := preload("res://environment/spatial_index.gd").new()
var animals: Array[Vector2] = []
var surface := PackedInt32Array()
var weather_biomes := PackedByteArray()
var weather_snow := PackedByteArray([0,0,0,0])
var weather_frame := -1

# Both draw passes share the same climate decision. Only the biome is static.
func prepare_weather():
	var frame := Engine.get_process_frames()
	if frame == weather_frame:
		return
	weather_frame = frame
	for biome in 4:
		weather_snow[biome] = int(snow_in_biome(biome))
var flight_heights := {}
var surface_water := {}
var daylight := 1.0
var wind := 0.0
var cloud_drift := 0.0

var events = preload("res://environment/world_events.gd").new()

func day_number() -> int:
	return floori(clock / DAY + 8.0 / 24.0) + 1

func season() -> int:
	return floori(clock / DAY) % 4

func snowing(x: int) -> bool:
	return weather > 0 and snow_in_biome(terrain.biome(x))

func snow_in_biome(biome: int) -> bool:
	return biome_temperature(biome) <= 0 or (biome == 3 and season() != 1)

func wind_at(x: float) -> float:
	var gust := 0.5 + 0.5 * sin(clock*2.7 + x*0.012 + sin(clock*0.9))
	return wind * (0.6 + 0.65*gust)
var tint := CanvasModulate.new()
var lamps: Array[PointLight2D] = []
var rock_mask := LightOccluder2D.new()
var shadow_dirty := true
var graphics_quality := 1
var detail_level := 1
var shadow_level := 1
var weather_visible := true
var shadow_samples := {}
var shadow_origin := Vector2.INF
var shadow_time := -1.0
const ROCK_MASK := 2
var sources := {}
var forage := preload("res://environment/foraging.gd").new()
var caves := preload("res://environment/cave_art.gd").new()
var atmosphere = preload("res://environment/atmosphere.gd").new()
var sky := preload("res://environment/sky.gd").new()
@onready var generator = $"../WaterGenerator"
@onready var caption = $"../HUD".climate
@onready var terrain = $"../Terrain"
@onready var water = $"../Water"
@onready var player = $"../Player"

const PlantArt = preload("res://environment/plant_art.gd")
var plant_art: PlantArt

func _ready():
	plant_art = PlantArt.new()
	plant_art.setup(self)
	z_index = -1
	wildlife.z_index = 2
	add_child(wildlife)
	add_child(tint)
	var falloff := GradientTexture2D.new()
	falloff.width = 256
	falloff.height = 256
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(0.5,0.5)
	falloff.fill_to = Vector2(1,0.5)
	falloff.gradient = Gradient.new()
	falloff.gradient.offsets = PackedFloat32Array([0,0.25,0.65,1])
	falloff.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.82),Color(1,1,1,0.18),Color(1,1,1,0)])
	for i in 8:
		var lamp := PointLight2D.new()
		lamp.texture = falloff
		lamp.enabled = false
		add_child(lamp)
		lamps.append(lamp)
	rock_mask.occluder = OccluderPolygon2D.new()
	rock_mask.occluder_light_mask = ROCK_MASK
	add_child(rock_mask)
	lamps[0].shadow_item_cull_mask = ROCK_MASK
	lamps[0].color = Color("#ffdfae")
	lamps[0].texture_scale = 1.15
	lamps[0].shadow_filter = Light2D.SHADOW_FILTER_PCF5
	lamps[0].shadow_filter_smooth = 2.0
	lamps[0].shadow_color = Color(0.06,0.07,0.12,0.84)
	add_child(sky)
	add_child(caves)
	add_child(atmosphere)
	sky.z_as_relative = false
	sky.z_index = -10
	terrain.solidity_changed.connect(on_terrain)
	terrain.excavated.connect(caves.uncover)
	events.setup(self)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_constant_override("outline_size", 4)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	update_light()

func simulation_focus() -> Array[Vector2]:
	var focus: Array[Vector2] = [player.position]
	var partner = get_node_or_null("../Partner")
	if is_instance_valid(partner):
		focus.append(partner.position)
	return focus

func populate(seed_animals := true):
	weather_biomes.resize(terrain.WIDTH)
	for x in terrain.WIDTH:
		weather_biomes[x] = terrain.biome(x)
	weather_frame = -1
	map_reset.emit()
	caves.edges.clear()
	shadow_dirty = true
	flight_heights.clear()
	surface_water.clear()
	frost_edges.clear()
	for key in water.water_pixels.counts:
		if key.y*128 >= 780:
			continue
		for p in water.water_pixels.positions(key):
			if p.y < 780:
				record_water(p,true)
				if p.y <= 680 and not water.has_water(p.x,p.y-1):
					frost_edges[p] = true
	moving.clear()
	pending_fluids.clear()
	fluid_batch.clear()
	fluid_step = step
	deferred_steps = 0
	thermal_edges.clear()
	new_contacts.clear()
	fluid_chunks.clear()
	fluid_cells.clear()
	for cell in fluids:
		register_fluid(cell)
	if not water.wet_changed.is_connected(water_changed):
		water.wet_changed.connect(water_changed)
	if surface.is_empty():
		surface.resize(terrain.WIDTH)
		for x in terrain.WIDTH:
			var y: int = terrain.materials.surface(x)
			surface[x] = y if y >= 0 else terrain.HEIGHT
	sand_batch.clear()
	trees_to_check.clear()
	climate_due = false
	loose.clear()
	dormant.clear()
	focus_chunks.clear()
	focus_window = Rect2i()
	ice.clear()
	pending_ground = terrain.materials.reactive.duplicate()
	for key in terrain.materials.keys_written(false):
		pending_ground[key] = true
	ground_queue.clear()
	forage.seed_surface(self)
	forage.rebuild(caves)
	if seed_animals:
		wildlife.seed_world()
	flowers.clear()
	flower_index.cells.clear()
	animals.clear()
	for x in range(24,terrain.WIDTH-20,13):
		var y := surface[x]
		if terrain.get_terrain_material(x,y) not in [Ground.GRAS, Ground.SAND]:
			continue
		var chance := 0.21
		if terrain.profile == Worlds.MIXED:
			var local_x := x%6000
			chance += 0.72*(smoothstep(890,1110,local_x)*(1-smoothstep(2080,2320,local_x)) + smoothstep(4160,4400,local_x)*(1-smoothstep(5030,5270,local_x)))
		elif terrain.biome(x) == 1:
			chance = 0.9
		if hash(Vector2i(x,terrain.map_seed))%100 < chance*100 or x < 200:
			flowers.append(Vector2i(x,y))
			flower_index.add(Vector2i(x,y))
	for x in range(290,terrain.WIDTH-100,1426):
		animals.append(Vector2(x,surface[x]-40))
	queue_redraw()

# Separate buckets for drawing, without the wake-up margin.
func erase_fluid(p: Vector2i):
	if fluids.erase(p):
		fluid_changed.emit(p,0)
	moving.erase(p)
	pending_fluids.erase(p)
	thermal_edges.erase(p)
	new_contacts.erase(p)
	var key := Vector2i(p.x >> 6, p.y >> 6)
	if fluid_cells.has(key):
		fluid_cells[key].erase(p)
		if fluid_cells[key].is_empty():
			fluid_cells.erase(key)

func register_fluid(p: Vector2i):
	fluid_changed.emit(p,fluids[p])
	var key := Vector2i(p.x >> 6, p.y >> 6)
	if not fluid_cells.has(key):
		fluid_cells[key] = {}
	fluid_cells[key][p] = true
	moving[p] = true
	if fluids.get(p) == LAVA and not fluids.has(p+Vector2i.UP):
		thermal_edges[p] = true
	# Include a margin so changes across a chunk boundary also wake this cell.
	fluid_chunks[key] = true
	var x := p.x & 63
	var y := p.y & 63
	if x != 0 and x != 63 and y != 0 and y != 63:
		return
	var low := Vector2i((p.x-1)>>6, (p.y-1)>>6)
	var high := Vector2i((p.x+1)>>6, (p.y+1)>>6)
	fluid_chunks[low] = true
	fluid_chunks[high] = true
	fluid_chunks[Vector2i(low.x,high.y)] = true
	fluid_chunks[Vector2i(high.x,low.y)] = true

func move_fluid(p: Vector2i, q: Vector2i, kind: int):
	erase_fluid(p)
	fluids[q] = kind
	register_fluid(q)

func wake_fluids(p: Vector2i):
	if not fluid_chunks.has(Vector2i(p.x>>6, p.y>>6)):
		return
	for offset: Vector2i in NEIGHBORS:
		var q := p + offset
		if fluids.has(q):
			moving[q] = true
	var below := p+Vector2i.DOWN
	if fluids.get(below) == LAVA and not fluids.has(p):
		thermal_edges[below] = true

func record_water(p: Vector2i, wet: bool):
	if wet:
		surface_water[p.x] = surface_water.get(p.x,0)+1
		if surface_water[p.x] == 1 or p.y < flight_heights.get(p.x,0):
			flight_heights[p.x] = p.y
	elif surface_water.has(p.x):
		surface_water[p.x] -= 1
		if surface_water[p.x] == 0:
			surface_water.erase(p.x)
		if flight_heights.get(p.x,780) == p.y:
			flight_heights.erase(p.x)

func water_top(x: int) -> int:
	if not flight_heights.has(x):
		for y in 780:
			if water.has_water(x,y):
				flight_heights[x] = y
				return y
	return flight_heights.get(x,780)

func water_changed(p: Vector2i, wet: bool):
	if p.y < 780:
		record_water(p,wet)
	wake_fluids(p)
	if p.y > 680:
		return
	var below := p+Vector2i.DOWN
	if wet:
		frost_edges.erase(below)
		if not water.has_water(p.x,p.y-1):
			frost_edges[p] = true
	else:
		frost_edges.erase(p)
		if water.has_water(p.x,p.y+1):
			frost_edges[below] = true

func on_terrain(p: Vector2i, solid: bool):
	caves.invalidate_edge(p)
	if not shadow_dirty and shadow_samples.has(p):
		shadow_dirty = true
	wake_fluids(p)
	if not solid:
		if caves.plants.erase(p) and not forage.roots.has(p) and not forage.giants.has(p):
			forage.sites.erase(p)
	if solid:
		erase_fluid(p)
		var material: int = terrain.get_terrain_material(p.x,p.y)
		if material in [Ground.SCHNEE,Ground.EIS]:
			for d in [Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				if thermal_edges.has(p+d*2):
					new_contacts[p+d*2] = true
		if material == Ground.SAND:
			loose[p] = true
		elif material == Ground.EIS:
			ice[p] = true
	else:
		atmosphere.torches.erase(p)
		events.snow.erase(p)
		ice.erase(p)
		for x in range(p.x-1,p.x+2):
			if terrain.get_terrain_material(x,p.y-1) == Ground.SAND:
				loose[Vector2i(x,p.y-1)] = true
	if surface.is_empty():
		return
	if solid and p.y < surface[p.x]:
		surface[p.x] = p.y
	elif not solid and p.y == surface[p.x]:
		var y := p.y + 1
		while y < terrain.HEIGHT and not terrain.is_solid(p.x,y):
			y += 1
		surface[p.x] = y

func _process(delta):
	clock += delta
	wind = move_toward(wind, float(weather), delta * 0.85)
	cloud_drift += delta*(1.0+wind*1.6)
	hour = fposmod(hour + 24.0 * delta / DAY,24.0)
	remaining -= delta
	if get_parent().journey.current in [7,8,9]:
		weather = 0
		remaining = 150.0
	elif remaining <= 0:
		advance_weather(randf())
	flash = maxf(0, flash-delta)
	if weather == 2:
		next_bolt -= delta
		if next_bolt <= 0:
			flash = 0.19
			next_bolt = randf_range(4,10)
	update_light()
	sky.refresh()
	caves.queue_redraw()
	queue_redraw()

func advance_weather(roll: float):
	if weather == 0:
		weather = 1
		remaining = randf_range(22, 38)
	elif weather == 1 and roll < 0.2:
		weather = 2
		remaining = randf_range(12, 21)
		next_bolt = randf_range(1, 3)
	else:
		weather = 0
		remaining = randf_range(140, 240)
		flash = 0.0

# Gruppiere benachbarte Lichtquellen, besonders an Lavaoberflächen.
func request_light(p: Vector2, color: Color):
	var key := Vector2i(p/40.0)
	if not sources.has(key):
		sources[key] = [p,color]

# A local silhouette follows the lamp. Leave a lit rim on the diggable face.
func update_shadow(origin: Vector2):
	var distance := origin.distance_squared_to(shadow_origin)
	if distance < 16 and not shadow_dirty:
		return
	if distance < 144 and clock >= shadow_time and clock-shadow_time < 0.06:
		return
	shadow_origin = origin
	shadow_time = clock
	shadow_dirty = false
	shadow_samples.clear()
	var outline := PackedVector2Array()
	var ground = terrain.materials
	var width: int = terrain.WIDTH
	var height: int = terrain.HEIGHT
	var rays := 216 if shadow_level == 2 else 144
	for i in rays:
		var ray := Vector2.RIGHT.rotated(i*TAU/rays)
		var reach := 160
		for radius in range(4,148,4):
			var sample := Vector2i(origin+ray*radius)
			if sample.x < 0 or sample.y < 0 or sample.x >= width or sample.y >= height:
				break
			# Only these cells, up to and including the first wall, affect the outline.
			shadow_samples[sample] = true
			if ground.read(sample.x,sample.y) != 0:
				reach = radius+10
				break
		outline.append(ray*reach)
	rock_mask.position = origin
	rock_mask.occluder.polygon = outline

func light_visible(view: Rect2, center: Vector2, radius: float) -> bool:
	var nearest := center.clamp(view.position,view.end)
	return center.distance_squared_to(nearest) < radius*radius

func update_lamps(depth: float):
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var origin: Vector2 = player.position + Vector2.UP*17
	var head := lamps[0]
	var active := depth*0.79 > 0.01 and light_visible(view,origin,128*head.texture_scale)
	if head.enabled != active:
		head.enabled = active
	head.shadow_enabled = active and shadow_level > 0
	rock_mask.visible = head.shadow_enabled
	if active:
		head.position = origin
		head.energy = depth*0.79
		if head.shadow_enabled:
			update_shadow(origin)
	# Requests come from the previous draw. Recheck after camera moves and teleports.
	if daylight < 0.6:
		for group in ["town_houses","settlements"]:
			for house in get_tree().get_nodes_in_group(group):
				if group == "settlements" and house.model in [house.FIELD,house.PARK]:
					continue
				if house.is_visible_in_tree() and view.grow(80).has_point(house.global_position):
					request_light(house.global_position + Vector2.UP*17, Color("#ffbb64"))
	var nearby := []
	for source in sources.values():
		var scale_factor := 0.78 if source[1] == atmosphere.TORCH else 0.58
		if light_visible(view,source[0],128*scale_factor):
			nearby.append(source)
	sources.clear()
	var budget := 3 if graphics_quality == 0 else lamps.size()-1
	if nearby.size() > budget:
		nearby.sort_custom(func(a,b): return origin.distance_squared_to(a[0]) < origin.distance_squared_to(b[0]))
	for i in range(1,lamps.size()):
		var lamp := lamps[i]
		lamp.enabled = i <= budget and i <= nearby.size()
		if lamp.enabled:
			lamp.position = nearby[i-1][0]
			lamp.color = nearby[i-1][1]
			lamp.texture_scale = 0.78 if lamp.color == atmosphere.TORCH else 0.58
			lamp.energy = 0.66 + 0.09*sin(clock*2.4+lamp.position.x)
			if lamp.color == atmosphere.TORCH:
				lamp.energy += 0.08*sin(clock*13+lamp.position.x)

func update_light():
	var was_dark := daylight < 0.6
	daylight = smoothstep(-0.2,0.28,sin((hour-6)*TAU/24))
	if was_dark != (daylight < 0.6):
		get_tree().call_group("town_houses","queue_redraw")
		get_tree().call_group("settlements","queue_redraw")
	var light := Color("#6979ac").lerp(Color.WHITE,daylight)
	var twilight := 4*daylight*(1-daylight)
	light = light.lerp(Color("#ffc195"),twilight*0.42)
	light = light.lerp(Color("#737f99"),0.22 * wind)
	var ground: int = terrain.surface_height(clampi(int(player.position.x),0,terrain.WIDTH-1))
	var depth := smoothstep(610,830,player.position.y) * smoothstep(24,100,player.position.y-ground)
	tint.color = light.lerp(Color.WHITE,flash*4 if weather_visible else 0.0).lerp(Color("#606588"),depth)
	update_lamps(depth)

	var x := clampi(int(player.position.x),0,terrain.WIDTH-1)
	var region: String = terrain.BIOMES[terrain.biome(x)]
	if terrain.profile in [Worlds.WEST,Worlds.KNIGHTS,Worlds.OCEAN]:
		region = ["Inselmeer","Wilder Westen","Ritterland"][terrain.profile-Worlds.OCEAN]
	if player.position.y > 680:
		var kind: int = terrain.depths.at(x,int(player.position.y))
		if caves.map_until > clock:
			region = "Schatzkarte · "+caves.clue(player.position)
		if kind == caves.Deep.PIT:
			tint.color = tint.color.darkened(0.52)
		region = caves.Deep.NAMES[kind] if kind >= 0 else caves.REGIONS[caves.region_at(x, int(player.position.y))]
	var conditions: String = ("Schneesturm" if weather == 2 else "Schnee") if snowing(x) else WEATHER[weather]
	var event_name: String = events.EVENTS[events.hazard] if events.hazard else conditions
	var journey = get_parent().journey
	if journey.current:
		region = journey.D.NAMES[journey.current]
		if journey.dust():
			event_name = "Staubsturm"
		elif journey.current in [7,9]:
			event_name = "Vakuum" if player.position.distance_to(player.spawn_position) > 85 else "Luftkuppel"
	var text := "Tag %d · %02d:%02d · %s · %d °C\n%s · %s" % [day_number(),int(hour),int(hour*60)%60,events.SEASONS[season()],temperature(x),region,event_name]
	if get_parent().research.has("forecast"):
		text += " · %d s" % ceili(remaining)
	if caption.text != text:
		caption.text = text

func _exit_tree():
	GameAudio.set_underground(false)

# Save files already contain every fluid and sand cell. These queues are
# derived state and are rebuilt by populate() on load.
func nearby_chunk(key: Vector2i) -> bool:
	return focus_chunks.is_empty() or focus_window.has_point(key) or water.in_range_of_player(key,focus_chunks)

func park_distant(p: Vector2i) -> bool:
	var key := p/128
	if nearby_chunk(key):
		return false
	if not dormant.has(key):
		dormant[key] = {}
	dormant[key][p] = true
	return true

var pending_ground := {}
var ground_queue := []

func activate_ground():
	ground_queue.clear()
	for key in pending_ground:
		if nearby_chunk(key):
			ground_queue.append(key)

func scan_ground(key: Vector2i):
	pending_ground.erase(key)
	var ground = terrain.materials
	var tile: PackedByteArray = ground.page(key)
	for material in [Ground.SAND,Ground.EIS]:
		var index := tile.find(material)
		while index >= 0:
			var p: Vector2i = key*ground.SIDE+Vector2i(index%ground.SIDE,index/ground.SIDE)
			if material == Ground.EIS:
				ice[p] = true
			elif not terrain.is_solid(p.x,p.y+1):
				loose[p] = true
			index = tile.find(material,index+1)

func stream_motion():
	var centers := []
	for pos in simulation_focus():
		centers.append(Vector2i(pos)/128)
	if centers == focus_chunks and focus_window == terrain.previous_window:
		return
	focus_chunks = centers
	focus_window = terrain.previous_window
	wildlife.stream_population()
	activate_ground()
	for key in dormant.keys():
		if not nearby_chunk(key):
			continue
		for p in dormant[key]:
			if fluids.has(p):
				moving[p] = true
			elif terrain.get_terrain_material(p.x,p.y) == Ground.SAND:
				loose[p] = true
		dormant.erase(key)

func _physics_process(delta):
	tick += delta
	if surface.is_empty():
		return
	if not ground_queue.is_empty():
		scan_ground(ground_queue.pop_back())
	if tick < 0.12:
		var deadline := Time.get_ticks_usec()+NATURE_BUDGET_US
		if climate_due:
			climate_due = false
			phase_changes(12)
		elif not trees_to_check.is_empty():
			for i in mini(32,trees_to_check.size()):
				var tree = trees_to_check.pop_back()
				if is_instance_valid(tree) and (tree.burning or tree.near_fluid()):
					tree.check_fire(self,water)
		if not sand_batch.is_empty() and Time.get_ticks_usec() < deadline:
			move_sand(deadline)
		if not pending_fluids.is_empty() and Time.get_ticks_usec() < deadline:
			continue_fluids(deadline-Time.get_ticks_usec())
		return
	tick = 0
	step += 1
	stream_motion()
	events.tick()
	var depth: float = player.position.y - terrain.surface_height(int(player.position.x))
	GameAudio.set_underground(depth > (114 if GameAudio.underground else 160))
	# Bewegung, Klima und Brandprüfung auf die folgenden Takte verteilen.
	events.drop_rubble()
	if sand_batch.is_empty():
		prepare_sand()
	climate_due = true
	if step % 8 == 0 and trees_to_check.is_empty():
		trees_to_check = get_tree().get_nodes_in_group("trees")
	if not pending_fluids.is_empty() or not moving.is_empty():
		simulate(NATURE_BUDGET_US)
	else:
		deferred_steps = 0
	if weather and step % 3 == 0 and water.water_pixels.size() < water.MAX_WATER_PIXELS - 1024:
		var x := clampi(int(player.position.x)+randi_range(-240,240),1,terrain.WIDTH-2)
		if snowing(x):
			events.snowfall(x)
		else:
			water.rainfall(x,2)
	elif not weather and step % 8 == 0 and daylight > 0.6 and not water.rain.is_empty():
		water.evaporate()
	check_lava(player)
	check_lava(get_node_or_null("../Partner"))
	if is_instance_valid(get_parent().reserve_worker):
		check_lava(get_parent().reserve_worker)

func temperature(x: int) -> int:
	return biome_temperature(terrain.biome(x))

func biome_temperature(biome: int) -> int:
	if get_parent().journey.current == 1:
		return 65
	return [12, 9, 26, -8][biome] + roundi(daylight * 12) - weather * 2 + [0,10,-6,-26][season()]

func occupied(p: Vector2i) -> bool:
	for actor in [player, get_node_or_null("../Partner"), get_parent().reserve_worker]:
		if is_instance_valid(actor) and not actor.is_dead and not is_instance_valid(actor.inside):
			var offset := p - Vector2i(actor.position)
			if absi(offset.x) <= actor.HALF_WIDTH and offset.y < 0 and offset.y >= -actor.BODY_HEIGHT:
				return true
	return false

func settle_sand():
	events.drop_rubble()
	if sand_batch.is_empty():
		prepare_sand()
	move_sand()

func prepare_sand():
	for p in loose:
		sand_batch.append(p)
		if sand_batch.size() >= 384:
			break
	sand_batch.reverse()

func move_sand(deadline := 0):
	while not sand_batch.is_empty():
		if deadline and sand_batch.size()%8 == 0 and Time.get_ticks_usec() >= deadline:
			break
		var p: Vector2i = sand_batch.pop_back()
		loose.erase(p)
		if park_distant(p) or events.rubble.has(p):
			continue
		if terrain.get_terrain_material(p.x,p.y) != Ground.SAND:
			continue
		var side := 1 if (step + p.x) % 2 else -1
		for dx in [0, side, -side]:
			var q := p + Vector2i(dx,1)
			if not water.can_flow_to(q) or (dx and terrain.is_solid(q.x,p.y)):
				continue
			if occupied(q):
				loose[p] = true
				continue
			terrain.set_terrain_material(p.x,p.y,Ground.LUFT)
			terrain.set_terrain_material(q.x,q.y,Ground.SAND)
			break

func thaw(p: Vector2i):
	if water.water_pixels.size() >= water.MAX_WATER_PIXELS:
		return
	terrain.set_terrain_material(p.x,p.y,Ground.LUFT)
	water.add_water(p.x,p.y)

# Begrenzte Stichprobe statt einer Kopie aller Eis- und Uferpixel.
# Unveränderte Stellen wandern ans Ende, damit alle Regionen drankommen.
func phase_batch(points: Dictionary, budget: int) -> Array[Vector2i]:
	var batch: Array[Vector2i] = []
	var limit := maxi(budget,mini(384,budget*4))
	for p in points:
		batch.append(p)
		if batch.size() >= limit:
			break
	return batch

func phase_changes(budget := 96):
	var heat_budget := maxi(1,budget/4)
	# Frischer Schnee auf Lava reagiert sofort, unabhängig von der Kartengröße.
	var contacts := phase_batch(new_contacts,budget)
	for p in phase_batch(thermal_edges,budget):
		if not new_contacts.has(p):
			contacts.append(p)
	for p in contacts:
		new_contacts.erase(p)
		if fluids.get(p) != LAVA or fluids.has(p + Vector2i.UP):
			thermal_edges.erase(p)
			continue
		thermal_edges.erase(p)
		thermal_edges[p] = true
		for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			var q: Vector2i = p + d * 2
			if not terrain.is_solid(p.x+d.x,p.y+d.y) and terrain.get_terrain_material(q.x,q.y) in [Ground.SCHNEE,Ground.EIS]:
				thaw(q)
				heat_budget -= 1
		if heat_budget <= 0:
			break
	# A uniformly frozen world cannot thaw any ice through ambient heat.
	if terrain.profile == Worlds.SNOW and temperature(3200) <= 0:
		freeze_edges(budget)
		return
	for p in phase_batch(ice,budget):
		if temperature(p.x) <= 0:
			ice.erase(p)
			ice[p] = true
		else:
			thaw(p)
			budget -= 1
			if budget <= 0:
				break
	freeze_edges(budget)

func freeze_edges(budget: int):
	if budget <= 0 or (season() != 3 and temperature(3200) >= 0):
		return
	for p in phase_batch(frost_edges,budget):
		if not frost_edges.has(p):
			continue
		if temperature(p.x) >= 0 or not water.has_water(p.x, p.y) or water.pending(p) or not water.can_flow_to(p + Vector2i.UP) or occupied(p):
			frost_edges.erase(p)
			frost_edges[p] = true
			continue
		terrain.set_terrain_material(p.x,p.y,Ground.EIS)
		budget -= 1
		if budget <= 0:
			break

func check_lava(actor):
	if actor and not is_instance_valid(actor.inside):
		var foot := Vector2i(actor.position)
		for y in range(-23,1):
			for x in range(-5,6):
				if fluids.get(foot + Vector2i(x,y)) == LAVA:
					actor.take_damage(30)
					return

func simulate(budget_usec := FLUID_BUDGET_USEC):
	if not pending_fluids.is_empty():
		# Bei Überlast keine Bewegungsphase der Lava überspringen.
		deferred_steps += 1
		continue_fluids(budget_usec)
		return
	pending_fluids = moving
	moving = {}
	fluid_step = step - deferred_steps
	continue_fluids(budget_usec)

func continue_fluids(budget_usec := FLUID_BUDGET_USEC):
	var deadline := Time.get_ticks_usec() + budget_usec
	while not pending_fluids.is_empty():
		# Nur einen kleinen Ausschnitt kopieren. Terrainänderungen können
		# während der Verarbeitung weitere Zellen aus der Warteliste löschen.
		fluid_batch.clear()
		for p: Vector2i in pending_fluids:
			fluid_batch.append(p)
			if fluid_batch.size() == FLUID_BATCH_SIZE:
				break
		process_fluid_batch()
		if Time.get_ticks_usec() >= deadline:
			break

func process_fluid_batch():
	var flow := FLOW if fluid_step % 2 else FLOW_LEFT
	var wet = water.water_pixels
	for p: Vector2i in fluid_batch:
		if not pending_fluids.erase(p) or park_distant(p):
			continue
		var kind: int = fluids.get(p,0)
		if not kind:
			continue
		if kind == LAVA:
			for d: Vector2i in CONTACT:
				var q := p+d
				if fluids.has(q):
					continue
				var material: int = terrain.get_terrain_material(q.x,q.y)
				if material == Ground.SCHNEE or material == Ground.EIS:
					thaw(q)
				if wet.has(q):
					water.remove_water(q.x,q.y)
					terrain.set_terrain_material(p.x,p.y,terrain.MaterialType.STEIN)
					break
			if not fluids.has(p):
				continue
			if fluid_step % 3:
				moving[p] = true
				continue
		elif wet.has(p+Vector2i.UP):
			var above: Vector2i = p+Vector2i.UP
			water.remove_water(above.x,above.y)
			move_fluid(p,above,kind)
			water.add_water(p.x,p.y)
			continue
		for d: Vector2i in flow:
			var q := p+d
			if fluids.has(q) or wet.has(q) or not terrain.is_water_passable(q.x,q.y):
				continue
			if d.y == 0 and not fluids.has(p+Vector2i.UP) and not water.can_flow_to(q+Vector2i.DOWN):
				continue
			move_fluid(p,q,kind)
			wake_fluids(p)
			water.activate_incoming(p)
			break

func visible_fluids(view: Rect2) -> Array:
	var buckets := []
	if fluid_cells.is_empty():
		return buckets
	for x in range(floori(view.position.x/64),ceili(view.end.x/64)):
		for y in range(floori(view.position.y/64),ceili(view.end.y/64)):
			var key := Vector2i(x,y)
			if fluid_cells.has(key):
				buckets.append(fluid_cells[key])
	return buckets

func _draw():
	if surface.is_empty():
		return
	events.draw_warning()
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	if weather_visible and weather and view.position.y < 780:
		draw_splashes(view.grow(16))
	view = view.grow(40)
	if view.position.y < 780:
		draw_meadow(view)
	for bucket in visible_fluids(view):
		draw_fluid_bucket(bucket,view)
	draw_surface_details(view)
	if view.position.y < 780:
		forage.draw(self,view)

func draw_fluid_bucket(bucket: Dictionary, view: Rect2):
	for p in bucket:
		if view.has_point(p) and fluids.has(p):
			var hot: bool = fluids[p] == LAVA
			var edge := not fluids.has(p+Vector2i.UP)
			if edge and hot:
				request_light(p,Color("#ff7138"))
			var color := Color("#ffc44d") if edge else Color("#ff5020")
			if not hot:
				color = Color("#9485bf") if edge else Color("#302741")
			draw_rect(Rect2(p,Vector2.ONE),color)

func draw_disc(p: Vector2, radius: float, color: Color):
	var half_size := Vector2.ONE*radius
	draw_texture_rect(sky.cloud_disc,Rect2(p-half_size,half_size*2),false,color)

func draw_surface_details(view: Rect2):
	if view.position.y >= 800:
		return
	if terrain.profile == Worlds.WEST:
		for x in terrain.landmarks:
			var base := Vector2(x,terrain.surface_height(x))
			if terrain.get_terrain_material(x+160,int(base.y)+65) not in [Ground.KOHLE, Ground.GOLD]:
				continue
			if not view.grow(180).has_point(base):
				continue
			for dx in range(10,175,32):
				var foot := base + Vector2(dx,mini(65,roundi(dx*0.52)))
				draw_rect(Rect2(foot-Vector2(2,34),Vector2(4,34)),Color("#744126"))
				draw_rect(Rect2(foot-Vector2(12,35),Vector2(24,4)),Color("#b77943"))
				draw_disc(foot-Vector2(6,27),3,Color("#ffcc58"))
	if terrain.profile == Worlds.KNIGHTS:
		for x in terrain.landmarks:
			for dx in [-55,55]:
				var base := Vector2(x+dx,terrain.surface_height(x)-58)
				if terrain.get_terrain_material(int(base.x),int(base.y)) != Ground.ZIEGEL:
					continue
				draw_line(base,base+Vector2.UP*29,Color("#453533"),2)
				draw_colored_polygon(PackedVector2Array([base+Vector2(0,-29),base+Vector2(20,-24+sin(clock*3)*2),base+Vector2(0,-18)]),Color("#c84048"))
	var wide := get_canvas_transform().x.length() < 0.9
	for p: Vector2i in flower_index.query(view):
		if surface[p.x] != p.y or water.has_water(p.x,p.y-1):
			continue
		var cactus: bool = terrain.biome(p.x) == 2
		var base := Vector2(p)
		if wide and absf(p.x-player.position.x) > 360:
			draw_line(base,base+Vector2.UP*(19 if cactus else 6),Color("#4a965c"),4 if cactus else 2)
			continue
		if cactus:
			draw_cactus(base, hash(Vector2i(p.x,terrain.map_seed)))
			continue
		var bend := wind_at(p.x)*1.7
		var tip := base + Vector2(sin(clock*2+p.x)-bend,-5-p.x%5)
		var green := Color("#49845a")
		draw_line(base,tip,green,1)
		draw_line(base+Vector2(0,-3),base+Vector2(4,-7),green,1)
		draw_disc(tip,2,[Color("#ffce56"),Color("#ffe6ed"),Color("#f77d74")][p.x%3])
	for a in animals:
		var bird := int(a.x)%2 == 0
		if bird:
			if wind < 1.5 and daylight > 0.12 and absf(a.x-view.get_center().x) < view.size.x/2+175:
				draw_flock(a,view)
			continue
		var pos := a + Vector2(sin(clock*0.55+a.x)*62,sin(clock*1.6+a.x)*7)
		if pos.x < view.position.x or pos.x >= view.end.x or view.position.y > 770:
			continue
		var ceiling := flight_height(roundi(pos.x))
		pos.y = ceiling-14+sin(clock*3)*4
		if not view.has_point(pos):
			continue
		var x := roundi(pos.x)
		if x < 0 or x >= surface.size() or surface[x]-ceiling > 12:
			continue
		if daylight > 0.25 and not weather and terrain.biome(x) != 3:
			var w := 0.65+absf(sin(clock*10+a.x))*2
			var tint: Color = [Color("#ffb246"),Color("#7ce4ff"),Color("#ff9bc3")][int(a.x)%3]
			for side in [-1,1]:
				draw_disc(pos+Vector2(w*side,-1),w,tint)
				draw_disc(pos+Vector2(w*side,1.3),w*0.66,tint.darkened(0.18))
				draw_disc(pos+Vector2(w*side,-1),w*0.36,Color("#fff6c1"))
			draw_line(pos-Vector2.DOWN*2,pos+Vector2.DOWN*2,Color("#492c38"),1)

func draw_flock(home: Vector2, view: Rect2):
	var phase := clock*0.28+home.x
	var leader := home+Vector2(115*sin(phase),-34+sin(phase*3)*10)
	var count := 2+int(home.x/713)%2
	for i in count:
		var rank := ceili(i/2.0)
		var x := leader.x-18*rank*cos(phase)
		if x < 8 or x >= surface.size()-8 or x < view.position.x-8 or x > view.end.x+8:
			continue
		var y := leader.y+rank*(9 if i%2 else -9)+sin(clock*2+i)*3
		var p := Vector2(x,minf(y,flight_height(roundi(x))-22))
		var wing := sin(clock*9+home.x+i)*3.7*(0.6+0.4*sin(clock*1.2+i))-1
		var ink := Color("#233248")
		for side in [-1,1]:
			draw_colored_polygon([p,p+Vector2(side*3,wing-1),p+Vector2(side*6,wing*0.8),p+Vector2(side*3,wing+0.5),p+Vector2(0,1.3)],ink)
		draw_disc(p,1.2,ink)


func draw_meadow(view: Rect2):
	var stride := 21 if get_canvas_transform().x.length() < 0.9 else 7
	var start := maxi(0,floori(view.position.x/stride)*stride)
	var blades := PackedVector2Array()
	var colors := PackedColorArray()
	for x in range(start,mini(surface.size(),ceili(view.end.x)),stride):
		var y := surface[x]
		if y > 780 or y < view.position.y or y > view.end.y or water.has_water(x,y-1):
			continue
		if terrain.get_terrain_material(x,y) != Ground.GRAS:
			continue
		var code := hash(Vector2i(x,terrain.map_seed))
		var base := Vector2(x,y)
		var sway := sin(clock*2.1+x*0.09)*0.75 - wind_at(x)*1.6
		for i in (1 if stride == 21 else 3):
			var root := base + Vector2(i-1,0)
			var tip := root + Vector2(sway+i-1,-2-((code>>(i*3))%5))
			blades.append(root)
			blades.append(tip)
			colors.append(Color("#679441") if i != 1 else Color("#a6c85a"))
		if daylight < 0.5 and not weather and code%6 == 0:
			var bug := base + Vector2(sin(clock+x)*7,-19+sin(clock*1.6+x)*6)
			if bug.y > flight_height(x)-4:
				continue
			var pulse := (1-daylight*2)*(0.58+0.42*sin(clock*2+x))
			draw_circle(bug,4,Color(0.75,1,0.25,pulse*0.18))
			draw_circle(bug,1.1,Color(1,1,0.43,pulse))
	if not blades.is_empty():
		draw_multiline_colors(blades, colors, 1)

# Cache the top of each water column. Both wings must clear the bank.
func flight_height(x: int) -> int:
	var ceiling := 780
	for column in range(maxi(0,x-7),mini(surface.size(),x+8)):
		ceiling = mini(ceiling,surface[column])
		if surface_water.has(column):
			ceiling = mini(ceiling,water_top(column))
	return ceiling

func draw_cactus(base: Vector2, code: int):
	var height := 20 + code%15
	var flower := (code>>6)%3
	draw_set_transform(base,-0.012*wind_at(base.x))
	draw_rect(Rect2(-8,-1,16,2),Color("#83482770"))
	for side in [-1,1]:
		var y: int = -8-(code >> (5+side))%7
		var length: int = 6+(code >> (8+side))%7
		var joint := Vector2(side*8,y)
		draw_line(Vector2(0,y),joint,Color("#174b41"),6)
		draw_line(Vector2(0,y-1),joint+Vector2.UP,Color("#5ea75b"),3)
		plant_art.stamp(self,plant_art.ARM+length-6,joint+Vector2.DOWN*2,Rect2(-5,-19,10,20))
	plant_art.stamp(self,plant_art.TRUNK+height-20,Vector2.ZERO,Rect2(-6,-39,12,40))
	var bloom := Vector2(-1,-height-2)
	plant_art.stamp(self,plant_art.BLOOM+flower,bloom,Rect2(-5,-5,10,10))
	draw_set_transform(Vector2.ZERO)

func draw_splashes(view: Rect2):
	prepare_weather()
	# Aufprallpunkte bleiben während eines Spritzers an derselben Weltposition.
	var spacing := 26 if weather == 1 else 14
	spacing = roundi(spacing/get_parent().particle_density)
	var left := maxi(0,floori(view.position.x / spacing))
	var right := mini(terrain.WIDTH / spacing + 1,ceili(view.end.x / spacing))
	for i in range(left,right):
		var phase := clock*3.4 + i*0.618
		var t := fposmod(phase,1.0)
		var x := i*spacing + posmod(i*37 + floori(phase)*17,spacing)
		if x >= surface.size() or x < view.position.x or x >= view.end.x or surface[x] < view.position.y or weather_snow[weather_biomes[x]]:
			continue
		var y := surface[x]
		var wet: bool = (y > 780 or surface_water.has(x)) and water.has_water(x,y-1)
		if wet:
			if terrain.profile == Worlds.OCEAN and water.has_water(x,Worlds.SEA_LEVEL):
				y = Worlds.SEA_LEVEL
			else:
				while y > view.position.y and y > 0 and water.has_water(x,y-1):
					y -= 1
		var p := Vector2(x,y)
		if not view.has_point(p):
			continue
		var tint := Color(0.75,0.91,1.0,0.85*(1.0-t))
		if wet:
			draw_line(p-Vector2.RIGHT*8*t,p+Vector2.RIGHT*8*t,tint,1.2)
		var center := p + Vector2(-wind*1.6*t,-(12+4*weather)*t*(1-t))
		var dx := Vector2(5*t,0)
		draw_line(center-dx,center-dx+Vector2(-1,1),tint,1.1)
		draw_line(center+dx,center+dx+Vector2.ONE,tint,1.1)

func snapshot() -> Dictionary:
	return {"wildlife":wildlife.snapshot(),"rain":water.rain.duplicate(),"torches":atmosphere.torches.duplicate(),"events":events.snapshot(),"hour":hour,"weather":weather,"remaining":remaining,"clock":clock,"drift":cloud_drift,
		"vaults":caves.vaults.duplicate(),"chambers":caves.chambers.duplicate(),
		"picked":forage.picked.duplicate(),"collection":caves.collection.duplicate(),"plants":caves.plants.duplicate(),
		"sea":generator.sea,"banks":generator.banks.duplicate(),"fossils":caves.fossils.duplicate(),"bolt":next_bolt,"flash":flash,"fluids":fluids.duplicate(),"step":step,"tick":tick}

func valid(data, ground, wet, seed_id := 0) -> bool:
	if ground is Dictionary:
		var reader = preload("res://environment/terrain_pages.gd").new()
		reader.reset(seed_id,ground.blocks)
		ground = reader
	if not data is Dictionary or not data.get("fluids") is Dictionary or data.fluids.size() > MAX_FLUIDS:
		return false
	if data.has("wildlife") and not wildlife.valid(data.wildlife):
		return false
	if not forage.valid(data.get("picked",{}),terrain):
		return false
	var drops = data.get("rain",{})
	if not drops is Dictionary or drops.size() > water.MAX_RAIN:
		return false
	for p in drops:
		if not p is Vector2i or not wet.has(p) or drops[p] != true:
			return false
	if not atmosphere.valid(data.get("torches",{})) or not events.valid(data.get("events",{})):
		return false
	var coast = data.get("sea", Rect2i())
	if not coast is Rect2i or (coast != Rect2i() and (not coast.has_area() or not Rect2i(0,0,terrain.WIDTH,terrain.HEIGHT).encloses(coast))):
		return false
	var banks = data.get("banks", [])
	if not banks is Array or banks.size() > generator.LAKE_COUNT*(1+generator.EXTRA_SEAS.size()):
		return false
	for bank in banks:
		if not bank is Rect2i or not bank.has_area() or not Rect2i(0,0,terrain.WIDTH,terrain.HEIGHT).encloses(bank):
			return false
	var sealed = data.get("vaults",{})
	var rooms = data.get("chambers",{})
	if not sealed is Dictionary or not rooms is Dictionary or sealed.size()+rooms.size() > 96:
		return false
	for cell in sealed:
		if not cell is Vector2i or not sealed[cell] is Vector2i or sealed[cell]/caves.Treasure.CELL != cell or rooms.has(sealed[cell]):
			return false
	for center in sealed.values()+rooms.keys():
		if not center is Vector2i or center.x < 44 or center.x >= terrain.WIDTH-44 or center.y < 1250 or center.y >= terrain.HEIGHT-26:
			return false
	for field in ["plants","collection","fossils"]:
		var points = data.get(field,{})
		if not points is Dictionary or points.size() > 16384:
			return false
		for p in points:
			if not p is Vector2i or not terrain.is_inside(p.x,p.y):
				return false
			if points[p] is bool:
				if not points[p]:
					return false
			elif field == "plants" or not points[p] is int or points[p] not in range(1,7):
				return false
			elif points[p] >= 4 and not rooms.has(p-caves.Treasure.CHEST):
				return false
	var finds = data.get("fossils", {})
	if not finds is Dictionary or finds.size() > 4096:
		return false
	for point in finds:
		if not point is Vector2i or not terrain.is_inside(point.x,point.y) or point.y < 1250 or data.get("collection",{}).has(point):
			return false
	for key in ["hour","remaining","clock","bolt","flash","tick","drift"]:
		if key == "drift" and not data.has(key):
			continue
		if not data.get(key) is float or not is_finite(data[key]) or data[key] < 0:
			return false
	if data.hour >= 24 or not data.get("weather") is int or data.weather not in [0,1,2]:
		return false
	if not data.get("step") is int or data.step < 0:
		return false
	for p in data.fluids:
		if not p is Vector2i or not terrain.is_inside(p.x,p.y) or wet.has(p):
			return false
		if ground.read(p.x,p.y) != 0 or data.fluids[p] not in [LAVA,OIL]:
			return false
	return true

func restore(data: Dictionary):
	caves.map_until = -1.0
	caves.gas_timer = 0.0
	hour = data.get("hour",8.0)
	weather = data.get("weather",0)
	wind = float(weather)
	remaining = data.get("remaining",150.0)
	clock = data.get("clock",0.0)
	events.restore(data.get("events",{}))
	atmosphere.torches = data.get("torches",{}).duplicate()
	cloud_drift = data.get("drift",clock)
	next_bolt = data.get("bolt",4.0)
	flash = data.get("flash",0.0)
	step = data.get("step",0)
	tick = data.get("tick",0.0)
	generator.sea = data.get("sea", Rect2i())
	generator.banks = data.get("banks", []).duplicate()
	if generator.banks.is_empty() and generator.sea.has_area():
		generator.banks.append(generator.sea.grow_individual(generator.BEACH_WIDTH,0,generator.BEACH_WIDTH,0))
	caves.vaults = data.get("vaults",{}).duplicate() if data.has("vaults") else caves.Treasure.sites(terrain)
	caves.chambers = data.get("chambers",{}).duplicate()
	caves.hint_until = -1
	caves.fossils = data.get("fossils",{}).duplicate()
	caves.rebuild_details()
	caves.reveal_time.clear()
	forage.picked = data.get("picked",{}).duplicate()
	caves.collection = data.get("collection",{}).duplicate()
	if data.has("plants"):
		caves.plants.clear()
		for point in data.plants:
			caves.plants.add(point)
	else:
		caves.seed_legacy_plants()
	water.rain = data.get("rain",{}).duplicate()
	fluids = data.get("fluids",{}).duplicate()
	populate()
	if data.has("wildlife"):
		wildlife.restore(data.wildlife)
	update_light()



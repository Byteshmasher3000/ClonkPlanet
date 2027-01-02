extends RefCounted

# Nur diese Szenen und Eigenschaften dürfen aus Spielständen entstehen.
const SCENES = {
	"defense": preload("res://buildings/defense.tscn"),
	"settlement": preload("res://buildings/settlement.tscn"),
	"market": preload("res://buildings/market.tscn"),
	"museum": preload("res://buildings/museum.tscn"),
	"fluid_station": preload("res://buildings/fluid_station.tscn"),
	"pole": preload("res://power/pole.tscn"),
	"transport": preload("res://gameplay/transport.tscn"),
	"item": preload("res://gameplay/item.tscn"),
	"cart": preload("res://gameplay/cart.tscn"),
	"tree": preload("res://environment/tree.tscn"),
	"warehouse": preload("res://buildings/warehouse.tscn"),
	"factory": preload("res://buildings/factory.tscn"),
	"hydro": preload("res://power/hydro.tscn"),
	"workshop": preload("res://buildings/workshop.tscn"),
	"water_pump": preload("res://buildings/water_pump.tscn"),
	"coal_power_plant": preload("res://power/coal_power_plant.tscn"),
	"wind_turbine": preload("res://power/wind_turbine.tscn"),
	"battery": preload("res://power/battery.tscn"),
}
const FIELDS = {
	"defense": "model cooldown",
	"settlement": "model staff grain flour bread progress cooldown",
	"market": "",
	"museum": "featured",
	"fluid_station": "kind amount valves branch_a branch_b",
	"Player": "pickup_exclusions position oxygen swimming head_underwater drowning_timer health is_dead invulnerable_timer respawn_timer spawn_position velocity grounded jump_was_pressed fall_jump_used jump_buffer facing animation_time is_walking is_digging dig_timer dig_animation dig_target selected_slot active_radius fill_pixels sand_buffer snow_buffer earth_buffer collected_stone collected_gold stone_buffer gold_buffer iron_buffer silber_buffer kupfer_buffer schwefel_buffer ore_pixels coal_buffer brick_mining_buffer",
	"TerrainBuilder": "place_timer stone_buffer brick_buffer",
	"BuildManager": "selected_building build_mode",
	"BuildingManager": "check_timer",
	"Water": "simulation_timer flow_direction",
	"PowerManager": "update_timer storage_step",
	"CableManager": "network_timer",
	"item": "charge item_type stack_count velocity grounded pickup_timer",
	"pole": "",
	"transport": "mode depth shaft_depth direction filter_slot",
	"cart": "parked lamp_on pickup_exclusions model fuel heading automatic cargo selected_cargo velocity grounded wheel_rotation grabbed",
	"tree": "burning health growth is_cut is_falling fall_progress fall_direction hit_timer",
	"warehouse": "bulk_only level assignment cargo mine_counts charges pumps sand snow buckets water_buckets lava_buckets silver copper sulfur silver_bars copper_bars industry_stock stored_stone stored_gold stored_wood stored_planks stored_bricks stored_bars stored_coal stored_earth stored_saplings stored_iron ingots tools parts",
	"factory": "level chain model production_active job production_timer production_duration status_text stock auto_job",
	"hydro": "current_power angle",
	"workshop": "stored_planks stored_bricks stored_bars production_active production_type production_timer production_duration production_powered status_text",
	"water_pump": "fluid inlet_link outlet_link enabled irrigating pumping requested_power check_timer transfer_credit status_text rotor_angle intake_position outlet_position",
	"coal_power_plant": "generator stored_coal burn_remaining current_power smoke_timer flame_time",
	"wind_turbine": "level wind_strength target_wind wind_timer rotor_angle current_power",
	"battery": "",
}
const FIXED = ["Player", "TerrainBuilder", "BuildManager", "BuildingManager", "Water", "PowerManager", "CableManager"]
const PORTS = ["pole", "transport", "factory", "hydro", "battery", "wind_turbine", "coal_power_plant", "workshop", "water_pump"]


static func kind_of(node) -> String:
	var kind = node.scene_file_path.get_file().get_basename()
	if SCENES.has(kind) and SCENES[kind].resource_path == node.scene_file_path:
		return kind
	return ""


static func fields(kind: String) -> PackedStringArray:
	var names = FIELDS[kind].split(" ", false)
	if SCENES.has(kind):
		names.append("position")
		names.append("z_index")
	return names


static func capture_fields(node, kind: String) -> Dictionary:
	var values := {}
	for key in fields(kind):
		values[key] = node.get(key)
	return values.duplicate(true)


static func capture(world, live := false) -> Dictionary:
	var buildings = world.get_node("BuildingManager")
	var power = world.get_node("PowerManager")
	var water = world.get_node("Water")
	buildings.register_buildings()
	var state = {
		"journey": world.journey.snapshot() if not live else {},
		"journal": world.get_node("HUD").journal.snapshot() if not live else {},
		"rules": world.rules.snapshot(),
		"charges": world.hazards.charges.duplicate(true),
		"research": world.research.level,
		"projects": world.research.snapshot(),
		"research_stages": world.research.NAMES.size(),
		"combat": world.combat.snapshot(),
		"market": world.market.snapshot(),
		"population": world.population.snapshot(),
		"outer_regions": true,
		"regional_rooms": world.terrain.depths.regional,
		"legacy_bottom": world.get_node("Terrain").depths.legacy_bottom,
		"dimensions": Vector2i(world.get_node("Terrain").WIDTH,world.get_node("Terrain").HEIGHT),
		"profile": world.get_node("Terrain").profile,
		"variation": world.get_node("Terrain").variation,
		"map_seed": world.get_node("Terrain").map_seed,
		"terrain": world.get_node("Terrain").materials.snapshot() if not live else null,
		"nature": world.get_node("Nature").snapshot() if not live else null,
		"water": water.water_pixels.keys() if not live else null,
		"active": water.pending_positions() if not live else null,
		"objects": [], "cables": [],
	}
	for key in FIXED:
		state[key] = capture_fields(world.get_node(key), key)
	var ids := {}
	for node in world.get_children():
		var kind := kind_of(node)
		if kind.is_empty() or node.is_queued_for_deletion():
			continue
		ids[node] = state.objects.size()
		var record = {"kind": kind, "values": capture_fields(node, kind)}
		if live:
			record.id = node.get_instance_id()
			record.shown = node.visible
		if buildings.building_states.has(node):
			record.damage = buildings.building_states[node].duplicate()
		if power.storages.has(node):
			record.energy = power.storages[node].energy
		if power.consumers.has(node):
			record.demand = power.consumers[node].demand
		state.objects.append(record)
	var player = world.get_node("Player")
	if is_instance_valid(world.reserve_worker):
		state.worker = capture_fields(world.reserve_worker, "Player")
	state.carried = ids.get(player.carried_item, -1)
	state.hand = player.hand
	state.inventory = []
	for item in player.inventory:
		state.inventory.append(ids.get(item, -1))
	for cable in world.get_node("CableManager").cables:
		if ids.has(cable.a) and ids.has(cable.b):
			state.cables.append(Vector2i(ids[cable.a], ids[cable.b]))
	return state


static func valid_fields(node, kind, values) -> bool:
	if not values is Dictionary:
		return false
	if kind == "Player":
		if not values.has("pickup_exclusions"):
			values.pickup_exclusions = {}
		if not values.pickup_exclusions is Dictionary:
			return false
		for id in values.pickup_exclusions:
			if not id is int or not preload("res://data/goods.gd").DATA.has(id):
				return false
	if kind == "warehouse" and not values.has("bulk_only"):
		values.bulk_only = false
	if kind in ["warehouse","factory","wind_turbine"]:
		if not values.has("level"):
			values.level = 1
		if values.level not in [1,2,3]:
			return false
	if kind == "factory":
		if not values.has("chain"):
			values.chain = 0
		if values.chain not in [0,1,2]:
			return false
	if kind in ["warehouse","Player"]:
		var field := "industry_stock" if kind == "warehouse" else "ore_pixels"
		var count: int = node.ITEM_NAMES.size()-25 if kind == "warehouse" else node.VEIN_GOODS.size()
		if not values.has(field):
			var empty: Array[int] = []
			empty.resize(count)
			values[field] = empty
		if kind == "warehouse" and values[field] is Array and values[field].size() in [46,62]:
			while values[field].size() < count:
				values[field].append(0)
		if not values[field] is Array or values[field].size() != count or not values[field].all(func(n): return n is int and n >= 0):
			return false
	if kind == "warehouse":
		if not values.has("assignment"):
			values.assignment = 0
			values.cargo = -1
			values.mine_counts = {}
		if values.assignment not in [0,1,2,3] or not values.get("mine_counts") is Dictionary:
			return false
		if values.get("cargo") != -1 and values.get("cargo") not in preload("res://gameplay/cart.gd").CARGO_TYPES:
			return false
		for id in values.mine_counts:
			if id not in [0,1,6,9,20,21,22,25,26,27,28,29,30,47] or not values.mine_counts[id] is int or values.mine_counts[id] not in range(100):
				return false
	if kind == "transport" and not values.has("shaft_depth"):
		values.shaft_depth = values.get("depth",0.0)
	if kind == "transport" and not values.has("filter_slot"):
		values.filter_slot = -1
	if kind == "factory" and not values.has("auto_job"):
		values.auto_job = -1
	if kind == "BuildManager" and values.get("selected_building") not in node.BuildingType.values():
		return false
	if kind == "tree" and not values.has("burning"):
		values.burning = false
	if kind == "cart" and not values.has("model"):
		values.model = 0
		values.automatic = false
	if kind == "cart":
		for field in ["parked","lamp_on"]:
			if not values.has(field):
				values[field] = false
		if not values.has("pickup_exclusions"):
			values.pickup_exclusions = {}
		if not values.pickup_exclusions is Dictionary:
			return false
		for id in values.pickup_exclusions:
			if id not in node.CARGO_TYPES:
				return false
		if not values.has("fuel"):
			values.fuel = 60.0
		if not values.has("heading"):
			values.heading = 1
		if values.heading not in [-1,1] or not values.fuel is float or not (values.fuel >= 0 and values.fuel <= 60):
			return false
	# Spielstaende vor der Einfuehrung physischer Erde.
	if kind == "item" and not values.has("stack_count"):
		values.stack_count = 1
	if kind == "water_pump" and not values.has("fluid"):
		values.fluid = 0
		values.inlet_link = false
		values.outlet_link = false
	if kind == "water_pump" and not values.has("irrigating"):
		values.irrigating = false
	if kind == "Player" and not values.has("fall_jump_used"):
		values.fall_jump_used = false
		values.jump_buffer = 0.0
	if kind == "Player" and not values.has("sand_buffer"):
		values.sand_buffer = 0
		values.snow_buffer = 0
	if kind == "Player":
		for field in ["iron_buffer", "silber_buffer", "kupfer_buffer", "schwefel_buffer"]:
			if not values.has(field):
				values[field] = 0
	if kind == "item" and not values.has("charge"):
		values.charge = 0.0
	if kind == "warehouse":
		if not values.has("charges"):
			values.charges = node.charges.duplicate()
			values.pumps = 0
		for field in ["ingots", "tools", "parts", "sand", "snow", "buckets", "water_buckets", "lava_buckets", "silver", "copper", "sulfur", "silver_bars", "copper_bars"]:
			if not values.has(field):
				values[field] = 0
		if not values.has("stored_iron"):
			values.stored_iron = 0
		if not values.has("stored_saplings"):
			values.stored_saplings = 0
	if kind == "Player" and not values.has("fill_pixels"):
		values.fill_pixels = 0 if values.has("earth_buffer") else values.get("collected_earth", 0)
	if kind == "Player" and not values.has("earth_buffer"):
		values.earth_buffer = 0
	if kind == "warehouse" and not values.has("stored_earth"):
		values.stored_earth = 0
	for key in fields(kind):
		if not values.has(key) or typeof(values[key]) != typeof(node.get(key)):
			return false
	if kind == "defense":
		return values.model in range(3) and is_finite(values.cooldown) and values.cooldown >= 0 and values.cooldown <= 2
	if kind == "settlement":
		return preload("res://buildings/settlement.gd").valid(values)
	return true


static func water_index(state: Dictionary, seen) -> bool:
	const Ground = preload("res://environment/terrain.gd")
	var bounds := Rect2i(0, 0, Ground.WIDTH, Ground.HEIGHT)
	var reader = Ground.Pages.new()
	reader.reset(state.get("map_seed",-1),state.terrain.blocks)
	for pos in state.water:
		if not pos is Vector2i or not bounds.has_point(pos) or seen.has(pos):
			return false
		if reader.read(pos.x,pos.y) != Ground.MaterialType.LUFT:
			return false
		if seen is Dictionary:
			seen[pos] = true
		else:
			seen.add(pos)
	for pos in state.active:
		if not seen.has(pos):
			return false
	return true


static func validate(world, state: Dictionary, freshly_captured := false) -> bool:
	if not world.journey.valid(state.get("journey",{})):
		return false
	if not world.get_node("HUD").journal.valid(state.get("journal",{})):
		return false
	if not world.rules.valid(state.get("rules",{})):
		return false
	if not world.hazards.valid(state.get("charges",[])):
		return false
	if typeof(state.get("research", 4)) != TYPE_INT or state.get("research", 4) not in range(1,world.research.NAMES.size()+1):
		return false
	if not world.research.valid(state.get("projects")):
		return false
	if not world.combat.valid(state.get("combat",{})):
		return false
	if state.has("population") and not world.population.valid(state.population):
		return false
	if state.has("market") and not world.market.valid(state.market):
		return false
	if state.has("worker") and not valid_fields(world.get_node("Player"), "Player", state.worker):
		return false
	if not Worlds.valid_profile(state):
		return false
	var terrain = world.get_node("Terrain")
	if state.get("legacy_bottom",0) not in [0,2000,3000,4500]:
		return false
	if state.get("dimensions",Vector2i(terrain.WIDTH,terrain.HEIGHT)) != Vector2i(terrain.WIDTH,terrain.HEIGHT):
		return false
	# Beim Speichern prüft write_slot die komprimierten Seiten im Schreibthread.
	if not freshly_captured and not terrain.Pages.valid(state.get("terrain"),terrain.MaterialType.size()):
		return false
	for key in ["water", "active", "objects", "cables"]:
		if not state.get(key) is Array:
			return false
	if state.water.size() > world.get_node("Water").MAX_WATER_PIXELS:
		return false
	var seen = preload("res://environment/water_pages.gd").new()
	if freshly_captured:
		# Beim Aufnehmen existiert der Index bereits. Der Schreibthread prüft
		# anschließend alle kopierten Positionen, bevor er eine Datei anlegt.
		seen = world.get_node("Water").water_pixels
	elif not water_index(state, seen):
		return false
	if state.has("nature") and not world.get_node("Nature").valid(state.nature,state.terrain,seen,state.get("map_seed",-1)):
		return false
	for key in FIXED:
		if not valid_fields(world.get_node(key), key, state.get(key)):
			return false
	for record in state.objects:
		if not record is Dictionary or not SCENES.has(record.get("kind")):
			return false
		var sample = SCENES[record.kind].instantiate()
		var valid := valid_fields(sample, record.kind, record.get("values"))
		sample.free()
		if not valid:
			return false
		var types := preload("res://gameplay/cart.gd").ITEM_NAMES.size()
		if record.kind == "fluid_station":
			var station = record.values
			var spec = preload("res://buildings/fluid_station.gd")
			if station.kind not in range(4) or station.amount < 0 or station.amount > spec.CAPACITY or station.valves not in range(4):
				return false
			if station.kind == spec.SPLITTER and station.amount != 0:
				return false
			for endpoint in [station.branch_a,station.branch_b]:
				if endpoint != spec.NONE and (not terrain.is_inside(endpoint.x,endpoint.y) or station.kind != spec.SPLITTER):
					return false
		if record.kind == "water_pump" and (record.values.fluid not in range(3) or (record.values.irrigating and record.values.fluid != 0)):
			return false
		if record.kind == "museum":
			var exhibits = record.values.featured
			if exhibits.size() > 3 or not exhibits.all(func(p): return state.get("nature",{}).get("collection",{}).has(p)):
				return false
		if record.kind == "factory":
			var data = record.values
			var recipes = preload("res://buildings/factory.gd").RECIPES
			if data.model not in range(recipes.size()) or data.job not in range(recipes[data.model].size()):
				return false
			if data.auto_job < -1 or data.auto_job >= recipes[data.model].size():
				return false
			if data.stock.size() == 2 or (data.model == 6 and data.stock.size() == 13) or (data.model in [0,7] and data.stock.size() == 5):
				while data.stock.size() < recipes[data.model].size():
					data.stock.append(0)
			if data.stock.size() != recipes[data.model].size() or not data.stock.all(func(n): return n is int and n >= 0):
				return false
		if record.kind == "transport":
			if record.values.filter_slot < -1 or record.values.filter_slot >= types:
				return false
			if record.values.mode not in preload("res://gameplay/transport.gd").Mode.values() or record.values.direction not in [-1, 1]:
				return false
			if not is_finite(record.values.shaft_depth) or record.values.shaft_depth < 0 or record.values.shaft_depth > terrain.HEIGHT:
				return false
			if not is_finite(record.values.depth) or record.values.depth < 0 or record.values.depth > terrain.HEIGHT:
				return false
			if record.values.mode == 0 and not record.get("demand") is float:
				return false
		if record.kind == "cart":
			if record.values.model not in range(preload("res://gameplay/cart.gd").Model.size()):
				return false
			if record.values.cargo.size() in [7, 8, 9, 10, 13, 16, 18, 65, 81]:
				while record.values.cargo.size() < types:
					record.values.cargo.append(0)
			if record.values.cargo.size() != types or record.values.selected_cargo not in range(types):
				return false
		if record.kind == "item" and (record.values.item_type not in range(preload("res://gameplay/item.gd").ItemType.size()) or record.values.stack_count not in range(1, 48)):
			return false
		if record.kind == "warehouse":
			if record.values.pumps < 0 or not record.values.charges.all(func(v): return v is float and v >= 0 and v <= 1000):
				return false
		if record.kind == "item" and record.values.item_type == 13:
			if record.values.stack_count != 1 or not (record.values.charge >= 0 and record.values.charge <= 1000):
				return false
		if record.kind == "battery" and not record.get("energy") is float:
			return false
		if record.kind in ["factory", "workshop", "water_pump"] and not record.get("demand") is float:
			return false
		if record.has("damage"):
			if not record.damage is Dictionary or not record.damage.get("sprinkler",false) is bool:
				return false
			var heat = record.damage.get("heat",0.0)
			if not heat is float or not (heat >= 0 and heat <= 10):
				return false
			for key in ["health", "max_health", "support"]:
				if typeof(record.damage.get(key)) not in [TYPE_FLOAT, TYPE_INT]:
					return false
	if not state.get("carried") is int or state.carried < -1 or state.carried >= state.objects.size():
		return false
	if state.carried >= 0 and state.objects[state.carried].kind != "item":
		return false
	if state.has("inventory"):
		if not state.inventory is Array or state.inventory.size() not in [3, 20] or not state.get("hand") is int or state.hand not in range(-1, state.inventory.size()):
			return false
		if (state.inventory[state.hand] if state.hand >= 0 else -1) != state.carried:
			return false
		for id in state.inventory:
			if not id is int or id < -1 or id >= state.objects.size():
				return false
			if id >= 0 and (state.objects[id].kind != "item" or state.inventory.count(id) != 1):
				return false
	for edge in state.cables:
		if not edge is Vector2i or edge.x == edge.y:
			return false
		for index in [edge.x, edge.y]:
			if index < 0 or index >= state.objects.size() or state.objects[index].kind not in PORTS:
				return false
			if state.objects[index].kind == "transport" and state.objects[index].values.mode != 0:
				return false
	return true


static func apply_fields(node, kind, values) -> void:
	for key in fields(kind):
		node.set(key, values[key])
	node.queue_redraw()


static func expand_legacy(state: Dictionary,destination := -1) -> bool:
	const Ground = preload("res://environment/terrain.gd")
	if state.get("terrain") is Dictionary:
		return true
	if not state.get("terrain") is PackedByteArray:
		return false
	var old_size = state.get("dimensions", Vector2i(4000,2000))
	if old_size not in [Vector2i(4000,2000), Vector2i(6000,4500), Vector2i(6000,3000),Vector2i(6000,6144)]:
		return true
	if state.terrain.size() != old_size.x * old_size.y:
		return false
	if not Worlds.valid_profile(state) or not state.get("water") is Array:
		return false
	# Frische Randgebiete erzeugen, ohne Daten aus der gerade gespielten Welt zu übernehmen.
	var extra = Ground.new()
	extra.map_seed = state.get("map_seed",-1)
	extra.profile = state.get("profile",0)
	extra.variation = state.get("variation",0)
	if destination < 0:
		destination = state.journey.get("current",0) if state.get("journey") is Dictionary else 0
	if destination > 0 and destination < preload("res://environment/destinations.gd").NAMES.size():
		var addition := {Player={},market={coins=0},combat={}}
		preload("res://environment/destinations.gd").generate(addition,destination,extra.map_seed)
		extra.materials.reset(extra.map_seed,addition.terrain.blocks)
		for point in addition.water:
			if point.x >= old_size.x:
				state.water.append(point)
		if state.get("nature") is Dictionary and state.nature.get("fluids") is Dictionary:
			for point in addition.nature.fluids:
				if point.x >= old_size.x and state.nature.fluids.size() < 12000:
					state.nature.fluids[point] = addition.nature.fluids[point]
	else:
		extra.depths.regional = false
		extra.generate_terrain()
		var caves = preload("res://environment/water_generator.gd").new()
		caves.terrain = extra
		caves.rng = Worlds.generator(extra.map_seed,extra.profile,2)
		caves.generate_caves()
		if extra.profile != Worlds.OCEAN and state.get("nature") is Dictionary and state.nature.get("banks",[]) is Array:
			caves.generate_outer_lakes(state.water)
			state.nature.banks = state.nature.get("banks",[])+caves.banks
		caves.free()
		if extra.profile == Worlds.OCEAN:
			for x in range(old_size.x,extra.WIDTH):
				for y in range(Worlds.SEA_LEVEL,extra.surface_height(x)):
					state.water.append(Vector2i(x,y))
	extra.materials.overlay(state.terrain,old_size)
	state.erase("outer_regions")
	state.erase("regional_rooms")
	state.terrain = extra.materials.snapshot()
	if old_size.y != 6144:
		state.legacy_bottom = old_size.y
	elif state.get("projects") is Dictionary and state.projects.get("completed") is Dictionary and state.projects.completed.has("core"):
		state.projects.original_core = true
	state.dimensions = Vector2i(extra.WIDTH,extra.HEIGHT)
	extra.free()
	return true

static func restore(world, state: Dictionary) -> bool:
	if not expand_legacy(state):
		return false
	if not validate(world, state):
		return false
	configure_terrain(world.terrain,state)
	return restore_contents(world,state)

static func restore_trip(world,state: Dictionary,screen) -> bool:
	await screen.advance(45,"Geländeblöcke prüfen")
	if not validate(world,state):
		return false
	configure_terrain(world.terrain,state)
	await screen.advance(78,"Siedlung und Inventar laden")
	return restore_contents(world,state)

static func configure_terrain(terrain,state: Dictionary):
	terrain.profile = state.get("profile",0)
	terrain.variation = state.get("variation",0)
	terrain.map_seed = state.get("map_seed",-1)
	terrain.depths.regional = state.get("regional_rooms",false) == true
	terrain.depths.legacy_bottom = state.get("legacy_bottom",0)
	terrain.configure_map()
	terrain.materials.reset(terrain.map_seed,state.terrain.blocks)
	terrain.rebuild_palette()

static func restore_outer_regions(world):
	var terrain = world.terrain
	var nature = world.get_node("Nature")
	var caves = nature.caves
	caves.seed_outer_plants(terrain.materials)
	nature.forage.rebuild(caves)
	var sites: Dictionary = caves.Treasure.sites(terrain)
	for cell in sites:
		if caves.vaults.size()+caves.chambers.size() >= 60:
			break
		var point: Vector2i = sites[cell]
		if (point.x >= 6000 or point.y >= 6144) and not caves.chambers.has(point):
			caves.vaults.get_or_add(cell,point)
	var trees = world.get_tree().get_nodes_in_group("trees")
	if not trees.any(func(tree): return not tree.is_queued_for_deletion() and tree.position.x >= 6000):
		world.generate_trees(6000)
	world.population.generate_villages(Worlds.generator(terrain.map_seed,terrain.profile,70),1)

static func restore_contents(world,state: Dictionary) -> bool:
	var terrain = world.get_node("Terrain")
	var water = world.get_node("Water")
	var positions: Array[Vector2i] = []
	positions.assign(state.water)
	if not water.restore_water_positions(positions,false):
		return false
	world.journey.restore(state.get("journey",{}))
	world.get_node("Nature").surface.clear()
	world.get_node("Nature").restore(state.get("nature",{}))
	world.market.restore(state.get("market",{}))
	world.hazards.restore(state.get("charges",[]))
	world.research.level = state.get("research", 4)
	world.research.configure(terrain.profile)
	world.research.restore(state.projects)
	if not state.has("research_stages") and world.research.level == 5:
		world.research.level = 7
	world.combat.restore(state.get("combat",{}))
	world.rules.restore(state.get("rules",{}))
	world.get_node("HUD").journal.restore(state.get("journal",{}))
	for pos in state.active:
		water.active_pixels[pos] = true
	var player = world.get_node("Player")
	var buildings = world.get_node("BuildingManager")
	var cables = world.get_node("CableManager")
	var power = world.get_node("PowerManager")
	player.inside = null
	player.show()
	player.inventory.fill(null)
	cables.selected_connection = null
	cables.cables.clear()
	buildings.building_states.clear()
	buildings.particles.clear()
	world.get_node("BuildManager").stock = null
	for node in world.get_children():
		if not kind_of(node).is_empty():
			world.remove_child(node)
			node.queue_free()
	for key in FIXED:
		apply_fields(world.get_node(key), key, state[key])
	if is_instance_valid(world.reserve_worker):
		world.reserve_worker.free()
	if state.has("worker"):
		world.add_worker()
		apply_fields(world.reserve_worker, "Player", state.worker)
	# _ready registriert Stromanschlüsse und setzt Pumpenpositionen zurück.
	# Daher erst danach die gespeicherten Werte und Verbindungen einsetzen.
	var nodes := []
	for record in state.objects:
		var node = SCENES[record.kind].instantiate()
		if record.kind in ["settlement","factory"]:
			node.model = record.values.model
		if record.kind == "transport":
			node.mode = record.values.mode
		world.add_child(node)
		nodes.append(node)
		apply_fields(node, record.kind, record.values)
		if record.kind == "tree" and node.is_cut:
			node.queue_free()
		if record.has("damage") and node.is_in_group("buildings"):
			buildings.building_states[node] = record.damage.duplicate()
		if record.kind == "battery":
			power.storages[node].energy = record.energy
		if power.producers.has(node):
			power.set_production(node, node.current_power)
		if power.consumers.has(node):
			power.set_demand(node, record.demand)
	world.population.restore(state.get("population",{}))
	if not state.get("outer_regions",false) and world.journey.current == 0:
		restore_outer_regions(world)
	var inventory = state.get("inventory", [state.carried, -1, -1])
	for i in inventory.size():
		if inventory[i] >= 0:
			var item = nodes[inventory[i]]
			item.carrier = player
			player.inventory[i] = item
	player.select_hand(state.get("hand", 0) if state.carried >= 0 else -1)
	for edge in state.cables:
		cables.cables.append({"a": nodes[edge.x], "b": nodes[edge.y]})
	cables.update_networks()
	cables.refresh_wires(true)
	player.recover_position()
	player.get_node("Camera2D").reset_smoothing()
	return true



extends Node2D

var particle_density := 1.0

const ITEM_SCENE = preload("res://gameplay/item.tscn")
const WAREHOUSE_SCENE = preload("res://buildings/warehouse.tscn")
const TREE_SCENE = preload("res://environment/tree.tscn")
const WORKSHOP_SCENE = preload("res://buildings/workshop.tscn")
const CART_SCENE = preload("res://gameplay/cart.tscn")
const WIND_TURBINE_SCENE = preload("res://power/wind_turbine.tscn")
const COAL_POWER_PLANT_SCENE = preload("res://power/coal_power_plant.tscn")
const BATTERY_SCENE = preload("res://power/battery.tscn")
const WATER_PUMP_SCENE = preload("res://buildings/water_pump.tscn")

@export var test_buildings_on_start := false
@export var starter_machines := false

@onready var terrain = $Terrain
var breeze_rng := RandomNumberGenerator.new()
var next_breeze := 0.0
var population := preload("res://environment/population.gd").new()
var market := preload("res://gameplay/market.gd").new()
var rules = preload("res://gameplay/game_modes.gd").new()
var research = preload("res://gameplay/research.gd").new()
var hazards = preload("res://gameplay/hazards.gd").new()
var combat = preload("res://gameplay/combat.gd").new()
var journey = preload("res://gameplay/expeditions.gd").new()
var industry = preload("res://gameplay/future.gd").new()
var reserve_worker
var stock_revision := 0
@onready var main_actor = $Player
@onready var network = $Coop

# Visible chunks and both LAN players always get the full simulation.
func simulation_tier(point: Vector2) -> int:
	if terrain.previous_window.has_point(Vector2i(point)/128):
		return 0
	var distance := point.distance_squared_to(main_actor.position)
	if is_instance_valid(network.guest):
		distance = minf(distance,point.distance_squared_to(network.guest.position))
	return 0 if distance <= 900*900 else (1 if distance <= 2400*2400 else 2)


func add_worker():
	reserve_worker = preload("res://gameplay/player.gd").new()
	reserve_worker.partner = true
	reserve_worker.spawn_position = $Player.spawn_position
	reserve_worker.modulate = Color("#99dcff")
	add_child(reserve_worker)


func switch_worker():
	if $Coop.joining or $Coop.hosting or $BuildManager.build_mode:
		return
	for cart in get_tree().get_nodes_in_group("carts"):
		if cart.riding() or cart.grabbed:
			return
	if not is_instance_valid(reserve_worker):
		add_worker()
	if reserve_worker.is_dead:
		return
	var snapshot = preload("res://persistence/world_snapshot.gd")
	var active = snapshot.capture_fields($Player, "Player")
	snapshot.apply_fields($Player, "Player", snapshot.capture_fields(reserve_worker, "Player"))
	snapshot.apply_fields(reserve_worker, "Player", active)
	$Player/Camera2D.reset_smoothing()
	$Player.queue_redraw()
	reserve_worker.queue_redraw()

func _process(delta):
	next_breeze -= delta
	if next_breeze > 0.0:
		return
	# Lokale Böen können gleichzeitig an verschiedenen Stellen vorbeiziehen.
	var wind: float = $Nature.wind
	next_breeze = breeze_rng.randf_range(0.35, 1.25) / (1.0 + wind)
	var center := breeze_rng.randf_range(0.0, terrain.WIDTH)
	var radius := breeze_rng.randf_range(160.0, 360.0) * (1.0+wind*0.55)
	var speed := breeze_rng.randf_range(190.0, 440.0)
	var strength := breeze_rng.randf_range(0.55, 1.1) * (1.0+wind*0.4)
	for tree in get_tree().get_nodes_in_group("trees"):
		if tree.get_parent() != self:
			continue
		var offset: float = tree.position.x - center
		if absf(offset) >= radius:
			continue
		var weight := 1.0 - smoothstep(0.15, 1.0, absf(offset) / radius)
		if breeze_rng.randf() < weight:
			var delay := (offset + radius) / speed + breeze_rng.randf_range(0.0, 0.5)
			tree.schedule_breeze(delay, strength * weight)

var idle_items := Node.new()
var dust_pool := preload("res://gameplay/burst_pool.gd").new()
var chip_pool := preload("res://gameplay/burst_pool.gd").new()

func _ready():
	idle_items.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(idle_items)
	research.configure(terrain.profile)
	add_child(journey)
	add_child(industry)
	add_child(rules)
	add_child(combat)
	add_child(hazards)
	add_child(population)
	if not Worlds.pending.is_empty():
		terrain.z_index = -2
		return
	if terrain.profile != Worlds.MIXED or terrain.map_seed >= 0:
		var start_y := prepare_ground(100,14)
		$Player.spawn_position = Vector2(100,start_y-1)
		$Player.position = $Player.spawn_position
		$Player/Camera2D.reset_smoothing()
	spawn_warehouse(320)
	spawn_workshop(450)
	if starter_machines:
		spawn_cart(270)
		spawn_wind_turbine(200)
		spawn_coal_power_plant(600)
		spawn_battery(160)
		spawn_water_pump(800)
	if test_buildings_on_start and terrain.profile == Worlds.MIXED:
		spawn_test_buildings()
	generate_trees()
	rules.start(Worlds.game_mode)

	# Auch beim Spielstart isolierte Stromanschluesse eindeutig zuordnen.
	var cable_manager = get_node_or_null("CableManager")
	if is_instance_valid(cable_manager):
		cable_manager.update_networks()

func recycle_item(item):
	if item.get_parent() != self or item.is_queued_for_deletion():
		return
	item.remove_from_group("items")
	item.hide()
	item.carrier = null
	if idle_items.get_child_count() >= 128:
		item.queue_free()
		return
	item.reparent(idle_items,false)

func spawn_item(type: int, spawn_pos: Vector2, start_velocity: Vector2 = Vector2.ZERO):
	var item
	if idle_items.get_child_count():
		item = idle_items.get_child(-1)
		idle_items.remove_child(item)
		item.transform = Transform2D.IDENTITY
		item.grounded = false
		item.charge = 0.0
		item.stack_count = 1
		item.pickup_timer = 0.0
		item.show()
		item.request_ready()
	else:
		item = ITEM_SCENE.instantiate()
	item.item_type = type
	item.position = to_local(spawn_pos)
	item.velocity = start_velocity
	add_child(item)
	return item

func find_surface(x: int) -> int:
	if x < 0 or x >= terrain.WIDTH:
		return -1
	return terrain.materials.surface(x)

func prepare_ground(x: int, half_width: int) -> int:
	var surface_y = find_surface(x)
	if surface_y < 0:
		return -1
	for px in range(x - half_width, x + half_width + 1):
		var ground_y = find_surface(px)
		if ground_y < 0:
			continue
		if ground_y < surface_y:
			for py in range(ground_y, surface_y):
				terrain.set_terrain_material(px, py, terrain.MaterialType.LUFT)
		elif ground_y > surface_y:
			for py in range(surface_y, ground_y):
				terrain.set_terrain_material(px, py, terrain.MaterialType.ERDE)
		if terrain.get_terrain_material(px, surface_y) == terrain.MaterialType.ERDE:
			terrain.set_terrain_material(px, surface_y, terrain.MaterialType.GRAS)
	terrain.update_chunks()
	return surface_y

func spawn_warehouse(x: int, bulk_only := false, floor_y := -1):
	var surface_y = floor_y if floor_y >= 0 else prepare_ground(x, 40)
	if surface_y < 0:
		return null
	var warehouse = WAREHOUSE_SCENE.instantiate()
	warehouse.bulk_only = bulk_only
	warehouse.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	warehouse.z_index = -1
	terrain.z_index = -2
	add_child(warehouse)
	return warehouse

func spawn_workshop(x: int, floor_y := -1):
	var surface_y = floor_y if floor_y >= 0 else prepare_ground(x, 45)
	if surface_y < 0:
		return null
	var workshop = WORKSHOP_SCENE.instantiate()
	workshop.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	workshop.z_index = -1
	terrain.z_index = -2
	add_child(workshop)
	return workshop

func spawn_test_buildings():
	for model in range(3):
		var factory = preload("res://buildings/factory.tscn").instantiate()
		factory.model = model
		place_test_object(factory, 1220 + model * 110, 45)

	# Der erste See wird nach _ready erzeugt. Das Rad ragt ins Becken.
	var generator = $WaterGenerator
	var section: float = (6000 - generator.SAFE_START_X - 150) / float(generator.LAKE_COUNT)
	var lake_x := roundi(generator.SAFE_START_X + section * 0.5)
	var bank_y := prepare_ground(lake_x - 40, 85)
	place_test_object(preload("res://power/hydro.tscn").instantiate(), lake_x - 86, 39)
	if bank_y >= 0:
		var boat = CART_SCENE.instantiate()
		boat.model = 2
		boat.position = to_local(terrain.to_global(Vector2(lake_x, bank_y)))
		add_child(boat)

	for mode in range(3):
		var transport = preload("res://gameplay/transport.tscn").instantiate()
		transport.mode = mode
		place_test_object(transport, 1520 + mode * 80, 24)
	var motor_cart = CART_SCENE.instantiate()
	motor_cart.model = 1
	place_test_object(motor_cart, 1760, 18)

func place_test_object(object: Node2D, x: int, half_width: int):
	var y := prepare_ground(x, half_width)
	if y < 0:
		object.free()
		return
	object.position = to_local(terrain.to_global(Vector2(x, y)))
	add_child(object)

func generate_trees(first := 0):
	var trees := Worlds.generator(terrain.map_seed,terrain.profile,3)
	if first == 0:
		spawn_tree(65)
		spawn_tree(525)
	var sites := population.occupied_sites() if first > 0 else PackedFloat32Array()
	var x := 1820 if test_buildings_on_start and terrain.profile == Worlds.MIXED else 700
	while x < terrain.WIDTH - 50:
		if x >= first and (first == 0 or (population.clear_site(x,70,sites) and find_surface(x) == terrain.surface_height(x) and not $Water.has_water(x,find_surface(x)-1))) and terrain.biome(x) != 2 and (terrain.profile != Worlds.OCEAN or find_surface(x) < Worlds.SEA_LEVEL) and terrain.get_terrain_material(x,find_surface(x)) != terrain.MaterialType.ZIEGEL:
			spawn_tree(x)
		x += trees.randi_range(44, 80) if terrain.biome(x) == 1 else trees.randi_range(85, 145)

func spawn_tree(x: int, surface_y := -1):
	if surface_y < 0:
		surface_y = find_surface(x)
	if surface_y < 0:
		return null
	var tree = TREE_SCENE.instantiate()
	tree.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	tree.z_index = -1
	add_child(tree)
	return tree

func spawn_cart(x: int):
	var surface_y = find_surface(x)
	if surface_y < 0:
		return null
	var cart = CART_SCENE.instantiate()
	cart.position = to_local(terrain.to_global(Vector2(x, surface_y - 40)))
	cart.z_index = 0
	add_child(cart)
	return cart

func spawn_wind_turbine(x: int, floor_y := -1):
	var surface_y = floor_y if floor_y >= 0 else prepare_ground(x, 14)
	if surface_y < 0:
		return null
	var turbine = WIND_TURBINE_SCENE.instantiate()
	turbine.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	turbine.z_index = -1
	add_child(turbine)
	return turbine

func spawn_coal_power_plant(x: int, floor_y := -1):
	var surface_y = floor_y if floor_y >= 0 else prepare_ground(x, 48)
	if surface_y < 0:
		return null
	var plant = COAL_POWER_PLANT_SCENE.instantiate()
	plant.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	plant.z_index = -1
	terrain.z_index = -2
	add_child(plant)
	return plant

func spawn_battery(x: int):
	var surface_y = prepare_ground(x, 8)
	if surface_y < 0:
		return null
	var battery = BATTERY_SCENE.instantiate()
	battery.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	battery.z_index = -1
	terrain.z_index = -2
	add_child(battery)
	return battery

func spawn_water_pump(x: int):
	var surface_y = prepare_ground(x, 8)
	if surface_y < 0:
		return null
	var pump = WATER_PUMP_SCENE.instantiate()
	pump.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	pump.z_index = -1
	terrain.z_index = -2
	add_child(pump)
	return pump

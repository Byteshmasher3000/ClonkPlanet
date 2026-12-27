extends Node2D

const ITEM_SCENE = preload("res://gameplay/item.tscn")
const WAREHOUSE_SCENE = preload("res://buildings/warehouse.tscn")
const TREE_SCENE = preload("res://environment/tree.tscn")
const WORKSHOP_SCENE = preload("res://buildings/workshop.tscn")
const CART_SCENE = preload("res://gameplay/cart.tscn")
const WIND_TURBINE_SCENE = preload("res://power/wind_turbine.tscn")
const COAL_POWER_PLANT_SCENE = preload("res://power/coal_power_plant.tscn")
const BATTERY_SCENE = preload("res://power/battery.tscn")
const WATER_PUMP_SCENE = preload("res://buildings/water_pump.tscn")

@onready var terrain = $Terrain
var breeze_rng := RandomNumberGenerator.new()
var next_breeze := 0.0

func _process(delta):
	next_breeze -= delta
	if next_breeze > 0.0:
		return
	# Lokale Böen können gleichzeitig an verschiedenen Stellen vorbeiziehen.
	next_breeze = breeze_rng.randf_range(0.35, 1.25)
	var center := breeze_rng.randf_range(0.0, terrain.WIDTH)
	var radius := breeze_rng.randf_range(160.0, 360.0)
	var speed := breeze_rng.randf_range(190.0, 440.0)
	var strength := breeze_rng.randf_range(0.55, 1.1)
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

func _ready():
	spawn_item(0, Vector2(130, 450))
	spawn_item(0, Vector2(160, 450))
	spawn_item(1, Vector2(190, 450))
	spawn_item(2, Vector2(220, 450))
	spawn_item(2, Vector2(250, 450))
	spawn_warehouse(320)
	spawn_workshop(450)
	spawn_cart(270)
	spawn_wind_turbine(200)
	spawn_coal_power_plant(600)
	spawn_battery(160)
	spawn_water_pump(800)
	generate_trees()

	# Auch beim Spielstart isolierte Stromanschluesse eindeutig zuordnen.
	var cable_manager = get_node_or_null("CableManager")
	if is_instance_valid(cable_manager):
		cable_manager.update_networks()

func spawn_item(type: int, spawn_pos: Vector2, start_velocity: Vector2 = Vector2.ZERO):
	var item = ITEM_SCENE.instantiate()
	item.item_type = type
	item.position = to_local(spawn_pos)
	item.velocity = start_velocity
	add_child(item)
	return item

func find_surface(x: int) -> int:
	if x < 0 or x >= terrain.WIDTH:
		return -1
	for y in range(terrain.HEIGHT):
		if terrain.is_solid(x, y):
			return y
	return -1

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

func spawn_warehouse(x: int):
	var surface_y = prepare_ground(x, 40)
	if surface_y < 0:
		return null
	var warehouse = WAREHOUSE_SCENE.instantiate()
	warehouse.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	warehouse.z_index = -1
	terrain.z_index = -2
	add_child(warehouse)
	return warehouse

func spawn_workshop(x: int):
	var surface_y = prepare_ground(x, 45)
	if surface_y < 0:
		return null
	var workshop = WORKSHOP_SCENE.instantiate()
	workshop.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	workshop.z_index = -1
	terrain.z_index = -2
	add_child(workshop)
	return workshop

func generate_trees():
	spawn_tree(65)
	spawn_tree(525)
	var x := 700
	while x < terrain.WIDTH - 50:
		spawn_tree(x)
		x += randi_range(65, 140)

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

func spawn_wind_turbine(x: int):
	var surface_y = prepare_ground(x, 14)
	if surface_y < 0:
		return null
	var turbine = WIND_TURBINE_SCENE.instantiate()
	turbine.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	turbine.z_index = -1
	add_child(turbine)
	return turbine

func spawn_coal_power_plant(x: int):
	var surface_y = prepare_ground(x, 48)
	if surface_y < 0:
		return null
	var plant = COAL_POWER_PLANT_SCENE.instantiate()
	plant.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	plant.z_index = -1
	terrain.z_index = -2
	add_child(plant)
	return plant

func spawn_battery(x: int):
	var surface_y = prepare_ground(x, 22)
	if surface_y < 0:
		return null
	var battery = BATTERY_SCENE.instantiate()
	battery.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	battery.z_index = -1
	terrain.z_index = -2
	add_child(battery)
	return battery

func spawn_water_pump(x: int):
	var surface_y = prepare_ground(x, 18)
	if surface_y < 0:
		return null
	var pump = WATER_PUMP_SCENE.instantiate()
	pump.position = to_local(terrain.to_global(Vector2(x, surface_y)))
	pump.z_index = -1
	terrain.z_index = -2
	add_child(pump)
	return pump

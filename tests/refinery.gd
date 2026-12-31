extends Node

const G = preload("res://gameplay/item.gd").ItemType
@onready var world = get_parent()
@onready var player = $"../Player"
@onready var builder = $"../BuildManager"
var depot

func _ready():
	call_deferred("run")

func tank(x: int, amount: int):
	var t = preload("res://buildings/fluid_station.tscn").instantiate()
	t.kind = 2
	t.amount = amount
	t.position = Vector2(x,120)
	world.add_child(t)
	return t

func construct(plan: int, x: int):
	builder.selected_building = plan
	builder.preview_position = Vector2(x,120)
	builder.preview_x = x
	builder.can_build = true
	for id in builder.costs():
		assert(depot.change_stock(id,builder.costs()[id]))
	builder.place_building()

func run():
	depot = get_tree().get_first_node_in_group("warehouses")
	world.research.level = 5
	construct(builder.BuildingType.RAFFINERIE,1200)
	var plant = get_tree().get_nodes_in_group("factories").back()
	assert(plant.model == plant.REFINERY)
	assert($"../BuildingManager".plan_id(plant) == builder.BuildingType.RAFFINERIE)
	var near_tank = tank(1100,15)
	var other = tank(1300,65)
	var far_tank = tank(1410,150)
	other.toggle(0)
	plant.start_production(0)
	assert(not plant.production_active and near_tank.amount == 15)
	other.toggle(0)
	player.position = plant.position
	var rooms = $"../HUD".rooms
	rooms.enter()
	assert(player.inside == plant and not rooms.keys[KEY_F4].visible)
	rooms.keys[KEY_U].pressed.emit()
	assert(plant.production_active and plant.oil_available() == 50)
	plant._process(11.0)
	assert(plant.stock[0] == 2 and plant.take(0) and plant.take(0))
	rooms.leave()
	plant.start_production(1)
	assert(plant.production_active and plant.oil_available() == 30)
	plant.finish_production()
	assert(plant.stock[1] == 2 and plant.take(1))
	plant.start_production(2)
	assert(not plant.production_active and player.count_items(G.KUNSTSTOFF) == 1)
	assert(depot.change_stock(G.SCHWEFEL,1))
	plant.start_production(2)
	assert(plant.production_active)
	plant.finish_production()
	assert(plant.stock[2] == 2 and plant.take(2))
	plant.cycle_auto()
	plant._process(1.0)
	assert(plant.production_active and plant.oil_available() == 0 and far_tank.amount == 150)
	plant.finish_production()
	plant._process(1.0)
	assert(not plant.production_active and depot.get_stock(G.TREIBSTOFF) == 2)
	var cart = preload("res://gameplay/cart.tscn").instantiate()
	cart.model = cart.Model.MOTOR
	world.add_child(cart)
	cart.fuel = 0
	cart.cargo[6] = 1
	cart.refuel()
	assert(cart.fuel == 60 and cart.cargo[6] == 1 and player.count_items(G.TREIBSTOFF) == 1)
	world.research.level = 6
	construct(builder.BuildingType.GENERATOR,1600)
	var gen = get_tree().get_nodes_in_group("coal_power_plants").back()
	assert(gen.generator and $"../BuildingManager".plan_id(gen) == builder.BuildingType.GENERATOR)
	gen.supply_coal()
	gen._physics_process(0.1)
	assert(gen.current_power == 300 and gen.burn_remaining == 45)
	gen._physics_process(45.0)
	assert(gen.current_power == 0)
	cart.fuel = 0
	cart.refuel()
	assert(cart.fuel == 30 and cart.cargo[6] == 0)
	print("PASS refinery")
	get_tree().quit()

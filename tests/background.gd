extends Node

const Factory = preload("res://buildings/factory.tscn")
const Snapshot = preload("res://persistence/world_snapshot.gd")

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var player = $"../Player"
	var power = $"../PowerManager"
	world.research.level = 4
	player.position = Vector2(200,460)
	var plants := []
	for i in 3:
		var plant = Factory.instantiate()
		plant.position = player.position+Vector2([50,1500,10000][i],0)
		world.add_child(plant)
		assert(world.simulation_tier(plant.position) == i)
		plant._process(0.01)
		assert(not plant.is_processing())
		plant.begin_job(0)
		assert(plant.is_processing())
		plants.append(plant)
	for plant in plants:
		power.consumers[plant].powered = true
		plant._process(0.075)
		var saved = Snapshot.capture_fields(plant,"factory")
		assert(is_equal_approx(saved.production_timer,plant.production_duration-0.075))
		power.consumers[plant].powered = false
		plant._process(7.0)
		assert(plant.production_active and is_equal_approx(saved.production_timer,plant.production_timer))
		power.consumers[plant].powered = true
		plant._process(plant.production_timer+0.001)
		assert(not plant.production_active and plant.stock[0] == 1)
		plant._process(0.1)
		assert(not plant.is_processing())
	var far = plants.back()
	var depot = get_tree().get_first_node_in_group("warehouses")
	far.auto_job = 0
	assert(far.is_processing())
	far._process(0.02)
	assert(not far.production_active and far.stock[0] == 0)
	assert(depot.change_stock(9,2) and depot.change_stock(6,1))
	far._process(0.02)
	assert(far.production_active and depot.get_stock(9) == 0)
	player.position = far.position
	assert(world.simulation_tier(far.position) == 0)
	var hydro = preload("res://power/hydro.tscn").instantiate()
	world.add_child(hydro)
	hydro.position = Vector2(12000,60)
	hydro._physics_process(0.1)
	assert(not hydro.dirty)
	var water = $"../Water"
	assert(water.add_water(12041,60,false))
	assert(hydro.dirty)
	hydro._physics_process(0.1)
	assert(hydro.current_power > 0 and not hydro.dirty)
	water.remove_water(12041,60)
	hydro._physics_process(0.1)
	assert(hydro.current_power == 0)
	print("PASS background")
	get_tree().quit()

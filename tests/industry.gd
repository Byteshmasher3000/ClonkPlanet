extends Node

func _ready():
	call_deferred("run")


func run():
	var world = get_parent()
	var depot = get_tree().get_first_node_in_group("warehouses")
	var manager = world.get_node("BuildingManager")
	var wind = get_tree().get_first_node_in_group("wind_turbines")
	manager.register_buildings()
	manager.building_states[wind].health = 50.0
	depot.tools = 1
	manager.repair_nearest_building(wind)
	assert(manager.building_states[wind].health > 50 and depot.tools == 0)
	var power = world.get_node("PowerManager")
	for model in 3:
		var plant = preload("res://buildings/factory.tscn").instantiate()
		plant.model = model
		world.add_child(plant)
		for index in plant.RECIPES[model].size():
			var recipe = plant.RECIPES[model][index]
			for id in recipe.inputs:
				assert(depot.change_stock(id, recipe.inputs[id]))
			plant.start_production(index)
			assert(plant.production_active)
			plant._process(10.0)
			assert(plant.stock[index] == 0)
			power.set_network(wind, 42)
			power.set_network(plant, 42)
			power.set_production(wind, 100.0)
			power.update_power_networks()
			plant._process(10.0)
			assert(plant.stock[index] == recipe.amount)
			plant.take(index)
			assert(world.get_node("Player").carried_item.item_type == recipe.output)
	var hydro = preload("res://power/hydro.tscn").instantiate()
	world.add_child(hydro)
	var water = world.get_node("Water")
	hydro.global_position = water.terrain.to_global(Vector2(100, 100))
	hydro._physics_process(0.1)
	assert(hydro.current_power == 0)
	water.add_water(149, 100)
	hydro._physics_process(0.1)
	assert(hydro.current_power > 0)
	var snapshot = preload("res://persistence/world_snapshot.gd")
	assert(snapshot.restore(world, snapshot.capture(world)))
	assert(get_tree().get_nodes_in_group("factories").size() == 3)
	print("PASS industry")
	get_tree().quit()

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
			if model == plant.SMITHY:
				assert(plant.stock[index] == 0)
				assert(world.get_node("Player").count_items(recipe.output) == 1)
			else:
				assert(plant.stock[index] == recipe.amount)
				assert(plant.take(index))
				assert(world.get_node("Player").carried_item.item_type == recipe.output)
	var workshop = get_tree().get_first_node_in_group("workshops")
	var player = world.get_node("Player")
	var hand = player.hand
	for product in 3:
		var count = player.count_items(product + 3)
		workshop.production_type = product
		workshop.finish_production()
		assert(player.count_items(product + 3) == count + (1 if product == 2 else 2))
		assert(player.hand == hand)
	assert(workshop.stored_planks + workshop.stored_bricks + workshop.stored_bars == 0)
	var bricks = player.count_items(4)
	assert(player.consume_items(4, bricks))
	var stack = world.spawn_item(4, player.position)
	stack.stack_count = player.STACK_LIMIT - 1
	player.store_item(stack)
	while player.inventory.has(null):
		player.store_item(world.spawn_item(player.BATTERY, player.position))
	workshop.production_type = workshop.Product.ZIEGEL
	workshop.finish_production()
	assert(stack.stack_count == player.STACK_LIMIT and workshop.stored_bricks == 1)
	workshop.finish_production()
	assert(workshop.stored_bricks == 3)
	player.consume_items(4, 1)
	workshop.withdraw_product(4)
	assert(workshop.stored_bricks == 2 and stack.stack_count == player.STACK_LIMIT)
	var hydro = preload("res://power/hydro.tscn").instantiate()
	world.add_child(hydro)
	var water = world.get_node("Water")
	hydro.global_position = water.terrain.to_global(Vector2(100, 100))
	hydro._physics_process(0.1)
	assert(hydro.current_power == 0)
	water.add_water(149, 100)
	hydro._physics_process(0.1)
	assert(hydro.current_power > 0)
	var plant = get_tree().get_first_node_in_group("factories")
	assert(depot.change_stock(9, 2) and depot.change_stock(6, 1))
	var before = depot.ingots
	plant.cycle_auto()
	plant._process(0.1)
	assert(plant.production_active)
	plant.finish_production()
	plant._process(1.0)
	assert(depot.ingots == before + 1 and plant.stock[0] == 0)
	player.position = Vector2(220, 310)
	world.switch_worker()
	assert(world.reserve_worker.position == Vector2(220, 310))
	world.switch_worker()
	assert(player.position == Vector2(220, 310))
	var snapshot = preload("res://persistence/world_snapshot.gd")
	assert(snapshot.restore(world, snapshot.capture(world)))
	assert(get_tree().get_nodes_in_group("factories").size() == 3)
	assert(is_instance_valid(world.reserve_worker))
	assert(get_tree().get_first_node_in_group("factories").auto_job == 0)
	print("PASS industry")
	get_tree().quit()

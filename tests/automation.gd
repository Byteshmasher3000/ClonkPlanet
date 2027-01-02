extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")
const Expansion = preload("res://buildings/expansion.gd")

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var depot = get_tree().get_first_node_in_group("warehouses")
	var terrain = world.get_node("Terrain")
	depot.position = Vector2(1020,100)
	for x in range(960,1150):
		terrain.set_terrain_material(x,100,terrain.MaterialType.STEIN)
	var rooms = world.get_node("HUD").rooms
	var player = world.get_node("Player")
	var origin = player.position
	player.position = depot.position
	rooms.enter()
	rooms.upgrade.pressed.emit()
	assert(rooms.expansion_panel.visible and rooms.confirm_upgrade.disabled)
	assert(rooms.effects.text.contains("100 → 250"))
	rooms.close_expansion()
	depot.stored_planks = 2
	depot.stored_stone = 2
	rooms.upgrade.pressed.emit()
	assert(depot.level == 1 and depot.get_total_stock() == 4)
	rooms.confirm_upgrade.pressed.emit()
	assert(not rooms.expansion_panel.visible)
	assert(depot.CAPACITY == 250 and depot.get_total_stock() == 0)
	depot.stored_planks = 4
	depot.ingots = 2
	Expansion.upgrade(depot)
	assert(depot.level == 3 and depot.get_total_stock() == 0)
	rooms.upgrade.pressed.emit()
	assert(not rooms.confirm_upgrade.visible and rooms.effects.text.contains("500"))
	rooms.leave()
	player.position = origin
	# Die Pumpenkette benötigt die Freischaltung der Wasserpumpe.
	world.research.level = 4
	var plants := []
	for model in 3:
		var plant = preload("res://buildings/factory.tscn").instantiate()
		plant.model = model
		world.add_child(plant)
		plant.position = Vector2(1500+model*100,100)
		player.position = plant.position
		rooms.enter()
		rooms.upgrade.pressed.emit()
		assert(rooms.effects.text.contains("100 % → 125 %"))
		assert(is_equal_approx(plant.job_duration(0,2),plant.job_duration(0,1)/1.25))
		if model == 0 and DisplayServer.get_name() != "headless":
			get_tree().paused = true
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
			assert(get_viewport().get_texture().get_image().save_png("res://build/expansion.png") == OK)
			get_tree().paused = false
		rooms.leave()
		player.position = origin
		plant.position = Vector2.ZERO
		plant.chain = 2
		plants.append(plant)
	depot.stored_iron = 4
	depot.stored_coal = 2
	depot.stored_wood = 1
	for tick in 8:
		for plant in plants:
			plant._process(0.6)
			if plant.production_active:
				plant.finish_production()
	assert(depot.pumps == 1 and depot.stored_planks == 2 and depot.get_total_stock() == 3)
	var belt = preload("res://gameplay/transport.tscn").instantiate()
	belt.mode = belt.Mode.BELT
	belt.position = depot.position + Vector2(40,0)
	belt.filter_slot = belt.Cart.CARGO_TYPES.find(3)
	world.add_child(belt)
	belt._physics_process(1.0)
	assert(depot.stored_planks == 1)
	belt._physics_process(1.0)
	assert(depot.stored_planks == 1)
	var stack = get_tree().get_nodes_in_group("items").back()
	assert(stack.item_type == 3 and stack.velocity.x > 0)
	stack.queue_free()
	var worker = depot.worker
	depot.assignment = 3
	var ore = world.spawn_item(9,depot.position+Vector2(22,-5))
	ore.grounded = true
	for tick in 20:
		worker._physics_process(0.1)
	assert(depot.stored_iron == 1 and ore.is_queued_for_deletion())
	depot.assignment = 1
	worker.reset_target()
	var tree = preload("res://environment/tree.tscn").instantiate()
	tree.position = depot.position + Vector2(14,0)
	world.add_child(tree)
	for tick in 9:
		worker._physics_process(0.7)
	assert(tree.is_falling)
	depot.assignment = 2
	worker.reset_target()
	worker.position = Vector2(74,0)
	for x in range(1100,1110):
		for y in range(80,100):
			terrain.set_terrain_material(x,y,terrain.MaterialType.EISEN)
	worker._physics_process(1)
	assert(worker.action == "Abbau" and depot.mine_counts[9] > 0)
	assert(terrain.is_solid(1100,100) and not terrain.is_solid(1100,99))
	worker._physics_process(1)
	assert(worker.position.x > 74)
	worker._physics_process(1)
	assert(depot.mine_counts[9] == 60)
	assert(get_tree().get_nodes_in_group("items").back().item_type == 9)
	var other = preload("res://buildings/warehouse.tscn").instantiate()
	other.position = Vector2(1300,100)
	world.add_child(other)
	other.stored_iron = 2
	other.stored_coal = 1
	for plant in plants:
		plant.chain = 1
	for tick in 4:
		for plant in plants:
			plant._process(0.6)
			if plant.production_active:
				plant.finish_production()
	assert(other.tools + depot.tools == 1)
	for plant in plants:
		plant.chain = 2
	var previous = Snapshot.capture_fields(depot,"warehouse")
	for key in ["bulk_only","level","assignment","cargo","mine_counts"]:
		previous.erase(key)
	assert(Snapshot.valid_fields(depot,"warehouse",previous))
	assert(previous.level == 1 and previous.assignment == 0 and previous.cargo == -1)
	previous.level = 4
	assert(not Snapshot.valid_fields(depot,"warehouse",previous))
	var bulk = preload("res://buildings/warehouse.tscn").instantiate()
	bulk.bulk_only = true
	bulk.position = Vector2(1500,100)
	world.add_child(bulk)
	assert(bulk.CAPACITY == 1000 and not bulk.change_stock(2,1))
	assert(bulk.change_stock(0,1) and bulk.change_stock(15,1))
	assert(bulk.change_stock(7,997))
	rooms.toggle_pack()
	rooms.show_pickup_filters()
	var filters = rooms.details.get_child(1).get_child(0)
	assert(filters.get_child(0).text == "Erde")
	filters.get_child(0).button_pressed = false
	assert(7 in player.pickup_exclusions)
	rooms.toggle_pack()
	var earth = world.spawn_item(7,player.position)
	earth.stack_count = 2
	earth.pickup_timer = 0
	earth._physics_process(0.0)
	assert(earth.carrier == null)
	assert(player.store_item(earth))
	player.position = bulk.position
	rooms.enter()
	assert(rooms.title.text == "Schüttgutlager" and not rooms.upgrade.visible)
	rooms.keys[KEY_F].pressed.emit()
	assert(bulk.stored_earth == 998 and player.count_items(7) == 1)
	rooms.transfer_all.button_pressed = true
	rooms.keys[rooms.STOCK_KEYS[7]].pressed.emit()
	var transferred: int = player.count_items(7)
	assert(transferred > 300 and transferred + bulk.stored_earth == 999)
	assert(player.slot_for(7) == -1)
	rooms.deposits[7].pressed.emit()
	assert(bulk.stored_earth == 998 and player.count_items(7) == 1)
	rooms.leave()
	player.position = origin
	assert(bulk.get_total_stock() == 1000 and player.count_items(7) == 1)
	var data = Snapshot.capture(world)
	assert(Snapshot.restore(world,data))
	var restored = get_tree().get_first_node_in_group("warehouses")
	assert(restored.level == 3 and restored.assignment == 2 and restored.mine_counts[9] > 0)
	assert(get_tree().get_first_node_in_group("factories").chain == 2)
	assert(7 in player.pickup_exclusions)
	assert(get_tree().get_nodes_in_group("warehouses").any(func(d): return d.bulk_only and d.get_total_stock() == 1000))
	print("PASS automation")
	get_tree().quit()

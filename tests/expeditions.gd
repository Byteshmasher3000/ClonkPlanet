extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")
const Save = preload("res://persistence/save_manager.gd")

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var route = world.journey
	var p = $"../Player"
	var depot = get_tree().get_first_node_in_group("warehouses")
	assert(not route.available())
	world.research.level = 10
	world.research.completed.port = true
	world.research.sites.port = p.position
	world.research.sites.dam = Vector2(700,450)
	world.research.queue = ["dam"]
	world.research.elapsed = 85.0
	assert(depot.change_stock(2,7))
	assert(p.store_item(world.spawn_item(87,p.position),true))
	var original = world.terrain.materials.snapshot()
	var dialog = $"../HUD".dialogs
	dialog.open_research()
	dialog.travel_button.pressed.emit()
	await dialog.depart(7)
	assert(not get_tree().paused)
	assert(route.current == 7 and route.gravity() < 0.3)
	assert(p.count_items(87) == 1 and world.market.coins == 10)
	assert(not route.vacuum())
	p.position.x += 120
	assert(route.vacuum())
	world.terrain.set_terrain_material(210,465,19)
	assert(p.store_item(world.spawn_item(47,p.position),true))
	assert(route.submit().contains("1/10"))
	world.research.queue = ["solar","geo"]
	world.research.elapsed = 12.0
	var shipment = world.spawn_item(88,p.position)
	shipment.stack_count = 3
	assert(p.store_item(shipment,true))
	assert(route.ship(0).contains("verschickt") and p.count_items(88) == 0)
	var state = Snapshot.capture(world)
	var path := "res://build/test-expedition.save"
	assert(Save.write_slot(path,state))
	assert(Snapshot.restore(world,Save.read_slot(path)))
	assert(route.current == 7 and route.samples == [7])
	print(await route.travel(0))
	assert(route.current == 0 and world.terrain.materials.snapshot() == original)
	assert(get_tree().get_first_node_in_group("warehouses").get_stock(2) == 7)
	assert(p.count_items(87) == 1 and p.count_items(47) == 0)
	assert(world.research.has("port"))
	assert(world.research.queue == ["solar","geo","dam"] and world.research.elapsed == 12.0)
	assert(world.research.paused_build == 85.0)
	var delivered := 0
	for item in world.get_children():
		if Snapshot.kind_of(item) == "item" and item.item_type == 88:
			delivered += item.stack_count
	assert(delivered == 3)
	assert(depot == null or not is_instance_valid(depot) or depot.is_queued_for_deletion())
	assert(get_tree().get_first_node_in_group("warehouses").change_stock(49,1))
	assert(route.trade(7).contains("Export"))
	print(await route.travel(7))
	assert(route.current == 7 and world.terrain.get_terrain_material(210,465) == 19)
	assert(p.count_items(87) == 1)
	assert(world.research.queue == ["solar","geo"] and world.research.elapsed == 12.0)
	print("PASS expeditions")
	get_tree().quit()

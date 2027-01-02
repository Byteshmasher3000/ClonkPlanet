extends Node

func _ready():
	call_deferred("run")

func press(code: int, shift := false):
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	key.shift_pressed = shift
	get_viewport().push_input(key)

func run():
	Bindings.mapping.clear()
	var world = get_parent()
	var player = world.get_node("Player")
	var rooms = world.get_node("HUD").rooms
	var plant = get_tree().get_first_node_in_group("coal_power_plants")
	var cart = get_tree().get_first_node_in_group("carts")
	player.position = plant.position
	cart.position = plant.position
	var coal = world.spawn_item(player.Goods.KOHLE,player.position)
	coal.stack_count = 3
	assert(player.store_item(coal))
	press(KEY_F)
	assert(plant.stored_coal == 1 and coal.stack_count == 2 and not player.inside and not player.inventory_open)
	plant._physics_process(0.1)
	assert(plant.current_power > 0 and plant.burn_remaining == 30)
	press(KEY_W)
	assert(player.inside == plant)
	press(KEY_F)
	assert(plant.stored_coal == 1 and coal.stack_count == 1)
	press(KEY_ESCAPE)
	plant.stored_coal = plant.CAPACITY
	press(KEY_F)
	assert(coal.stack_count == 1)
	press(KEY_F,true)
	assert(rooms.vehicle == cart)
	rooms.toggle_pack()
	for group in ["batteries","water_pumps"]:
		var device = get_tree().get_first_node_in_group(group)
		var battery: bool = group == "batteries"
		if battery:
			device.power_manager.storages[device].energy = 123.0
		player.position = device.position + Vector2.UP*12
		if battery:
			while player.inventory.has(null):
				assert(player.store_item(world.spawn_item(player.BATTERY,player.position)))
			press(KEY_E)
			assert(not device.is_queued_for_deletion() and not player.carried_item)
			for i in player.inventory.size():
				if player.inventory[i].item_type == player.BATTERY:
					player.consume_slot(i)
		press(KEY_E)
		assert(device.is_queued_for_deletion() and player.carried_item)
		assert(player.carried_item.item_type == (player.BATTERY if battery else player.PUMP))
		var held = player.carried_item
		player.position = Vector2(310 if battery else 420,100)
		var x := int(player.position.x)
		player.terrain.set_terrain_material(x,90,player.terrain.MaterialType.STEIN)
		press(KEY_E)
		assert(player.carried_item == held)
		player.terrain.set_terrain_material(x,90,player.terrain.MaterialType.LUFT)
		press(KEY_E)
		var placed = get_tree().get_nodes_in_group(group).back()
		assert(placed != device and placed.position == player.position and not player.carried_item)
		if battery:
			assert(placed.power_manager.get_storage_state(placed).energy == 123)
		press(KEY_W)
		assert(player.inside == placed)
		press(KEY_E)
		assert(placed.is_queued_for_deletion() and player.carried_item and not player.inside)
		player.select_hand(-1)
	print("Utilities OK")
	get_tree().quit()

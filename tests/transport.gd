extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var depot = get_tree().get_first_node_in_group("warehouses")
	var cart = get_tree().get_first_node_in_group("carts")
	var base := Vector2(280, 80)
	cart.position = base
	var player = world.get_node("Player")
	player.position = base
	cart.model = 1
	cart.grabbed = true
	var key := InputEventKey.new()
	key.keycode = KEY_D
	key.physical_keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	cart._physics_process(0.05)
	assert(cart.position.x > base.x + 5 and player.position.x == cart.position.x)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	cart.grabbed = false
	cart.position = base
	cart.model = 2
	cart.automatic = true
	var item = world.spawn_item(12, base)
	item.stack_count = 17
	cart.transfer()
	assert(cart.cargo[12] == 15 and item.stack_count == 2)
	assert(cart.get_buoyancy() > cart.GRAVITY)
	cart.position = depot.position
	var before = depot.parts
	cart.transfer()
	assert(depot.parts == before + 1 and cart.cargo[12] == 14)
	cart.position = base
	for mode in 3:
		var rig = preload("res://gameplay/transport.tscn").instantiate()
		rig.mode = mode
		rig.position = base
		world.add_child(rig)
		if mode == 0:
			var power = world.get_node("PowerManager")
			var wind = get_tree().get_first_node_in_group("wind_turbines")
			assert(not power.has_power(rig))
			power.set_network(wind, 42)
			power.set_network(rig, 42)
			power.set_production(wind, 100.0)
			power.update_power_networks()
			assert(power.has_power(rig))
			player.position = base
			rig.advance(1, 0.5, player)
			assert(player.position.y == base.y + 36)
			rig.advance(-1, 0.5, player)
			assert(player.position == base)
		elif mode == 1:
			rig.advance(1, 0.5, cart)
			assert(cart.position.y == base.y + 20)
		else:
			rig._physics_process(0.1)
			assert(item.velocity.x > 0)
			player.position = base + Vector2.UP * 50
			for i in 12:
				item._physics_process(0.016)
				rig._physics_process(0.016)
			assert(item.position.x > base.x + 10 and item.position.y == base.y - 9)
	var state = Snapshot.capture(world)
	assert(Snapshot.restore(world, state))
	assert(get_tree().get_nodes_in_group("transport").size() == 3)
	print("Transport OK")
	get_tree().quit()

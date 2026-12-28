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
			var pole = preload("res://power/pole.tscn").instantiate()
			pole.position = wind.position.lerp(base, 0.5)
			world.add_child(pole)
			var cables = world.get_node("CableManager")
			assert(pole in cables.get_connections())
			cables.cables.append({"a":wind, "b":pole})
			cables.cables.append({"a":pole, "b":rig})
			power.set_production(wind, 100.0)
			cables.update_networks()
			assert(power.has_power(rig))
			player.position = base
			player.velocity = Vector2.ZERO
			var terrain = world.get_node("Terrain")
			var start := Vector2i(terrain.to_local(rig.global_position))
			for x in range(start.x - 18, start.x + 18):
				terrain.set_terrain_material(x, start.y, terrain.MaterialType.ERDE)
			terrain.set_terrain_material(start.x + 10, start.y + 3, terrain.MaterialType.STEIN)
			key = InputEventKey.new()
			key.keycode = KEY_DOWN
			key.pressed = true
			Input.parse_input_event(key)
			Input.flush_buffered_events()
			rig._physics_process(0.1)
			assert(rig.depth == 0)
			var select := InputEventKey.new()
			select.keycode = KEY_W
			select.pressed = true
			rig._input(select)
			rig._physics_process(0.1)
			assert(rig.depth == 3 and not terrain.is_solid(start.x - 17, start.y))
			assert(terrain.is_solid(start.x - 18, start.y))
			for x in [start.x - 18, start.x + 17]:
				terrain.set_terrain_material(x, start.y, terrain.MaterialType.LUFT)
			rig._input(select)
			assert(not rig.is_in_group("selected_lift"))
			key = key.duplicate()
			key.pressed = false
			Input.parse_input_event(key)
			Input.flush_buffered_events()
			rig.advance(-1, 0.1, player)
			terrain.set_terrain_material(start.x + 10, start.y + 3, terrain.MaterialType.LUFT)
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
	var restored = get_tree().get_first_node_in_group("power_poles")
	assert(restored != null)
	assert(world.get_node("CableManager").cables.filter(func(c): return c.a == restored or c.b == restored).size() == 2)
	assert(get_tree().get_nodes_in_group("transport").size() == 3)
	print("Transport OK")
	get_tree().quit()

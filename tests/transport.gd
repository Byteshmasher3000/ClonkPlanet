extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")

func _ready():
	call_deferred("run")

func run():
	get_parent().research.level = 4
	var world = get_parent()
	var depot = get_tree().get_first_node_in_group("warehouses")
	var cart = get_tree().get_first_node_in_group("carts")
	var base := Vector2(280, 80)
	cart.position = base
	var player = world.get_node("Player")
	player.position = base
	cart.model = 1
	assert(cart.CAPACITY == 300)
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
	var rooms = world.get_node("HUD").rooms
	rooms.open_cargo()
	assert(player.inventory_open and rooms.vehicle == cart)
	rooms.move_cargo(12,false)
	assert(cart.cargo[12] == 13)
	rooms.move_cargo(12,true)
	assert(cart.cargo[12] == 14)
	player.position.x += 100
	rooms._process(0)
	rooms.open_cargo()
	assert(not player.inventory_open and not cart.cargo_open)
	player.position = base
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
			cables.refresh_wires()
			assert(cables.wire_layers.size() == cables.cables.size())
			var endpoint: Vector2 = cables.endpoints[-1]
			rig.position.x += 8
			cables.refresh_wires()
			assert(cables.endpoints[-1].is_equal_approx(endpoint + Vector2(8, 0)))
			rig.position = base
			cables.refresh_wires()
			assert(cables.endpoints[-1].is_equal_approx(endpoint))
			assert(is_equal_approx(wind.rotor.rotation, wind.rotor_angle))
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
			assert(player.position.y == base.y + 45) # Mechanik erhöht das Tempo um 25 %.
			rig.advance(-1, 0.5, player)
			assert(player.position == base)
			assert(rig.shaft_depth == 45)
			player.position = base + Vector2(26,30)
			cart.model = 0
			cart.position = base
			rig._physics_process(0.5)
			assert(rig.depth == 30 and cart.position.y == base.y+30)
			player.position = base + Vector2(100,30)
			rig._physics_process(0.5)
			assert(rig.depth == 0 and cart.position == base)
			player.position = base
			rig._input(select)
			key.pressed = true
			rig._input(key)
			rig._input(key)
			rig._physics_process(0.1)
			assert(rig.automatic_axis == 1 and rig.depth == 9)
			rig._input(key)
			rig._physics_process(0.1)
			assert(rig.automatic_axis == 0 and rig.depth == 9)
			rig._input(select)
			player.position.x += 100
			rig._physics_process(0.5)
			player.position = base
			cart.model = 2
		elif mode == 1:
			rig.advance(1, 0.5, cart)
			assert(cart.position.y == base.y + 25)
		else:
			rig._physics_process(0.1)
			assert(item.velocity.x > 0)
			player.position = base + Vector2.UP * 50
			for i in 12:
				item._physics_process(0.016)
				rig._physics_process(0.016)
			assert(item.position.x > base.x + 10 and item.position.y == base.y - 9)
	var builder = world.get_node("BuildManager")
	var station := Vector2(410, 120)
	player.position = station
	cart.model = 0
	cart.position = station + Vector2(0,-30)
	cart.cargo[3] = 4
	depot.stored_planks = 0
	depot.ingots = 2
	depot.stored_coal = 1
	for plan in [builder.BuildingType.STOLLEN, builder.BuildingType.SCHIENE, builder.BuildingType.SCHIENE]:
		builder.selected_building = plan
		builder.update_preview(station if not get_tree().has_group("rails") else station + Vector2(45, 3))
		assert(builder.can_build, builder.status_text)
		builder.place_building()
		assert(builder.build_mode)
	assert(cart.cargo[3] == 0)
	builder.update_preview(station)
	assert(not builder.can_build and builder.status_text == "Platz freihalten")
	builder.build_mode = false
	assert(get_tree().get_nodes_in_group("rails").size() == 2)
	assert(get_tree().get_nodes_in_group("rails")[1].position == station + Vector2(48, 0))
	cart.model = 0
	assert(cart.CAPACITY == 150)
	cart.position = station - Vector2(0, 7)
	cart.velocity = Vector2(0, 60)
	cart._physics_process(0.05)
	assert(cart.grounded and cart.position.y == station.y-5)
	cart.grabbed = true
	assert(cart.riding())
	cart.grabbed = false
	player.position = cart.position
	rooms.open_cargo()
	assert(rooms.vehicle == cart)
	rooms.brake_button.pressed.emit()
	rooms.lamp_button.pressed.emit()
	assert(cart.parked and cart.lamp_on and cart.velocity.x == 0)
	rooms.set_cart_filter(false,7)
	cart.cargo.fill(0)
	cart.cargo[7] = 146
	rooms.cargo_all.button_pressed = true
	rooms.move_cargo(7,false)
	assert(cart.cargo[7] == 0 and player.count_items(7) >= 146)
	rooms.move_cargo(7,true)
	assert(cart.cargo[7] >= 146 and cart.get_total_cargo() <= 150)
	rooms.toggle_pack()
	var supply = preload("res://gameplay/materials.gd").new(player,cart.position,false)
	var stored: int = supply.count(7)
	supply.with_carts(cart.position + Vector2(97,0))
	assert(supply.count(7) == stored)
	supply.with_carts(cart.position)
	assert(supply.count(7) == stored + cart.cargo[7])
	assert(supply.consume({7:10}) and supply.count(7) == stored + cart.cargo[7])
	var earth_before: int = cart.cargo[7]
	var workshop = get_tree().get_first_node_in_group("workshops")
	var original_cart_position = cart.position
	cart.position = workshop.position
	assert(workshop.consume_recipe({7:2}))
	assert(cart.cargo[7] == earth_before-2)
	earth_before -= 2
	cart.position = original_cart_position
	var pile = world.spawn_item(7,cart.position)
	cart.transfer()
	assert(cart.cargo[7] == earth_before and not pile.is_queued_for_deletion())
	pile.queue_free()
	var bulk = preload("res://buildings/warehouse.tscn").instantiate()
	bulk.bulk_only = true
	bulk.position = depot.position + Vector2(40,0)
	world.add_child(bulk)
	var wood_before: int = depot.stored_wood
	cart.cargo[2] = 3
	var rail_position: Vector2 = cart.position
	cart.position = depot.position
	assert(cart.unload_nearby())
	assert(bulk.stored_earth == earth_before and depot.stored_wood == wood_before + 3)
	cart.position = rail_position
	player.position = base
	var state = Snapshot.capture(world)
	assert(Snapshot.restore(world, state))
	var saved_cart = get_tree().get_first_node_in_group("carts")
	assert(saved_cart.parked and saved_cart.lamp_on and 7 in saved_cart.pickup_exclusions)
	var restored = get_tree().get_first_node_in_group("power_poles")
	assert(restored != null)
	assert(world.get_node("CableManager").cables.filter(func(c): return c.a == restored or c.b == restored).size() == 2)
	assert(get_tree().get_nodes_in_group("transport").size() == 6)
	assert(get_tree().get_nodes_in_group("rails").size() == 2)
	var hud = world.get_node("HUD")
	hud.minimap.refresh()
	assert(hud.minimap.handle_key(KEY_0) and not hud.minimap.visible)
	assert(hud.minimap.handle_key(KEY_0) and hud.minimap.visible)
	var camera = player.get_node("Camera2D")
	assert(hud.minimap.handle_key(KEY_PAGEUP) and camera.zoom.x > Worlds.DEFAULT_ZOOM)
	assert(hud.minimap.handle_key(KEY_PAGEDOWN) and is_equal_approx(camera.zoom.x, Worlds.DEFAULT_ZOOM))
	assert(hud.minimap.handle_key(KEY_HOME) and camera.zoom == Vector2.ONE * Worlds.DEFAULT_ZOOM)
	# Auch nach einem langen Frame monoton zoomen und am Ziel anhalten.
	for amount in [-30,30]:
		hud.minimap.scroll_zoom(amount)
		var goal: float = hud.minimap.limit_zoom(0.0 if amount < 0 else 10.0)
		assert(is_equal_approx(hud.minimap.target_zoom,goal))
		for i in 60:
			var previous: float = camera.zoom.x
			hud.minimap._process(0.15 if i == 0 else 1.0/60)
			assert(camera.zoom.x >= minf(previous,goal) and camera.zoom.x <= maxf(previous,goal))
			assert(camera.zoom.x == camera.zoom.y)
			if i == 0:
				assert(camera.zoom.x != goal)
		assert(camera.zoom.x == goal and hud.minimap.target_zoom == 0.0)
	hud.minimap.scroll_zoom(-1)
	assert(hud.minimap.handle_key(KEY_HOME) and hud.minimap.target_zoom == 0.0)
	var manager = world.get_node("BuildingManager")
	player.selected_slot = 3
	player.select_hand(-1)
	player.position = restored.position
	var point: Vector2 = restored.position + Vector2.UP * 5
	manager.target = manager.find_target(point)
	assert(manager.target == restored)
	manager.advance_dismantle(1.0,point)
	assert(not restored.is_queued_for_deletion())
	manager.advance_dismantle(1.0,point + Vector2.RIGHT * 100)
	assert(manager.target == null and not restored.is_queued_for_deletion())
	manager.target = manager.find_target(point)
	manager.advance_dismantle(1.6,point)
	assert(restored.is_queued_for_deletion())
	for edge in world.get_node("CableManager").cables:
		assert(edge.a != restored and edge.b != restored)
	depot = get_tree().get_first_node_in_group("warehouses")
	player.position = depot.position
	assert(depot.change_stock(player.Goods.LAVAEIMER,1))
	manager.target = manager.find_target(depot.position)
	manager.advance_dismantle(1.6,depot.position)
	assert(depot.is_queued_for_deletion())
	assert(get_tree().get_nodes_in_group("items").any(func(i): return i.item_type == player.Goods.LAVAEIMER))
	var sample = world.spawn_item(player.Goods.QUARZ,player.position)
	sample.stack_count = 3
	assert(player.store_item(sample))
	var slot: int = player.inventory.find(sample)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	rooms.discard_stack(click,slot)
	assert(sample.stack_count == 2 and player.hand == -1)
	click.shift_pressed = true
	rooms.discard_stack(click,slot)
	assert(not player.inventory[slot] and not sample.carrier)
	var ground = world.get_node("Terrain")
	builder.selected_building = builder.BuildingType.LAGERHAUS
	player.position = Vector2(400,900)
	for id in builder.costs():
		var supply_item = world.spawn_item(id,player.position)
		supply_item.stack_count = builder.costs()[id]
		assert(player.store_item(supply_item))
	for x in range(360,440):
		for y in range(840,900):
			ground.set_terrain_material(x,y,ground.MaterialType.LUFT)
		ground.set_terrain_material(x,900,ground.MaterialType.STEIN)
	var surface_before: int = world.find_surface(400)
	ground.set_terrain_material(410,841,ground.MaterialType.STEIN)
	builder.update_preview(Vector2(400,890))
	assert(not builder.can_build)
	ground.set_terrain_material(410,841,ground.MaterialType.LUFT)
	builder.update_preview(Vector2(400,890))
	assert(builder.can_build and builder.tunnel_floor == 900,builder.status_text)
	builder.place_building()
	assert(get_tree().get_nodes_in_group("warehouses").any(func(w): return w.position == Vector2(400,900)))
	assert(world.find_surface(400) == surface_before)
	print("Transport OK")
	get_tree().quit()

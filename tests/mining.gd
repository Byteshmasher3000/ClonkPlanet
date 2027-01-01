extends Node

func _ready():
	call_deferred("run")


func press(key: Key, down: bool):
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func run():
	var world = get_parent()
	var player = world.get_node("Player")
	var terrain = world.get_node("Terrain")
	check_landscape(world, player, terrain)
	check_pump(world)
	player.global_position = terrain.to_global(Vector2(100, 60))
	for x in range(70, 131):
		for y in range(20, 91):
			terrain.set_terrain_material(x, y, terrain.MaterialType.LUFT)
	var feet: Vector2 = player.position
	for y in range(51,61):
		terrain.set_terrain_material(106,y,terrain.MaterialType.STEIN)
	assert(not player.try_step_up(1.0))
	terrain.set_terrain_material(106,51,terrain.MaterialType.LUFT)
	assert(player.try_step_up(1.0) and player.position == feet + Vector2(1,-8))
	player.position = feet
	for y in range(52,61):
		terrain.set_terrain_material(106,y,terrain.MaterialType.LUFT)
	press(KEY_SHIFT, true)
	player.swing_at(0.01,player.global_position + Vector2(20,-12))
	assert(player.active_radius == 3 and not player.tunnel_preview.has_area())
	press(KEY_SHIFT, false)
	player.handle_digging(0.01)
	check_jumps(player, terrain)
	var target: Vector2 = terrain.to_global(Vector2(100, 66))
	terrain.set_terrain_material(100, 60, terrain.MaterialType.EISEN)
	player.selected_slot = 1
	player.iron_buffer = 99
	player.swing_at(player.PICKAXE_INTERVAL * terrain.HARDNESS[terrain.MaterialType.EISEN] * 0.75, target)
	assert(player.iron_buffer == 0)
	assert(get_tree().get_nodes_in_group("items").back().item_type == player.ITEM_IRON)
	for mineral in ["SILBER", "KUPFER", "SCHWEFEL", "LEHM", "KALKSTEIN", "ZINNERZ", "QUARZ", "BAUXIT", "DIAMANT", "LITHIUM"]:
		var pixels := {}
		pixels[terrain.MaterialType[mineral]] = 100
		player.credit_mining(0, pixels, player)
		assert(get_tree().get_nodes_in_group("items").back().item_type == player.Goods[mineral])
	player.handle_digging(0.01)
	player.selected_slot = 0
	terrain.set_terrain_material(100, 60, terrain.MaterialType.ERDE)
	player.earth_buffer = 298
	player.swing_at(0.12, target)
	assert(player.is_digging and terrain.is_solid(100, 60))
	player.handle_digging(0.01)
	assert(not player.is_digging and player.dig_timer == 0)
	player.swing_at(0.12, target)
	assert(player.earth_buffer == 298)
	player.swing_at(0.06, target)
	assert(player.earth_buffer == 299)
	var first_take: int = player.last_shovel
	assert(first_take >= 0)
	terrain.set_terrain_material(100, 61, terrain.MaterialType.ERDE)
	player.swing_at(0.07, target)
	player.swing_at(0.17, target)
	assert(player.last_shovel != first_take)
	var soil = get_tree().get_nodes_in_group("items").back()
	assert(soil.item_type == player.ITEM_EARTH and player.earth_buffer == 0)
	soil._physics_process(0.016)
	assert(player.count_items(7) == 1 and not player.carried_item)
	var builder = world.get_node("TerrainBuilder")
	terrain.set_terrain_material(123, 61, terrain.MaterialType.STEIN)
	builder.preview_position = terrain.to_global(Vector2(123, 60))
	builder.place_material(terrain.MaterialType.ERDE, 2)
	assert(terrain.is_solid(123, 60) and player.count_items(7) == 0)
	assert(player.fill_pixels > 280 and player.fill_pixels < 300)
	assert(builder.pour_time > 0)
	var remaining: int = player.fill_pixels
	builder.place_material(terrain.MaterialType.ERDE, 2)
	assert(player.fill_pixels == remaining)
	player.handle_digging(0.01)
	for x in range(90, 106):
		terrain.set_terrain_material(x, 60, terrain.MaterialType.ERDE)
	# Auch der dritte Schlag muss bei weicher Erde noch Material treffen.
	for x in range(106, 146):
		for y in range(36, 61):
			terrain.set_terrain_material(x, y, terrain.MaterialType.ERDE)
	press(KEY_D, true)
	for frame in 36:
		advance(player, Vector2.RIGHT)
	assert(player.global_position.x > terrain.to_global(Vector2(110, 60)).x)
	assert(player.streak >= 2 and not player.collides(player.position))
	assert(terrain.is_solid(108, 60))
	for x in range(90, 160):
		for y in range(20, 70):
			terrain.set_terrain_material(x, y, terrain.MaterialType.ERDE if x >= 106 or y >= 60 else terrain.MaterialType.LUFT)
	player.global_position = terrain.to_global(Vector2(100, 60))
	player.velocity = Vector2.ZERO
	for frame in 50:
		advance(player, Vector2(1, -1))
	assert(player.global_position.y < terrain.to_global(Vector2(100, 56)).y)
	assert(not player.collides(player.position))
	press(KEY_D, false)
	for i in 20:
		var stack = world.spawn_item(1, player.position)
		stack.stack_count = 47 if i < 19 else 46
		stack._physics_process(0.016)
	assert(player.count_items(1) == 939)
	var last = world.spawn_item(1, player.position)
	last._physics_process(0.016)
	assert(player.inventory[19].stack_count == 47)
	var extra = world.spawn_item(1, player.position)
	extra._physics_process(0.016)
	assert(not extra.carrier and not extra.is_queued_for_deletion())
	var rooms = world.get_node("HUD").rooms
	press(KEY_TAB, true)
	press(KEY_TAB, false)
	assert(rooms.bag.visible and rooms.cells.size() == 20)
	assert(rooms.cells[19].get_meta("stack").y == 47 and rooms.cells[19].tooltip_text.contains("47"))
	rooms.cells[19].pressed.emit()
	assert(not player.inventory_open and player.hand == 19)
	player.drop_item()
	assert(player.inventory[19].stack_count == 46)
	extra._physics_process(0.016)
	assert(player.count_items(1) == 940)
	print("Mining OK")
	get_tree().quit()


func advance(player, direction: Vector2):
	player.swing_at(1.0 / 60, player.global_position + Vector2(0, -12) + direction * 30)
	player.move_axis(32.0 / 60, true)


func check_landscape(world, player, terrain):
	# Vor dem Aushöhlen prüfen, da Räume bestehende Vorkommen anschneiden.
	var raw = preload("res://environment/terrain.gd").new()
	raw.map_seed = terrain.map_seed
	raw.variation = terrain.variation
	raw.profile = terrain.profile
	raw.generate_terrain()
	check_deposits(raw)
	raw.free()
	check_controls(world,player,terrain)

func check_deposits(terrain):
	var soil: int = terrain.materials.count(terrain.MaterialType.ERDE)
	var gold: int = terrain.materials.count(terrain.MaterialType.GOLD)
	var coal: int = terrain.materials.count(terrain.MaterialType.KOHLE)
	var iron: int = terrain.materials.count(terrain.MaterialType.EISEN)
	print("Erde ", soil, ", Gold ", gold, ", Eisen ", iron, ", Kohle ", coal)
	assert(iron > 0 and (iron + gold + coal) * 30 < soil)
	for x in terrain.WIDTH:
		if x%6000 < 3000:
			assert(absi(terrain.surface_height(x) - 500) <= 72)
		else:
			assert(terrain.surface_height(x) >= 280 and terrain.surface_height(x) <= 572)
	var deposits := {}
	for bounds in terrain.ore_bounds:
		var center: Vector2i = bounds.get_center()
		var kind: int = terrain.get_terrain_material(center.x, center.y)
		deposits[kind] = deposits.get(kind, 0) + 1
		if kind == terrain.MaterialType.STEIN:
			continue
		assert(terrain.fits_stratum(kind, bounds))
		var size := 0
		var previous := Vector2i()
		for x in range(bounds.position.x, bounds.end.x):
			var first: int = bounds.end.y
			var last := -1
			for y in range(bounds.position.y, bounds.end.y):
				if terrain.get_terrain_material(x, y) == kind:
					first = mini(first, y)
					last = y
					size += 1
			if last >= 0:
				if previous.y > 0:
					assert(first <= previous.y and last >= previous.x)
				previous = Vector2i(first, last)
		assert(size >= 1100 and size <= 2600,str(kind," ",size))
	print("Vorkommen ", deposits)
	for ore in range(terrain.MaterialType.LEHM,terrain.MaterialType.LITHIUM+1):
		assert(deposits.get(ore,0) > 0 and terrain.HARDNESS[ore] > 0)
	assert(deposits.get(terrain.MaterialType.EISEN) == 48)
	assert(deposits.get(terrain.MaterialType.KOHLE) == 48)
	assert(deposits.get(terrain.MaterialType.KUPFER) == 24)
	for ore in [terrain.MaterialType.SILBER, terrain.MaterialType.GOLD, terrain.MaterialType.SCHWEFEL]:
		assert(deposits.get(ore) == 54)
	assert(deposits.get(terrain.MaterialType.STEIN) == 528)
	assert(gold > 0 and coal > 0)

func check_controls(world, player, terrain):
	# Über HUD-Elementen ist der Mausrad-Zoom absichtlich gesperrt.
	var motion := InputEventMouseMotion.new()
	motion.position = get_viewport().get_visible_rect().get_center()
	get_viewport().push_input(motion, true)
	var event := InputEventMouseButton.new()
	event.pressed = true
	event.button_index = MOUSE_BUTTON_WHEEL_UP
	var camera = player.get_node("Camera2D")
	var zoom = camera.zoom.x
	player._input(event)
	var map = world.get_node("HUD").minimap
	map._process(0.016)
	assert(camera.zoom.x > zoom and camera.zoom.x < map.target_zoom and player.selected_slot == 0)
	map.handle_key(KEY_HOME)
	event.shift_pressed = true
	player._input(event)
	assert(player.selected_slot == 5)
	event.button_index = MOUSE_BUTTON_WHEEL_DOWN
	player._input(event)
	assert(player.selected_slot == 0)
	var tree = get_tree().get_first_node_in_group("trees")
	for hit in tree.MAX_HEALTH:
		tree.chop(1)
	tree._process(1.0)
	tree._process(120.0)
	assert(tree.is_cut and tree.is_queued_for_deletion())
	var seeds := 0
	for item in get_tree().get_nodes_in_group("items"):
		if item.item_type == player.ITEM_SAPLING:
			seeds += 1
			assert(player.store_item(item, true))
	assert(seeds == 1)
	var builder = world.get_node("TerrainBuilder")
	var manager = world.get_node("BuildManager")
	player.global_position = terrain.to_global(Vector2(1060, 100))
	for x in range(950, 1051):
		var top := 100 + floori((x - 1000) * 0.4)
		for y in range(top, 140):
			terrain.set_terrain_material(x, y, terrain.MaterialType.ERDE)
	manager.preview_x = 1000
	terrain.set_terrain_material(980, 95, terrain.MaterialType.GOLD)
	assert(not manager.plan_ground(1000) and manager.grade.is_empty())
	assert(terrain.get_terrain_material(980, 95) == terrain.MaterialType.GOLD)
	terrain.set_terrain_material(980, 95, terrain.MaterialType.ERDE)
	terrain.set_terrain_material(1000, 103, terrain.MaterialType.LUFT)
	assert(not manager.plan_ground(1000) and manager.grade.is_empty())
	terrain.set_terrain_material(1000, 103, terrain.MaterialType.ERDE)
	assert(manager.plan_ground(1000))
	manager.level_ground()
	for x in range(960, 1041):
		assert(world.find_surface(x) == 100)
	assert(manager.plan_ground(1000) and manager.grade.is_empty())
	builder.plant_seedling(terrain.to_global(Vector2(960, 100)))
	assert(player.count_items(player.ITEM_SAPLING) == 1)
	builder.plant_seedling(terrain.to_global(Vector2(1040, 100)))
	assert(player.count_items(player.ITEM_SAPLING) == 0)
	var planted = get_tree().get_nodes_in_group("trees").back()
	assert(planted.growth < 1 and not planted.is_cut)
	planted._process(31.0)
	assert(planted.growth == 1.0)


func check_jumps(player, terrain):
	var start: Vector2 = player.position
	var tick := 1.0 / 60.0
	player.velocity.y = 400.0
	press(KEY_SPACE, true)
	player._physics_process(tick)
	assert(player.velocity.y == -player.JUMP_FORCE and player.fall_jump_used)
	press(KEY_SPACE, false)
	player._physics_process(tick)
	player.velocity.y = 40.0
	player.touch_keys.append(KEY_SPACE)
	player._physics_process(tick)
	assert(player.velocity.y > 0.0)
	# Die gepufferte Eingabe loest erst nach der Landung aus.
	for x in range(90, 111):
		terrain.set_terrain_material(x, 60, terrain.MaterialType.ERDE)
	player.position = start
	player._physics_process(tick)
	assert(player.grounded and not player.fall_jump_used)
	player._physics_process(tick)
	assert(player.velocity.y == -player.JUMP_FORCE and not player.fall_jump_used)
	player.velocity.y = 5.0
	player._physics_process(tick)
	assert(player.velocity.y > 0.0)
	player.touch_keys.clear()
	player._physics_process(tick)
	player.touch_keys.append(KEY_SPACE)
	player._physics_process(tick)
	assert(player.velocity.y == -player.JUMP_FORCE and player.fall_jump_used)
	player.touch_keys.clear()
	for x in range(90, 111):
		terrain.set_terrain_material(x, 60, terrain.MaterialType.LUFT)
	player.position = start
	player.velocity = Vector2.ZERO
	player.fall_jump_used = false
	player.jump_was_pressed = false


func check_pump(world):
	var water = world.get_node("Water")
	var power = world.get_node("PowerManager")
	var pump = get_tree().get_first_node_in_group("water_pumps")
	var wind = get_tree().get_first_node_in_group("wind_turbines")
	var inlet: Vector2i = pump.terrain_pixel_at(pump.global_position) + Vector2i(-35, -90)
	var outlet := inlet + Vector2i(70, 0)
	for i in 12:
		assert(water.add_water(inlet.x + i, inlet.y))
	pump.set_hose_endpoint(true, inlet)
	pump.set_hose_endpoint(false, outlet)
	var before: int = water.water_pixels.size()
	pump.toggle_pump()
	pump._physics_process(0.11)
	assert(not pump.pumping and water.water_pixels.size() == before)
	power.set_network(wind, 42)
	power.set_network(pump, 42)
	power.set_production(wind, 100.0)
	power.update_power_networks()
	pump._physics_process(0.11)
	assert(water.has_water(outlet.x, outlet.y) and water.water_pixels.size() == before)
	var sapling = world.spawn_tree(outlet.x, outlet.y + 20)
	sapling.growth = 0.2
	for i in 12:
		assert(water.add_water(inlet.x + i, inlet.y))
	pump.switch_mode()
	pump._physics_process(0.11)
	assert(pump.pumping and sapling.growth > 0.2)
	assert(water.water_pixels.size() == before + 9)
	sapling.growth = 1.0
	pump._physics_process(0.11)
	assert(not pump.pumping and pump.requested_power == 0.0)
	water.stream_view(Rect2(128,128,128,128))
	assert(water.add_water(200, 127))
	assert(water.add_water(200, 128))
	var image: Image = water.chunk_images[Vector2i(1, 1)]
	assert(image.get_pixel(72, 15).a > 0.9)
	water.remove_water(200, 127)
	assert(image.get_pixel(72, 15).a == 0.0)
	water.splash(pump.global_position, 120)
	print("Pump OK")


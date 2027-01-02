extends Node


func _ready() -> void:
	call_deferred("run")


func run() -> void:
	get_parent().research.level = 4
	var hud = get_parent().get_node("HUD")
	var hero = get_parent().get_node("Player")
	var start: Vector2 = hero.position
	hero.position = Vector2(23117,11708)
	hud._process(0.0)
	assert(hud.coordinates.visible and hud.coordinates.text == "X 23117   ·   Y 11708" + ("" if hud.climate.visible else "\nTag 1"))
	hero.position = start
	hud._process(0.0)
	assert(not hud.coordinates.text.contains("23117"))
	var toggle := InputEventKey.new()
	toggle.keycode = KEY_F3
	toggle.pressed = true
	assert(not hud.diagnostics.visible)
	hud._input(toggle)
	hud.sample_performance(0.1)
	assert(hud.diagnostics.visible and hud.diagnostics.text.contains("FPS"))
	hud._input(toggle)
	assert(not hud.diagnostics.visible)
	for touch in [false, true]:
		hud.touch = touch
		var last_scale := 0.0
		var last_extent := 0
		for height in [540, 720, 900, 1080, 1440, 2160]:
			var pixels := Vector2i(height * 16 / 9, height)
			var extent: int = hud.display_extent(pixels)
			var scale_factor := float(height) / extent
			assert(scale_factor > last_scale and extent > last_extent)
			assert(extent == hud.display_extent(Vector2i(height, pixels.x)))
			last_scale = scale_factor
			last_extent = extent
	hud.info.button_pressed = true
	hud.get_node("OxygenPanel").show()
	for size in [Vector2(480, 480), Vector2(540, 1170), Vector2(1170, 540), Vector2(540, 540),
			Vector2(960, 540), Vector2(1024, 576), Vector2(2048, 864)]:
		for touch in [false, true]:
			hud.touch = touch
			var area := Rect2(Vector2(24, 8), size)
			hud.arrange_controls(area)
			var occupied: Array[Rect2] = []
			for control in hud.get_children():
				if not control is Control or not control.visible or control == hud.notification:
					continue
				var rect := Rect2(control.position, control.size * control.scale)
				# Der leere Meldungscontainer hat ohne Fenster keinen gültigen Anker.
				if control == hud.finds and not rect.has_area():
					for label in control.get_children():
						assert(not label.visible)
					continue
				assert(area.encloses(rect), str(size, control.name, rect))
				for other in occupied:
					assert(not rect.intersects(other), str(size, control.name, rect, other))
				occupied.append(rect)
			var panel_size := Vector2(288, 246)
			for corner in [area.position, area.end, Vector2(area.end.x, area.position.y),
					Vector2(area.position.x, area.end.y)]:
				hud.layout_frame = -1
				var desired := Rect2(corner - panel_size / 2, panel_size)
				var placed := Rect2(hud.place_display(desired), panel_size)
				assert(area.encloses(placed), str(area, placed))
				if size.x >= 960:
					for other in occupied:
						assert(not placed.intersects(other), str(placed, other))
	var finger := InputEventScreenTouch.new()
	finger.position = hud.movement[KEY_A].get_rect().get_center()
	finger.pressed = true
	hud._input(finger)
	assert(KEY_A in hud.player.touch_keys)
	finger.pressed = false
	hud._input(finger)
	assert(hud.player.touch_keys.is_empty())
	var display = preload("res://ui/building_display.gd")
	var building := Node2D.new()
	add_child(building)
	for group in ["warehouses", "workshops", "water_pumps", "batteries", "coal_power_plants", "wind_turbines"]:
		building.add_to_group(group)
		building.global_position = hud.player.global_position
		assert(display.in_front(building, hud.player))
		building.position.x += 45
		assert(not display.in_front(building, hud.player))
		building.global_position = hud.player.global_position + Vector2(0, 25)
		assert(not display.in_front(building, hud.player))
		building.remove_from_group(group)
	building.queue_free()
	var rooms = hud.rooms
	var player = hud.player
	var event := InputEventKey.new()
	event.pressed = true
	var factory = preload("res://buildings/factory.tscn").instantiate()
	factory.model = 2
	factory.position = Vector2(1000, 400)
	get_parent().add_child(factory)
	var hydro = preload("res://power/hydro.tscn").instantiate()
	hydro.position = Vector2(1150, 400)
	get_parent().add_child(hydro)
	var tank = preload("res://buildings/fluid_station.tscn").instantiate()
	tank.position = Vector2(1340,300)
	get_parent().add_child(tank)
	var post = preload("res://buildings/market.tscn").instantiate()
	post.position = Vector2(1510,300)
	get_parent().add_child(post)
	var museum = preload("res://buildings/museum.tscn").instantiate()
	museum.position = Vector2(1640,300)
	get_parent().add_child(museum)
	var home = preload("res://buildings/settlement.tscn").instantiate()
	home.position = Vector2(1810,300)
	get_parent().add_child(home)
	for group in rooms.TYPES:
		var target = get_tree().get_first_node_in_group(group)
		player.global_position = target.global_position
		event.keycode = KEY_W
		get_viewport().push_input(event)
		assert(rooms.active and player.inside == target and player.visible == target.is_in_group("devices"), group)
		assert(rooms.card.get_combined_minimum_size().x <= 520, group)
		assert(rooms.card.get_combined_minimum_size().y <= 520, str(group,rooms.card.get_combined_minimum_size()))
		if group == "factories":
			assert(rooms.keys[KEY_I].text.contains("Bauteil"))
			assert(rooms.keys[KEY_U].text.contains("Werkzeug"))
			rooms.room_search.text = "bauteil"
			rooms.refresh(target)
			assert(rooms.keys[KEY_I].visible and not rooms.keys[KEY_U].visible)
			rooms.room_search.text = "xyz123"
			rooms.refresh(target)
			assert(rooms.no_results.visible)
			rooms.room_search.clear()
			rooms.refresh(target)
			var depot = get_tree().get_first_node_in_group("warehouses")
			depot.ingots = 4
			depot.stored_planks = 3
			event.keycode = KEY_I
			get_viewport().push_input(event)
			assert(target.production_active and target.job == 1)
			var power = get_parent().get_node("PowerManager")
			var wind = get_tree().get_first_node_in_group("wind_turbines")
			power.set_network(wind, 42)
			power.set_network(target, 42)
			power.set_production(wind, 100.0)
			power.update_power_networks()
			target._process(5.1)
			assert(player.count_items(12) == 1 and player.count_items(11) == 0)
			assert(player.carried_item.item_type == 12 and depot.ingots == 2)
			var build = get_parent().get_node("BuildManager")
			build.selected_building = build.BuildingType.AUFZUG
			build.update_preview()
			assert(build.get_cost_text().contains("Bauteil 1/1"))
			assert(build.stock.enough(build.costs()))
			depot.stored_planks = 0
		if group == "warehouses":
			target.stored_wood = 3
			for i in 3:
				player.select_hand(-1)
				rooms.refresh(target)
				rooms.keys[KEY_C].pressed.emit()
				assert(player.carried_item.item_type == 2)
			assert(target.stored_wood == 0)
			rooms.refresh(target)
			rooms.keys[KEY_F].pressed.emit()
			assert(target.stored_wood == 1 and player.carried_item.stack_count == 2)
			player.select_hand(-1)
			rooms.refresh(target)
			assert(rooms.deposits[2].visible)
			rooms.deposits[2].pressed.emit()
			assert(target.stored_wood == 2 and player.count_items(2) == 1)
			rooms.keys[KEY_C].pressed.emit()
			assert(target.stored_wood == 1 and player.count_items(2) == 2)
		if group == "water_pumps":
			for i in [1,2,0]:
				rooms.fluid_buttons[i].pressed.emit()
				rooms.refresh(target)
				assert(target.fluid == i and rooms.title.text.contains(target.Station.NAMES[i]))
			var zoom = rooms.camera.zoom
			rooms.keys[KEY_F2].pressed.emit()
			assert(rooms.hose == 0 and rooms.preview.visible)
			var original = target.intake_position
			target.set_hose_endpoint(true, Vector2i(-1, -1))
			assert(target.message_error and target.intake_position == original)
			var point = target.terrain_pixel_at(target.global_position + Vector2(-24, -45))
			assert(target.endpoint_error(point, true).is_empty())
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			click.position = target.terrain.get_global_transform_with_canvas() * (Vector2(point) + Vector2(0.5, 0.5))
			rooms.place_hose(click)
			assert(target.intake_position == point and rooms.hose == -1)
			assert(rooms.camera.zoom == zoom)
			rooms.leave()
			for i in 2:
				var transform = target.terrain.get_global_transform_with_canvas()
				click.position = transform * Vector2(target.intake_position if i == 0 else target.outlet_position)
				click.pressed = true
				rooms._input(click)
				assert(rooms.drag_end == i)
				var goal = target.terrain_pixel_at(target.global_position + Vector2(-60 if i == 0 else 60,-60))
				click.position = transform * (Vector2(goal)+Vector2(0.5,0.5))
				click.pressed = false
				rooms._input(click)
				assert(rooms.drag_end == -1)
				assert(goal == (target.intake_position if i == 0 else target.outlet_position))
			rooms.enter()
		if target.is_in_group("devices"):
			assert(not target.is_in_group("buildings"))
			var id = player.BATTERY if group == "batteries" else player.PUMP
			if id == player.BATTERY:
				target.power_manager.storages[target].energy = 375.0
			rooms.keys[KEY_E].pressed.emit()
			assert(not rooms.active and player.carried_item.item_type == id)
			var depot = get_tree().get_first_node_in_group("warehouses")
			depot.deposit_type(id)
			assert(depot.get_stock(id) == 1)
			depot.withdraw_item(id)
			player.use_hand()
			assert(player.count_items(id) == 0)
			var placed = get_tree().get_nodes_in_group(group).back()
			assert(placed != target and placed.position == player.position)
			if id == player.BATTERY:
				assert(placed.power_manager.get_storage_state(placed).energy == 375.0)
			continue
		event.keycode = KEY_ESCAPE
		get_viewport().push_input(event)
		assert(not rooms.active and player.visible)
	var builder = get_parent().get_node("BuildManager")
	var store = get_tree().get_first_node_in_group("warehouses")
	var wood = get_parent().spawn_item(3, player.position)
	wood.stack_count = 4
	assert(player.store_item(wood, true))
	builder.toggle_build_mode()
	assert(builder.build_mode and not player.carried_item)
	builder.selected_building = builder.BuildingType.WERKSTATT
	store.stored_planks = 0
	store.stored_stone = 4
	builder.update_preview()
	assert(builder.get_cost_text().contains("Brett 4/4"))
	assert(builder.stock.enough(builder.costs()))
	builder.cycle_building(1)
	builder.cycle_building(1)
	assert(builder.selected_building == builder.BuildingType.WINDRAD)
	builder.cycle_building(-1)
	assert(builder.selected_building == builder.BuildingType.KOHLEKRAFTWERK)
	event.keycode = KEY_G
	get_viewport().push_input(event)
	assert(rooms.bag.visible and rooms.crafting.visible and not builder.build_mode)
	assert(rooms.device_rows.size() == builder.DEVICES.size())
	store.stored_bars = 0
	rooms.refresh_pack()
	assert(rooms.device_rows[player.PUMP].disabled)
	assert(not builder.craft_device(player.PUMP) and player.count_items(3) == 4)
	store.stored_bars = 1
	rooms.refresh_pack()
	assert(not rooms.device_rows[player.PUMP].disabled)
	assert(rooms.device_rows[player.PUMP].text.contains("Brett 4/2"))
	rooms.device_rows[player.PUMP].pressed.emit()
	assert(player.carried_item.item_type == player.PUMP and not rooms.bag.visible)
	assert(player.count_items(3) == 2 and store.stored_stone == 2 and store.stored_bars == 0)
	store.remove_from_group("warehouses")
	for id in builder.DEVICES[player.BATTERY]:
		var part = get_parent().spawn_item(id, player.position)
		part.stack_count = builder.DEVICES[player.BATTERY][id]
		assert(player.store_item(part))
	rooms.toggle_pack()
	rooms.device_tab.pressed.emit()
	assert(not rooms.device_rows[player.BATTERY].disabled)
	rooms.device_rows[player.BATTERY].pressed.emit()
	assert(player.carried_item.item_type == player.BATTERY)
	store.add_to_group("warehouses")
	# Die letzten zwei Bretter kommen aus dem Rucksack, der Rest aus dem Lager.
	store.stored_planks = 2
	store.stored_stone = 4
	builder.selected_building = builder.BuildingType.WERKSTATT
	builder.preview_x = 1000
	builder.grade.clear()
	builder.can_build = true
	var workshops = get_tree().get_nodes_in_group("workshops").size()
	builder.place_building()
	assert(get_tree().get_nodes_in_group("workshops").size() == workshops + 1)
	assert(player.count_items(3) == 0 and store.stored_planks == 0 and store.stored_stone == 0)
	store.stored_stone = 3
	store.stored_bricks = 2
	store.stored_bars = 1
	while player.inventory.has(null):
		assert(player.store_item(get_parent().spawn_item(player.BATTERY, player.position)))
	assert(not builder.craft_device(player.BATTERY) and store.stored_bars == 1)
	player.consume_items(player.BATTERY, 1)
	assert(player.store_item(get_parent().spawn_item(5, player.position)))
	assert(builder.craft_device(player.BATTERY))
	assert(store.stored_bars == 1 and player.count_items(5) == 0)
	# Auch die befüllte Anzeige prüfen, unabhängig vom Fenster des Testlaufs.
	hud.finds.mined("Stein")
	await get_tree().process_frame
	await get_tree().process_frame
	assert(hud.finds.mining.visible and hud.finds.get_rect().has_area())
	assert(hud.finds.get_combined_minimum_size().x <= 480)
	assert(absf(hud.finds.mining.get_global_rect().get_center().x - hud.safe_bounds.get_center().x) < 1.0)
	print("PASS hud_layout")
	get_tree().quit()

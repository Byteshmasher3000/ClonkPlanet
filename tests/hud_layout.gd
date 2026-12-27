extends Node


func _ready() -> void:
	call_deferred("run")


func run() -> void:
	var hud = get_parent().get_node("HUD")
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
	for group in rooms.TYPES:
		var target = get_tree().get_first_node_in_group(group)
		player.global_position = target.global_position
		event.keycode = KEY_W
		get_viewport().push_input(event)
		assert(rooms.active and player.inside == target and player.visible == target.is_in_group("devices"), group)
		assert(rooms.card.get_combined_minimum_size().x <= 520, group)
		assert(rooms.card.get_combined_minimum_size().y <= 520, group)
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
	for plan in [builder.BuildingType.BATTERIE, builder.BuildingType.WASSERPUMPE]:
		player.select_hand(-1)
		builder.selected_building = plan
		for id in builder.costs():
			assert(store.change_stock(id, builder.costs()[id]))
		builder.update_preview()
		assert(builder.can_build and builder.grade.is_empty())
		builder.place_building()
		assert(player.carried_item.item_type == (player.BATTERY if plan == builder.BuildingType.BATTERIE else player.PUMP))
	print("PASS hud_layout")
	get_tree().quit()

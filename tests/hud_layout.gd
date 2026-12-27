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
	hud.carried_label.get_parent().show()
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
	print("PASS hud_layout")
	get_tree().quit()

extends RefCounted

static var frame: StyleBoxFlat


static func draw_frame(item: Node2D, panel: Rect2) -> void:
	if frame == null:
		frame = StyleBoxFlat.new()
		frame.bg_color = Color("#10212df8")
		frame.border_color = Color("#53717c")
		frame.set_border_width_all(1)
		frame.set_corner_radius_all(4)
		frame.shadow_color = Color("#06111c66")
		frame.shadow_size = 3
	item.draw_style_box(frame, panel)
	var center := Vector2(panel.get_center().x, panel.end.y)
	item.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-4, -1), center + Vector2(4, -1), center + Vector2(0, 3)
	]), Color("#ffd079"))


# Compare the player's feet with the facade, not the interaction radius.
static func in_front(building: Node2D, player: Node2D) -> bool:
	if not is_instance_valid(player) or player.is_dead:
		return false
	var feet := building.to_local(player.global_position)
	if absf(feet.y) > (24 if building.is_in_group("devices") else 10):
		return false
	var half_width := 32
	if building.is_in_group("fluid_stations"):
		half_width = 16
	elif building.is_in_group("workshops"):
		half_width = 37
	elif building.is_in_group("coal_power_plants"):
		half_width = 40
	elif building.is_in_group("batteries"):
		half_width = 18
	elif building.is_in_group("water_pumps"):
		half_width = 14
	elif building.is_in_group("wind_turbines"):
		half_width = 16
	return absf(feet.x) <= half_width



# Keep the lower edge near the roof while shrinking the information panel.
static func place(item: Node2D, panel: Rect2, base := Vector2.ZERO) -> bool:
	var hud := item.get_tree().get_first_node_in_group("game_hud")
	if hud == null or not hud.safe_bounds.has_area():
		draw_frame(item, panel)
		return true
	var canvas := item.get_global_transform_with_canvas()
	var screen := canvas * panel
	var anchor := Vector2(screen.get_center().x, screen.end.y)
	# Only attach a panel to a building that is still in view.
	var building := Rect2(canvas * base, Vector2.ZERO).expand(anchor).grow(24)
	if not hud.safe_bounds.intersects(building):
		return false
	var factor := minf(0.8, hud.safe_bounds.size.x / screen.size.x)
	var size := screen.size * factor
	var desired := Rect2(anchor - Vector2(size.x / 2, size.y), size)
	var position: Vector2 = hud.place_display(desired)
	item.draw_set_transform(canvas.affine_inverse() * position - panel.position * factor, 0, Vector2.ONE * factor)
	draw_frame(item, panel)
	return true

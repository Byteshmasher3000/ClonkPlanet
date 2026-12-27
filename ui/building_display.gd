extends RefCounted


# Keep the lower edge near the roof while shrinking the information panel.
static func place(item: Node2D, panel: Rect2, base := Vector2.ZERO) -> bool:
	var hud := item.get_tree().get_first_node_in_group("game_hud")
	if hud == null or not hud.safe_bounds.has_area():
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
	return true

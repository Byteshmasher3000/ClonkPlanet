extends CanvasLayer

const Item = preload("res://gameplay/item.gd")
const Display = preload("res://ui/building_display.gd")
const TYPES := {
	"factories": "Produktion", "hydro": "Wasserkraftwerk", "warehouses": "Lager", "workshops": "Werkstatt", "water_pumps": "Wasserpumpe",
	"coal_power_plants": "Kohlekraftwerk", "batteries": "Batterie", "wind_turbines": "Windkraftanlage"
}
const ITEMS := ["Stein", "Gold", "Holz", "Brett", "Ziegel", "Barren", "Kohle", "Erde", "Setzling", "Eisenerz", "Eisenbarren", "Werkzeug", "Bauteil"]

@onready var hud = get_parent()
@onready var player = hud.player
@onready var world = player.get_parent()
@onready var manager = world.get_node("BuildingManager")
var active := false
var kind := ""
var door := Button.new()
var pickup := Button.new()
var shade := ColorRect.new()
var card := PanelContainer.new()
var title := Label.new()
var status := Label.new()
var grid := GridContainer.new()
var bag := ColorRect.new()
var cells: Array[Button] = []
var bag_title := Label.new()
var room_pack: Button
var keys := {}
var hose := -1
var preview := Control.new()
var cancel: Button
var hint := Label.new()
var bounds: Rect2
@onready var camera: Camera2D = player.get_node("Camera2D")
var previous_zoom := Vector2.ONE


func button(parent: Node, caption: String, action: Callable) -> Button:
	var b := Button.new()
	hud.style_button(b)
	b.focus_mode = Control.FOCUS_NONE
	b.text = caption
	b.custom_minimum_size.y = 42
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _ready():
	layer = 5
	hud.style_button(door)
	door.pressed.connect(enter)
	door.hide()
	add_child(door)
	hud.style_button(pickup)
	pickup.text = "E · Hand"
	pickup.pressed.connect(player.use_hand)
	add_child(pickup)
	add_child(shade)
	shade.color = Color("#07131ec9")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.hide()
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(card)
	var frame = hud.surface()
	frame.set_content_margin_all(15)
	card.add_theme_stylebox_override("panel", frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	title.add_theme_color_override("font_color", hud.GOLD)
	title.add_theme_font_size_override("font_size", 22)
	column.add_child(title)
	status.custom_minimum_size = Vector2(394, 48)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_size_override("font_size", 15)
	status.add_theme_color_override("font_color", hud.MUTED)
	column.add_child(status)
	grid.columns = 2
	column.add_child(grid)
	room_pack = button(column, "", toggle_pack)
	button(column, "Verlassen   ·   Esc", leave)
	add_child(preview)
	preview.hide()
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.draw.connect(draw_hose)
	preview.gui_input.connect(place_hose)
	hint.add_theme_constant_override("outline_size", 5)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(hint)
	cancel = button(preview, "Abbrechen", stop_hose)
	create_pack()


func layout(area: Rect2):
	bounds = area
	if hose >= 0:
		fit_hose()
	door.size = Vector2(234, 44)
	door.position = area.get_center() + Vector2(-117, 38)
	pickup.visible = hud.touch and not active
	pickup.size = Vector2(94, 44)
	pickup.position = Vector2(area.get_center().x - 47, area.end.y - 124)
	cancel.position = area.position + Vector2(6, 6)
	hint.position = area.position + Vector2(130, 14)


func create_pack():
	add_child(bag)
	bag.color = Color("#07131ec9")
	bag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bag.hide()
	var center := CenterContainer.new()
	bag.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var frame = hud.surface()
	frame.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", frame)
	var column := VBoxContainer.new()
	panel.add_child(column)
	column.add_theme_constant_override("separation", 8)
	bag_title.add_theme_color_override("font_color", hud.GOLD)
	bag_title.add_theme_font_size_override("font_size", 18)
	column.add_child(bag_title)
	var slots := GridContainer.new()
	slots.columns = 5
	column.add_child(slots)
	for i in player.INVENTORY_SIZE:
		var cell := button(slots, "", choose_slot.bind(i))
		cell.custom_minimum_size = Vector2(78, 60)
		cell.add_theme_font_size_override("font_size", 13)
		cell.toggle_mode = true
		cell.draw.connect(draw_stack.bind(cell, i))
		cells.append(cell)
	var row := HBoxContainer.new()
	column.add_child(row)
	button(row, "Werkzeug", choose_slot.bind(-1))
	button(row, "Esc   Schliessen", toggle_pack)


func draw_stack(cell: Button, index: int):
	var stack = player.inventory[index]
	if not stack:
		return
	cell.draw_set_transform(Vector2(cell.size.x * 0.5, 18), 0, Vector2(2, 2))
	Item.draw_icon(cell, stack.item_type)
	cell.draw_set_transform(Vector2.ZERO)


func choose_slot(index: int):
	player.select_hand(index if index >= 0 and player.inventory[index] else -1)
	if player.carried_item:
		world.get_node("BuildManager").build_mode = false
	if player.carried_item and player.carried_item.item_type == player.ITEM_EARTH:
		player.selected_slot = 0
	toggle_pack()


func pack_caption() -> String:
	var held = player.carried_item
	if held and held.item_type == player.ITEM_SAPLING:
		return "Setzling - Rechtsklick"
	if held:
		return "Tab   %s  x%d" % [ITEMS[held.item_type], held.stack_count]
	return "Tab   Inventar   %d/20" % (player.INVENTORY_SIZE - player.inventory.count(null))


func toggle_pack():
	if player.is_dead and not bag.visible:
		return
	bag.visible = not bag.visible
	player.inventory_open = bag.visible
	if bag.visible:
		hud.fingers.clear()
		hud.update_movement()
		refresh_pack()


func refresh_pack():
	bag_title.text = "Inventar    %d / 20          max. 47 pro Stapel" % (cells.size() - player.inventory.count(null))
	for i in cells.size():
		var stack = player.inventory[i]
		var cell := cells[i]
		cell.text = "\n%s %d" % [ITEMS[stack.item_type], stack.stack_count] if stack else "-"
		cell.set_pressed_no_signal(player.hand == i)
		cell.add_theme_color_override("font_color", hud.INK if stack else hud.MUTED)


func nearby():
	if player.is_dead:
		return null
	var found = null
	var distance := INF
	for group in TYPES:
		for node in get_tree().get_nodes_in_group(group):
			if node.is_queued_for_deletion() or not Display.in_front(node, player):
				continue
			var d: float = node.global_position.distance_squared_to(player.global_position)
			if d < distance:
				distance = d
				found = node
				kind = group
	return found


func enter():
	if active:
		return
	var target = nearby()
	if not target:
		return
	active = true
	player.inside = target
	player.hide()
	player.select_hand(player.hand)
	player.velocity = Vector2.ZERO
	player.is_digging = false
	hud.fingers.clear()
	hud.update_movement()
	world.get_node("BuildManager").build_mode = false
	door.hide()
	pickup.hide()
	title.text = target.NAMES[target.model] if kind == "factories" else TYPES[kind]
	grid.columns = 3 if kind == "warehouses" else 2
	keys.clear()
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	match kind:
		"warehouses":
			option(KEY_F, "Einlagern", target.deposit_item)
			for i in target.ITEM_NAMES.size():
				option([KEY_Z, KEY_X, KEY_C, KEY_V, KEY_T, KEY_G, KEY_Y, KEY_J, KEY_U, KEY_I, KEY_O, KEY_N, KEY_M][i], ITEMS[i], target.withdraw_item.bind(i))
		"factories":
			for i in target.RECIPES[target.model].size():
				var recipe = target.RECIPES[target.model][i]
				option([KEY_U, KEY_I][i], recipe.label, target.start_production.bind(i))
				option([KEY_J, KEY_N][i], ITEMS[recipe.output], target.take.bind(i))
		"workshops":
			for i in 3:
				option([KEY_U, KEY_I, KEY_O][i], ["Bretter · 1 Holz", "Ziegel · 2 Erde", "Barren · 2 Gold"][i], target.start_production.bind(i))
				option([KEY_J, KEY_N, KEY_M][i], ITEMS[i+3], target.withdraw_product.bind(i+3))
			option(KEY_F6, "Lore bauen", target.start_cart_production)
		"water_pumps":
			option(KEY_F2, "Einlass setzen", start_hose.bind(0))
			option(KEY_F3, "Auslass setzen", start_hose.bind(1))
			option(KEY_F4, "Modus", target.switch_mode)
			option(KEY_F10, "Pumpe", target.toggle_pump)
		"coal_power_plants":
			option(KEY_F, "Kohle nachlegen", target.supply_coal)
	if manager.building_states.has(target):
		option(KEY_R, "Reparieren · 1 Werkzeug" if kind == "wind_turbines" else "Reparieren", manager.repair_nearest_building.bind(target))
	shade.show()
	refresh(target)


func option(key: int, text: String, action: Callable):
	keys[key] = button(grid, OS.get_keycode_string(key) + " · " + text, action)


func leave():
	if hose >= 0:
		stop_hose()
	active = false
	player.inside = null
	player.show()
	player.select_hand(player.hand)
	hose = -1
	preview.hide()
	shade.hide()
	layout(bounds)


func _input(event):
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key = event.keycode if event.keycode else event.physical_keycode
	if key == KEY_TAB and hose < 0:
		toggle_pack()
	elif bag.visible:
		if key == KEY_ESCAPE:
			toggle_pack()
	elif not active:
		if key != KEY_W or not nearby():
			return
		enter()
	elif key == KEY_ESCAPE:
		if hose >= 0:
			stop_hose()
		else:
			leave()
	elif hose < 0 and keys.has(key) and not keys[key].disabled:
		keys[key].pressed.emit()
		if hose < 0:
			refresh(player.inside)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta):
	if bag.visible:
		if player.is_dead:
			toggle_pack()
		else:
			refresh_pack()
	if not active:
		var target = nearby()
		door.visible = target != null
		if target:
			door.text = "W · " + (target.NAMES[target.model] if kind == "factories" else TYPES[kind]) + " betreten"
		return
	var b = player.inside
	if not is_instance_valid(b) or b.is_queued_for_deletion() or player.is_dead:
		leave()
	elif hose >= 0:
		preview.queue_redraw()
	else:
		refresh(b)


func refresh(b):
	room_pack.text = pack_caption()
	var held = player.carried_item
	if is_instance_valid(held):
		held.hide()
	match kind:
		"warehouses":
			var count = b.get_total_stock()
			status.text = "%d / %d belegt   ·   Ware zum Entnehmen wählen" % [count, b.CAPACITY]
			keys[KEY_F].disabled = not held or held.item_type >= b.ITEM_NAMES.size() or count >= b.CAPACITY
			for i in b.ITEM_NAMES.size():
				var key = [KEY_Z, KEY_X, KEY_C, KEY_V, KEY_T, KEY_G, KEY_Y, KEY_J, KEY_U, KEY_I, KEY_O, KEY_N, KEY_M][i]
				keys[key].text = "%s · %s  × %d" % [b.ITEM_KEYS[i], ITEMS[i], b.get_stock(i)]
				keys[key].disabled = player.slot_for(i) < 0 or b.get_stock(i) == 0
		"hydro":
			status.text = "%d / 80 E · Wasser am Rad rechts erforderlich" % b.current_power
		"factories":
			status.text = b.status_text + " · Zutaten aus einem Lager"
			if b.production_active:
				status.text = "%d %% · %d E · %s" % [100 * b.get_progress(), b.get_power_demand(), "In Arbeit" if b.production_powered else "Strom fehlt"]
			for i in b.RECIPES[b.model].size():
				var recipe = b.RECIPES[b.model][i]
				keys[[KEY_U, KEY_I][i]].disabled = b.production_active
				var key = [KEY_J, KEY_N][i]
				keys[key].text = "%s · %s nehmen (%d)" % [OS.get_keycode_string(key), ITEMS[recipe.output], b.stock[i]]
				keys[key].disabled = b.stock[i] == 0 or player.slot_for(recipe.output) < 0
		"workshops":
			status.text = b.status_text + "   ·   Lore benötigt 4 Bretter und 2 Stein"
			if b.production_active:
				status.text = "Fortschritt %d %%   ·   %s" % [100 * b.get_progress(), "In Arbeit" if b.production_powered else "Strom fehlt"]
			for key in [KEY_U, KEY_I, KEY_O, KEY_F6]:
				keys[key].disabled = b.production_active
			for i in 3:
				var stock = [b.stored_planks, b.stored_bricks, b.stored_bars][i]
				var key = [KEY_J, KEY_N, KEY_M][i]
				keys[key].text = "%s · %s nehmen (%d)" % [OS.get_keycode_string(key), ITEMS[i+3], stock]
				keys[key].disabled = player.slot_for(i + 3) < 0 or stock == 0
		"water_pumps":
			keys[KEY_F4].text = "F4 · " + ("Bewässern" if b.irrigating else "Umpumpen")
			keys[KEY_F10].text = "F10 · Ausschalten" if b.enabled else "F10 · Einschalten"
			status.text = "%s   ·   %d E   ·   max. %d px" % [b.message_text if b.message_timer > 0 else b.status_text, b.requested_power, b.MAX_HOSE_LENGTH]
			status.text += "\n" + ("Auslass nahe Setzlingen platzieren" if b.irrigating else "F4 wechselt zur Bewässerung")
		"coal_power_plants":
			status.text = "%d E   ·   Kohle %d / %d   ·   %d s Restzeit" % [b.current_power, b.stored_coal, b.CAPACITY, b.burn_remaining]
			keys[KEY_F].disabled = not held or held.item_type != 6 or b.stored_coal >= b.CAPACITY
		"batteries":
			var state = b.power_manager.get_storage_state(b)
			status.text = "%d / %d E   ·   Laden +%d   ·   Entladen −%d E/s" % [state.energy, b.CAPACITY, state.charge_power, state.discharge_power]
		"wind_turbines":
			status.text = "Wind %d %%   ·   Leistung %d / %d E" % [100 * b.wind_strength, b.current_power, b.MAX_POWER]
	if manager.status_timer > 0:
		status.text += "\n" + manager.status_text


func start_hose(index: int):
	previous_zoom = camera.zoom
	hose = index
	fit_hose()
	shade.hide()
	preview.show()
	preview.queue_redraw()


func fit_hose():
	# Include the port offset and leave space for the cancel button.
	var space := minf(bounds.size.x, bounds.size.y) * 0.5 - 56
	var ratio: float = space / (player.inside.MAX_HOSE_LENGTH + 36.0)
	camera.zoom = Vector2.ONE * minf(previous_zoom.x, ratio)
	camera.force_update_scroll()


func stop_hose():
	camera.zoom = previous_zoom
	camera.force_update_scroll()
	hose = -1
	preview.hide()
	shade.show()


func draw_hose():
	var pump = player.inside
	if hose < 0 or not is_instance_valid(pump):
		return
	var inlet := hose == 0
	var port: Vector2 = pump.get_global_transform_with_canvas() * (pump.INTAKE_PORT if inlet else pump.OUTLET_PORT)
	var point := preview.get_local_mouse_position()
	var target = pump.terrain_pixel_at(pump.get_global_mouse_position())
	var error = pump.endpoint_error(target, inlet)
	var color: Color = hud.MINT if error.is_empty() else hud.CORAL
	preview.draw_arc(port, pump.MAX_HOSE_LENGTH * camera.zoom.x, 0, TAU, 96, Color("#85d9ff99"), 2, true)
	if not inlet and pump.irrigating:
		preview.draw_circle(point, pump.SPRAY_RADIUS * camera.zoom.x, Color(color, 0.12))
		preview.draw_arc(point, pump.SPRAY_RADIUS * camera.zoom.x, 0, TAU, 64, color, 2)
	preview.draw_dashed_line(port, point, color, 3, 7)
	preview.draw_circle(point, 11, color, false, 2, true)
	hint.text = ("Einlass" if inlet else "Auslass") + " · " + ("Ziel anklicken" if error.is_empty() else error)


func place_hose(event):
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		stop_hose()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		var pump = player.inside
		var point = pump.get_canvas_transform().affine_inverse() * event.position
		var target = pump.terrain_pixel_at(point)
		pump.set_hose_endpoint(hose == 0, target)
		if not pump.message_error:
			stop_hose()
	preview.accept_event()

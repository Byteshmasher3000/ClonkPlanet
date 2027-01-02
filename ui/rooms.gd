extends CanvasLayer

const Item = preload("res://gameplay/item.gd")
const Display = preload("res://ui/building_display.gd")
const TYPES := {
	"settlements": "Siedlung",
	"markets": "Handelsposten", "museums": "Museum",
	"fluid_stations": "Rohranlage",
	"factories": "Produktion", "hydro": "Wasserkraftwerk", "warehouses": "Lager", "workshops": "Werkstatt", "water_pumps": "Wasserpumpe",
	"coal_power_plants": "Kohlekraftwerk · Dampfmaschine", "batteries": "Batterie", "wind_turbines": "Windkraftanlage"
}
static var ITEMS = preload("res://data/goods.gd").NAMES
const STOCK_KEYS = [KEY_Z, KEY_X, KEY_C, KEY_V, KEY_T, KEY_G, KEY_Y, KEY_J, KEY_U, KEY_I, KEY_O, KEY_N, KEY_M, KEY_B, KEY_P, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]
const MAKE_KEYS := [KEY_U, KEY_I, KEY_O, KEY_T, KEY_Y, KEY_A, KEY_B, KEY_D, KEY_H, KEY_K, KEY_L, KEY_Q, KEY_KP_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]
const TAKE_KEYS := [KEY_J, KEY_N, KEY_P, KEY_V, KEY_C, KEY_X, KEY_Z, KEY_F6, KEY_F7, KEY_F8, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_7, KEY_KP_8, KEY_KP_9, KEY_KP_ADD, KEY_KP_SUBTRACT, KEY_KP_MULTIPLY, KEY_KP_DIVIDE]
var gear_rows: Array[Button] = []
const Catalog = preload("res://data/goods.gd")
var room_search := LineEdit.new()
var transfer_all := CheckBox.new()
var bag_search := LineEdit.new()
var no_results := Label.new()
var exchange := HBoxContainer.new()
var deposits := []
var empty_labels := []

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
var market_tab: Button
var orders_open := false
var quote_day := -1
var trade_message := ""
var trade_tick := 0.0
var trade_rows := []
var trade_list: VBoxContainer
const Expansion = preload("res://buildings/expansion.gd")
var upgrade: Button
var expansion_panel := PanelContainer.new()
var expansion_title := Label.new()
var effects := Label.new()
var price := Label.new()
var confirm_upgrade: Button
var preview_level := 0
var expansion_update := 0
var town_hint := Label.new()
var factory_auto: Button
var status := Label.new()
var grid := GridContainer.new()
var interior := Control.new()
var recipe_scroll := ScrollContainer.new()
var freight: Button
var vehicle
var details := VBoxContainer.new()
var cargo_rows := [null,null]
var auto_button: Button
var cargo_all: CheckBox
var cargo_filters: VBoxContainer
var brake_button: Button
var lamp_button: Button
var bag := ColorRect.new()
var cells: Array[Button] = []
var bag_title := Label.new()
var sort_button: Button
var activity := ProgressBar.new()
var slots := GridContainer.new()
var tools_row := HBoxContainer.new()
var crafting := VBoxContainer.new()
var device_rows := {}
var device_tab: Button
var build_tab: Button
@onready var builder = world.get_node("BuildManager")
var room_pack: Button
var keys := {}
var hose := -1
var fluid_buttons: Array[Button] = []
var handle := Control.new()
var drag_pump
var drag_end := -1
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
	freight = button(self,"",open_cargo)
	freight.hide()
	hud.style_button(door)
	door.pressed.connect(enter)
	door.hide()
	add_child(door)
	hud.style_button(pickup)
	pickup.text = "Hand"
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
	var heading := HBoxContainer.new()
	column.add_child(heading)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	upgrade = button(heading,"",open_expansion)
	center.add_child(expansion_panel)
	expansion_panel.hide()
	expansion_panel.add_theme_stylebox_override("panel",frame)
	var plan := VBoxContainer.new()
	plan.custom_minimum_size.x = 390
	plan.add_theme_constant_override("separation",12)
	expansion_panel.add_child(plan)
	for line in [expansion_title,effects,price]:
		if line == effects:
			var details_scroll := ScrollContainer.new()
			details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			plan.add_child(details_scroll)
			details_scroll.add_child(effects)
		else:
			plan.add_child(line)
		line.add_theme_font_size_override("font_size",19 if line == expansion_title else 15)
	expansion_title.add_theme_color_override("font_color",hud.GOLD)
	effects.add_theme_constant_override("line_spacing",6)
	var actions := HBoxContainer.new()
	plan.add_child(actions)
	button(actions,"Zurück · Esc",close_expansion)
	confirm_upgrade = button(actions,"Ausbauen · Enter",apply_expansion)
	upgrade.add_theme_font_size_override("font_size",14)
	upgrade.hide()
	factory_auto = button(heading,"",func(): player.inside.cycle_auto())
	factory_auto.add_theme_font_size_override("font_size",14)
	factory_auto.hide()
	market_tab = button(heading,"Aufträge",switch_market)
	market_tab.hide()
	column.add_child(interior)
	interior.custom_minimum_size = Vector2(394,86)
	interior.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interior.hide()
	interior.draw.connect(func():
		if is_instance_valid(player.inside) and player.inside.is_in_group("town_houses"):
			player.inside.draw_room(interior)
	)
	status.custom_minimum_size = Vector2(394, 48)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_size_override("font_size", 15)
	status.add_theme_color_override("font_color", hud.MUTED)
	column.add_child(status)
	activity.show_percentage = false
	activity.max_value = 1.0
	activity.step = 0.001
	activity.custom_minimum_size.y = 7
	activity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.style_track(activity)
	var fill := StyleBoxFlat.new()
	fill.bg_color = hud.MINT
	fill.set_corner_radius_all(3)
	activity.add_theme_stylebox_override("fill", fill)
	activity.hide()
	column.add_child(activity)
	town_hint.add_theme_color_override("font_color",hud.MINT)
	town_hint.add_theme_font_size_override("font_size",14)
	town_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	town_hint.custom_minimum_size.x = 394
	town_hint.size.x = 394
	status.size.x = 394
	town_hint.hide()
	column.add_child(town_hint)
	grid.columns = 2
	var search_row := HBoxContainer.new()
	column.add_child(search_row)
	room_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_row.add_child(room_search)
	transfer_all.text = "Alles"
	transfer_all.focus_mode = Control.FOCUS_NONE
	transfer_all.tooltip_text = "Alle Stapel der angeklickten Ware übertragen · auch mit Umschalt + Klick"
	search_row.add_child(transfer_all)
	room_search.clear_button_enabled = true
	no_results.text = "Keine passenden Rezepte"
	no_results.hide()
	column.add_child(no_results)
	column.add_child(exchange)
	column.add_child(recipe_scroll)
	recipe_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	recipe_scroll.add_child(grid)
	room_pack = button(column, "", toggle_pack)
	button(column, "Schließen   ·   Esc", leave)
	add_child(handle)
	handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	handle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	handle.draw.connect(draw_handle)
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
	var header := HBoxContainer.new()
	column.add_child(header)
	bag_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(bag_title)
	sort_button = button(header, "Sortieren", sort_inventory)
	sort_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	sort_button.custom_minimum_size = Vector2(102, 36)
	sort_button.tooltip_text = "Nach Namen ordnen · Stapel bleiben erhalten"
	slots.visibility_changed.connect(func(): sort_button.visible = slots.visible)
	bag_search.placeholder_text = "Ware oder Gruppe suchen · Ziehen zum Sortieren"
	bag_search.clear_button_enabled = true
	column.add_child(bag_search)
	slots.visibility_changed.connect(func(): bag_search.visible = slots.visible)
	slots.columns = 5
	column.add_child(slots)
	for i in player.INVENTORY_SIZE:
		var cell := button(slots, "", choose_slot.bind(i))
		cell.custom_minimum_size = Vector2(78, 60)
		cell.add_theme_font_size_override("font_size", 13)
		cell.toggle_mode = true
		cell.draw.connect(draw_stack.bind(cell, i))
		cell.gui_input.connect(discard_stack.bind(i))
		cell.set_drag_forwarding(drag_stack.bind(i),can_drop_stack.bind(i),drop_stack.bind(i))
		cell.clip_text = true
		cells.append(cell)
	column.add_child(tools_row)
	button(tools_row, "Werkzeug", choose_slot.bind(-1))
	build_tab = button(tools_row, "Bauen", func(): toggle_pack(); hud.dialogs.open_build())
	device_tab = button(tools_row, "Geräte", show_crafting)
	button(tools_row, "Filter", show_pickup_filters).tooltip_text = "Automatisches Einsammeln einstellen"
	button(tools_row, "Funde", show_finds)
	button(tools_row, "Esc", toggle_pack)
	column.add_child(details)
	details.hide()
	column.add_child(crafting)
	crafting.custom_minimum_size.x = 390
	crafting.add_theme_constant_override("separation", 5)
	crafting.hide()
	var hint_line := Label.new()
	hint_line.text = "Inventar + Lager  /  Bedarf"
	hint_line.add_theme_color_override("font_color", hud.MUTED)
	crafting.add_child(hint_line)
	for id in builder.DEVICES:
		var row := button(crafting, "", make_device.bind(id))
		row.custom_minimum_size.y = 48
		row.add_theme_font_size_override("font_size", 15)
		row.draw.connect(draw_device.bind(row, id))
		device_rows[id] = row
	var equipment := GridContainer.new()
	equipment.columns = 2
	crafting.add_child(equipment)
	for i in world.combat.GEAR.size():
		var row := button(equipment,"",world.combat.craft.bind(i))
		row.custom_minimum_size = Vector2(192,48)
		row.add_theme_color_override("font_disabled_color",hud.MUTED)
		row.add_theme_font_size_override("font_size",13)
		gear_rows.append(row)
	var actions := HBoxContainer.new()
	crafting.add_child(actions)
	button(actions, "Inventar", show_inventory)
	button(actions, "Esc · Schließen", toggle_pack)


func draw_device(row: Button, id: int):
	row.draw_set_transform(Vector2(26, 36), 0, Vector2(2.5, 2.5))
	Item.draw_icon(row, id)
	row.draw_set_transform(Vector2.ZERO)


func list_column(parent: Control, width: int) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(width, 216)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	return rows


func show_pickup_filters():
	slots.hide()
	tools_row.hide()
	details.show()
	bag_title.text = "Sammelfilter · automatisch aufheben"
	var search := LineEdit.new()
	search.placeholder_text = "Ware oder Gruppe suchen"
	search.clear_button_enabled = true
	details.add_child(search)
	var rows := list_column(details,396)
	var order := [Catalog.ItemType.ERDE,Catalog.ItemType.SAND,Catalog.ItemType.STEIN]
	for id in ITEMS.size():
		if id not in order:
			order.append(id)
	for id in order:
		var toggle := CheckButton.new()
		toggle.text = ITEMS[id]
		toggle.button_pressed = id not in player.pickup_exclusions
		toggle.toggled.connect(set_pickup_enabled.bind(id))
		rows.add_child(toggle)
	search.text_changed.connect(func(query):
		for index in order.size():
			rows.get_child(index).visible = matches_item(order[index],query.strip_edges()))
	button(details,"Zurück zum Inventar",show_inventory)

func set_pickup_enabled(enabled: bool, id: int):
	if enabled:
		player.pickup_exclusions.erase(id)
	else:
		player.pickup_exclusions[id] = true


func show_finds():
	slots.hide()
	tools_row.hide()
	details.show()
	var caves = world.get_node("Nature").caves
	bag_title.text = "Fundbuch   ·   %d" % caves.collection.size()
	var rows := list_column(details, 396)
	if get_tree().has_group("museums"):
		var clue := Label.new()
		clue.text = caves.clue(player.position)
		clue.add_theme_font_size_override("font_size",14)
		clue.add_theme_color_override("font_color",hud.GOLD)
		rows.add_child(clue)
	if caves.collection.is_empty():
		var hint_label := Label.new()
		hint_label.text = "Noch keine Funde.\nGrabe tief und berge Schätze\nmit leerer Hand über %s." % Bindings.caption(KEY_E)
		rows.add_child(hint_label)
	for p in caves.collection:
		find_row(rows,caves,p,null)
	button(details, "Zurück zum Inventar", show_inventory)


func find_row(parent, caves, point: Vector2i, museum):
	var row := button(parent,"",toggle_display.bind(museum,point))
	row.custom_minimum_size = Vector2(380,54)
	row.add_theme_font_size_override("font_size",14)
	var level: int = caves.grade(point)
	row.text = "%s\n%s  ·  Fundort %d / %d" % [caves.description(point),caves.GRADES[level],point.x,point.y]
	row.add_theme_color_override("font_color",caves.GRADE_COLORS[level])
	row.draw.connect(draw_find.bind(row,caves.find_kind(point),hash(point)%2 == 0))
	if museum:
		row.set_meta("point",point)
		row.toggle_mode = true
	else:
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE


func draw_find(row: Button, kind_id: int, fish: bool):
	row.draw_set_transform(Vector2(24,row.size.y/2),0,Vector2.ONE*1.8)
	preload("res://environment/treasures.gd").icon(row,kind_id,fish)
	row.draw_set_transform(Vector2.ZERO)


func toggle_display(museum, point: Vector2i):
	if is_instance_valid(museum) and player.inside == museum:
		museum.toggle_exhibit(point)
		update_exhibits(museum)


func update_exhibits(museum):
	for row in grid.get_children():
		if row.has_meta("point"):
			var selected: bool = museum.featured.has(row.get_meta("point"))
			row.set_pressed_no_signal(selected)
			row.disabled = not selected and museum.featured.size() >= 3


func clear_details():
	if is_instance_valid(vehicle):
		vehicle.cargo_open = false
	vehicle = null
	details.hide()
	for child in details.get_children():
		details.remove_child(child)
		child.queue_free()


func quick_target(group: String):
	if active or bag.visible or builder.build_mode or player.is_dead:
		return null
	var closest = null
	var best := INF
	for node in get_tree().get_nodes_in_group(group):
		if node.is_queued_for_deletion() or not Display.in_front(node,player):
			continue
		var distance: float = node.global_position.distance_squared_to(player.global_position)
		if distance < best:
			closest = node
			best = distance
	return closest

func nearby_vehicle():
	if active or builder.build_mode or player.is_dead:
		return null
	for cart in get_tree().get_nodes_in_group("carts"):
		if not cart.is_queued_for_deletion() and cart.global_position.distance_to(player.global_position) <= cart.MAX_HANDLE_DISTANCE and cart.is_active_cart():
			return cart
	return null


func open_cargo():
	var target = nearby_vehicle()
	if bag.visible or not target:
		return
	toggle_pack()
	vehicle = target
	vehicle.cargo_open = true
	slots.hide()
	tools_row.hide()
	details.show()
	var columns := HBoxContainer.new()
	details.add_child(columns)
	for loading in [true,false]:
		var side := VBoxContainer.new()
		columns.add_child(side)
		var heading := Label.new()
		heading.text = "Inventar   →" if loading else "←   Fracht"
		heading.add_theme_color_override("font_color",hud.MINT)
		side.add_child(heading)
		var rows := list_column(side,208)
		for i in vehicle.CARGO_TYPES.size():
			var row := button(rows,"",move_cargo.bind(i,loading))
			row.add_theme_font_size_override("font_size",14)
			row.draw.connect(draw_stock_icon.bind(row,vehicle.CARGO_TYPES[i]))
		var empty := Label.new()
		empty.text = "Keine Ladung"
		rows.add_child(empty)
		cargo_rows[int(loading)] = rows
	var actions := HBoxContainer.new()
	details.add_child(actions)
	auto_button = button(actions,"",toggle_transfer)
	cargo_all = CheckBox.new()
	cargo_all.text = "Alles"
	cargo_all.tooltip_text = "Alle Stapel einer Ware übertragen · auch mit Umschalt + Klick"
	actions.add_child(cargo_all)
	button(actions,"Schließen",toggle_pack)
	if vehicle.is_mine_cart():
		var controls := HBoxContainer.new()
		details.add_child(controls)
		var unload := button(controls,"Ins Lager",func():
			vehicle.unload_nearby()
			refresh_cargo())
		unload.tooltip_text = "Fracht an Lager im Umkreis von 48 Pixeln abgeben"
		brake_button = button(controls,"",func():
			vehicle.set_brake(not vehicle.parked)
			refresh_cargo())
		lamp_button = button(controls,"",func():
			vehicle.lamp_on = not vehicle.lamp_on
			vehicle.queue_redraw()
			refresh_cargo())
		var filter_button := button(controls,"Filter",func():
			columns.visible = not columns.visible
			cargo_filters.visible = not columns.visible)
		filter_button.tooltip_text = "Automatisches Einsammeln · an = mitnehmen"
		cargo_filters = VBoxContainer.new()
		details.add_child(cargo_filters)
		details.move_child(cargo_filters,1)
		cargo_filters.hide()
		var search := LineEdit.new()
		search.placeholder_text = "Sammelfilter · Ware oder Gruppe suchen"
		search.clear_button_enabled = true
		cargo_filters.add_child(search)
		var filters := list_column(cargo_filters,416)
		filters.get_parent().custom_minimum_size.y = 194
		var order := [Catalog.ItemType.ERDE,Catalog.ItemType.SAND,Catalog.ItemType.STEIN]
		for id in vehicle.CARGO_TYPES:
			if id not in order:
				order.append(id)
		for id in order:
			var toggle := CheckButton.new()
			toggle.text = ITEMS[id]
			toggle.button_pressed = id not in vehicle.pickup_exclusions
			toggle.toggled.connect(set_cart_filter.bind(id))
			filters.add_child(toggle)
		search.text_changed.connect(func(query):
			for index in order.size():
				filters.get_child(index).visible = matches_item(order[index],query.strip_edges()))
		filter_button.pressed.connect(func(): filter_button.text = "Fracht" if cargo_filters.visible else "Filter")
	refresh_cargo()


func set_cart_filter(enabled: bool, id: int):
	if enabled:
		vehicle.pickup_exclusions.erase(id)
	else:
		vehicle.pickup_exclusions[id] = true


func toggle_transfer():
	if is_instance_valid(vehicle) and vehicle == nearby_vehicle():
		vehicle.automatic = not vehicle.automatic
		refresh_cargo()


func move_cargo(i: int, loading: bool):
	if not is_instance_valid(vehicle) or vehicle != nearby_vehicle():
		return
	var all_stacks := cargo_all.button_pressed or Input.is_key_pressed(KEY_SHIFT)
	if loading:
		var id: int = vehicle.CARGO_TYPES[i]
		var amount := mini(player.count_items(id),vehicle.CAPACITY-vehicle.get_total_cargo())
		if not all_stacks:
			amount = mini(1,amount)
		for slot in player.inventory.size():
			if amount <= 0:
				break
			var stack = player.inventory[slot]
			if stack and stack.item_type == id:
				var taken := mini(amount,stack.stack_count)
				for unit in taken:
					player.consume_slot(slot)
				vehicle.cargo[i] += taken
				amount -= taken
	else:
		vehicle.selected_cargo = i
		vehicle.unload_item(all_stacks)
	vehicle.queue_redraw()
	refresh_cargo()


func refresh_cargo():
	var total: int = vehicle.get_total_cargo()
	bag_title.text = "%s   ·   %d / %d" % [vehicle.MODEL_NAMES[vehicle.model],total,vehicle.CAPACITY]
	if vehicle.is_mine_cart():
		brake_button.text = "Bremse " + ("an" if vehicle.parked else "aus")
		lamp_button.text = "Licht " + ("an" if vehicle.lamp_on else "aus")
	auto_button.text = "Automatik   " + ("An" if vehicle.automatic else "Aus")
	for loading in [true,false]:
		var rows = cargo_rows[int(loading)]
		var empty := true
		for i in vehicle.CARGO_TYPES.size():
			var id: int = vehicle.CARGO_TYPES[i]
			var count: int = player.count_items(id) if loading else vehicle.cargo[i]
			var row = rows.get_child(i)
			row.visible = count > 0
			if count > 0:
				empty = false
				row.text = "    %s  × %d" % [vehicle.ITEM_NAMES[i],count]
				row.disabled = total >= vehicle.CAPACITY if loading else player.slot_for(id) < 0
		rows.get_child(-1).visible = empty


func matches_item(id: int, query: String) -> bool:
	return query.is_empty() or ITEMS[id].containsn(query) or Catalog.DATA[id].group.containsn(query)

func show_inventory():
	bag_search.clear()
	clear_details()
	crafting.hide()
	slots.show()
	tools_row.show()
	device_tab.visible = not active
	build_tab.visible = not active
	refresh_pack()


func show_crafting():
	if active or player.is_dead:
		return
	builder.build_mode = false
	if not bag.visible:
		toggle_pack()
	clear_details()
	slots.hide()
	tools_row.hide()
	crafting.show()
	refresh_pack()


func make_device(id: int):
	if builder.craft_device(id):
		toggle_pack()
	else:
		refresh_pack()


func refresh_crafting():
	bag_title.text = "Gegenstände herstellen"
	var supply = builder.Materials.new(player, player.global_position)
	for i in gear_rows.size():
		var cost: Dictionary = world.combat.COST[i]
		var owned: bool = world.combat.gear[i]
		var labels := PackedStringArray()
		for id in cost:
			labels.append("%s %d/%d" % [ITEMS[id],supply.count(id),cost[id]])
		var key := Bindings.caption(KEY_7+i) if i < 3 else "Passiv"
		gear_rows[i].text = key+" · "+world.combat.GEAR[i]+"\n"+("Ausgerüstet" if owned else "   ".join(labels))
		gear_rows[i].disabled = owned or not supply.enough(cost)
	for id in device_rows:
		var recipe: Dictionary = builder.DEVICES[id]
		var row: Button = device_rows[id]
		var labels := PackedStringArray()
		for material in recipe:
			labels.append("%s %d/%d" % [ITEMS[material], supply.count(material), recipe[material]])
		var enough: bool = supply.enough(recipe)
		row.disabled = not enough or not supply.fits_after_crafting(recipe, id)
		var action := "Herstellen"
		if row.disabled:
			action = "Inventar voll" if enough else "Material fehlt"
		if builder.world.research.level < builder.device_level(id):
			row.disabled = true
			action = "[Ende] · Stufe %d" % builder.device_level(id)
		row.text = "%s  ·  %s\n%s" % [ITEMS[id], action, "   ".join(labels)]
		row.add_theme_color_override("font_color", hud.MINT)
		row.add_theme_color_override("font_disabled_color", hud.MUTED)


func drag_stack(_at: Vector2, index: int):
	var item = player.inventory[index]
	if not item:
		return null
	var ghost := Label.new()
	ghost.text = "%s × %d" % [ITEMS[item.item_type],item.stack_count]
	ghost.add_theme_stylebox_override("normal",hud.surface(true))
	ghost.add_theme_color_override("font_color",hud.GOLD)
	cells[index].set_drag_preview(ghost)
	return {source=index,item=item}

func can_drop_stack(_at: Vector2, data, index: int) -> bool:
	return bag.visible and slots.visible and data is Dictionary and data.get("source") in range(cells.size()) and data.source != index and is_instance_valid(data.get("item")) and player.inventory[data.source] == data.item

func drop_stack(at: Vector2, data, index: int):
	if not can_drop_stack(at,data,index):
		return
	var source: int = data.source
	var incoming = data.item
	var other = player.inventory[index]
	var hand: int = player.hand
	if other and incoming.item_type == other.item_type and incoming.item_type != player.BATTERY and incoming.item_type not in player.BUCKETS and other.stack_count < player.STACK_LIMIT:
		var amount := mini(incoming.stack_count,player.STACK_LIMIT-other.stack_count)
		incoming.stack_count -= amount
		other.stack_count += amount
		if incoming.stack_count == 0:
			player.inventory[source] = null
			incoming.queue_free()
			if hand == source:
				hand = index
	else:
		player.inventory[index] = incoming
		player.inventory[source] = other
		if hand == source:
			hand = index
		elif hand == index:
			hand = source
	player.select_hand(hand)
	refresh_pack()

func sort_inventory():
	var held = player.carried_item
	var items: Array = player.inventory.filter(func(item): return item != null)
	# Keep the original order of stacks with the same name.
	for i in range(1, items.size()):
		var item = items[i]
		var j := i
		while j > 0 and ITEMS[items[j-1].item_type] > ITEMS[item.item_type]:
			items[j] = items[j-1]
			j -= 1
		items[j] = item
	items.resize(player.inventory.size())
	player.inventory.assign(items)
	player.select_hand(items.find(held) if held else -1)
	refresh_pack()


func draw_stack(cell: Button, index: int):
	var stack = player.inventory[index]
	if not stack:
		return
	if stack.stack_count > 1:
		cell.draw_rect(Rect2(3,3,22,17),hud.TRACK)
		cell.draw_string(ThemeDB.fallback_font,Vector2(4,16),str(stack.stack_count),HORIZONTAL_ALIGNMENT_CENTER,20,12,hud.GOLD)
	cell.draw_set_transform(Vector2(cell.size.x * 0.5, 18), 0, Vector2(2, 2))
	Item.draw_icon(cell, stack.item_type)
	cell.draw_set_transform(Vector2.ZERO)


func discard_stack(event: InputEvent, index: int):
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		return
	if not player.inventory[index] or is_instance_valid(player.inside):
		return
	var previous: int = player.hand
	player.select_hand(index)
	player.release_item(player.global_position + Vector2.UP * 12, Vector2(player.facing * 95,-65), event.shift_pressed)
	if previous != index:
		player.select_hand(previous)
	refresh_pack()
	cells[index].accept_event()

func choose_slot(index: int):
	player.select_hand(index if index >= 0 and player.inventory[index] else -1)
	if player.carried_item:
		world.get_node("BuildManager").build_mode = false
	if player.carried_item and player.carried_item.item_type == player.ITEM_EARTH:
		player.selected_slot = 0
	toggle_pack()


func pack_caption() -> String:
	var held = player.carried_item
	var nature = world.get_node("Nature")
	if not active and nature.clock < nature.caves.hint_until:
		return "Hohler Klang …"
	if held and not active and player.HEALING.has(held.item_type):
		return Bindings.caption(KEY_E) + " · " + ITEMS[held.item_type] + " verwenden"
	if held and held.item_type in player.BUCKETS:
		return Bindings.caption(KEY_E) + " · " + ("Schöpfen" if held.item_type == Item.ItemType.EIMER else ITEMS[held.item_type] + " leeren")
	if held and held.item_type in [player.BATTERY, player.PUMP]:
		return Bindings.caption(KEY_E) + " · %s aufstellen" % ITEMS[held.item_type]
	if held and held.item_type == player.ITEM_SAPLING:
		return "Setzling - Rechtsklick"
	if held:
		return Bindings.caption(KEY_TAB) + "   %s  x%d" % [ITEMS[held.item_type], held.stack_count]
	if quick_target("devices"):
		return Bindings.caption(KEY_E) + " · Gerät einpacken"
	if not active and world.get_node("Nature").caves.nearest_find(player.position + Vector2.UP * 12).x >= 0:
		return Bindings.caption(KEY_E) + " · Fund bergen"
	if not active:
		var crop: int = nature.forage.nearby_kind(player)
		if crop >= 0:
			return Bindings.caption(KEY_E) + " · " + ITEMS[crop] + " sammeln"
		if not world.get_node("Coop").joining:
			var action: String = nature.wildlife.hint()
			if not action.is_empty():
				return action
	return Bindings.caption(KEY_TAB) + "   Inventar   %d/20" % (player.INVENTORY_SIZE - player.inventory.count(null))


func toggle_pack():
	if player.is_dead and not bag.visible:
		return
	bag.visible = not bag.visible
	player.inventory_open = bag.visible
	if not bag.visible:
		clear_details()
	if bag.visible:
		hud.fingers.clear()
		hud.update_movement()
		show_inventory()


func refresh_pack():
	if details.visible:
		if is_instance_valid(vehicle):
			refresh_cargo()
		return
	if crafting.visible:
		refresh_crafting()
		return
	bag_title.text = "Inventar   %d/20   ·   %d Münzen" % [cells.size() - player.inventory.count(null),world.market.coins]
	for i in cells.size():
		var stack = player.inventory[i]
		var cell := cells[i]
		cell.modulate.a = 1.0 if not stack or matches_item(stack.item_type,bag_search.text.strip_edges()) else 0.28
		var signature := Vector3i(stack.item_type if stack else -1,stack.stack_count if stack else 0,int(player.hand == i))
		if cell.get_meta("stack",Vector3i(-2,0,0)) == signature:
			continue
		cell.set_meta("stack",signature)
		cell.text = "\n"+ITEMS[stack.item_type] if stack else ""
		var text_size := 13
		while text_size>9 and cell.get_theme_font("font").get_string_size(cell.text.strip_edges(),HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x>66:
			text_size -= 1
		cell.add_theme_font_size_override("font_size",text_size)
		cell.tooltip_text = "%s × %d · Ziehen zum Umsortieren\nRechtsklick wirft 1 weg · Umschalt + Rechtsklick den Stapel" % [ITEMS[stack.item_type],stack.stack_count] if stack else "Freier Platz"
		cell.queue_redraw()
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
	if not builder.build_mode:
		var house = world.population.doorway()
		if house and not found:
			kind = "markets" if house.shop else "council"
			return house
		var speaker = world.population.nearby()
		if speaker and speaker.global_position.distance_squared_to(player.global_position) < distance:
			found = speaker
			kind = "markets" if speaker.role == speaker.MERCHANT else "locals"
	return found


func enter():
	if active:
		return
	var target = nearby()
	if not target:
		return
	active = true
	player.inside = target
	if not target.is_in_group("devices") and not target.is_in_group("locals"):
		player.hide()
	player.select_hand(player.hand)
	player.velocity = Vector2.ZERO
	player.is_digging = false
	hud.fingers.clear()
	hud.update_movement()
	world.get_node("BuildManager").build_mode = false
	door.hide()
	pickup.hide()
	interior.visible = target.is_in_group("town_houses")
	interior.queue_redraw()
	title.text = target.caption() if interior.visible or target.is_in_group("locals") else (target.NAMES[target.model] if kind == "factories" else TYPES[kind])
	if kind == "coal_power_plants" and target.generator:
		title.text = "Treibstoffgenerator"
	room_search.clear()
	room_search.visible = kind in ["warehouses","factories"]
	room_search.get_parent().visible = room_search.visible
	transfer_all.visible = kind == "warehouses"
	transfer_all.button_pressed = false
	room_search.placeholder_text = "Ware oder Gruppe" if kind == "warehouses" else "Produkt, Zutat oder Gruppe"
	no_results.hide()
	factory_auto.visible = kind == "factories"
	market_tab.visible = kind == "markets"
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL if kind == "council" else Control.SIZE_SHRINK_BEGIN
	grid.columns = 1 if kind in ["museums","markets","council"] else 2
	var scrollable: bool = kind in ["museums","markets","factories","workshops","water_pumps"] or (kind == "settlements" and target.model in [target.HOME,target.BLOCK,target.HALL])
	recipe_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if scrollable else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	town_hint.visible = kind == "settlements" and target.model in [target.HOME,target.BLOCK,target.HALL]
	var max_height := 206 if town_hint.visible else (192 if kind == "workshops" else (212 if kind == "factories" else 252))
	var width := 420 if kind == "museums" else (438 if kind == "markets" else 464)
	recipe_scroll.custom_minimum_size = Vector2(width,clampf(bounds.size.y-(320 if town_hint.visible else (296 if room_search.visible else 256)),125,max_height)) if scrollable else Vector2.ZERO
	if interior.visible:
		recipe_scroll.custom_minimum_size = Vector2(438,clampf(bounds.size.y-358,100,158) if target.shop else 96)
	recipe_scroll.show()
	recipe_scroll.scroll_vertical = 0
	exchange.visible = kind == "warehouses"
	room_pack.visible = not exchange.visible and not target.is_in_group("devices")
	keys.clear()
	upgrade.visible = kind in ["warehouses","factories","wind_turbines"]
	if upgrade.visible:
		keys[KEY_F2] = upgrade
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	match kind:
		"council":
			option(KEY_U,"Spenden",target.negotiate.bind(0))
			option(KEY_I,"Abkommen",target.negotiate.bind(1))
		"settlements":
			target.configure(self)
		"locals":
			if target.role == target.GUEST:
				recipe_scroll.custom_minimum_size = Vector2(394,48)
				option(KEY_U, "Helfen", target.help_guest)
		"markets":
			orders_open = false
			trade_message = ""
			trade_list = VBoxContainer.new()
			grid.add_child(trade_list)
			create_market()
		"museums":
			for point in target.caves.collection:
				find_row(grid,target.caves,point,target)
			update_exhibits(target)
		"warehouses":
			if target.bulk_only:
				title.text = "Schüttgutlager"
				upgrade.hide()
			create_exchange(target)
			option(KEY_F4,"Aufgabe",target.next_task)
		"factories":
			if target.model == target.DRILL:
				target.survey_deposits()
			for i in target.RECIPES[target.model].size():
				var recipe = target.RECIPES[target.model][i]
				var key = MAKE_KEYS[i]
				option(key, str(target.yield_count(recipe)) + " × " + ITEMS[recipe.output] + "\n" + target.recipe_label(recipe), target.select_job.bind(i))
				var row: Button = keys[key]
				row.custom_minimum_size = Vector2(220, 58)
				row.add_theme_font_size_override("font_size", 14)
				row.draw.connect(draw_stock_icon.bind(row, recipe.output))
				option(TAKE_KEYS[i], ITEMS[recipe.output], target.take.bind(i))
			keys[KEY_M] = factory_auto
			option(KEY_F4,"Kette",target.cycle_chain)
			keys[KEY_F4].visible = target.model < target.REFINERY
		"workshops":
			for i in 3:
				option([KEY_U, KEY_I, KEY_O][i], ["2 Bretter · 1 Holz", "2 Ziegel · 2 Erde", "1 Goldbarren · 2 Gold"][i], target.start_production.bind(i))
				option([KEY_J, KEY_N, KEY_M][i], ITEMS[i+3], target.withdraw_product.bind(i+3))
			option(KEY_F6, "Lore bauen", target.start_cart_production)
		"fluid_stations":
			title.text = "Rohrverteiler" if target.kind == target.SPLITTER else target.NAMES[target.kind] + "tank"
			option(KEY_U, "Ventil", target.toggle.bind(0))
			if target.kind == target.SPLITTER:
				option(KEY_I, "Ventil B", target.toggle.bind(1))
				option(KEY_F2, "Rohr A", start_hose.bind(0))
				option(KEY_F3, "Rohr B", start_hose.bind(1))
				option(KEY_F4, "Rohre trennen", target.disconnect_pipes)
			elif target.kind in [0,1]:
				option(KEY_E, "Metalleimer", target.use_bucket.bind(player))
		"water_pumps":
			fluid_buttons.clear()
			for i in target.Station.NAMES.size():
				fluid_buttons.append(button(grid,target.Station.NAMES[i],target.select_fluid.bind(i)))
			option(KEY_U, "Weiter", target.cycle_fluid)
			option(KEY_F2, "Einlass setzen", start_hose.bind(0))
			option(KEY_F3, "Auslass setzen", start_hose.bind(1))
			option(KEY_F4, "Modus", target.switch_mode)
			option(KEY_F10, "Pumpe", target.toggle_pump)
		"coal_power_plants":
			option(KEY_F, ITEMS[target.fuel_item()] + " nachlegen", target.supply_coal)
	if target.is_in_group("devices"):
		option(KEY_E, "Einpacken", pack_device)
	if manager.building_states.has(target):
		option(KEY_R, "Reparieren · 1 Werkzeug" if kind == "wind_turbines" else "Reparieren", manager.repair_nearest_building.bind(target))
	shade.show()
	refresh(target)


func switch_market():
	orders_open = not orders_open
	trade_message = ""
	create_market()
	refresh_market()


func trade(action: String, key: int, day: int):
	if not active or kind != "markets":
		return
	trade_message = world.market.transact(player.inside,day,action,key)
	trade_tick = 0
	refresh_market()


func create_market():
	var market = world.market
	market.sync(world)
	quote_day = market.day
	trade_tick = 0
	market_tab.text = "Zum Markt" if orders_open else "Aufträge"
	recipe_scroll.scroll_vertical = 0
	trade_rows.clear()
	for child in trade_list.get_children():
		trade_list.remove_child(child)
		child.queue_free()
	var entries: Array = range(market.orders.size()) if orders_open else market.assortment(player.inside)
	if interior.visible and not orders_open:
		var region = market.region(player.inside)
		var goods: Array = region.goods + region.wanted
		for id in goods:
			entries.erase(id)
		entries = goods + entries
	for key in entries:
		var id: int = market.orders[key].id if orders_open else key
		var line := HBoxContainer.new()
		trade_list.add_child(line)
		var info := Label.new()
		info.custom_minimum_size = Vector2(266 if orders_open else 180,50)
		info.add_theme_font_size_override("font_size",14)
		info.draw.connect(draw_stock_icon.bind(info,id))
		line.add_child(info)
		var entry := {id=id,key=key,info=info}
		if orders_open:
			entry.deliver = button(line,"",trade.bind("order",key,quote_day))
			entry.deliver.custom_minimum_size.x = 142
			entry.deliver.add_theme_font_size_override("font_size",14)
		else:
			var offer = market.quote(player.inside,id)
			entry.buy = button(line,"Kaufen\n%d" % offer.buy,trade.bind("buy",id,quote_day))
			entry.sell = button(line,"Verkaufen\n%d" % offer.sell,trade.bind("sell",id,quote_day))
			for b in [entry.buy,entry.sell]:
				b.custom_minimum_size.x = 115
				b.add_theme_font_size_override("font_size",14)
			entry.sell.add_theme_color_override("font_color",hud.MINT)
			if interior.visible:
				var local = market.region(player.inside)
				if id in local.goods:
					entry.tag = "Angebot"
					entry.buy.add_theme_color_override("font_color",hud.GOLD)
				elif id in local.wanted:
					entry.tag = "Gesucht"
					entry.sell.add_theme_color_override("font_color",hud.GOLD)
				var route = market.best_route(player.inside,id,offer.buy)
				if not route.is_empty():
					entry.route = "%s %s  +%d" % [route.direction,route.town,route.profit]
		trade_rows.append(entry)


func refresh_market():
	var market = world.market
	market.sync(world)
	if quote_day != market.day:
		trade_message = "Neuer Markttag · Preise und Aufträge aktualisiert"
		create_market()
	var nature = world.get_node("Nature")
	var now: float = nature.clock
	var note := "Bestand aus Inventar und Lager · Kauf ins Inventar"
	if interior.visible:
		var rank: int = world.population.relations[player.inside.zone]
		var hall = player.inside
		note = "%s · %s · Trend noch %d T." % [hall.TYPES[hall.style],hall.RANKS[rank],market.PERIOD-market.day%market.PERIOD]
	if orders_open:
		note = "Bis 00:00 · 25 % auf den höheren Orts- oder Tagespreis"
	status.text = "●  %d Münzen     ·     Tag %d     ·     %02d:%02d\n%s" % [market.coins,market.day+1,int(nature.hour),int(nature.hour*60)%60,note if trade_message.is_empty() else trade_message]
	if now < trade_tick:
		return
	trade_tick = now+0.25
	var supply := preload("res://gameplay/materials.gd").new(player,player.global_position)
	for row in trade_rows:
		var count := supply.count(row.id)
		if orders_open:
			var job = market.orders[row.key]
			var done: bool = (market.completed & (1<<row.key)) != 0
			row.info.text = "        %s\n        %s   %d / %d" % [market.CLIENTS[row.key],ITEMS[row.id],count,job.amount]
			row.deliver.text = "Geliefert" if done else "Liefern · +%d" % market.reward(player.inside,job)
			row.deliver.disabled = done or count < job.amount
		else:
			var price = market.quote(player.inside,row.id)
			var change := roundi(100.0*price.sell/market.BASE[row.id])-100
			row.info.text = "        %s\n        × %d    %+d %%" % [ITEMS[row.id],count,change]
			row.info.tooltip_text = "Bestand und Abweichung vom Grundpreis"
			if row.has("tag") or row.has("route"):
				var tip: String = row.get("route",row.get("tag",""))
				row.info.text = "        %s × %d\n        %s" % [ITEMS[row.id],count,tip]
				row.info.tooltip_text = "%s · %+d %% zum Grundpreis" % [row.get("tag","Handelsware"),change]
				if row.has("route"):
					row.info.tooltip_text += "\nGewinn pro Stück bei Weiterverkauf heute"
			row.buy.text = "Kaufen\n%d" % price.buy
			row.sell.text = "Verkaufen\n%d" % price.sell
			row.buy.disabled = market.coins < price.buy or player.slot_for(row.id) < 0
			row.buy.tooltip_text = "Zu wenig Münzen" if market.coins < price.buy else ("Inventar voll" if row.buy.disabled else "Ein Stück kaufen")
			if interior.visible and row.id in player.inside.exports:
				row.buy.tooltip_text += "\nLokales Produkt · %d %% Rabatt" % (10*world.population.relations[player.inside.zone])
			row.sell.disabled = count <= 0
			row.sell.tooltip_text = "Kein Bestand" if count <= 0 else "Ein Stück aus Inventar oder Lager verkaufen"
		row.info.add_theme_color_override("font_color",hud.INK if count else hud.MUTED)


func pack_device(device = player.inside):
	if not is_instance_valid(device) or device.is_queued_for_deletion() or not device.is_in_group("devices"):
		return
	var type = player.BATTERY if device.is_in_group("batteries") else player.PUMP
	if player.slot_for(type) < 0:
		world.get_node("TerrainBuilder").show_status("Inventar voll")
		return
	var item = world.spawn_item(type, player.global_position)
	if type == player.BATTERY:
		item.charge = device.power_manager.get_storage_state(device).energy
	if not player.store_item(item, true):
		world.recycle_item(item)
		return
	if active:
		leave()
	device.queue_free()
	world.get_node("TerrainBuilder").show_status("%s · %s zum Aufstellen" % [ITEMS[type],Bindings.caption(KEY_E)])
	var cables = world.get_node("CableManager")
	if cables.selected_connection == device:
		cables.selected_connection = null
	cables.remove_invalid_cables()
	cables.update_networks()


func transfer_goods(depot, id: int, withdraw: bool):
	var all_stacks := transfer_all.button_pressed or Input.is_key_pressed(KEY_SHIFT)
	if withdraw:
		depot.withdraw_item(id,all_stacks)
	elif all_stacks:
		depot.deposit_bulk(id)
	else:
		depot.deposit_type(id)
	refresh(depot)

func create_exchange(depot):
	for child in exchange.get_children():
		exchange.remove_child(child)
		child.queue_free()
	deposits.clear()
	empty_labels.clear()
	for side in 2:
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = 202
		exchange.add_child(column)
		var heading := Label.new()
		heading.text = "Inventar  →" if side == 0 else "← Hier / Gesamt"
		heading.add_theme_color_override("font_color", hud.GOLD)
		column.add_child(heading)
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size.y = clampf(bounds.size.y - 380, 90, 160)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		column.add_child(scroll)
		var rows := VBoxContainer.new()
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(rows)
		var empty := Label.new()
		empty.text = "Leer"
		empty.add_theme_color_override("font_color", hud.MUTED)
		rows.add_child(empty)
		empty_labels.append(empty)
		for i in ITEMS.size():
			var row := button(rows, "", transfer_goods.bind(depot,i,side == 1))
			row.tooltip_text = "Einlagern · Umschalt + Klick für alle Stapel"
			row.custom_minimum_size.y = 36
			row.add_theme_font_size_override("font_size", 14)
			row.draw.connect(draw_stock_icon.bind(row, i))
			if side == 0:
				deposits.append(row)
			else:
				keys[STOCK_KEYS[i] if i < STOCK_KEYS.size() else -i] = row
	if depot.bulk_only:
		option(KEY_F, "Schüttgut einlagern", depot.deposit_bulk)
	else:
		option(KEY_F, "Einlagern", deposit_first.bind(depot))


func draw_stock_icon(row: Control, id: int):
	row.draw_set_transform(Vector2(15, row.size.y / 2), 0, Vector2(1.4,1.4))
	Item.draw_icon(row, id)
	row.draw_set_transform(Vector2.ZERO)


func deposit_first(depot):
	if player.carried_item:
		depot.deposit_item()
	else:
		for stack in player.inventory:
			if stack:
				depot.deposit_type(stack.item_type)
				return


func option(key: int, text: String, action: Callable):
	keys[key] = button(grid, Bindings.caption(key) + " · " + text, action)

func ingredient_line(label: String, have: int, need: int) -> String:
	var result := "OK" if have >= need else "fehlt %d" % (need-have)
	return "%s %d/%d · %s" % [label,have,need,result]

func ingredient_lines(inputs: Dictionary, supply) -> String:
	var lines := PackedStringArray()
	for id in inputs:
		lines.append(ingredient_line(ITEMS[id],supply.count(id),inputs[id]))
	return "\n".join(lines)


func open_expansion():
	var b = player.inside
	if not is_instance_valid(b) or not upgrade.visible:
		return
	preview_level = b.level
	card.hide()
	expansion_panel.show()
	refresh_expansion(b)

func close_expansion():
	expansion_panel.hide()
	card.show()

func apply_expansion():
	var b = player.inside
	if not expansion_panel.visible or not is_instance_valid(b) or b.is_queued_for_deletion() or b.level != preview_level:
		return
	Expansion.upgrade(b)
	if b.level > preview_level:
		close_expansion()
		refresh(b)
		hud.notification.text = "%s · Stufe %d erreicht" % [title.text,b.level]
		hud.notification_time = 3.0

func refresh_expansion(b):
	expansion_update = Time.get_ticks_msec() + 200
	var tier: int = b.level
	if tier != preview_level:
		close_expansion()
		return
	var next := mini(tier+1,3)
	var maximum := tier == 3
	expansion_title.text = "%s   ·   Stufe %d" % [title.text,tier] + ("   ·   Maximum" if maximum else " → %d" % next)
	var lines := PackedStringArray()
	if kind == "wind_turbines":
		if not maximum:
			lines.append("Ausbau zum Modell „%s“" % b.NAMES[next-1])
		lines.append("Spitzenleistung    %d E" % b.peak(tier) + ("" if maximum else " → %d E" % b.peak(next)))
		lines.append("Bei %d %% Wind    %d E" % [100*b.wind_strength,b.current_power] + ("" if maximum else " → %d E" % (b.wind_strength*b.peak(next))))
		if not maximum:
			var need: int = Expansion.required(b)
			lines.append("Forschung %d · %s · %s" % [need,world.research.NAMES[need-1],"erforscht" if world.research.level >= need else "noch gesperrt"])
	elif kind == "warehouses":
		lines.append("Lagerplätze    %d" % b.CAPACITY + ("" if maximum else " → %d" % b.CAPACITIES[next-1]))
		lines.append("Belegt    %d     ·     Frei    %d" % [b.get_total_stock(),b.CAPACITY-b.get_total_stock()])
	else:
		var tech = world.research
		lines.append("Grundtempo    %d %%" % (100*b.speed(tier)) + ("" if maximum else " → %d %%" % (100*b.speed(next))))
		lines.append("Mit Strom pro Auftrag   ·   Leistungsbedarf bleibt gleich")
		var boost: float = b.powered_speed()
		for i in b.RECIPES[b.model].size():
			var recipe = b.RECIPES[b.model][i]
			var required: int = b.recipe_level(b.model,i)
			var text: String = ITEMS[recipe.output] + "    "
			if required > tech.level:
				text += "ab Forschung %d · %s" % [required,tech.NAMES[required-1]]
			else:
				text += "%.2f" % (b.job_duration(i,tier)/boost)
				if not maximum:
					text += " → %.2f" % (b.job_duration(i,next)/boost)
				text = text.replace(".",",") + " s   ·   %d E" % recipe.demand
			lines.append(text)
		lines.append("Forschung %d   ·   %s" % [tech.level, "Automatik ab Stufe 4" if tech.level < 4 else ("Automatik aktivierbar" if tech.level < 7 else "Automatik und +50 % mit Strom")])
		if b.production_active and not maximum:
			lines.append("Das neue Tempo gilt ab dem nächsten Auftrag.")
	effects.text = "\n".join(lines)
	effects.get_parent().custom_minimum_size.y = minf(effects.get_minimum_size().y, maxf(110,get_viewport().get_visible_rect().size.y-245))
	confirm_upgrade.visible = not maximum
	price.visible = not maximum
	if maximum:
		return
	var supply = preload("res://gameplay/materials.gd").new(player,b.global_position)
	var cost: Dictionary = Expansion.cost(b)
	var amounts := PackedStringArray()
	for id in cost:
		amounts.append("%s %d/%d" % [ITEMS[id],supply.count(id),cost[id]])
	confirm_upgrade.disabled = not supply.enough(cost) or world.research.level < Expansion.required(b)
	price.text = "Freier Ausbau" if supply.unlimited else "Vorrat / Kosten     " + "   ·   ".join(amounts)
	price.add_theme_color_override("font_color",Color("#ffac86") if confirm_upgrade.disabled else hud.MINT)

func leave():
	close_expansion()
	if hose >= 0:
		stop_hose()
	active = false
	player.inside = null
	player.recover_position()
	player.show()
	player.select_hand(player.hand)
	hose = -1
	preview.hide()
	shade.hide()
	layout(bounds)


func find_handle(point: Vector2) -> Array:
	if active or player.is_dead or player.inventory_open or builder.build_mode or get_tree().paused:
		return []
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered and Rect2(Vector2.ZERO,hovered.size).has_point(hovered.get_global_transform_with_canvas().affine_inverse() * point):
		return []
	var best := 16.0
	var result := []
	for pump in get_tree().get_nodes_in_group("water_pumps"):
		if pump.is_queued_for_deletion() or not pump.is_visible_in_tree():
			continue
		var transform = pump.terrain.get_global_transform_with_canvas()
		for i in 2:
			var end: Vector2 = transform * Vector2(pump.intake_position if i == 0 else pump.outlet_position)
			var distance := point.distance_to(end)
			if distance < best:
				best = distance
				result = [pump,i,end]
	return result

func draw_handle():
	if drag_end >= 0:
		return
	var hit := find_handle(handle.get_local_mouse_position())
	if hit.is_empty():
		return
	var color: Color = hud.MINT if hit[1] == 0 else hud.GOLD
	handle.draw_circle(hit[2],18,Color("#081924aa"))
	handle.draw_circle(hit[2],18,color,false,3,true)
	handle.draw_string(ThemeDB.fallback_font,hit[2]+Vector2(-28,-24),"Einlass" if hit[1] == 0 else "Auslass",HORIZONTAL_ALIGNMENT_CENTER,64,15,color)

func end_drag():
	if is_instance_valid(drag_pump):
		drag_pump.dragged_end = -1
		drag_pump.queue_redraw()
	drag_end = -1
	drag_pump = null
	preview.hide()
	cancel.show()

func _input(event):
	if drag_end >= 0:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if is_instance_valid(drag_pump):
				var point: Vector2 = drag_pump.get_canvas_transform().affine_inverse() * event.position
				drag_pump.set_hose_endpoint(drag_end == 0,drag_pump.terrain_pixel_at(point))
			end_drag()
		elif (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.keycode == KEY_ESCAPE):
			end_drag()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := find_handle(event.position)
		if not hit.is_empty():
			drag_pump = hit[0]
			drag_end = hit[1]
			drag_pump.dragged_end = drag_end
			cancel.hide()
			preview.show()
			preview.queue_redraw()
			get_viewport().set_input_as_handled()
			return
	var focus := get_viewport().gui_get_focus_owner()
	if focus == room_search or focus == bag_search or (focus is LineEdit and details.is_ancestor_of(focus)):
		if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
			focus.release_focus()
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key = Bindings.logical(event)
	if expansion_panel.visible:
		if key in [KEY_ESCAPE,KEY_F2]:
			close_expansion()
		elif key in [KEY_ENTER,KEY_KP_ENTER] and confirm_upgrade.visible and not confirm_upgrade.disabled:
			apply_expansion()
		get_viewport().set_input_as_handled()
		return
	var plant = quick_target("coal_power_plants") if key == KEY_F else null
	if plant and not (event.shift_pressed and nearby_vehicle()):
		var fuel: String = ITEMS[plant.fuel_item()]
		var message := "Vorrat voll" if plant.stored_coal >= plant.CAPACITY else "Kein %s im Inventar" % fuel
		if plant.supply_coal():
			message = "%s nachgelegt" % fuel
		world.get_node("TerrainBuilder").show_status(message)
	elif key == KEY_F and not bag.visible and nearby_vehicle():
		open_cargo()
	elif bag.visible and details.visible and is_instance_valid(vehicle):
		if key in [KEY_ESCAPE,KEY_F,KEY_TAB]:
			toggle_pack()
	elif key == KEY_G and not active:
		if bag.visible and crafting.visible:
			toggle_pack()
		else:
			show_crafting()
	elif key == KEY_TAB and hose < 0:
		if bag.visible and crafting.visible:
			show_inventory()
		else:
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
	elif hose < 0 and keys.has(key) and keys[key].visible and not keys[key].disabled:
		keys[key].pressed.emit()
		if active and hose < 0:
			refresh(player.inside)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta):
	handle.queue_redraw()
	if drag_end >= 0:
		if not is_instance_valid(drag_pump) or player.is_dead or not get_window().has_focus():
			end_drag()
		else:
			drag_pump.queue_redraw()
			preview.queue_redraw()
			return
	var cart = nearby_vehicle()
	var plant = quick_target("coal_power_plants")
	freight.visible = cart != null and not bag.visible
	if freight.visible:
		freight.text = ("Umschalt+" if plant else "") + "%s · Fracht %d/%d" % [Bindings.caption(KEY_F),cart.get_total_cargo(),cart.CAPACITY]
		freight.reset_size()
		freight.position = cart.get_global_transform_with_canvas().origin - Vector2(freight.size.x/2,112)
		freight.position = freight.position.clamp(bounds.position,bounds.end-freight.size)
	if bag.visible:
		if player.is_dead or (vehicle != null and (not is_instance_valid(vehicle) or vehicle != cart)):
			toggle_pack()
		else:
			refresh_pack()
	if not active:
		var target = nearby()
		door.visible = target != null
		if target and target.is_in_group("town_houses"):
			door.text = Bindings.caption(KEY_W)+(" · Markthalle betreten" if target.shop else " · Rathaus betreten")
		elif target and target.is_in_group("locals"):
			door.text = Bindings.caption(KEY_W)+" · "+target.caption()
		elif target:
			door.text = Bindings.caption(KEY_W) + " · " + (target.NAMES[target.model] if kind in ["factories","settlements"] else ("Treibstoffgenerator" if kind == "coal_power_plants" and target.generator else TYPES[kind])) + (" bedienen" if target.is_in_group("devices") else " betreten")
		if plant:
			door.text = "%s · %s\n%s · %s nachlegen" % [Bindings.caption(KEY_W),"Kraftwerk" if target == plant and not plant.generator else ("Generator" if target == plant else "Bedienen"),Bindings.caption(KEY_F),ITEMS[plant.fuel_item()]]
		return
	var b = player.inside
	if not is_instance_valid(b) or b.is_queued_for_deletion() or player.is_dead:
		leave()
	elif hose >= 0:
		preview.queue_redraw()
	else:
		refresh(b)


func refresh(b):
	activity.visible = not expansion_panel.visible and kind in ["warehouses", "factories", "workshops"]
	if activity.visible and kind != "warehouses":
		activity.value = b.get_progress() if b.production_active else 0.0
	if expansion_panel.visible:
		if Time.get_ticks_msec() >= expansion_update:
			refresh_expansion(b)
		return
	if upgrade.visible:
		if kind == "wind_turbines":
			title.text = b.NAMES[b.level-1]
		upgrade.text = "F2 · Stufe %d · %s" % [b.level,"Details" if b.level == 3 else "Ausbau"]
		upgrade.tooltip_text = "Kapazität und Kosten" if kind == "warehouses" else "Tempo, Strom und Forschung"
		if kind == "wind_turbines":
			upgrade.tooltip_text = "Leistung, Forschung und Kosten"
	room_pack.text = pack_caption()
	var held = player.carried_item
	if is_instance_valid(held):
		held.hide()
	if b.is_in_group("devices"):
		keys[KEY_E].disabled = player.slot_for(player.BATTERY if kind == "batteries" else player.PUMP) < 0
		keys[KEY_E].text = "Inventar voll" if keys[KEY_E].disabled else Bindings.caption(KEY_E) + " · Einpacken"
	match kind:
		"council":
			b.council(self)
		"settlements":
			b.panel(self)
		"locals":
			status.text = b.dialogue()
			if b.role == b.GUEST:
				var task = b.TASKS[b.code%b.TASKS.size()]
				var count := preload("res://gameplay/materials.gd").new(player,b.position).count(task[2])
				keys[KEY_U].disabled = b.helped or count < task[3]
				keys[KEY_U].text = "Erledigt · +%d Münzen" % task[4] if b.helped else "%s · %s %d/%d liefern · +%d Münzen" % [Bindings.caption(KEY_U),ITEMS[task[2]],count,task[3],task[4]]
		"markets":
			refresh_market()
		"museums":
			status.text = "Vitrinen %d/3 · Fund anklicken → Ende → Forschungszweige" % b.featured.size()
			if b.caves.collection.is_empty():
				status.text = "Mit leerer Hand und %s bergen. Tipp unter Tab → Funde." % Bindings.caption(KEY_E)
			status.text += "\n"+b.caves.clue(b.position)
		"warehouses":
			var count = b.get_total_stock()
			activity.value = float(count) / b.CAPACITY
			var supply = preload("res://gameplay/materials.gd").new(player,b.global_position,false)
			var total := 0
			var capacity := 0
			for depot in supply.depots:
				total += depot.get_total_stock()
				capacity += depot.CAPACITY
			keys[KEY_F4].text = "F4 · " + b.worker.JOBS[b.assignment]
			status.text = "Hier %d/%d · Alle Lager %d/%d · %s\n%s" % [count,b.CAPACITY,total,capacity,b.worker.action,"Erde · Sand · Stein" if b.bulk_only else ("Maximalstufe" if b.level == 3 else "Ausbau auf %d Plätze" % b.CAPACITIES[b.level])]
			var query := room_search.text.strip_edges()
			var amounts := {}
			for stack in player.inventory:
				if stack and b.accepts(stack.item_type):
					amounts[stack.item_type] = amounts.get(stack.item_type,0) + stack.stack_count
			for label in empty_labels:
				label.text = "Leer" if query.is_empty() else "Keine Treffer"
				label.show()
			keys[KEY_F].disabled = amounts.is_empty() or count >= b.CAPACITY or not query.is_empty()
			for i in ITEMS.size():
				var amount: int = amounts.get(i,0)
				var row = deposits[i]
				var stock = keys[STOCK_KEYS[i] if i < STOCK_KEYS.size() else -i]
				if not b.accepts(i) or not matches_item(i,query):
					row.hide()
					stock.hide()
					continue
				row.visible = amount > 0
				if row.visible:
					empty_labels[0].hide()
				row.text = "    %s  × %d" % [ITEMS[i], amount]
				row.disabled = count >= b.CAPACITY
				var available = supply.count(i)
				stock.visible = available > 0
				if stock.visible:
					empty_labels[1].hide()
				else:
					continue
				stock.text = "    %s  %d / %d" % [ITEMS[i], b.get_stock(i), available]
				stock.tooltip_text = (Bindings.caption(STOCK_KEYS[i]) + " · " if i < STOCK_KEYS.size() else "") + "Entnehmen · Umschalt + Klick für alle Stapel"
				if supply.unlimited:
					stock.text = "    %s  ∞" % ITEMS[i]
				stock.disabled = (b.get_stock(i) == 0 and not supply.unlimited) or player.slot_for(i) < 0
		"hydro":
			status.text = "%d / %d E · Wasser am Rad rechts erforderlich" % [b.current_power, 120 if builder.world.research.level >= 6 else 80]
		"factories":
			keys[KEY_F4].disabled = builder.world.research.level < 4
			keys[KEY_M].disabled = keys[KEY_F4].disabled
			keys[KEY_F4].disabled = keys[KEY_F4].disabled or b.model >= b.REFINERY
			keys[KEY_F4].text = "F4 · Kette: " + b.CHAINS[b.chain]
			keys[KEY_M].text = Bindings.caption(KEY_M) + " · Auto: " + ("Aus" if b.auto_job < 0 else ITEMS[b.RECIPES[b.model][b.auto_job].output])
			if b.model == b.DRILL:
				keys[KEY_M].text = "M · Automatik stoppen"
				keys[KEY_M].disabled = b.auto_job < 0
			if builder.world.research.level < 4:
				keys[KEY_M].text = "Auto · Stufe 4"
				keys[KEY_F4].text = "Kette · Stufe 4"
			status.text = b.status_text
			if b.production_active:
				var product = ITEMS[b.RECIPES[b.model][b.job].output]
				status.text = "%s · %d %% · %d E · %s" % [product, 100 * b.get_progress(), b.get_power_demand(), "In Arbeit" if b.production_powered else ("Strom fehlt" if b.model == b.DRILL else "Handbetrieb")]
			elif b.model == b.LAB:
				status.text = "Ende · Forschungszweige\n" + world.research.summary()
			elif b.model == b.DRILL:
				status.text += "\n90 E · Rohstoff für den Dauerbetrieb wählen"
			elif b.model == b.REFINERY:
				status.text += "\nÖl im Umkreis von 200 px · %d (offene Tanks)" % b.oil_available()
			elif b.model in [b.STABLE,b.COOP]:
				status.text += "\nGetreide füttern · 40 s Erholung je Tier"
			elif b.model == b.APIARY:
				status.text += "\nBienen sammeln von Frühling bis Herbst"
			elif b.model == b.WEAVERY:
				status.text += "\nWinterkleidung im Inventar · +20 % Tempo im Winter"
			elif b.model == b.GREENHOUSE:
				status.text += "\nGanzjähriger Anbau · ein Teil der Ernte als Saatgut"
			elif b.model == b.SMITHY:
				status.text += "\nWerkzeug = Hammer   ·   Zahnräder ab Stufe 3"
			status.text = "Tempo %d %% · " % (100*b.speed(b.level)) + status.text
			var query := room_search.text.strip_edges()
			var found := false
			var manual: bool = b.auto_job < 0 and b.chain == 0 and b.staff_job < 0
			var materials = preload("res://gameplay/materials.gd").new(player,b.global_position,manual).with_carts(b.global_position)
			for i in b.RECIPES[b.model].size():
				var recipe = b.RECIPES[b.model][i]
				var show_row: bool = matches_item(recipe.output,query) or recipe.label.containsn(query)
				for ingredient in recipe.inputs:
					if matches_item(ingredient,query):
						show_row = true
						break
				keys[MAKE_KEYS[i]].visible = show_row
				keys[TAKE_KEYS[i]].visible = show_row
				if not show_row:
					continue
				found = true
				keys[MAKE_KEYS[i]].tooltip_text = "%s · %.1f s · %d E" % [b.recipe_label(recipe),recipe.seconds,recipe.demand]
				var required: int = b.recipe_level(b.model,i)
				var locked: bool = world.research.level < required
				keys[MAKE_KEYS[i]].disabled = b.production_active or b.auto_job >= 0 or b.chain > 0 or locked
				if b.model == b.DRILL:
					var available: int = b.survey.get(recipe.mineral,0)
					keys[MAKE_KEYS[i]].text = "%s · %s\n%d förderbar" % [Bindings.caption(MAKE_KEYS[i]),ITEMS[recipe.output],available]
					if available == 0:
						keys[MAKE_KEYS[i]].disabled = true
				elif not locked:
					var details: String = b.recipe_label(recipe)
					if not materials.unlimited:
						if recipe.has("oil"):
							details = ingredient_line("Tanköl",b.oil_available(),b.oil_cost(recipe))
						elif not recipe.inputs.is_empty():
							details = ingredient_lines(recipe.inputs,materials)
							if not manual:
								details = "Lager + Loren\n" + details
					keys[MAKE_KEYS[i]].text = "%s · %d × %s\n%s" % [Bindings.caption(MAKE_KEYS[i]),b.yield_count(recipe),ITEMS[recipe.output],details]
				if locked:
					keys[MAKE_KEYS[i]].text = "%s · %s\nForschung Stufe %d" % [Bindings.caption(MAKE_KEYS[i]),ITEMS[recipe.output],required]
				var key = TAKE_KEYS[i]
				keys[key].text = "%s · %s nehmen (%d)" % [Bindings.caption(key), ITEMS[recipe.output], b.stock[i]]
				keys[key].disabled = b.stock[i] == 0 or player.slot_for(recipe.output) < 0
			no_results.visible = not found
			recipe_scroll.visible = found
		"workshops":
			status.text = b.status_text + " · Ohne Strom im Gebäude bleiben.\nLore benötigt 4 Bretter und 2 Stein"
			if b.production_active:
				status.text = "%s · %d %% · %d E · %s" % [["Bretter","Ziegel","Goldbarren","Lore"][b.production_type],100 * b.get_progress(),b.get_power_demand(),"Strombetrieb" if b.production_powered else "Handbetrieb · bleiben"]
			var materials = preload("res://gameplay/materials.gd").new(player,b.global_position).with_carts(b.global_position)
			for i in b.INPUTS.size():
				var key = [KEY_U, KEY_I, KEY_O, KEY_F6][i]
				keys[key].disabled = b.production_active
				if not materials.unlimited:
					var product := "Lore" if i == b.Product.LORE else "%d × %s" % [b.AMOUNTS[i],ITEMS[b.OUTPUTS[i]]]
					keys[key].text = "%s · %s\n%s" % [Bindings.caption(key),product,ingredient_lines(b.INPUTS[i],materials)]
			for i in 3:
				var stock = [b.stored_planks, b.stored_bricks, b.stored_bars][i]
				var key = [KEY_J, KEY_N, KEY_M][i]
				keys[key].text = "%s · %s nehmen (%d)" % [Bindings.caption(key), ITEMS[i+3], stock]
				keys[key].disabled = player.slot_for(i + 3) < 0 or stock == 0
		"fluid_stations":
			keys[KEY_U].text = Bindings.caption(KEY_U) + " · Ventil A " + ("schließen" if b.valves & 1 else "öffnen")
			if b.kind == b.SPLITTER:
				keys[KEY_I].text = Bindings.caption(KEY_I) + " · Ventil B " + ("schließen" if b.valves & 2 else "öffnen")
				status.text = "A: %s   ·   B: %s   ·   max. 400 px" % ["frei" if b.branch_a == b.NONE else "verbunden", "frei" if b.branch_b == b.NONE else "verbunden"]
			else:
				if keys.has(KEY_E):
					var change: int = b.bucket_delta(player)
					keys[KEY_E].disabled = change == 0
					keys[KEY_E].text = Bindings.caption(KEY_E) + " · " + ("Eimer füllen" if change < 0 else ("Eimer leeren" if change > 0 else "Metalleimer"))
				status.text = "%s   ·   %d / %d px   ·   %d %%   ·   %s" % [b.NAMES[b.kind],b.amount,b.CAPACITY,100.0*b.amount/b.CAPACITY,"Offen" if b.valves & 1 else "Geschlossen"]
		"water_pumps":
			title.text = "Pumpe · Aktiv: " + b.Station.NAMES[b.fluid]
			for i in fluid_buttons.size():
				var btn := fluid_buttons[i]
				btn.text = ("● " if i == b.fluid else "") + b.Station.NAMES[i]
				btn.add_theme_color_override("font_color",b.Station.COLORS[i] if i == b.fluid else Color.WHITE)
			keys[KEY_F4].text = "F4 · " + ("Umpumpen" if b.irrigating else "Bewässern")
			keys[KEY_F10].text = "F10 · Ausschalten" if b.enabled else "F10 · Einschalten"
			status.text = "%s · %s · %d E" % ["Bewässerung" if b.irrigating else "Transport", b.message_text if b.message_timer > 0 else b.status_text, b.requested_power]
			status.text += "\nRohrenden draußen mit linker Maustaste ziehen."
		"coal_power_plants":
			status.text = "%d E   ·   %s %d / %d   ·   %d s Restzeit" % [b.current_power, ITEMS[b.fuel_item()], b.stored_coal, b.CAPACITY, b.burn_remaining]
			keys[KEY_F].text = Bindings.caption(KEY_F) + " · Nachlegen (%d)" % player.count_items(b.fuel_item())
			keys[KEY_F].disabled = b.stored_coal >= b.CAPACITY or (player.count_items(b.fuel_item()) == 0 and world.rules.mode != world.rules.SANDBOX)
		"batteries":
			var state = b.power_manager.get_storage_state(b)
			status.text = "%d / %d E   ·   Laden +%d   ·   Entladen −%d E/s" % [state.energy, state.capacity, state.charge_power, state.discharge_power]
			if world.research.has("cells"):
				status.text += "\nZelltechnik · maximal 120 E/s"
		"wind_turbines":
			status.text = "Wind %d %%   ·   Leistung %d / %d E" % [100 * b.wind_strength, b.current_power, b.peak(b.level)]
			var connected: bool = world.get_node("CableManager").cables.any(func(c): return c.a == b or c.b == b)
			status.text += "\n" + ("Kabel angeschlossen" if connected else "Mit einem Kabel an die Werkstatt anschließen.")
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
	var pump = drag_pump if drag_end >= 0 else player.inside
	if (hose < 0 and drag_end < 0) or not is_instance_valid(pump):
		return
	var inlet := (drag_end if drag_end >= 0 else hose) == 0
	var port: Vector2 = pump.get_global_transform_with_canvas() * (pump.INTAKE_PORT if inlet else pump.OUTLET_PORT)
	var point := preview.get_local_mouse_position()
	var target = pump.terrain_pixel_at(pump.get_global_mouse_position())
	var error = pump.endpoint_error(target, inlet)
	var color: Color = hud.MINT if error.is_empty() else hud.CORAL
	preview.draw_arc(port, pump.MAX_HOSE_LENGTH * camera.zoom.x, 0, TAU, 96, Color("#85d9ff99"), 2, true)
	if pump.is_in_group("water_pumps") and not inlet and pump.irrigating:
		preview.draw_circle(point, pump.SPRAY_RADIUS * camera.zoom.x, Color(color, 0.12))
		preview.draw_arc(point, pump.SPRAY_RADIUS * camera.zoom.x, 0, TAU, 64, color, 2)
	preview.draw_dashed_line(port, point, color, 3, 7)
	preview.draw_circle(point, 11, color, false, 2, true)
	var label := ("Rohr A" if inlet else "Rohr B") if pump.is_in_group("fluid_stations") else ("Einlass" if inlet else "Auslass")
	var station = preload("res://buildings/fluid_station.gd").at(get_tree(),target,true)
	var destination := "Zum Setzen loslassen" if drag_end >= 0 else "Ziel anklicken"
	if station:
		destination = "Verteiler" if station.kind == station.SPLITTER else station.NAMES[station.kind] + "tank"
	hint.text = label + " · " + (destination if error.is_empty() else error)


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

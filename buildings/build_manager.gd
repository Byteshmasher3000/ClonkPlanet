extends Node2D

enum BuildingType {
	LAGERHAUS,
	WERKSTATT,
	KOHLEKRAFTWERK,
	BATTERIE,
	WASSERPUMPE
}

const BUILD_REACH = 100.0
const MAX_GROUND_DIFFERENCE = 8

# Baukosten Kohlekraftwerk (vorlaeufige Spielbalance).
const COAL_STONE_COST = 6
const COAL_BRICK_COST = 6
const COAL_BAR_COST = 2

# Baukosten der Batterie.
const BATTERY_STONE_COST = 3
const BATTERY_BRICK_COST = 2
const BATTERY_BAR_COST = 1

# Baukosten der Wasserpumpe.
const PUMP_STONE_COST = 2
const PUMP_PLANK_COST = 2
const PUMP_BAR_COST = 1

var selected_building := BuildingType.LAGERHAUS

var build_mode := false
var can_build := false

var preview_position := Vector2.ZERO
var preview_x := 0

var status_text := ""

var source_warehouse: Node2D = null

@onready var world = get_parent()
@onready var player = world.get_node("Player")
@onready var terrain = world.get_node("Terrain")


func _ready():

	z_index = 10

	queue_redraw()


func _input(event):
	if event is InputEventMouseButton and get_viewport().gui_get_hovered_control() != null:
		return

	if event is InputEventKey:
		if event.pressed and not event.echo:

			if event.physical_keycode == KEY_B:
				toggle_build_mode()

			elif event.physical_keycode == KEY_ESCAPE:
				build_mode = false

	if not build_mode:
		return

	if player.is_dead or player.selected_slot != 3:
		build_mode = false
		return

	if event is InputEventMouseButton:
		if event.pressed:

			match event.button_index:

				MOUSE_BUTTON_WHEEL_UP:

					cycle_building(1)
					update_preview()

				MOUSE_BUTTON_WHEEL_DOWN:

					cycle_building(-1)
					update_preview()

				MOUSE_BUTTON_LEFT:

					update_preview()

					if can_build:
						place_building()


func _process(_delta):

	if player.is_dead:
		build_mode = false

	if player.selected_slot != 3:
		build_mode = false

	if build_mode:
		update_preview()

	queue_redraw()


func toggle_build_mode():

	if player.is_dead:
		return

	if build_mode:
		build_mode = false
		return

	if is_instance_valid(player.carried_item):
		return

	player.selected_slot = 3
	build_mode = true


# Mausrad in beide Richtungen durch die Gebaeudetypen schalten.
func cycle_building(direction: int):

	match selected_building:

		BuildingType.LAGERHAUS:
			selected_building = BuildingType.WERKSTATT if direction > 0 else BuildingType.WASSERPUMPE

		BuildingType.WERKSTATT:
			selected_building = BuildingType.KOHLEKRAFTWERK if direction > 0 else BuildingType.LAGERHAUS

		BuildingType.KOHLEKRAFTWERK:
			selected_building = BuildingType.BATTERIE if direction > 0 else BuildingType.WERKSTATT

		BuildingType.BATTERIE:
			selected_building = BuildingType.WASSERPUMPE if direction > 0 else BuildingType.KOHLEKRAFTWERK

		BuildingType.WASSERPUMPE:
			selected_building = BuildingType.LAGERHAUS if direction > 0 else BuildingType.BATTERIE


func get_building_name() -> String:

	match selected_building:

		BuildingType.LAGERHAUS:
			return "Lagerhaus"

		BuildingType.WERKSTATT:
			return "Werkstatt"

		BuildingType.KOHLEKRAFTWERK:
			return "Kohlekraftwerk"

		BuildingType.BATTERIE:
			return "Batterie"

		BuildingType.WASSERPUMPE:
			return "Wasserpumpe"

	return ""


func get_half_width() -> int:

	match selected_building:

		BuildingType.LAGERHAUS:
			return 40

		BuildingType.WERKSTATT:
			return 45

		BuildingType.KOHLEKRAFTWERK:
			# Entspricht world.spawn_coal_power_plant().
			return 48

		BuildingType.BATTERIE:
			# Entspricht world.spawn_battery().
			return 22

		BuildingType.WASSERPUMPE:
			# Entspricht world.spawn_water_pump().
			return 18

	return 40


func get_wood_cost() -> int:

	if selected_building == BuildingType.LAGERHAUS:
		return 5

	return 0


func get_stone_cost() -> int:

	match selected_building:

		BuildingType.LAGERHAUS:
			return 3

		BuildingType.WERKSTATT:
			return 4

		BuildingType.KOHLEKRAFTWERK:
			return COAL_STONE_COST

		BuildingType.BATTERIE:
			return BATTERY_STONE_COST

		BuildingType.WASSERPUMPE:
			return PUMP_STONE_COST

	return 0


func get_plank_cost() -> int:

	if selected_building == BuildingType.WERKSTATT:
		return 4

	if selected_building == BuildingType.WASSERPUMPE:
		return PUMP_PLANK_COST

	return 0


func get_brick_cost() -> int:

	if selected_building == BuildingType.KOHLEKRAFTWERK:
		return COAL_BRICK_COST

	if selected_building == BuildingType.BATTERIE:
		return BATTERY_BRICK_COST

	return 0


func get_bar_cost() -> int:

	if selected_building == BuildingType.KOHLEKRAFTWERK:
		return COAL_BAR_COST

	if selected_building == BuildingType.BATTERIE:
		return BATTERY_BAR_COST

	if selected_building == BuildingType.WASSERPUMPE:
		return PUMP_BAR_COST

	return 0


func get_cost_text() -> String:

	match selected_building:

		BuildingType.LAGERHAUS:
			return "%d Holz / %d Stein" % [get_wood_cost(), get_stone_cost()]

		BuildingType.WERKSTATT:
			return "%d Bretter / %d Stein" % [get_plank_cost(), get_stone_cost()]

		BuildingType.KOHLEKRAFTWERK, BuildingType.BATTERIE:
			return "%d Stein / %d Ziegel / %d Goldbarren" % [get_stone_cost(), get_brick_cost(), get_bar_cost()]

		BuildingType.WASSERPUMPE:
			return "%d Stein / %d Bretter / %d Goldbarren" % [get_stone_cost(), get_plank_cost(), get_bar_cost()]

	return ""


func update_preview():

	can_build = false
	source_warehouse = null

	var mouse_pos = get_global_mouse_position()
	var local_mouse = terrain.to_local(mouse_pos)

	preview_x = roundi(local_mouse.x)
	preview_position = mouse_pos

	var half_width = get_half_width()

	if preview_x < half_width:
		status_text = "Zu nah am Weltrand"
		return

	if preview_x >= terrain.WIDTH - half_width:
		status_text = "Zu nah am Weltrand"
		return

	var surface_y = world.find_surface(preview_x)

	if surface_y < 0:
		status_text = "Kein Untergrund"
		return

	preview_position = terrain.to_global(
		Vector2(preview_x, surface_y)
	)

	if player.global_position.distance_to(
		preview_position
	) > BUILD_REACH:

		status_text = "Zu weit entfernt"
		return

	if is_instance_valid(player.carried_item):
		status_text = "Haende nicht frei"
		return

	if not check_building_distance():
		status_text = "Gebaeude im Weg"
		return

	if not check_tree_distance():
		status_text = "Baum im Weg"
		return

	source_warehouse = find_material_warehouse()

	if not is_instance_valid(source_warehouse):
		status_text = "Baumaterial fehlt"
		return

	if not check_ground(preview_x, surface_y):
		status_text = "Untergrund ungeeignet"
		return

	can_build = true
	status_text = "Linksklick: Bauen"


func check_ground(x: int, surface_y: int) -> bool:

	var half_width = get_half_width()

	for px in range(
		x - half_width,
		x + half_width + 1
	):

		var ground_y = world.find_surface(px)

		if ground_y < 0:
			return false

		if absi(ground_y - surface_y) > MAX_GROUND_DIFFERENCE:
			return false

		for py in range(ground_y, ground_y + 6):

			if not terrain.is_solid(px, py):
				return false

	return true


func check_building_distance() -> bool:

	# Stromerzeuger und Speicher einbeziehen, auch wenn sie in
	# mehreren Gruppen registriert sind.
	var checked: Dictionary = {}

	for group_name in ["buildings", "coal_power_plants", "wind_turbines", "batteries", "water_pumps"]:

		for building in get_tree().get_nodes_in_group(group_name):

			if building.is_queued_for_deletion() or checked.has(building):
				continue

			checked[building] = true

			var distance_x = absf(
				building.global_position.x
				- preview_position.x
			)

			var clearance := 55

			if building.is_in_group("wind_turbines"):
				clearance = 35
			elif building.is_in_group("batteries"):
				# 22 Pixel Fundament plus 10 Pixel Sicherheitsabstand.
				clearance = 32
			elif building.is_in_group("water_pumps"):
				# 18 Pixel Fundament plus 10 Pixel Sicherheitsabstand.
				clearance = 28

			if distance_x < get_half_width() + clearance:
				return false

	return true


func check_tree_distance() -> bool:

	for tree in get_tree().get_nodes_in_group("trees"):

		var distance_x = absf(
			tree.global_position.x
			- preview_position.x
		)

		if distance_x < get_half_width() + 25:
			return false

	return true


# Das gesamte Baumaterial muss aus demselben Lager kommen.
func warehouse_has_materials(warehouse: Node2D) -> bool:

	if not is_instance_valid(warehouse):
		return false

	if warehouse.is_queued_for_deletion():
		return false

	return (
		warehouse.get_stock(2) >= get_wood_cost()
		and warehouse.get_stock(0) >= get_stone_cost()
		and warehouse.get_stock(3) >= get_plank_cost()
		and warehouse.get_stock(4) >= get_brick_cost()
		and warehouse.get_stock(5) >= get_bar_cost()
	)


func find_material_warehouse() -> Node2D:

	var nearest: Node2D = null
	var nearest_distance := INF

	for warehouse in get_tree().get_nodes_in_group(
		"warehouses"
	):

		if not warehouse_has_materials(warehouse):
			continue

		var distance = preview_position.distance_to(
			warehouse.global_position
		)

		if distance < nearest_distance:

			nearest_distance = distance
			nearest = warehouse

	return nearest


func place_building():

	if not can_build:
		return

	if not warehouse_has_materials(source_warehouse):
		can_build = false
		status_text = "Baumaterial fehlt"
		return

	var building: Node2D = null

	match selected_building:

		BuildingType.LAGERHAUS:
			building = world.spawn_warehouse(preview_x)

		BuildingType.WERKSTATT:
			building = world.spawn_workshop(preview_x)

		BuildingType.KOHLEKRAFTWERK:
			building = world.spawn_coal_power_plant(preview_x)

		BuildingType.BATTERIE:
			building = world.spawn_battery(preview_x)

		BuildingType.WASSERPUMPE:
			building = world.spawn_water_pump(preview_x)

	if not is_instance_valid(building):
		return

	# Erst nach erfolgreichem Erstellen des Gebaeudes Material abziehen.
	# Item-IDs bleiben unveraendert (Stein 0, Holz 2, Brett 3, Ziegel 4, Barren 5).
	if get_wood_cost() > 0:
		source_warehouse.change_stock(2, -get_wood_cost())
	if get_stone_cost() > 0:
		source_warehouse.change_stock(0, -get_stone_cost())
	if get_plank_cost() > 0:
		source_warehouse.change_stock(3, -get_plank_cost())
	if get_brick_cost() > 0:
		source_warehouse.change_stock(4, -get_brick_cost())
	if get_bar_cost() > 0:
		source_warehouse.change_stock(5, -get_bar_cost())

	source_warehouse.queue_redraw()

	build_mode = false
	can_build = false


func _draw():

	if not build_mode:
		return

	var pos = to_local(preview_position)

	var half_width = get_half_width()
	var wall_width = half_width - 8

	var preview_color = Color(1.0, 0.2, 0.2, 0.4)
	var outline_color = Color("#FF5555")

	if can_build:

		preview_color = Color(0.3, 1.0, 0.3, 0.4)
		outline_color = Color("#55FF55")

	if selected_building == BuildingType.KOHLEKRAFTWERK:
		draw_coal_preview(pos, preview_color, outline_color)
	elif selected_building == BuildingType.BATTERIE:
		draw_battery_preview(pos, preview_color, outline_color)
	elif selected_building == BuildingType.WASSERPUMPE:
		draw_pump_preview(pos, preview_color, outline_color)
	else:
		# Wand
		draw_rect(
			Rect2(
				pos + Vector2(-wall_width, -36),
				Vector2(wall_width * 2, 36)
			),
			preview_color
		)

		# Dach
		draw_colored_polygon(
			PackedVector2Array([
				pos + Vector2(-half_width + 2, -34),
				pos + Vector2(0, -58),
				pos + Vector2(half_width - 2, -34)
			]),
			preview_color
		)

		# Schornstein der Werkstatt
		if selected_building == BuildingType.WERKSTATT:

			draw_rect(
				Rect2(
					pos + Vector2(19, -63),
					Vector2(9, 30)
				),
				preview_color
			)

		# Tuer
		draw_rect(
			Rect2(
				pos + Vector2(-8, -22),
				Vector2(16, 22)
			),
			outline_color,
			false,
			1.0
		)

		# Umriss
		draw_rect(
			Rect2(
				pos + Vector2(-half_width, -65),
				Vector2(half_width * 2, 65)
			),
			outline_color,
			false,
			1.0
		)

	# Informationsfenster
	var info_pos: Vector2 = pos
	var panel_half_width := 90.0

	if selected_building == BuildingType.KOHLEKRAFTWERK:
		info_pos.y -= 9.0
		panel_half_width = 110.0
	elif selected_building == BuildingType.BATTERIE:
		info_pos.y += 28.0
		panel_half_width = 110.0
	elif selected_building == BuildingType.WASSERPUMPE:
		info_pos.y += 36.0
		panel_half_width = 110.0

	if not preload("res://ui/building_display.gd").place(self, Rect2(info_pos + Vector2(-panel_half_width, -123), Vector2(panel_half_width * 2, 55)), pos):
		return
	draw_rect(
		Rect2(
			info_pos + Vector2(-panel_half_width, -123),
			Vector2(panel_half_width * 2.0, 55)
		),
		Color("#202830EE")
	)

	var font = ThemeDB.fallback_font

	draw_string(
		font,
		info_pos + Vector2(-panel_half_width + 6.0, -111),
		get_building_name(),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		10,
		Color.WHITE
	)

	draw_string(
		font,
		info_pos + Vector2(-panel_half_width + 6.0, -99),
		get_cost_text(),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		9,
		Color.WHITE
	)

	draw_string(
		font,
		info_pos + Vector2(-panel_half_width + 6.0, -87),
		status_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		9,
		outline_color
	)

	draw_string(
		font,
		info_pos + Vector2(-panel_half_width + 6.0, -75),
		"Mausrad: Gebaeude wechseln",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		9,
		Color("#BFC3C9")
	)


# Vorschau passend zur vorhandenen Kohlekraftwerk-Grafik.
func draw_coal_preview(pos: Vector2, preview_color: Color, outline_color: Color):

	# Schornstein und Kopfstueck
	draw_rect(Rect2(pos + Vector2(21, -68), Vector2(14, 68)), preview_color)
	draw_rect(Rect2(pos + Vector2(18, -71), Vector2(20, 5)), preview_color)

	# Ziegelwand und flaches Trapezdach
	draw_rect(Rect2(pos + Vector2(-40, -36), Vector2(80, 36)), preview_color)
	draw_colored_polygon(
		PackedVector2Array([
			pos + Vector2(-44, -36),
			pos + Vector2(-30, -49),
			pos + Vector2(30, -49),
			pos + Vector2(44, -36)
		]),
		preview_color
	)

	# Feuerkammer und Generator
	draw_rect(Rect2(pos + Vector2(-32, -26), Vector2(24, 22)), outline_color, false, 1.0)
	draw_rect(Rect2(pos + Vector2(-5, -28), Vector2(25, 24)), outline_color, false, 1.0)
	draw_circle(pos + Vector2(0, -16), 3.0, outline_color)

	# Umriss in Originalgroesse inklusive Fundamentbreite
	draw_rect(Rect2(pos + Vector2(-48, -72), Vector2(96, 72)), outline_color, false, 1.0)


# Vorschau passend zum Batterie-Sockel, Gehaeuse und Kabelanschluss.
func draw_battery_preview(pos: Vector2, preview_color: Color, outline_color: Color):

	draw_rect(Rect2(pos + Vector2(-20, -4), Vector2(40, 4)), preview_color)
	draw_rect(Rect2(pos + Vector2(-18, -32), Vector2(36, 28)), preview_color)
	draw_rect(Rect2(pos + Vector2(-12, -36), Vector2(7, 4)), preview_color)
	draw_rect(Rect2(pos + Vector2(5, -36), Vector2(7, 4)), preview_color)

	draw_rect(Rect2(pos + Vector2(-14, -29), Vector2(28, 8)), outline_color, false, 1.0)
	draw_circle(pos + Vector2(0, -16), 3.0, outline_color)

	draw_rect(Rect2(pos + Vector2(-22, -38), Vector2(44, 38)), outline_color, false, 1.0)


# Pumpengehaeuse in Originalgroesse; die Leitungen werden nach dem Bau gesetzt.
func draw_pump_preview(pos: Vector2, preview_color: Color, outline_color: Color):

	draw_rect(Rect2(pos + Vector2(-16, -4), Vector2(32, 4)), preview_color)
	draw_rect(Rect2(pos + Vector2(-14, -28), Vector2(28, 24)), preview_color)

	draw_line(pos + Vector2(-14, -14), pos + Vector2(-18, -14), outline_color, 2.0)
	draw_line(pos + Vector2(14, -24), pos + Vector2(18, -24), outline_color, 2.0)

	draw_arc(pos + Vector2(-6, -15), 6.0, 0.0, TAU, 18, outline_color, 1.0)
	draw_circle(pos + Vector2(0, -16), 2.0, outline_color)

	draw_rect(Rect2(pos + Vector2(-18, -31), Vector2(36, 31)), outline_color, false, 1.0)

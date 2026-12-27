extends Node2D

enum BuildingType {
	LAGERHAUS,
	WERKSTATT,
	KOHLEKRAFTWERK,
	BATTERIE,
	WASSERPUMPE,
	WINDRAD, OFEN, SAEGEWERK, SCHMIEDE, WASSERKRAFT, AUFZUG, WINDE, BAND, MOTORLORE, BOOT
}

const PLANS = {
	BuildingType.AUFZUG: ["Elektroaufzug", {3: 3, 10: 2, 12: 1}],
	BuildingType.WINDE: ["Seilwinde", {2: 3, 10: 1}],
	BuildingType.BAND: ["Förderband", {3: 2, 10: 1}],
	BuildingType.MOTORLORE: ["Motorlore", {3: 2, 12: 1}],
	BuildingType.BOOT: ["Boot", {3: 4}],
	BuildingType.WINDRAD: ["Windrad", {0: 3, 3: 4, 10: 1}],
	BuildingType.OFEN: ["Schmelzofen", {0: 4, 4: 5}],
	BuildingType.SAEGEWERK: ["Sägewerk", {0: 3, 2: 5}],
	BuildingType.SCHMIEDE: ["Schmiede", {4: 4, 3: 3, 10: 2}],
	BuildingType.WASSERKRAFT: ["Wasserkraftwerk", {0: 6, 3: 4, 12: 2}]
}

func costs() -> Dictionary:
	if selected_building in PLANS:
		return PLANS[selected_building][1]
	return {2: get_wood_cost(), 0: get_stone_cost(), 3: get_plank_cost(), 4: get_brick_cost(), 5: get_bar_cost()}


const BUILD_REACH = 100.0
const MAX_GROUND_DIFFERENCE = 8
const MAX_GRADING = 38
const BANK = 8
var grade: Array[Vector3i] = []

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
	if is_instance_valid(player.inside) or player.inventory_open:
		return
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

				MOUSE_BUTTON_RIGHT:
					update_preview()
					if not grade.is_empty():
						level_ground()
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

	selected_building = wrapi(selected_building + direction, 0, BuildingType.size()) as BuildingType


func get_building_name() -> String:
	if selected_building in PLANS:
		return PLANS[selected_building][0]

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
	if selected_building >= BuildingType.AUFZUG:
		return 24 if selected_building == BuildingType.BAND else 18
	if selected_building == BuildingType.WINDRAD:
		return 25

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
	if selected_building in PLANS:
		var labels := PackedStringArray()
		var materials := costs()
		for id in materials:
			labels.append("%d %s" % [materials[id], preload("res://buildings/warehouse.gd").ITEM_NAMES[id]])
		return " / ".join(labels)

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
	grade.clear()

	can_build = false
	source_warehouse = null

	var mouse_pos = get_global_mouse_position()
	var local_mouse = terrain.to_local(mouse_pos)

	preview_x = roundi(local_mouse.x)
	preview_position = mouse_pos

	if selected_building in [BuildingType.BATTERIE, BuildingType.WASSERPUMPE]:
		preview_position = player.global_position
		source_warehouse = find_material_warehouse()
		var type = player.BATTERY if selected_building == BuildingType.BATTERIE else player.PUMP
		status_text = "Baumaterial fehlt"
		if is_instance_valid(source_warehouse):
			can_build = player.slot_for(type) >= 0
			status_text = "Klick: Ins Inventar" if can_build else "Inventar voll"
		return

	var half_width = get_half_width()

	if preview_x < half_width:
		status_text = "Zu nah am Weltrand"
		return

	if preview_x >= terrain.WIDTH - half_width:
		status_text = "Zu nah am Weltrand"
		return

	if selected_building >= BuildingType.AUFZUG:
		preview_position = mouse_pos.round()
		var base := Vector2i(terrain.to_local(preview_position))
		status_text = "Zu weit entfernt"
		if player.global_position.distance_to(preview_position) > BUILD_REACH:
			return
		status_text = "Hände nicht frei"
		if is_instance_valid(player.carried_item):
			return
		status_text = "Platz freihalten"
		var height := 4 if selected_building == BuildingType.BAND else 24
		for x in range(base.x - half_width, base.x + half_width):
			for y in range(base.y - height, base.y):
				if not terrain.is_inside(x, y) or terrain.is_solid(x, y):
					return
		for rig in get_tree().get_nodes_in_group("transport"):
			if rig.global_position.distance_to(preview_position) < 16:
				return
		source_warehouse = find_material_warehouse()
		can_build = is_instance_valid(source_warehouse)
		status_text = "Linksklick: Bauen" if can_build else "Baumaterial fehlt"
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

	if not plan_ground(preview_x):
		grade.clear()
		return
	if player.global_position.distance_to(preview_position) > BUILD_REACH:
		grade.clear()
		status_text = "Zu weit entfernt"
		return
	for column in grade:
		if absi(column.y - column.z) > MAX_GROUND_DIFFERENCE:
			status_text = "Rechtsklick: Boden planieren"
			return

	source_warehouse = find_material_warehouse()

	if not is_instance_valid(source_warehouse):
		status_text = "Baumaterial fehlt"
		return

	can_build = true
	status_text = "Linksklick: Bauen"


# Jede Spalte speichert x, bisherige und geplante Hoehe. Die mittlere
# Hoehe verteilt den Aushub auf die tiefer liegende Seite.
func plan_ground(x: int) -> bool:
	grade.clear()
	var width := get_half_width()
	var total := 0
	var heights := PackedInt32Array()
	for px in range(x - width, x + width + 1):
		var y: int = world.find_surface(px)
		if y < 0:
			status_text = "Kein Untergrund"
			return false
		total += y
		heights.append(y)
	var level := ceili(float(total) / heights.size())
	preview_position = terrain.to_global(Vector2(x, level))
	var feet := Vector2i(terrain.to_local(player.global_position).floor())
	var items := get_tree().get_nodes_in_group("items")
	var carts := get_tree().get_nodes_in_group("carts")
	var plan: Array[Vector3i] = []
	for px in range(maxi(0, x - width - BANK), mini(terrain.WIDTH, x + width + BANK + 1)):
		var edge := maxi(0, absi(px - x) - width)
		if edge > 0 and heights[0 if px < x else -1] == level:
			continue
		var y: int = heights[px - x + width] if edge == 0 else world.find_surface(px)
		var target := roundi(lerpf(level, y, float(edge) / (BANK + 1)))
		if y < 0 or absi(y - target) > MAX_GRADING:
			status_text = "Hang zu steil"
			return false
		for py in range(y, maxi(y, target) + 6):
			if not terrain.is_solid(px, py):
				status_text = "Hohlraum unter Fundament"
				return false
			if py <= target and y != target and terrain.get_terrain_material(px, py) not in [terrain.MaterialType.ERDE, terrain.MaterialType.GRAS]:
				status_text = "Fester Boden im Weg"
				return false
		if target < y:
			if absi(px - feet.x) <= player.HALF_WIDTH + 1 and target < feet.y and y > feet.y - player.BODY_HEIGHT - 1:
				status_text = "Aus dem Bauplatz treten"
				return false
			for cart in carts:
				var pos: Vector2 = terrain.to_local(cart.global_position)
				if absf(pos.x - px) <= 17 and target < pos.y and y > pos.y - 20:
					status_text = "Lore im Weg"
					return false
			for item in items:
				if item.carrier or item.is_queued_for_deletion():
					continue
				var p: Vector2 = terrain.to_local(item.global_position)
				if absf(p.x - px) <= 6 and p.y >= target - 6 and p.y < y + 6:
					status_text = "Gegenstand im Weg"
					return false
		if y != target:
			plan.append(Vector3i(px, y, target))
	grade = plan
	return true


func level_ground():
	for column in grade:
		for y in range(mini(column.y, column.z), maxi(column.y, column.z) + 1):
			var material = terrain.MaterialType.LUFT
			if y >= column.z:
				material = terrain.MaterialType.GRAS if y == column.z else terrain.MaterialType.ERDE
			terrain.set_terrain_material(column.x, y, material)
	terrain.update_chunks()
	grade.clear()


func check_building_distance() -> bool:

	# Stromerzeuger und Speicher einbeziehen, auch wenn sie in
	# mehreren Gruppen registriert sind.
	var checked: Dictionary = {}

	for group_name in ["buildings", "coal_power_plants", "wind_turbines"]:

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
		if tree.is_cut or tree.is_queued_for_deletion():
			continue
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

	var materials := costs()
	for id in materials:
		if warehouse.get_stock(id) < materials[id]:
			return false
	return true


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

	level_ground()
	var building: Node2D = null

	match selected_building:

		BuildingType.AUFZUG, BuildingType.WINDE, BuildingType.BAND:
			building = preload("res://gameplay/transport.tscn").instantiate()
			building.mode = selected_building - BuildingType.AUFZUG
		BuildingType.MOTORLORE, BuildingType.BOOT:
			building = preload("res://gameplay/cart.tscn").instantiate()
			building.model = 1 if selected_building == BuildingType.MOTORLORE else 2
		BuildingType.LAGERHAUS:
			building = world.spawn_warehouse(preview_x)

		BuildingType.WERKSTATT:
			building = world.spawn_workshop(preview_x)

		BuildingType.KOHLEKRAFTWERK:
			building = world.spawn_coal_power_plant(preview_x)

		BuildingType.BATTERIE, BuildingType.WASSERPUMPE:
			var type = player.BATTERY if selected_building == BuildingType.BATTERIE else player.PUMP
			if player.slot_for(type) < 0:
				return
			building = world.spawn_item(type, player.global_position)
			player.store_item(building, true)
		BuildingType.WINDRAD:
			building = world.spawn_wind_turbine(preview_x)
		BuildingType.WASSERKRAFT:
			building = preload("res://power/hydro.tscn").instantiate()
		BuildingType.OFEN, BuildingType.SAEGEWERK, BuildingType.SCHMIEDE:
			building = preload("res://buildings/factory.tscn").instantiate()
			building.model = selected_building - BuildingType.OFEN

	if building and not building.get_parent():
		building.position = world.to_local(preview_position)
		world.add_child(building)

	if not is_instance_valid(building):
		return

	var materials := costs()
	for id in materials:
		if materials[id]:
			source_warehouse.change_stock(id, -materials[id])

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

	if selected_building >= BuildingType.AUFZUG:
		var height := 4 if selected_building == BuildingType.BAND else 24
		var bounds := Rect2(pos - Vector2(half_width, height), Vector2(half_width * 2, height))
		draw_rect(bounds, preview_color)
		draw_rect(bounds, outline_color, false)
	elif selected_building == BuildingType.KOHLEKRAFTWERK:
		draw_coal_preview(pos, preview_color, outline_color)
	elif selected_building == BuildingType.WINDRAD:
		draw_rect(Rect2(pos + Vector2(-4,-64), Vector2(8,64)), preview_color)
		draw_arc(pos + Vector2(0,-64), 25, 0, TAU, 40, outline_color)
	elif selected_building in [BuildingType.BATTERIE, BuildingType.WASSERPUMPE]:
		draw_set_transform(pos + Vector2(12,-14))
		preload("res://gameplay/item.gd").draw_icon(self, player.BATTERY if selected_building == BuildingType.BATTERIE else player.PUMP)
		draw_set_transform(Vector2.ZERO)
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

	if not grade.is_empty():
		for column in grade:
			var start := to_local(terrain.to_global(Vector2(column.x, column.y)))
			var end := to_local(terrain.to_global(Vector2(column.x, column.z)))
			draw_line(start, end, Color("#f5a259aa") if column.y < column.z else Color("#81dbb6aa"))
		draw_line(pos - Vector2(half_width, 0), pos + Vector2(half_width, 0), Color("#ffe39b"), 2)

	# Informationsfenster
	var info_pos: Vector2 = pos
	var panel_half_width := 115.0 if selected_building in PLANS else 90.0
	if selected_building == BuildingType.WINDRAD:
		info_pos.y -= 28
	if selected_building == BuildingType.WASSERKRAFT:
		draw_arc(pos + Vector2(49, 0), 17, 0, TAU, 32, outline_color)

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
		"Rad: Auswahl  |  Rechts: Planieren" if not grade.is_empty() else "Mausrad: Gebaeude wechseln",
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

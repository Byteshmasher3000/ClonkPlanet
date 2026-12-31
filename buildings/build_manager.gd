extends Node2D

enum BuildingType {
	LAGERHAUS,
	WERKSTATT,
	KOHLEKRAFTWERK,
	RAFFINERIE, GENERATOR,
	WINDRAD = 5, OFEN, SAEGEWERK, SCHMIEDE, WASSERKRAFT, AUFZUG, WINDE, BAND, MOTORLORE, BOOT, STROMMAST, WASSERTANK, LAVATANK, OELTANK, VERTEILER, STOLLEN, SCHIENE, SORTIERER, LADESTATION, MUSEUM, HANDEL, WOHNHAUS, HOF, FELD, MUEHLE, BACKSTUBE, LABOR, ELEKTRONIK, TIEFBOHRER, KUECHE, WACHTURM, MAUER, FALLE, BAGGER, RADLADER, BOHRER, DAMPFLOK, LUFTSCHIFF, BALLON, UBOOT, DYNAMIT, FERNLADUNG, SPRINKLER
}

const Rig = preload("res://gameplay/transport.gd")
const Materials = preload("res://gameplay/materials.gd")
const Item = preload("res://gameplay/item.gd")
const DEVICES = {
	Item.ItemType.EIMER: {Item.ItemType.EISENBARREN: 2},
	Item.ItemType.BATTERIE: {0: 3, 4: 2, 5: 1},
	Item.ItemType.WASSERPUMPE: {0: 2, 3: 2, 5: 1},
}
const PLANS = {
	BuildingType.KUECHE: ["Küche & Apotheke", {3:4,4:3,0:2}],
	BuildingType.LABOR: ["Forschungszentrum", {3:5,4:4,24:2}],
	BuildingType.ELEKTRONIK: ["Elektronikfabrik", {34:3,36:3,35:4,46:1}],
	BuildingType.TIEFBOHRER: ["Tiefbohrer", {34:5,46:2,49:1,52:1}],
	BuildingType.RAFFINERIE: ["Raffinerie", {Item.ItemType.STAHL:4, Item.ItemType.BETON:3, Item.ItemType.STAHLROHR:2}],
	BuildingType.GENERATOR: ["Treibstoffgenerator", {Item.ItemType.ELEKTROMOTOR:1, Item.ItemType.STAHL:3, Item.ItemType.KUPFERDRAHT:4}],
	BuildingType.DYNAMIT: ["Dynamit · 5 s", {22:1, 2:1}],
	BuildingType.FERNLADUNG: ["Fernladung · Punkt", {22:1, 12:1}],
	BuildingType.SPRINKLER: ["Sprinkler", {10:2, 12:1}],
	BuildingType.BAGGER: ["Bagger", {10:4, 12:2, 6:1}],
	BuildingType.RADLADER: ["Radlader", {10:3, 12:1, 6:1}],
	BuildingType.BOHRER: ["Tunnelbohrer", {Item.ItemType.STAHL:4, Item.ItemType.ZAHNRAD:3, 6:1}],
	BuildingType.DAMPFLOK: ["Dampflok + 2 Wagen", {10:6, 3:6, 6:1}],
	BuildingType.LUFTSCHIFF: ["Luftschiff", {3:5, 12:3, 6:1}],
	BuildingType.BALLON: ["Heißluftballon", {3:3, 2:4, 6:1}],
	BuildingType.UBOOT: ["U-Boot", {Item.ItemType.STAHL:3, Item.ItemType.GLAS:2, Item.ItemType.STAHLROHR:2, 6:1}],
	BuildingType.LAGERHAUS: ["Lagerhaus", {2: 5, 0: 3}],
	BuildingType.WERKSTATT: ["Werkstatt", {3: 4, 0: 4}],
	BuildingType.KOHLEKRAFTWERK: ["Kohlekraftwerk", {0: 6, 4: 6, 5: 2}],
	BuildingType.WASSERTANK: ["Wassertank", {10: 2, 3: 2}],
	BuildingType.LAVATANK: ["Lavatank", {10: 3, 4: 4}],
	BuildingType.OELTANK: ["Öltank", {10: 3, 3: 1}],
	BuildingType.VERTEILER: ["Rohrverteiler", {10: 1, 12: 1}],
	BuildingType.STROMMAST: ["Strommast", {3: 2, 10: 1}],
	BuildingType.STOLLEN: ["Stollenverkleidung", {3: 2, 6: 1}],
	BuildingType.SCHIENE: ["Loren-Schiene", {3: 1, 10: 1}],
	BuildingType.AUFZUG: ["Aufzug", {3: 3, 10: 2, Item.ItemType.BAUTEIL: 1}],
	BuildingType.WINDE: ["Seilwinde", {2: 3, 10: 1}],
	BuildingType.BAND: ["Förderband", {3: 2, 10: 1}],
	BuildingType.SORTIERER: ["Sortierband", {3:2, 10:1, Item.ItemType.KUPFERBARREN:1}],
	BuildingType.LADESTATION: ["Lorenbelader", {3:3, 10:2, Item.ItemType.SILBERBARREN:1}],
	BuildingType.MOTORLORE: ["Motorlore", {3: 2, 12: 1}],
	BuildingType.BOOT: ["Boot", {3: 4}],
	BuildingType.WINDRAD: ["Holzwindrad", {2: 5, 0: 3}],
	BuildingType.OFEN: ["Schmelzofen", {0: 4, 4: 5}],
	BuildingType.SAEGEWERK: ["Sägewerk", {0: 3, 2: 5}],
	BuildingType.SCHMIEDE: ["Schmiede", {4: 4, 3: 3, 10: 2}],
	BuildingType.WASSERKRAFT: ["Wasserkraftwerk", {0: 6, 3: 4, 12: 2}],
	BuildingType.MUSEUM: ["Museum", {3:5, 4:6, 5:1}],
	BuildingType.HANDEL: ["Handelsposten", {3:4, 0:4, 4:2}],
	BuildingType.WOHNHAUS: ["Wohnhaus", {2:4, 0:2}],
	BuildingType.HOF: ["Bauernhof", {2:3, 0:2}],
	BuildingType.FELD: ["Getreidefeld", {2:1, 7:2}],
	BuildingType.MUEHLE: ["Getreidemühle", {3:3, 0:3}],
	BuildingType.BACKSTUBE: ["Bäckerei", {3:2, 4:3}],
	BuildingType.WACHTURM: ["Wachturm", {3:4,0:3,10:1}],
	BuildingType.MAUER: ["Steinmauer", {0:3}],
	BuildingType.FALLE: ["Stachelfalle", {2:2,0:1}]
}

func required_level(id: int) -> int:
	match id:
		BuildingType.DYNAMIT: return 2
		BuildingType.SPRINKLER: return 3
		BuildingType.LABOR, BuildingType.KUECHE: return 2
		BuildingType.TIEFBOHRER: return 7
		BuildingType.GENERATOR, BuildingType.ELEKTRONIK: return 6
		BuildingType.RAFFINERIE, BuildingType.BOHRER, BuildingType.UBOOT: return 5
		BuildingType.BALLON: return 3
		BuildingType.WINDRAD, BuildingType.LAGERHAUS, BuildingType.WERKSTATT, BuildingType.OFEN, BuildingType.SAEGEWERK, BuildingType.WOHNHAUS, BuildingType.MAUER, BuildingType.FALLE, BuildingType.STOLLEN:
			return 1
		BuildingType.SCHMIEDE, BuildingType.HOF, BuildingType.FELD, BuildingType.MUEHLE, BuildingType.BACKSTUBE, BuildingType.BOOT, BuildingType.HANDEL, BuildingType.MUSEUM, BuildingType.WACHTURM:
			return 2
		BuildingType.AUFZUG, BuildingType.WINDE, BuildingType.BAND, BuildingType.SCHIENE, BuildingType.MOTORLORE, BuildingType.SORTIERER, BuildingType.LADESTATION:
			return 3
	return 4

func unlocked(id: int) -> bool:
	return world.research.level >= required_level(id) and (id != BuildingType.TIEFBOHRER or world.research.has("deep"))

func device_level(id: int) -> int:
	return 2 if id == Item.ItemType.EIMER else 4

var side := 0

func plan_cost(plan: int) -> Dictionary:
	return {} if world.rules.free_plan(plan,side) else PLANS[plan][1]

func costs() -> Dictionary:
	return plan_cost(selected_building)


const BUILD_REACH = 100.0
const MAX_GROUND_DIFFERENCE = 8
const MAX_GRADING = 38
const BANK = 8
var grade: Array[Vector3i] = []

var selected_building := BuildingType.LAGERHAUS

var build_mode := false
var can_build := false

var preview_position := Vector2.ZERO
var preview_x := 0

var status_text := ""

var stock: Materials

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

			if Bindings.logical(event) == KEY_B:
				if build_mode:
					build_mode = false
				elif not player.is_dead:
					world.get_node("HUD").dialogs.open_build()
					get_viewport().set_input_as_handled()

			elif Bindings.logical(event) == KEY_ESCAPE and build_mode:
				get_viewport().set_input_as_handled()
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

	player.select_hand(-1)
	player.selected_slot = 3
	build_mode = true


# Mausrad in beide Richtungen durch die Gebaeudetypen schalten.
func cycle_building(direction: int):

	var plans := BuildingType.values()
	var index := wrapi(plans.find(selected_building) + direction, 0, plans.size())
	selected_building = plans[index] as BuildingType


func get_building_name() -> String:
	return PLANS[selected_building][0]


func is_conveyor() -> bool:
	return selected_building in [BuildingType.BAND, BuildingType.SORTIERER, BuildingType.LADESTATION]

func is_machine() -> bool:
	return selected_building >= BuildingType.BAGGER and selected_building <= BuildingType.UBOOT

func equipment_height() -> int:
	if is_machine():
		return 78 if selected_building in [BuildingType.BALLON, BuildingType.LUFTSCHIFF] else 36
	if is_conveyor():
		return 5 if selected_building == BuildingType.BAND else 30
	if selected_building == BuildingType.STOLLEN:
		return 26
	if selected_building == BuildingType.SCHIENE:
		return 4
	if selected_building == BuildingType.AUFZUG:
		return 64
	if selected_building >= BuildingType.WASSERTANK:
		return 18 if selected_building == BuildingType.VERTEILER else 38
	if selected_building == BuildingType.STROMMAST:
		return 37
	return 24

func get_half_width() -> int:
	if selected_building >= BuildingType.DYNAMIT:
		return 6
	if is_machine():
		return 18
	if selected_building >= BuildingType.WACHTURM:
		return preload("res://buildings/defense.gd").WIDTHS[selected_building-BuildingType.WACHTURM]
	if selected_building in [BuildingType.STOLLEN, BuildingType.SCHIENE]:
		return 24
	if selected_building == BuildingType.AUFZUG:
		return 23
	if selected_building == BuildingType.STROMMAST:
		return 8
	if selected_building >= BuildingType.AUFZUG and selected_building < BuildingType.MUSEUM:
		return 24 if is_conveyor() else 18
	if selected_building == BuildingType.WINDRAD:
		return 25

	match selected_building:

		BuildingType.LAGERHAUS:
			return 40

		BuildingType.WERKSTATT:
			return 45

		BuildingType.KOHLEKRAFTWERK, BuildingType.GENERATOR:
			# Entspricht world.spawn_coal_power_plant().
			return 48

	return 40


func get_cost_text() -> String:
	var labels := PackedStringArray()
	var recipe := costs()
	if recipe.is_empty():
		return "Wettbau · kostenlos"
	for id in recipe:
		labels.append("%s %d/%d" % [preload("res://buildings/warehouse.gd").ITEM_NAMES[id], stock.count(id), recipe[id]])
	return "  ·  ".join(labels)


func craft_device(id: int) -> bool:
	if world.research.level < device_level(id) or not DEVICES.has(id) or player.is_dead or is_instance_valid(player.inside):
		return false
	var supply := Materials.new(player, player.global_position)
	var recipe: Dictionary = DEVICES[id]
	if not supply.fits_after_crafting(recipe, id) or not supply.consume(recipe):
		return false
	player.store_item(world.spawn_item(id, player.global_position), true)
	return true


func section_mode() -> int:
	return Rig.Mode.TRACK if selected_building == BuildingType.SCHIENE else Rig.Mode.LINING

# A lining and a rail may share the same 48-pixel section.
func snap_section(point: Vector2) -> Vector2:
	var best := point
	var distance := 19.0
	for rig in get_tree().get_nodes_in_group("mine_sections"):
		if rig.is_queued_for_deletion():
			continue
		for offset in [-48, 0, 48]:
			if offset == 0 and rig.mode == section_mode():
				continue
			var candidate: Vector2 = rig.global_position + Vector2(offset,0)
			if candidate.distance_to(point) < distance:
				distance = candidate.distance_to(point)
				best = candidate
	if distance < 19:
		return best
	var base := Vector2i(terrain.to_local(point))
	for dy in range(-6, 16):
		for dx in range(-24, 24):
			if terrain.is_solid(base.x+dx, base.y+dy):
				return point + Vector2(0, dy)
	return point

func snap_belt(point: Vector2) -> Vector2:
	var best := point
	var distance := 18.0
	for rig in get_tree().get_nodes_in_group("conveyors"):
		if rig.is_queued_for_deletion():
			continue
		for dx in [-48,48]:
			var end: Vector2 = rig.global_position + Vector2(dx,0)
			if point.distance_to(end) < distance:
				distance = point.distance_to(end)
				best = end
	return best

func update_preview(mouse_pos: Vector2 = get_global_mouse_position()):
	grade.clear()

	can_build = false
	stock = Materials.new(player, player.global_position)

	if selected_building == BuildingType.TIEFBOHRER and not world.research.has("deep"):
		status_text = "Forschung · Bergbau · Tiefbohrung"
		return
	if world.research.level < required_level(selected_building):
		status_text = "Forschung [Ende] · Stufe %d" % required_level(selected_building)
		return
	var local_mouse = terrain.to_local(mouse_pos)

	preview_x = roundi(local_mouse.x)
	preview_position = mouse_pos
	if selected_building >= BuildingType.DYNAMIT:
		status_text = world.hazards.check_site(selected_building-BuildingType.DYNAMIT,mouse_pos)
		if status_text.is_empty():
			can_build = stock.enough(costs())
			status_text = "Linksklick zum Platzieren" if can_build else "Baumaterial fehlt"
		return

	var half_width = get_half_width()

	if preview_x < half_width:
		status_text = "Zu nah am Weltrand"
		return

	if preview_x >= terrain.WIDTH - half_width:
		status_text = "Zu nah am Weltrand"
		return

	if is_machine() or (selected_building >= BuildingType.AUFZUG and selected_building < BuildingType.MUSEUM):
		preview_position = mouse_pos.round()
		var section := selected_building in [BuildingType.STOLLEN, BuildingType.SCHIENE]
		if section:
			preview_position = snap_section(preview_position)
		elif is_conveyor():
			preview_position = snap_belt(preview_position)
		if selected_building == BuildingType.DAMPFLOK:
			var rails := get_tree().get_nodes_in_group("rails")
			for rail in rails:
				var gap: Vector2 = (rail.global_position-preview_position).abs()
				if gap.x <= 24 and gap.y <= 14:
					preview_position.y = rail.global_position.y - 5
					break
			if not preload("res://gameplay/cart.gd").train_supported(preview_position,rails):
				status_text = "Durchgehendes Gleis für zwei Wagen links nötig"
				return
		var base := Vector2i(terrain.to_local(preview_position))
		status_text = "Zu weit entfernt"
		if player.global_position.distance_to(preview_position) > BUILD_REACH:
			return
		status_text = "Platz freihalten"
		var height := equipment_height()
		var rear := 92 if selected_building == BuildingType.DAMPFLOK else 0
		for x in range(base.x - half_width - rear, base.x + half_width):
			for y in range(base.y - height, base.y):
				if not terrain.is_inside(x, y) or terrain.is_solid(x, y):
					return
		for rig in get_tree().get_nodes_in_group("transport") + get_tree().get_nodes_in_group("power_poles") + get_tree().get_nodes_in_group("fluid_stations"):
			if rig.is_queued_for_deletion():
				continue
			if is_conveyor() and rig.is_in_group("conveyors"):
				var gap: Vector2 = (rig.global_position-preview_position).abs()
				if gap.x < 48 and gap.y < 12:
					return
			if section and rig.is_in_group("mine_sections"):
				var offset: Vector2 = rig.global_position - preview_position
				if rig.mode == section_mode() and absf(offset.x) < 48 and absf(offset.y) < 26:
					return
				continue
			if rig.is_in_group("mine_sections") and (is_machine() or selected_building in [BuildingType.MOTORLORE, BuildingType.BOOT]):
				continue
			var clearance := 36 if rig.is_in_group("fluid_stations") or (selected_building >= BuildingType.WASSERTANK and not section) else 16
			if rig.global_position.distance_to(preview_position) < clearance:
				return
		can_build = stock.enough(costs())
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

	if not stock.enough(costs()):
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
			if py <= target and y != target and terrain.get_terrain_material(px, py) not in [terrain.MaterialType.ERDE, terrain.MaterialType.GRAS, terrain.MaterialType.SAND, terrain.MaterialType.SCHNEE]:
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

	for group_name in ["buildings", "coal_power_plants", "wind_turbines", "town_houses"]:

		for building in get_tree().get_nodes_in_group(group_name):

			if building.is_queued_for_deletion() or checked.has(building):
				continue

			checked[building] = true

			var distance_x = absf(
				building.global_position.x
				- preview_position.x
			)

			var clearance := 28 if building.is_in_group("town_houses") else 55
			if building.is_in_group("defenses"):
				clearance = building.WIDTHS[building.model]+1

			if building.is_in_group("wind_turbines"):
				clearance = 35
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


func place_building():

	if not unlocked(selected_building) or not can_build:
		return

	stock = Materials.new(player, preview_position)
	if not stock.enough(costs()):
		can_build = false
		status_text = "Baumaterial fehlt"
		return

	if selected_building >= BuildingType.DYNAMIT:
		if world.hazards.install(selected_building-BuildingType.DYNAMIT,preview_position,stock,costs()):
			build_mode = false
			can_build = false
		return
	level_ground()
	var building: Node2D = null

	match selected_building:

		BuildingType.WACHTURM, BuildingType.MAUER, BuildingType.FALLE:
			building = preload("res://buildings/defense.tscn").instantiate()
			building.model = selected_building - BuildingType.WACHTURM
		BuildingType.WOHNHAUS, BuildingType.HOF, BuildingType.FELD, BuildingType.MUEHLE, BuildingType.BACKSTUBE:
			building = preload("res://buildings/settlement.tscn").instantiate()
			building.model = selected_building - BuildingType.WOHNHAUS
		BuildingType.HANDEL:
			building = preload("res://buildings/market.tscn").instantiate()
		BuildingType.MUSEUM:
			building = preload("res://buildings/museum.tscn").instantiate()
		BuildingType.WASSERTANK, BuildingType.LAVATANK, BuildingType.OELTANK, BuildingType.VERTEILER:
			building = preload("res://buildings/fluid_station.tscn").instantiate()
			building.kind = selected_building - BuildingType.WASSERTANK
		BuildingType.STROMMAST:
			building = preload("res://power/pole.tscn").instantiate()
		BuildingType.STOLLEN, BuildingType.SCHIENE:
			building = preload("res://gameplay/transport.tscn").instantiate()
			building.mode = section_mode()
		BuildingType.SORTIERER, BuildingType.LADESTATION:
			building = preload("res://gameplay/transport.tscn").instantiate()
			building.mode = Rig.Mode.SORTER if selected_building == BuildingType.SORTIERER else Rig.Mode.LOADER
		BuildingType.AUFZUG, BuildingType.WINDE, BuildingType.BAND:
			building = preload("res://gameplay/transport.tscn").instantiate()
			building.mode = selected_building - BuildingType.AUFZUG
		BuildingType.BAGGER, BuildingType.RADLADER, BuildingType.BOHRER, BuildingType.DAMPFLOK, BuildingType.LUFTSCHIFF, BuildingType.BALLON, BuildingType.UBOOT:
			building = preload("res://gameplay/cart.tscn").instantiate()
			building.model = 3 + selected_building - BuildingType.BAGGER
		BuildingType.MOTORLORE, BuildingType.BOOT:
			building = preload("res://gameplay/cart.tscn").instantiate()
			building.model = 1 if selected_building == BuildingType.MOTORLORE else 2
		BuildingType.LAGERHAUS:
			building = world.spawn_warehouse(preview_x)

		BuildingType.WERKSTATT:
			building = world.spawn_workshop(preview_x)

		BuildingType.LABOR, BuildingType.ELEKTRONIK, BuildingType.TIEFBOHRER, BuildingType.KUECHE:
			building = preload("res://buildings/factory.tscn").instantiate()
			building.model = building.LAB + selected_building - BuildingType.LABOR
		BuildingType.RAFFINERIE:
			building = preload("res://buildings/factory.tscn").instantiate()
			building.model = building.REFINERY
		BuildingType.GENERATOR:
			building = world.spawn_coal_power_plant(preview_x)
			if building:
				building.generator = true
		BuildingType.KOHLEKRAFTWERK:
			building = world.spawn_coal_power_plant(preview_x)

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

	stock.consume(costs())
	world.rules.built(selected_building,side)
	build_mode = selected_building in [BuildingType.STOLLEN, BuildingType.SCHIENE, BuildingType.BAND]
	can_build = false


func _draw():

	if not build_mode or not stock:
		return

	var pos = to_local(preview_position)

	var half_width = get_half_width()
	var wall_width = half_width - 8

	var preview_color = Color(1.0, 0.2, 0.2, 0.4)
	var outline_color = Color("#FF5555")

	if can_build:

		preview_color = Color(0.3, 1.0, 0.3, 0.4)
		outline_color = Color("#55FF55")

	if selected_building >= BuildingType.DYNAMIT:
		draw_circle(pos,6,outline_color)
		if selected_building != BuildingType.SPRINKLER:
			draw_arc(pos,62,0,TAU,48,outline_color,1)
	elif is_machine() or (selected_building >= BuildingType.AUFZUG and selected_building < BuildingType.MUSEUM):
		var height := equipment_height()
		var bounds := Rect2(pos - Vector2(half_width, height), Vector2(half_width * 2, height))
		if selected_building in [BuildingType.STOLLEN, BuildingType.SCHIENE]:
			draw_set_transform(pos)
			Rig.draw_section(self, selected_building == BuildingType.SCHIENE)
			draw_set_transform(Vector2.ZERO)
		if selected_building == BuildingType.DAMPFLOK:
			bounds = bounds.grow_individual(92,0,0,0)
		draw_rect(bounds, preview_color)
		draw_rect(bounds, outline_color, false)
	elif selected_building >= BuildingType.WACHTURM:
		var h: int = preload("res://buildings/defense.gd").HEIGHTS[selected_building-BuildingType.WACHTURM]
		var area := Rect2(pos-Vector2(half_width,h),Vector2(2*half_width,h))
		draw_rect(area,preview_color)
		draw_rect(area,outline_color,false)
	elif selected_building in [BuildingType.KOHLEKRAFTWERK, BuildingType.GENERATOR]:
		draw_coal_preview(pos, preview_color, outline_color)
	elif selected_building == BuildingType.WINDRAD:
		draw_colored_polygon(PackedVector2Array([pos+Vector2(-15,0),pos+Vector2(-9,-60),pos+Vector2(0,-76),pos+Vector2(9,-60),pos+Vector2(15,0)]),preview_color)
		var hub: Vector2 = pos + Vector2(0,-64)
		for i in 4:
			var arm := Vector2.RIGHT.rotated(PI/4+i*PI/2)
			draw_line(hub,hub+arm*39,outline_color,2)
			draw_line(hub+arm*12,hub+arm*37,preview_color,9)
		draw_arc(hub,40,0,TAU,48,outline_color)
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
	var panel_half_width := maxf(115, ThemeDB.fallback_font.get_string_size(get_cost_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x / 2 + 8)
	if selected_building == BuildingType.WINDRAD:
		info_pos.y -= 42
	if selected_building == BuildingType.WASSERKRAFT:
		draw_arc(pos + Vector2(49, 0), 17, 0, TAU, 32, outline_color)

	if selected_building in [BuildingType.KOHLEKRAFTWERK, BuildingType.GENERATOR]:
		info_pos.y -= 9.0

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
		"Rad: Auswahl  |  Rechts: Planieren" if not grade.is_empty() else "Rad: Auswahl  |  G: Gegenstände",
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

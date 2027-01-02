extends Node2D

const RigMode = preload("res://gameplay/transport.gd").Mode
const Plan = preload("res://buildings/build_manager.gd").BuildingType
const GROUP_PLAN = {
	"markets": Plan.HANDEL, "museums": Plan.MUSEUM, "warehouses": Plan.LAGERHAUS, "workshops": Plan.WERKSTATT,
	"coal_power_plants": Plan.KOHLEKRAFTWERK, "hydro": Plan.WASSERKRAFT,
	"wind_turbines": Plan.WINDRAD, "power_poles": Plan.STROMMAST
}
const DISMANTLE_TIME := 1.5
var target: Node2D
var dismantle_time := 0.0
const CHECK_INTERVAL = 0.25
const MIN_SUPPORT = 0.60
const FOUNDATION_DAMAGE = 20.0

const REPAIR_AMOUNT = 25.0
const REPAIR_REACH = 48.0

# Kohlekraftwerk: Werte fuer das Gebaeude, nicht fuer den Stromerzeuger.
const COAL_MAX_HEALTH = 200.0
const COAL_FOUNDATION_HALF_WIDTH = 40
const COAL_REPAIR_ITEM = 4 # Ziegel

const BATTERY_MAX_HEALTH = 100.0
const BATTERY_FOUNDATION_HALF_WIDTH = 20
const BATTERY_REPAIR_ITEM = 0 # Stein

const PUMP_MAX_HEALTH = 100.0
const PUMP_FOUNDATION_HALF_WIDTH = 16
const PUMP_REPAIR_ITEM = 0 # Stein, gleiche Item-ID wie Batterie-Reparatur

var building_states: Dictionary = {}
var particles: Array = []
var idle_particles: Array[Dictionary] = []

var check_timer := 0.0
var support_tick := 0
var changed_ground := {}
var checked_origins := {}

func mark_ground(p: Vector2i, _solid: bool):
	changed_ground[p/128] = true

func needs_check(building: Node2D, origin: Vector2i) -> bool:
	if checked_origins.get(building) != origin:
		return true
	var tier: int = world.simulation_tier(building.position)
	var interval := 1 if tier == 0 else (4 if tier == 1 else 8)
	if (support_tick+origin.x) % interval == 0:
		return true
	if not changed_ground.is_empty():
		var a := (origin-Vector2i(64,0))/128
		var b := (origin+Vector2i(64,3))/128
		for x in range(a.x,b.x+1):
			for y in range(a.y,b.y+1):
				if changed_ground.has(Vector2i(x,y)):
					return true
	return false

var status_text := ""
var status_timer := 0.0

@onready var world = get_parent()
@onready var player = world.get_node("Player")
@onready var terrain = world.get_node("Terrain")
@onready var build_manager = world.get_node("BuildManager")


func _ready():
	z_index = 5
	terrain.solidity_changed.connect(mark_ground)


var last_feet := Vector2.INF
var last_dead := false
var had_effects := false

func _process(delta):

	if is_instance_valid(target):
		if not get_window().has_focus() or not Bindings.held(KEY_X) or get_viewport().gui_get_hovered_control():
			cancel_dismantle()
		else:
			advance_dismantle(delta, get_global_mouse_position())
	check_timer += delta

	if check_timer >= CHECK_INTERVAL:

		var elapsed = check_timer
		check_timer = 0.0

		register_buildings()
		update_buildings(elapsed)
		queue_redraw()

	status_timer = maxf(0.0, status_timer - delta)

	update_particles(delta)

	var effects := is_instance_valid(target) or not particles.is_empty() or status_timer > 0
	if effects or had_effects or last_feet != player.global_position or last_dead != player.is_dead:
		queue_redraw()
	last_feet = player.global_position
	last_dead = player.is_dead
	had_effects = effects


# Neue Gebaeude automatisch registrieren
func register_buildings():

	for building in get_tree().get_nodes_in_group(
		"buildings"
	):

		if building.is_queued_for_deletion():
			continue

		if building_states.has(building):
			continue

		var max_health := 100.0

		if building.is_in_group("defenses"):
			max_health = [150.0,240.0,70.0][building.model]
		elif building.is_in_group("workshops"):
			max_health = 150.0
		elif building.is_in_group("coal_power_plants"):
			max_health = COAL_MAX_HEALTH
		elif building.is_in_group("batteries"):
			max_health = BATTERY_MAX_HEALTH
		elif building.is_in_group("water_pumps"):
			max_health = PUMP_MAX_HEALTH

		building_states[building] = {
			"health": max_health,
			"max_health": max_health,
			"support": 1.0
		}


# Zustand aller Gebaeude aktualisieren
func update_buildings(delta: float):
	support_tick += 1
	# Keep only currently registered buildings.
	var current := {}

	for building in building_states.keys():

		if not is_instance_valid(building):
			building_states.erase(building)
			continue

		if building.is_queued_for_deletion():
			building_states.erase(building)
			continue

		var state: Dictionary = building_states[building]

		var origin := Vector2i(terrain.to_local(building.global_position).floor())
		current[building] = origin
		if needs_check(building,origin):
			state["support"] = calculate_support(building)

		# Schaden bei fehlendem Fundament
		if state["support"] < MIN_SUPPORT:

			state["health"] = maxf(
				0.0,
				state["health"]
				- FOUNDATION_DAMAGE * delta
			)

		if state["health"] <= 0.0:
			destroy_building(building)


	checked_origins = current
	changed_ground.clear()

# Fundament pruefen
func calculate_support(building: Node2D) -> float:

	var half_width := 12 if building.is_in_group("wind_turbines") else 32

	if building.is_in_group("defenses"):
		half_width = building.WIDTHS[building.model]
	elif building.is_in_group("workshops"):
		half_width = 36
	elif building.is_in_group("coal_power_plants"):
		half_width = COAL_FOUNDATION_HALF_WIDTH
	elif building.is_in_group("batteries"):
		half_width = BATTERY_FOUNDATION_HALF_WIDTH
	elif building.is_in_group("water_pumps"):
		half_width = PUMP_FOUNDATION_HALF_WIDTH

	var origin = terrain.to_local(
		building.global_position
	)

	var px = floori(origin.x)
	var py = floori(origin.y)

	var supported := 0
	var samples := 0

	for x in range(
		px - half_width,
		px + half_width + 1,
		2
	):

		samples += 1

		var solid_pixels := 0

		for y in range(py, py + 4):

			if terrain.is_solid(x, y):
				solid_pixels += 1

		if solid_pixels >= 3:
			supported += 1

	return float(supported) / float(samples)


# Tastatursteuerung
func plan_id(node) -> int:
	if node.is_in_group("warehouses") and node.bulk_only:
		return Plan.SCHUETTGUTLAGER
	if node.is_in_group("defenses"):
		return Plan.WACHTURM + node.model
	if node.is_in_group("settlements"):
		return Plan.RATHAUS + node.model - node.HALL if node.model >= node.HALL else Plan.WOHNHAUS + node.model
	if node.is_in_group("fluid_stations"):
		return Plan.WASSERTANK + node.kind
	if node.is_in_group("transport"):
		if node.mode == RigMode.LINING:
			return Plan.STOLLEN
		if node.mode == RigMode.TRACK:
			return Plan.SCHIENE
		if node.mode == RigMode.SORTER:
			return Plan.SORTIERER
		if node.mode == RigMode.LOADER:
			return Plan.LADESTATION
		return Plan.AUFZUG + node.mode
	if node.is_in_group("factories"):
		return node.Production.MODELS[node.model]
	if node.is_in_group("coal_power_plants") and node.generator:
		return Plan.GENERATOR
	for group in GROUP_PLAN:
		if node.is_in_group(group):
			return GROUP_PLAN[group]
	return -1

func find_target(point: Vector2) -> Node2D:
	if player.is_dead or player.inventory_open or is_instance_valid(player.inside) or player.carried_item or player.selected_slot != 3 or build_manager.build_mode:
		return null
	var closest: Node2D
	var distance := INF
	for group in ["buildings", "transport", "power_poles", "fluid_stations"]:
		for node in get_tree().get_nodes_in_group(group):
			if node.is_queued_for_deletion() or plan_id(node) < 0 or player.global_position.distance_to(node.global_position) > REPAIR_REACH:
				continue
			var offset: Vector2 = point - node.global_position
			var width := 36 if group == "buildings" else 14
			var height := 85 if group == "buildings" else 38
			if node.is_in_group("defenses"):
				width = node.WIDTHS[node.model]
				height = node.HEIGHTS[node.model]
			elif node.is_in_group("mine_sections"):
				width = 24
				height = 5 if node.mode == RigMode.TRACK else 26
				if node.mode == RigMode.LINING and offset.y > -5 and get_tree().get_nodes_in_group("rails").any(func(rail): return not rail.is_queued_for_deletion() and rail.position == node.position):
					continue
			elif group == "transport" and node.mode == 0:
				height = 64
				width = 23
			if absf(offset.x) <= width and offset.y >= -height and offset.y <= 4 and offset.length() < distance:
				closest = node
				distance = offset.length()
	return closest

func cancel_dismantle():
	target = null
	dismantle_time = 0.0

func advance_dismantle(delta: float, point: Vector2):
	if not is_instance_valid(target) or find_target(point) != target:
		cancel_dismantle()
		return
	var partner = world.get_node_or_null("Partner")
	if partner and partner.inside == target:
		show_status("Gebäude besetzt")
		cancel_dismantle()
		return
	if (target.is_in_group("workshops") or target.is_in_group("factories")) and target.production_active:
		show_status("Produktion läuft")
		cancel_dismantle()
		return
	if target.is_in_group("fluid_stations") and target.amount > 0:
		show_status("Tank zuerst leeren")
		cancel_dismantle()
		return
	dismantle_time += delta
	if dismantle_time >= DISMANTLE_TIME:
		var building := target
		cancel_dismantle()
		destroy_building(building, true)

func _input(event):
	if event is InputEventKey and not event.pressed and Bindings.logical(event) == KEY_X:
		cancel_dismantle()
	if player.inventory_open or is_instance_valid(player.inside):
		return

	if player.is_dead:
		return

	if player.selected_slot != 3:
		return

	if build_manager.build_mode:
		return

	if event is InputEventKey:

		if event.pressed and not event.echo:

			if Bindings.logical(event) == KEY_X and not get_viewport().gui_get_hovered_control():
				cancel_dismantle()
				target = find_target(get_global_mouse_position())
				if not target:
					show_status("Auf ein nahes Gebäude zeigen")
			if Bindings.logical(event) == KEY_R:
				repair_nearest_building()


# Naechstes Gebaeude suchen
func find_nearest_building() -> Node2D:

	var nearest: Node2D = null
	var nearest_distance := REPAIR_REACH

	for building in building_states.keys():

		if not is_instance_valid(building):
			continue

		if building.is_queued_for_deletion():
			continue

		var distance = player.global_position.distance_to(
			building.global_position
		)

		if distance <= nearest_distance:

			nearest = building
			nearest_distance = distance

	return nearest


# Reparatur
func repair_nearest_building(building = null):

	if is_instance_valid(player.carried_item):

		show_status("Haende nicht frei")
		return

	if building == null:
		building = find_nearest_building()

	if not is_instance_valid(building):

		show_status("Kein Gebaeude in Reichweite")
		return

	var state: Dictionary = building_states[building]

	if state["health"] >= state["max_health"]:

		show_status("Gebaeude unbeschaedigt")
		return

	if calculate_support(building) < MIN_SUPPORT:

		show_status("Fundament fehlt")
		return

	var material_type := 11 if building.is_in_group("wind_turbines") else 2

	if building.is_in_group("workshops"):
		material_type = 3
	elif building.is_in_group("coal_power_plants"):
		material_type = COAL_REPAIR_ITEM
	elif building.is_in_group("batteries"):
		material_type = BATTERY_REPAIR_ITEM
	elif building.is_in_group("water_pumps"):
		material_type = PUMP_REPAIR_ITEM

	var warehouse = find_repair_material(
		building,
		material_type
	)

	var unlimited: bool = world.rules.mode == world.rules.SANDBOX
	if not unlimited and not is_instance_valid(warehouse):

		show_missing_repair_material(material_type)
		return

	# Nur nach erfolgreicher Abbuchung reparieren.
	if not unlimited and not warehouse.change_stock(material_type, -1):
		show_missing_repair_material(material_type)
		return

	# Lebensenergie wiederherstellen
	state["health"] = minf(
		state["max_health"],
		state["health"] + REPAIR_AMOUNT
	)

	warehouse.queue_redraw()

	show_status("Gebaeude repariert")

	var repair_color := Color("#D6A579")

	if material_type == COAL_REPAIR_ITEM:
		repair_color = Color("#B75E43")
	elif material_type == BATTERY_REPAIR_ITEM:
		repair_color = Color("#A9A9A9")

	create_particles(
		building.global_position + Vector2(0, -20),
		repair_color,
		8
	)


func show_missing_repair_material(material_type: int):

	match material_type:
		11:
			show_status("1 Werkzeug fehlt")

		2:
			show_status("1 Holz fehlt")

		3:
			show_status("1 Brett fehlt")

		COAL_REPAIR_ITEM:
			show_status("1 Ziegel fehlt")

		BATTERY_REPAIR_ITEM:
			show_status("1 Stein fehlt")


# Reparaturmaterial suchen
func find_repair_material(
	building: Node2D,
	material_type: int
) -> Node2D:

	var nearest: Node2D = null
	var nearest_distance := INF

	for warehouse in get_tree().get_nodes_in_group(
		"warehouses"
	):

		if warehouse.is_queued_for_deletion():
			continue

		if warehouse.get_stock(material_type) <= 0:
			continue

		var distance = building.global_position.distance_to(
			warehouse.global_position
		)

		if distance < nearest_distance:

			nearest = warehouse
			nearest_distance = distance

	return nearest


# Gebaeude zerstoeren
func destroy_building(building: Node2D, manual := false):

	# Verhindert doppelte Bergung beim erneuten Aufruf.
	if not is_instance_valid(building) or building.is_queued_for_deletion():
		return

	var origin = building.global_position
	var is_coal_plant := building.is_in_group("coal_power_plants")
	var is_battery := building.is_in_group("batteries")
	var is_water_pump := building.is_in_group("water_pumps")

	# Lagerbestand retten
	if building.is_in_group("warehouses"):
		if building.cargo >= 0:
			spawn_salvage(building.cargo, origin)

		for type in building.ITEM_NAMES.size():

			var amount = building.get_stock(type)

			for i in range(amount):
				var item = spawn_salvage(type, origin)
				if type == 13:
					item.charge = building.charges[i]

		# Baumaterial zurueckgewinnen
		spawn_salvage(2, origin)
		spawn_salvage(2, origin)
		spawn_salvage(0, origin)

	elif building.is_in_group("factories"):
		for i in building.RECIPES[building.model].size():
			for unit in building.stock[i]:
				spawn_salvage(building.RECIPES[building.model][i].output, origin)

	# Fertige Waren der Werkstatt retten
	elif building.is_in_group("workshops"):

		for i in range(building.stored_planks):
			spawn_salvage(3, origin)

		for i in range(building.stored_bricks):
			spawn_salvage(4, origin)

		for i in range(building.stored_bars):
			spawn_salvage(5, origin)

		# Baumaterial zurueckgewinnen
		spawn_salvage(3, origin)
		spawn_salvage(3, origin)
		spawn_salvage(0, origin)
		spawn_salvage(0, origin)

	# Kraftwerk: unverbrannten Kohlevorrat und einen Teil der Baukosten retten.
	elif is_coal_plant:

		for i in range(building.stored_coal):
			spawn_salvage(building.fuel_item(), origin)

		var cost: Dictionary = build_manager.PLANS[plan_id(building)][1]
		for id in cost:
			for i in range(int(cost[id]/2)):
				spawn_salvage(id,origin)

	# Batterie: ein Teil der Baumaterialien bleibt erhalten.
	# Gespeicherte Energie geht beim Einsturz verloren.
	elif is_battery:

		spawn_salvage(0, origin)
		spawn_salvage(4, origin)

	# Wasserpumpe: ein Stein und ein Brett bleiben als Bergungsmaterial.
	# Die Leitungen gehoeren zur Pumpe und werden mit ihr entfernt.
	elif is_water_pump:

		spawn_salvage(0, origin)
		spawn_salvage(3, origin)

	# Bei weiteren Bauplänen die Hälfte je Material abrunden.
	if manual and not (building.is_in_group("warehouses") or building.is_in_group("workshops") or is_coal_plant):
		var recipe: Dictionary = build_manager.PLANS[plan_id(building)][1]
		for id in recipe:
			for i in floori(recipe[id] * 0.5):
				spawn_salvage(id, origin)

	# Einsturzpartikel
	var debris_color := Color("#A57849")

	if is_coal_plant:
		debris_color = Color("#B75E43")
	elif is_battery or is_water_pump:
		debris_color = Color("#777B80")

	create_particles(
		origin + Vector2(0, -25),
		debris_color,
		35
	)

	create_particles(
		origin + Vector2(0, -20),
		Color("#A9A9A9"),
		20
	)

	building_states.erase(building)

	if building.is_in_group("fluid_stations"):
		building.detach()
	if building.is_in_group("mine_sections") and building.mode == building.Mode.LINING:
		get_parent().get_node("Nature").events.check_later(Vector2i(building.position) + Vector2i.UP*12)
	building.queue_free()

	if building.is_in_group("power_producers") or building.is_in_group("power_consumers") or is_battery or building.is_in_group("power_poles"):
		# KabelManager ignoriert zur Loeschung vorgemerkte Anlagen.
		# Netz sofort neu berechnen; _exit_tree meldet das Objekt ab.
		var cable_manager = world.get_node_or_null("CableManager")

		if is_instance_valid(cable_manager):
			if cable_manager.selected_connection == building:
				cable_manager.selected_connection = null
			cable_manager.remove_invalid_cables()
			cable_manager.update_networks()

	show_status("Abgebaut" if manual else "Gebäude eingestürzt")


# Gegenstaende beim Einsturz erzeugen
func spawn_salvage(type: int, origin: Vector2):

	var spawn_pos = origin + Vector2(
		randf_range(-20.0, 20.0),
		randf_range(-40.0, -12.0)
	)

	var local_pos = terrain.to_local(spawn_pos)

	# Freien Platz oberhalb suchen
	for attempt in range(80):

		var blocked := false

		var px = floori(local_pos.x)
		var py = floori(local_pos.y)

		for x in range(px - 5, px + 6):
			for y in range(py - 5, py + 6):

				if terrain.is_solid(x, y):
					blocked = true
					break

			if blocked:
				break

		if not blocked:
			break

		local_pos.y -= 2.0

	spawn_pos = terrain.to_global(local_pos)

	return world.spawn_item(
		type,
		spawn_pos,
		Vector2(
			randf_range(-70.0, 70.0),
			randf_range(-120.0, -40.0)
		)
	)


# Staub und Holzsplitter erzeugen
func create_particles(
	origin: Vector2,
	color: Color,
	amount: int
):

	for i in roundi(amount*world.particle_density):

		var part: Dictionary = idle_particles.pop_back() if not idle_particles.is_empty() else {}
		part.position = origin + Vector2(
				randf_range(-25.0, 25.0),
				randf_range(-20.0, 20.0)
			)
		part.velocity = Vector2(
				randf_range(-90.0, 90.0),
				randf_range(-100.0, 20.0)
			)
		part.life = randf_range(0.5, 1.5)
		part.color = color
		part.size = randf_range(2.0, 5.0)
		particles.append(part)


func update_particles(delta: float):

	for i in range(particles.size() - 1, -1, -1):

		var particle: Dictionary = particles[i]

		particle["life"] -= delta

		if particle["life"] <= 0.0:

			if idle_particles.size() < 256:
				idle_particles.append(particle)
			particles[i] = particles.back()
			particles.pop_back()
			continue

		particle["velocity"] += Vector2(
			0,
			180.0 * delta
		)

		particle["position"] += (
			particle["velocity"] * delta
		)


func show_status(content: String):

	status_text = content
	status_timer = 2.5


# Anzeigen und Beschaedigungen zeichnen
func _draw():
	if is_instance_valid(target) and not target.is_queued_for_deletion():
		var marker := to_local(target.global_position) - Vector2(40,54)
		var label: String = build_manager.PLANS[plan_id(target)][0]
		draw_rect(Rect2(marker,Vector2(80,18)),Color("#202830ee"))
		draw_string(ThemeDB.fallback_font,marker+Vector2(0,10),label,HORIZONTAL_ALIGNMENT_CENTER,80,8)
		draw_rect(Rect2(marker+Vector2(0,14),Vector2(80*dismantle_time/DISMANTLE_TIME,4)),Color("#ff825a"))

	for building in building_states.keys():

		if not is_instance_valid(building):
			continue

		var state: Dictionary = building_states[building]

		var health_ratio = (
			state["health"] / state["max_health"]
		)
		var near: bool = building.global_position.distance_squared_to(player.global_position) < 128*128
		if not near and health_ratio > 0.75:
			continue
		var pos = to_local(building.global_position)

		if building.is_in_group("coal_power_plants"):
			draw_coal_damage(pos, health_ratio)
		elif building.is_in_group("batteries"):
			draw_battery_damage(pos, health_ratio)
		elif building.is_in_group("water_pumps"):
			draw_pump_damage(pos, health_ratio)
		else:
			draw_damage(pos, health_ratio)

		if near and preload("res://ui/building_display.gd").in_front(building, player):

			if building.is_in_group("batteries"):
				# Oberhalb des kleinen Gehaeuses, getrennt von der Ladeanzeige.
				draw_health_bar(pos, health_ratio, state["support"], 40.0, -40.0)
			elif building.is_in_group("water_pumps"):
				draw_health_bar(pos, health_ratio, state["support"], 32.0, -33.0)
			else:
				draw_health_bar(
					pos,
					health_ratio,
					state["support"]
				)

	# Einsturzpartikel
	for particle in particles:

		var color: Color = particle["color"]

		color.a = clampf(
			particle["life"],
			0.0,
			1.0
		)

		var size: float = particle["size"]

		draw_rect(
			Rect2(
				to_local(particle["position"]),
				Vector2(size, size)
			),
			color
		)

	# Statusmeldung beim Spieler
	if status_timer > 0.0:

		var pos = to_local(
			player.global_position
		)

		var font = ThemeDB.fallback_font

		var text_width = font.get_string_size(
			status_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			9
		).x

		draw_rect(
			Rect2(
				pos + Vector2(
					-text_width / 2.0 - 4,
					-45
				),
				Vector2(text_width + 8, 15)
			),
			Color("#202830EE")
		)

		draw_string(
			font,
			pos + Vector2(
				-text_width / 2.0,
				-34
			),
			status_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			9,
			Color.WHITE
		)


# Risse im Gebaeude
func draw_damage(
	pos: Vector2,
	health_ratio: float
):

	var crack_color = Color("#44352A")

	if health_ratio <= 0.75:

		draw_polyline(
			PackedVector2Array([
				pos + Vector2(-25, -35),
				pos + Vector2(-18, -28),
				pos + Vector2(-24, -20),
				pos + Vector2(-17, -12)
			]),
			crack_color,
			1.5
		)

	if health_ratio <= 0.50:

		draw_polyline(
			PackedVector2Array([
				pos + Vector2(25, -35),
				pos + Vector2(17, -27),
				pos + Vector2(26, -19),
				pos + Vector2(19, -8)
			]),
			crack_color,
			2.0
		)

	if health_ratio <= 0.25:

		draw_polyline(
			PackedVector2Array([
				pos + Vector2(0, -55),
				pos + Vector2(8, -46),
				pos + Vector2(2, -39),
				pos + Vector2(14, -34)
			]),
			crack_color,
			2.0
		)


# Risse in der Ziegelwand und am Schornstein des Kraftwerks.
func draw_coal_damage(pos: Vector2, health_ratio: float):

	var crack_color := Color("#512E25")

	if health_ratio <= 0.75:

		draw_polyline(
			PackedVector2Array([
				pos + Vector2(-36, -36),
				pos + Vector2(-32, -31),
				pos + Vector2(-37, -23),
				pos + Vector2(-33, -15)
			]),
			crack_color,
			1.5
		)

	if health_ratio <= 0.50:

		draw_polyline(
			PackedVector2Array([
				pos + Vector2(14, -36),
				pos + Vector2(21, -32),
				pos + Vector2(17, -25),
				pos + Vector2(22, -19)
			]),
			crack_color,
			2.0
		)

	if health_ratio <= 0.25:

		draw_polyline(
			PackedVector2Array([
				pos + Vector2(21, -65),
				pos + Vector2(31, -59),
				pos + Vector2(24, -53),
				pos + Vector2(35, -47)
			]),
			crack_color,
			2.0
		)


# Kleine Risse passend zum Batterie-Gehaeuse.
func draw_battery_damage(pos: Vector2, health_ratio: float):

	var crack_color := Color("#272A2E")

	if health_ratio <= 0.75:
		draw_polyline(PackedVector2Array([
			pos + Vector2(-17, -31),
			pos + Vector2(-12, -23),
			pos + Vector2(-16, -18)
		]), crack_color, 1.5)

	if health_ratio <= 0.50:
		draw_polyline(PackedVector2Array([
			pos + Vector2(16, -31),
			pos + Vector2(10, -23),
			pos + Vector2(15, -16)
		]), crack_color, 1.5)

	if health_ratio <= 0.25:
		draw_polyline(PackedVector2Array([
			pos + Vector2(-15, -13),
			pos + Vector2(-7, -9),
			pos + Vector2(-10, -5)
		]), crack_color, 2.0)


# Risse im kompakten Wasserpumpen-Gehaeuse.
func draw_pump_damage(pos: Vector2, health_ratio: float):

	var crack_color := Color("#272A2E")

	if health_ratio <= 0.75:
		draw_polyline(PackedVector2Array([
			pos + Vector2(-13, -27),
			pos + Vector2(-9, -23),
			pos + Vector2(-13, -18)
		]), crack_color, 1.5)

	if health_ratio <= 0.50:
		draw_polyline(PackedVector2Array([
			pos + Vector2(13, -27),
			pos + Vector2(9, -21),
			pos + Vector2(13, -15)
		]), crack_color, 1.5)

	if health_ratio <= 0.25:
		draw_polyline(PackedVector2Array([
			pos + Vector2(-12, -9),
			pos + Vector2(-6, -6),
			pos + Vector2(1, -8)
		]), crack_color, 2.0)


# Gebaeude-Lebensanzeige
func draw_health_bar(
	pos: Vector2,
	health_ratio: float,
	support: float,
	bar_width: float = 60.0,
	bar_y: float = -5.0
):

	var bar_pos = pos + Vector2(-bar_width / 2.0, bar_y)

	var bar_color = Color("#4CAF50")

	if health_ratio <= 0.25:
		bar_color = Color("#D9534F")

	elif health_ratio <= 0.60:
		bar_color = Color("#E3AD40")

	draw_rect(
		Rect2(bar_pos, Vector2(bar_width, 4)),
		Color("#333333")
	)

	draw_rect(
		Rect2(
			bar_pos,
			Vector2(bar_width * health_ratio, 4)
		),
		bar_color
	)

	if support < MIN_SUPPORT:

		draw_string(
			ThemeDB.fallback_font,
			pos + Vector2(-29, 10),
			"Fundament fehlt!",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			7,
			Color("#FF5555")
		)

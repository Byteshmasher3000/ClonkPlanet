extends Node2D

const Station = preload("res://buildings/fluid_station.gd")
var fluid := 0
var dragged_end := -1
var inlet_link := false
var outlet_link := false
@onready var nature = $"../Nature"

func cycle_fluid():
	select_fluid((fluid + 1) % Station.NAMES.size())

func select_fluid(index: int):
	if fluid == index:
		return
	fluid = index
	irrigating = false
	stop_pumping("Aus")
	message_timer = 0.0
	if enabled:
		update_pump()
	queue_redraw()

const POWER_DEMAND = 40.0
const PIXELS_PER_SECOND = 120.0
const CHECK_INTERVAL = 0.10
const MAX_TRANSFER_PER_STEP = 24
const MAX_HOSE_LENGTH = 400.0
const SPRAY_RADIUS := 65.0
const SPRAY_POWER := 15.0
const SPRAY_RATE := 30.0
var irrigating := false

const INTAKE_RADIUS = 12
const OUTLET_RADIUS = 4

# Beim Spawnen werden die bisherigen Testanschluesse voreingestellt.
const INTAKE_OFFSET = Vector2(-34, -7)
const OUTLET_OFFSET = Vector2(30, -44)

const INTAKE_PORT = Vector2(-7, -7)
const OUTLET_PORT = Vector2(7, -12)

var enabled := false:
	set(value):
		enabled = value
		set_physics_process(value)
var pumping := false
var requested_power := 0.0
var check_timer := 0.0
var transfer_credit := 0.0
var status_text := "Aus"
var rotor_angle := 0.0

# Endpunkte sind Terrain-Pixelkoordinaten, damit sie an ihrer Position bleiben.
var intake_position := Vector2i.ZERO
var outlet_position := Vector2i.ZERO

var player_nearby := false
var message_text := ""
var message_timer := 0.0
var message_error := false

var intake_offsets: Array[Vector2i] = []
var outlet_offsets: Array[Vector2i] = []

@onready var world = get_parent()
@onready var player = world.get_node("Player")
@onready var terrain = world.get_node("Terrain")
@onready var water = world.get_node_or_null("Water")
@onready var power_manager = world.get_node_or_null("PowerManager")


func _ready():
	set_physics_process(enabled)
	add_to_group("devices")
	add_to_group("water_pumps")
	add_to_group("power_consumers")

	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	intake_offsets = make_circle_offsets(INTAKE_RADIUS)
	outlet_offsets = make_circle_offsets(OUTLET_RADIUS)

	intake_position = terrain_pixel_at(to_global(INTAKE_OFFSET))
	outlet_position = terrain_pixel_at(to_global(OUTLET_OFFSET))

	# Zunaechst eindeutig unverbunden, bis CableManager ein Netz zuordnet.
	if is_instance_valid(power_manager):
		power_manager.register_consumer(self, 0.0, -1)

	queue_redraw()


func _exit_tree():
	if is_instance_valid(power_manager):
		power_manager.unregister_object(self)


# Vorberechnete Suchpositionen: vom Mittelpunkt nach aussen.
func make_circle_offsets(radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []

	for ring in range(radius + 1):
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):

				if maxi(absi(dx), absi(dy)) != ring:
					continue

				if dx * dx + dy * dy <= radius * radius:
					result.append(Vector2i(dx, dy))

	return result


func switch_mode():
	irrigating = not irrigating
	if irrigating:
		fluid = 0
	stop_pumping("Aus")
	message_timer = 0.0
	check_timer = 0.0
	if enabled:
		update_pump()
	queue_redraw()


func toggle_pump():
	enabled = not enabled
	pumping = false
	transfer_credit = 0.0
	check_timer = 0.0
	message_timer = 0.0

	if enabled:
		status_text = "Bereit"
		update_pump()
	else:
		status_text = "Aus"
		set_requested_power(0.0)

	queue_redraw()


# Maus- und Weltposition sicher in Terrain-Pixel umrechnen.
func terrain_pixel_at(global_pos: Vector2) -> Vector2i:
	var pos: Vector2 = terrain.to_local(global_pos)
	return Vector2i(floori(pos.x), floori(pos.y))


func pixel_to_pump_local(pos: Vector2i) -> Vector2:
	return to_local(terrain.to_global(Vector2(pos)))


# Die sichtbare Leitung und die Reichweitenpruefung benutzen
# dieselben Anschlusspunkte am Pumpengehaeuse.
func get_hose_length(pos: Vector2i, is_intake: bool) -> float:
	var port := INTAKE_PORT if is_intake else OUTLET_PORT
	return port.distance_to(pixel_to_pump_local(pos))


func endpoint_error(pos: Vector2i, is_intake: bool) -> String:
	var station = Station.at(get_tree(),pos,true)
	if station:
		pos = station.port()
	if not terrain.is_inside(pos.x, pos.y):
		return "Ausserhalb Welt"

	if get_hose_length(pos, is_intake) > MAX_HOSE_LENGTH:
		return "Leitung zu lang!"

	if terrain.is_solid(pos.x, pos.y):
		return "Fester Untergrund"

	var other := outlet_position if is_intake else intake_position
	var min_distance := INTAKE_RADIUS + OUTLET_RADIUS

	if pos.distance_squared_to(other) <= min_distance * min_distance:
		return "Punkte zu nah"

	return ""


func show_message(content: String, is_error: bool):
	message_text = content
	message_timer = 2.5
	message_error = is_error
	queue_redraw()


# F2 = Einlass, F3 = Auslass. Ein ungueltiger Versuch laesst
# den bereits vorhandenen Leitungspunkt unveraendert.
func set_hose_endpoint(is_intake: bool, target: Vector2i):
	var error := endpoint_error(target, is_intake)

	if not error.is_empty():
		show_message(error, true)
		return

	# Bei einer gueltigen Aenderung alten Pumpfortschritt verwerfen.
	# Dadurch kann keine gespeicherte Arbeitszeit auf die neue Leitung
	# uebertragen werden.
	var station = Station.at(get_tree(),target,true)
	if station:
		target = station.port()
	if is_intake:
		inlet_link = station != null
		intake_position = target
	else:
		outlet_link = station != null
		outlet_position = target

	pumping = false
	transfer_credit = 0.0
	check_timer = 0.0
	set_requested_power(0.0)

	if enabled:
		update_pump()
	else:
		status_text = "Aus"

	show_message("Rohr angeschlossen" if station else ("Einlass gesetzt" if is_intake else "Auslass gesetzt"), false)


# Auch eine ausgeschaltete Pumpe muss ihre Bedienhinweise anzeigen,
# sobald der Spieler in die Naehe kommt.
func _process(delta):
	message_timer = maxf(0.0, message_timer - delta)

	var nearby_now: bool = player.inside == self

	if (enabled and world.simulation_tier(position) == 0) or nearby_now or nearby_now != player_nearby:
		queue_redraw()

	player_nearby = nearby_now


# Nur bei vorhandenen Pumpbedingungen Leistung anfordern.
func set_requested_power(value: float):
	if is_equal_approx(requested_power, value):
		return

	requested_power = value

	if is_instance_valid(power_manager):
		power_manager.set_demand(self, requested_power)
		# Das Netz wird sofort geplant. Energie wird ausschliesslich
		# im Physikprozess des PowerManagers verrechnet.
		power_manager.update_power_networks()


func _physics_process(delta):
	if not enabled:
		return

	if not is_instance_valid(power_manager) or not is_instance_valid(water):
		status_text = "System fehlt"
		pumping = false
		transfer_credit = 0.0
		set_requested_power(0.0)
		return

	# Nur bereits verstrichene Zeit mit Stromversorgung auf die Pumpmenge buchen.
	if requested_power > 0.0 and power_manager.has_power(self):
		transfer_credit = minf(
			transfer_credit + (SPRAY_RATE if irrigating else PIXELS_PER_SECOND) * delta,
			float(MAX_TRANSFER_PER_STEP)
		)
	else:
		transfer_credit = 0.0
		pumping = false

	check_timer += delta

	if check_timer >= CHECK_INTERVAL:
		check_timer = 0.0
		update_pump()

	if pumping:
		rotor_angle += delta * 8.0


func get_intake_center() -> Vector2i:
	return intake_position


func get_outlet_center() -> Vector2i:
	return outlet_position


# Ausschliesslich einen kleinen Bereich um den Einlass abfragen.
func find_intake_pixels(center: Vector2i, limit: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []

	# Sitzt die Leitung im festen Terrain, ist der Einlass blockiert.
	if not terrain.is_inside(center.x, center.y):
		return result
	if terrain.is_solid(center.x, center.y):
		return result

	for offset in intake_offsets:

		var pos: Vector2i = center + offset

		if (fluid == 0 and water.has_water(pos.x, pos.y)) or (fluid != 0 and nature.fluids.get(pos) == fluid):

			result.append(pos)

			if result.size() >= limit:
				break

	return result


# Nur freie, befuellbare Positionen um den Auslass sammeln.
func find_outlet_pixels(center: Vector2i, limit: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []

	if not terrain.is_inside(center.x, center.y):
		return result
	if terrain.is_solid(center.x, center.y):
		return result

	for offset in outlet_offsets:

		var pos: Vector2i = center + offset

		if water.can_flow_to(pos):

			result.append(pos)

			if result.size() >= limit:
				break

	return result


func stop_pumping(reason: String):
	status_text = reason
	pumping = false
	transfer_credit = 0.0
	set_requested_power(0.0)


func update_pump():
	pumping = false

	if not enabled:
		stop_pumping("Aus")
		return

	if not is_instance_valid(water) or not is_instance_valid(power_manager):
		stop_pumping("System fehlt")
		return

	var intake := get_intake_center()
	var outlet := get_outlet_center()

	if get_hose_length(intake, true) > MAX_HOSE_LENGTH or get_hose_length(outlet, false) > MAX_HOSE_LENGTH:
		stop_pumping("Leitung zu lang!")
		return

	if not terrain.is_inside(intake.x, intake.y) or terrain.is_solid(intake.x, intake.y):
		stop_pumping("Einlass blockiert")
		return

	if not terrain.is_inside(outlet.x, outlet.y) or terrain.is_solid(outlet.x, outlet.y):
		stop_pumping("Auslass blockiert")
		return

	# Einlass und Auslass duerfen sich nicht ueberlappen.
	if intake.distance_squared_to(outlet) <= (INTAKE_RADIUS + OUTLET_RADIUS) * (INTAKE_RADIUS + OUTLET_RADIUS):
		stop_pumping("Punkte zu nah")
		return

	var count := mini(floori(transfer_credit), MAX_TRANSFER_PER_STEP)
	var search_count := maxi(1, count)

	var source_station = Station.at(get_tree(),intake) if inlet_link else null
	var sink_station = Station.at(get_tree(),outlet) if outlet_link else null
	if (inlet_link and not source_station) or (outlet_link and not sink_station):
		stop_pumping("Anschluss fehlt")
		return
	var inputs: Array = source_station.tanks(fluid) if source_station else []
	var outputs: Array = sink_station.tanks(fluid) if sink_station else []
	if (inlet_link and inputs.is_empty()) or (outlet_link and outputs.is_empty()):
		stop_pumping("Ventil zu oder falscher Tank")
		return
	for tank in inputs:
		if tank in outputs:
			stop_pumping("Gleicher Tank")
			return
	var sources: Array[Vector2i] = []
	if inlet_link:
		for tank in inputs:
			for i in mini(tank.amount,search_count-sources.size()):
				sources.append(tank.port())
	else:
		sources = find_intake_pixels(intake, search_count)

	if sources.is_empty():
		stop_pumping("Kein " + Station.NAMES[fluid])
		return

	if irrigating:
		if outlet_link:
			stop_pumping("Freien Sprühpunkt wählen")
			return
		water_saplings(sources, outlet, count)
		return

	var targets: Array[Vector2i] = []
	if outlet_link:
		while targets.size() < search_count:
			var before := targets.size()
			for tank in outputs:
				if tank.amount + targets.count(tank.port()) < Station.CAPACITY:
					targets.append(tank.port())
				if targets.size() == search_count:
					break
			if before == targets.size():
				break
	else:
		if inlet_link:
			var space: int = water.MAX_WATER_PIXELS - water.water_pixels.size() if fluid == 0 else nature.MAX_FLUIDS - nature.fluids.size()
			search_count = mini(space,search_count)
		if search_count > 0:
			targets = find_outlet_pixels(outlet, search_count)

	if targets.is_empty():
		stop_pumping("Auslass voll")
		return

	set_requested_power(POWER_DEMAND)

	if not power_manager.has_power(self):
		stop_flow_without_power()
		return

	if count <= 0:
		status_text = "Bereit"
		return

	var move_count := mini(count, mini(sources.size(), targets.size()))
	var moved_count := 0

	for i in range(move_count):

		var source: Vector2i = sources[i]
		var target: Vector2i = targets[i]

		if not inlet_link and not outlet_link and fluid == 0:
			water.move_water(source,target)
		else:
			take_unit(source)
			if outlet_link:
				var tank = Station.at(get_tree(),target)
				tank.amount += 1
				tank.queue_redraw()
			elif fluid == 0:
				water.add_water(target.x,target.y)
			else:
				nature.fluids[target] = fluid
				nature.register_fluid(target)
		moved_count += 1

	transfer_credit = maxf(0.0, transfer_credit - moved_count)

	if moved_count > 0:
		pumping = true
		status_text = "Pumpt " + Station.NAMES[fluid]

	# Nicht genutzte Arbeit verwerfen, wenn eine Seite bereits leer/voll ist.
	if move_count < count or moved_count < move_count:

		transfer_credit = 0.0

		if sources.size() < count:
			stop_pumping("Kein " + Station.NAMES[fluid])
		elif targets.size() < count:
			stop_pumping("Auslass voll")
		else:
			stop_pumping("Warte auf Wasser")


func take_unit(source: Vector2i):
	if inlet_link:
		var tank = Station.at(get_tree(),source)
		tank.amount -= 1
		tank.queue_redraw()
	elif fluid == 0:
		water.remove_water(source.x,source.y)
	else:
		nature.erase_fluid(source)
		nature.wake_fluids(source)
		water.activate_incoming(source)


func water_saplings(sources: Array[Vector2i], outlet: Vector2i, count: int):
	var trees: Array[Node2D] = []
	for tree in get_tree().get_nodes_in_group("trees"):
		if tree.is_cut or tree.is_falling or tree.growth >= 1.0 or tree.is_queued_for_deletion():
			continue
		var root := terrain_pixel_at(tree.global_position)
		if root.distance_to(outlet) <= SPRAY_RADIUS:
			trees.append(tree)
	if trees.is_empty():
		stop_pumping("Keine Setzlinge im Radius")
		return
	set_requested_power(SPRAY_POWER)
	if not power_manager.has_power(self):
		stop_flow_without_power()
		return
	var used := mini(count, sources.size())
	if used == 0:
		status_text = "Bereit"
		return
	# Wasser wird von den Wurzeln aufgenommen. Pro 300 Pixeln kommt
	# ein voller Wachstumszyklus hinzu, verteilt auf alle Setzlinge.
	for i in used:
		take_unit(sources[i])
	transfer_credit -= used
	for tree in trees:
		tree.growth = minf(1.0, tree.growth + used / (300.0 * trees.size()))
	pumping = true
	status_text = "Giesst %d Setzlinge" % trees.size()


func stop_flow_without_power():
	status_text = "Kein Strom"
	transfer_credit = 0.0


func draw_flow(start: Vector2, finish: Vector2):
	var steps := maxi(1, ceili(start.distance_to(finish) / 14.0))
	for i in steps:
		var t := (i + fmod(rotor_angle * 0.35, 1.0)) / steps
		draw_circle(start.lerp(finish, t), 1.3, Color("#96fbff"))


func _draw():
	var inlet := get_local_mouse_position() if dragged_end == 0 else pixel_to_pump_local(intake_position)
	var outlet := get_local_mouse_position() if dragged_end == 1 else pixel_to_pump_local(outlet_position)

	# Frei gelegte, geradlinige Schlauchleitungen.
	# Die Laenge entspricht exakt der geprueften Anschlussdistanz.
	draw_line(INTAKE_PORT, inlet, Color("#303238"), 5.0)
	draw_line(INTAKE_PORT, inlet, Station.COLORS[fluid], 3.0)
	draw_line(OUTLET_PORT, outlet, Color("#303238"), 5.0)
	draw_line(OUTLET_PORT, outlet, Station.COLORS[fluid], 3.0)

	if pumping:
		draw_flow(inlet, INTAKE_PORT)
		draw_flow(OUTLET_PORT, outlet)
		if irrigating:
			for i in 28:
				var t := fmod(rotor_angle * 0.17 + i * 0.618, 1.0)
				var dx := sin(i * 5.19) * SPRAY_RADIUS
				var drop := outlet + Vector2(dx * t, 8.0 * t - 95.0 * t * (1.0 - t))
				draw_line(drop, drop + Vector2(dx, 190 * t - 87).normalized() * 2.5, Color("#a2efff"), 1.0)
	if irrigating and player_nearby:
		draw_arc(outlet, SPRAY_RADIUS, 0, TAU, 48, Color("#8aecc3"), 1.0)

	draw_set_transform(Vector2.ZERO, 0, Vector2(0.5, 0.5))
	# Sockel und Pumpengehaeuse
	draw_rect(Rect2(-16, -4, 32, 4), Color("#777B80"))
	draw_rect(Rect2(-14, -28, 28, 24), Color("#50555B"))
	draw_rect(Rect2(-14, -28, 28, 3), Color("#AEB3B8"))
	draw_rect(Rect2(-14, -28, 28, 24), Color("#303238"), false, 1.0)

	# Rotoranzeige
	draw_circle(Vector2(-6, -15), 6, Color("#303238"))

	for i in range(3):
		var angle := rotor_angle + i * TAU / 3.0
		var direction := Vector2(cos(angle), sin(angle))
		draw_line(Vector2(-6, -15), Vector2(-6, -15) + direction * 5.0, Color("#7098AA"), 2.0)

	# Kabelanschluss und Betriebsleuchte
	draw_circle(Vector2(0, -16), 4, Color("#34383E"))
	draw_circle(Vector2(0, -16), 2, Color("#E7C56D"))

	var lamp := Color("#777B80")

	if pumping:
		lamp = Color("#4CAF50")
	elif enabled:
		lamp = Color("#E7C56D")

	draw_circle(Vector2(8, -24), 2.5, lamp)

	draw_set_transform(Vector2.ZERO)
	# Endpunkte bleiben sichtbar, auch wenn die Pumpe aus ist.
	draw_circle(inlet, 3.0, Color("#4299D9"))
	draw_circle(outlet, 3.0, Color("#287FC3"))

	if player_nearby and preload("res://ui/building_display.gd").in_front(self, player):

		draw_arc(inlet, float(INTAKE_RADIUS), 0.0, TAU, 28, Color("#4299D9"), 1.0)
		draw_arc(outlet, float(OUTLET_RADIUS + 2), 0.0, TAU, 18, Color("#7EC8FF"), 1.0)

		var font = ThemeDB.fallback_font
		draw_string(font, inlet + Vector2(-16, -16), "Einlass", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
		draw_string(font, outlet + Vector2(-14, -9), "Auslass", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)

extends Node2D

const POWER_DEMAND = 40.0
const PIXELS_PER_SECOND = 120.0
const CHECK_INTERVAL = 0.10
const MAX_TRANSFER_PER_STEP = 24
const INTERACTION_REACH = 48.0
const MAX_HOSE_LENGTH = 160.0

const INTAKE_RADIUS = 12
const OUTLET_RADIUS = 4

# Beim Spawnen werden die bisherigen Testanschluesse voreingestellt.
const INTAKE_OFFSET = Vector2(-34, -7)
const OUTLET_OFFSET = Vector2(30, -44)

const INTAKE_PORT = Vector2(-14, -14)
const OUTLET_PORT = Vector2(14, -24)

var enabled := false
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
	add_to_group("buildings")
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


# Nur die naechstgelegene Pumpe soll auf die Bedienung reagieren.
func is_active_pump() -> bool:
	if player.is_dead:
		return false

	var nearest: Node2D = null
	var nearest_distance := INTERACTION_REACH

	for pump in get_tree().get_nodes_in_group("water_pumps"):

		if pump.is_queued_for_deletion():
			continue

		var distance: float = player.global_position.distance_to(pump.global_position)

		if distance <= INTERACTION_REACH and (nearest == null or distance < nearest_distance):
			nearest = pump
			nearest_distance = distance

	return nearest == self


func _input(event):
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	if event.keycode != KEY_F2 and event.keycode != KEY_F3 and event.keycode != KEY_F10:
		return

	if not is_active_pump():
		return

	match event.keycode:

		KEY_F2:
			set_hose_endpoint(true)

		KEY_F3:
			set_hose_endpoint(false)

		KEY_F10:
			toggle_pump()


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
func set_hose_endpoint(is_intake: bool):
	var target := terrain_pixel_at(get_global_mouse_position())
	var error := endpoint_error(target, is_intake)

	if not error.is_empty():
		show_message(error, true)
		return

	# Bei einer gueltigen Aenderung alten Pumpfortschritt verwerfen.
	# Dadurch kann keine gespeicherte Arbeitszeit auf die neue Leitung
	# uebertragen werden.
	if is_intake:
		intake_position = target
	else:
		outlet_position = target

	pumping = false
	transfer_credit = 0.0
	check_timer = 0.0
	set_requested_power(0.0)

	if enabled:
		update_pump()
	else:
		status_text = "Aus"

	show_message("Einlass gesetzt" if is_intake else "Auslass gesetzt", false)


# Auch eine ausgeschaltete Pumpe muss ihre Bedienhinweise anzeigen,
# sobald der Spieler in die Naehe kommt.
func _process(delta):
	message_timer = maxf(0.0, message_timer - delta)

	var nearby_now := is_active_pump()

	if enabled or nearby_now or nearby_now != player_nearby:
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
			transfer_credit + PIXELS_PER_SECOND * delta,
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

		if water.has_water(pos.x, pos.y):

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

	var sources := find_intake_pixels(intake, search_count)

	if sources.is_empty():
		stop_pumping("Kein Wasser")
		return

	var targets := find_outlet_pixels(outlet, search_count)

	if targets.is_empty():
		stop_pumping("Auslass voll")
		return

	set_requested_power(POWER_DEMAND)

	if not power_manager.has_power(self):
		status_text = "Kein Strom"
		transfer_credit = 0.0
		return

	if count <= 0:
		status_text = "Bereit"
		return

	var move_count := mini(count, mini(sources.size(), targets.size()))
	var moved_count := 0

	for i in range(move_count):

		var source: Vector2i = sources[i]
		var target: Vector2i = targets[i]

		# Erneut pruefen und den vorhandenen Wasserpixel verschieben.
		# Es wird kein zusaetzliches Wasser erzeugt, auch am Wasserlimit nicht.
		if water.has_water(source.x, source.y) and water.can_flow_to(target):
			water.move_water(source, target)
			moved_count += 1

	transfer_credit = maxf(0.0, transfer_credit - moved_count)

	if moved_count > 0:
		pumping = true
		status_text = "Pumpt Wasser"

	# Nicht genutzte Arbeit verwerfen, wenn eine Seite bereits leer/voll ist.
	if move_count < count or moved_count < move_count:

		transfer_credit = 0.0

		if sources.size() < count:
			stop_pumping("Kein Wasser")
		elif targets.size() < count:
			stop_pumping("Auslass voll")
		else:
			stop_pumping("Warte auf Wasser")


func _draw():
	var inlet := pixel_to_pump_local(intake_position)
	var outlet := pixel_to_pump_local(outlet_position)

	# Frei gelegte, geradlinige Schlauchleitungen.
	# Die Laenge entspricht exakt der geprueften Anschlussdistanz.
	draw_line(INTAKE_PORT, inlet, Color("#303238"), 5.0)
	draw_line(INTAKE_PORT, inlet, Color("#7098AA"), 3.0)
	draw_line(OUTLET_PORT, outlet, Color("#303238"), 5.0)
	draw_line(OUTLET_PORT, outlet, Color("#7098AA"), 3.0)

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

	# Endpunkte bleiben sichtbar, auch wenn die Pumpe aus ist.
	draw_circle(inlet, 3.0, Color("#4299D9"))
	draw_circle(outlet, 3.0, Color("#287FC3"))

	if player_nearby:

		draw_arc(inlet, float(INTAKE_RADIUS), 0.0, TAU, 28, Color("#4299D9"), 1.0)
		draw_arc(outlet, float(OUTLET_RADIUS + 2), 0.0, TAU, 18, Color("#7EC8FF"), 1.0)

		var font = ThemeDB.fallback_font
		draw_string(font, inlet + Vector2(-16, -16), "Einlass", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
		draw_string(font, outlet + Vector2(-14, -9), "Auslass", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)

		draw_pump_display()


func draw_pump_display():
	var font = ThemeDB.fallback_font
	var color := Color("#BFC3C9")
	var display_status := status_text

	if pumping:
		color = Color("#4CAF50")
	elif enabled:
		color = Color("#E7C56D")

	if message_timer > 0.0:
		display_status = message_text
		color = Color("#D9534F") if message_error else Color("#4CAF50")

	# Links neben der Pumpe, im sichtbaren Bereich bei der bisherigen Kamera.
	if not preload("res://ui/building_display.gd").place(self, Rect2(-108, -126, 116, 70)):
		return
	draw_rect(Rect2(-108, -126, 116, 70), Color("#202830EE"))
	draw_rect(Rect2(-108, -126, 116, 70), Color("#E7C56D"), false, 1.0)

	draw_string(font, Vector2(-102, -115), "Wasserpumpe", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
	draw_string(font, Vector2(-102, -104), display_status, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, color)
	draw_string(font, Vector2(-102, -93), "Bedarf: " + str(roundi(requested_power)) + " E", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#E7C56D"))
	draw_string(font, Vector2(-102, -82), "F10: Ein / Aus", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
	draw_string(font, Vector2(-102, -71), "F2: Einlass setzen", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#9DD8FC"))
	draw_string(font, Vector2(-102, -60), "F3: Auslass setzen", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#9DD8FC"))

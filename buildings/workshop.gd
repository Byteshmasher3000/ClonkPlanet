extends Node2D

const INTERACTION_REACH = 48.0
const EARTH_PIXELS_PER_UNIT = 100

enum Product {
	BRETTER,
	ZIEGEL,
	GOLDBARREN,
	LORE
}

var stored_planks := 0
var stored_bricks := 0
var stored_bars := 0

var production_active := false
var production_type := Product.BRETTER
var production_timer := 0.0
var production_duration := 1.0

var player_nearby := false
var status_text := "Bereit"

@onready var world = get_parent()
@onready var player = world.get_node("Player")
@onready var power_manager = world.get_node("PowerManager")

var production_powered := false



func _ready():

	add_to_group("buildings")
	add_to_group("workshops")
	add_to_group("power_consumers")

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	power_manager.register_consumer(self, 0.0)

	queue_redraw()



func _exit_tree():
	if is_instance_valid(power_manager):
		power_manager.unregister_object(self)


func get_power_demand() -> float:
	if not production_active:
		return 0.0
	match production_type:
		Product.BRETTER:
			return 20.0
		Product.ZIEGEL:
			return 30.0
		Product.GOLDBARREN:
			return 50.0
		Product.LORE:
			return 60.0
	return 0.0


func refresh_power():
	power_manager.set_demand(self, get_power_demand())
	var cables = world.get_node_or_null("CableManager")
	if is_instance_valid(cables):
		cables.update_networks()
	else:
		power_manager.update_power_networks()
	production_powered = production_active and power_manager.has_power(self)


func _process(delta):
	player_nearby = is_active_workshop()
	production_powered = production_active and power_manager.has_power(self)
	if production_powered:
		production_timer = maxf(0.0, production_timer - delta)
		if production_timer <= 0.0:
			finish_production()
	queue_redraw()


func is_active_workshop() -> bool:

	if player.is_dead:
		return false

	var nearest: Node2D = null
	var nearest_distance := INTERACTION_REACH

	for workshop in get_tree().get_nodes_in_group("workshops"):

		if workshop.is_queued_for_deletion():
			continue

		var distance = player.global_position.distance_to(
			workshop.global_position
		)

		if distance <= INTERACTION_REACH:

			if nearest == null or distance < nearest_distance:

				nearest = workshop
				nearest_distance = distance

	return nearest == self


func _input(event):

	if not is_active_workshop():
		return

	if event is InputEventKey:

		if event.pressed and not event.echo:

			match event.keycode:

				KEY_U:
					start_production(Product.BRETTER)

				KEY_I:
					start_production(Product.ZIEGEL)

				KEY_O:
					start_production(Product.GOLDBARREN)

				KEY_J:
					withdraw_product(3)

				KEY_N:
					withdraw_product(4)

				KEY_M:
					withdraw_product(5)

				KEY_F6:
					start_cart_production()


# Produktion starten
func start_production(type: int):

	if production_active:
		return

	match type:

		Product.BRETTER:

			var warehouse = find_warehouse(1, 0)

			if not is_instance_valid(warehouse):

				status_text = "Holz fehlt"
				return

			warehouse.stored_wood -= 1
			warehouse.queue_redraw()

			production_duration = 3.0
			status_text = "Bretter werden hergestellt"

		Product.ZIEGEL:

			var earth_cost = 2 * EARTH_PIXELS_PER_UNIT

			if player.collected_earth < earth_cost:

				status_text = "Erde fehlt"
				return

			player.collected_earth -= earth_cost

			production_duration = 4.0
			status_text = "Ziegel werden hergestellt"

		Product.GOLDBARREN:

			var warehouse = find_warehouse(0, 2)

			if not is_instance_valid(warehouse):

				status_text = "Gold fehlt"
				return

			warehouse.stored_gold -= 2
			warehouse.queue_redraw()

			production_duration = 6.0
			status_text = "Gold wird verarbeitet"

		_:
			return

	production_type = type
	production_timer = production_duration
	production_active = true
	refresh_power()


# Lagerhaus mit Rohstoffen suchen
func find_warehouse(
	wood_cost: int,
	gold_cost: int
) -> Node2D:

	var nearest: Node2D = null
	var nearest_distance := INF

	for warehouse in get_tree().get_nodes_in_group("warehouses"):

		if warehouse.is_queued_for_deletion():
			continue

		if warehouse.stored_wood < wood_cost:
			continue

		if warehouse.stored_gold < gold_cost:
			continue

		var distance = global_position.distance_to(
			warehouse.global_position
		)

		if distance < nearest_distance:

			nearest = warehouse
			nearest_distance = distance

	return nearest


# Produktion abschliessen
func finish_production():

	match production_type:

		Product.BRETTER:

			stored_planks += 2
			status_text = "2 Bretter fertig"

		Product.ZIEGEL:

			stored_bricks += 2
			status_text = "2 Ziegel fertig"

		Product.GOLDBARREN:

			stored_bars += 1
			status_text = "1 Goldbarren fertig"

		Product.LORE:

			finish_cart_production()

	production_active = false
	production_timer = 0.0
	refresh_power()


# Produktionsfortschritt
func get_progress() -> float:

	if not production_active:
		return 0.0

	return clampf(
		1.0 - production_timer / production_duration,
		0.0,
		1.0
	)


# Fertige Waren entnehmen
func withdraw_product(type: int):

	if is_instance_valid(player.carried_item):

		status_text = "Haende nicht frei"
		return

	match type:

		3:

			if stored_planks <= 0:
				return

			stored_planks -= 1

		4:

			if stored_bricks <= 0:
				return

			stored_bricks -= 1

		5:

			if stored_bars <= 0:
				return

			stored_bars -= 1

		_:
			return

	var spawn_pos = (
		player.global_position
		+ Vector2(player.facing * 12, -14)
	)

	var item = world.spawn_item(
		type,
		spawn_pos
	)

	item.pick_up(player)
	player.carried_item = item

	status_text = "Ware entnommen"

	queue_redraw()


# Lore herstellen
func start_cart_production():

	if production_active:
		return

	var nearest: Node2D = null
	var nearest_distance := INF

	for warehouse in get_tree().get_nodes_in_group("warehouses"):

		if warehouse.is_queued_for_deletion():
			continue

		if warehouse.stored_planks < 4:
			continue

		if warehouse.stored_stone < 2:
			continue

		var distance = global_position.distance_to(
			warehouse.global_position
		)

		if distance < nearest_distance:

			nearest = warehouse
			nearest_distance = distance

	if not is_instance_valid(nearest):

		status_text = "4 Bretter / 2 Stein fehlen"
		return

	nearest.stored_planks -= 4
	nearest.stored_stone -= 2

	nearest.queue_redraw()

	production_type = Product.LORE
	production_duration = 8.0
	production_timer = 8.0
	production_active = true
	refresh_power()

	status_text = "Lore wird gebaut"


# Fertige Lore erzeugen
func finish_cart_production():

	var local_pos = world.terrain.to_local(
		global_position
	)

	var cart = world.spawn_cart(
		roundi(local_pos.x) + 35
	)

	if is_instance_valid(cart):

		status_text = "Lore fertig"

	else:

		status_text = "Kein Untergrund"


# Werkstatt zeichnen
func _draw():

	# Holzwand
	draw_rect(
		Rect2(-36, -36, 72, 36),
		Color("#A57849")
	)

	for y in range(-36, 0, 5):

		draw_line(
			Vector2(-36, y),
			Vector2(36, y),
			Color("#805333"),
			1.0
		)

	# Stuetzbalken
	draw_rect(
		Rect2(-36, -36, 4, 36),
		Color("#67462F")
	)

	draw_rect(
		Rect2(32, -36, 4, 36),
		Color("#67462F")
	)

	# Schornstein
	draw_rect(
		Rect2(19, -63, 9, 30),
		Color("#777B80")
	)

	draw_rect(
		Rect2(17, -65, 13, 4),
		Color("#50555B")
	)

	# Dach
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-42, -34),
			Vector2(0, -58),
			Vector2(42, -34)
		]),
		Color("#67462F")
	)

	draw_line(
		Vector2(-42, -34),
		Vector2(0, -58),
		Color("#98663C"),
		3.0
	)

	draw_line(
		Vector2(0, -58),
		Vector2(42, -34),
		Color("#98663C"),
		3.0
	)

	# Werkstatteingang
	draw_rect(
		Rect2(-12, -27, 24, 27),
		Color("#44352A")
	)

	# Werkbank
	draw_rect(
		Rect2(-10, -13, 20, 4),
		Color("#98663C")
	)

	draw_rect(
		Rect2(-8, -9, 3, 9),
		Color("#67462F")
	)

	draw_rect(
		Rect2(5, -9, 3, 9),
		Color("#67462F")
	)

	# Amboss
	draw_rect(
		Rect2(-6, -17, 12, 4),
		Color("#777B80")
	)

	draw_rect(
		Rect2(-3, -13, 6, 3),
		Color("#50555B")
	)

	# Fenster
	draw_window(Vector2(-28, -25))
	draw_window(Vector2(18, -25))

	# Schild
	draw_rect(
		Rect2(-24, -35, 48, 9),
		Color("#D6A579")
	)

	draw_string(
		ThemeDB.fallback_font,
		Vector2(-20, -28),
		"WERKSTATT",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		7,
		Color("#44352A")
	)

	if production_powered:

		draw_smoke()

	if player_nearby:

		draw_production_display()


func draw_window(pos: Vector2):

	draw_rect(
		Rect2(pos, Vector2(10, 12)),
		Color("#67462F")
	)

	draw_rect(
		Rect2(
			pos + Vector2(2, 2),
			Vector2(6, 8)
		),
		Color("#7098AA")
	)

	draw_line(
		pos + Vector2(5, 2),
		pos + Vector2(5, 10),
		Color("#67462F"),
		1.0
	)

	draw_line(
		pos + Vector2(2, 6),
		pos + Vector2(8, 6),
		Color("#67462F"),
		1.0
	)


# Rauch waehrend der Produktion
func draw_smoke():

	var time = Time.get_ticks_msec() / 1000.0

	for i in range(3):

		var progress = fposmod(
			time * 0.7 + i / 3.0,
			1.0
		)

		var pos = Vector2(
			23 + progress * 10,
			-68 - progress * 22
		)

		var size = 3.0 + progress * 4.0

		var color = Color(
			0.65,
			0.65,
			0.65,
			1.0 - progress
		)

		draw_rect(
			Rect2(pos, Vector2(size, size)),
			color
		)


# Produktionsmenue
func draw_production_display():
	if not preload("res://ui/building_display.gd").place(self, Rect2(-90, -218, 180, 154)):
		return

	draw_rect(
		Rect2(-90, -218, 180, 154),
		Color("#202830EE")
	)

	draw_rect(
		Rect2(-90, -218, 180, 154),
		Color("#E7C56D"),
		false,
		1.0
	)

	var power_text = "Strom: Leerlauf (0 E)"
	var power_color = Color("#BFC3C9")
	if production_active:
		if production_powered:
			power_text = "Strom: " + str(roundi(get_power_demand())) + " E"
			power_color = Color("#4CAF50")
		else:
			power_text = "Pause: " + str(roundi(get_power_demand())) + " E benoetigt"
			power_color = Color("#D9534F")
	draw_info_line(power_text, -206, power_color)

	draw_info_line(
		"Werkstatt",
		-182,
		Color.WHITE
	)

	draw_info_line(
		"U: Bretter (1 Holz)",
		-170,
		Color("#D6A579")
	)

	draw_info_line(
		"I: Ziegel (2 Erde)",
		-158,
		Color("#D68A6B")
	)

	draw_info_line(
		"O: Barren (2 Gold)",
		-146,
		Color("#EAC65B")
	)

	draw_info_line(
		"F6: Lore (4 Bretter / 2 Stein)",
		-134,
		Color("#BFC3C9")
	)

	draw_info_line(
		"J: Brett " + str(stored_planks),
		-122,
		Color("#D6A579")
	)

	draw_info_line(
		"N: Ziegel " + str(stored_bricks),
		-110,
		Color("#D68A6B")
	)

	draw_info_line(
		"M: Barren " + str(stored_bars),
		-98,
		Color("#EAC65B")
	)

	draw_info_line(
		status_text,
		-86,
		Color.WHITE
	)

	draw_rect(
		Rect2(-84, -79, 168, 9),
		Color("#333333")
	)

	draw_rect(
		Rect2(
			-84,
			-79,
			168 * get_progress(),
			9
		),
		Color("#4CAF50") if production_powered else Color("#D5AD45")
	)


func draw_info_line(
	content: String,
	y: float,
	color: Color
):

	draw_string(
		ThemeDB.fallback_font,
		Vector2(-84, y),
		content,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		9,
		color
	)


extends Node2D

const BUILD_REACH = 32.0

const EARTH_RADIUS = 9
const STONE_RADIUS = 6
const BRICK_RADIUS = 6

const PLACE_INTERVAL = 0.12
const PIXELS_PER_ITEM = 100

var place_timer := 0.0

var stone_buffer := 0
var brick_buffer := 0

var preview_position := Vector2.ZERO
var preview_radius := 9

var show_preview := false

var status_text := ""
var status_timer := 0.0

@onready var world = get_parent()
@onready var player = world.get_node("Player")
@onready var terrain = world.get_node("Terrain")
@onready var build_manager = world.get_node("BuildManager")


func _ready():
	z_index = 8


func _physics_process(delta):

	place_timer = maxf(
		0.0,
		place_timer - delta
	)

	status_timer = maxf(
		0.0,
		status_timer - delta
	)

	show_preview = false

	if player.is_dead or is_instance_valid(player.inside) or get_viewport().gui_get_hovered_control() != null:
		queue_redraw()
		return

	if build_manager.build_mode:
		queue_redraw()
		return

	if is_instance_valid(player.carried_item):
		queue_redraw()
		return

	var left_pressed = Input.is_mouse_button_pressed(
		MOUSE_BUTTON_LEFT
	)

	var right_pressed = Input.is_mouse_button_pressed(
		MOUSE_BUTTON_RIGHT
	)

	# Ziel auf Werkzeugreichweite begrenzen
	var origin = player.global_position + Vector2(0, -12)

	var mouse_pos = get_global_mouse_position()

	preview_position = origin + (
		mouse_pos - origin
	).limit_length(BUILD_REACH)

	# Schaufel: Erde platzieren
	if player.selected_slot == 0:

		if right_pressed and not left_pressed:

			show_preview = true
			preview_radius = EARTH_RADIUS

			if place_timer <= 0.0:

				place_timer = PLACE_INTERVAL

				place_material(
					terrain.MaterialType.ERDE,
					EARTH_RADIUS
				)

	# Maurerkelle
	elif player.selected_slot == 4:

		show_preview = true

		if right_pressed:

			preview_radius = BRICK_RADIUS

			if place_timer <= 0.0:

				place_timer = PLACE_INTERVAL

				place_material(
					terrain.MaterialType.ZIEGEL,
					BRICK_RADIUS
				)

		else:

			preview_radius = STONE_RADIUS

			if left_pressed:

				if place_timer <= 0.0:

					place_timer = PLACE_INTERVAL

					place_material(
						terrain.MaterialType.STEIN,
						STONE_RADIUS
					)

	queue_redraw()


# Material pixelweise platzieren
func place_material(
	material: int,
	radius: int
):

	var local_target = terrain.to_local(
		preview_position
	)

	var cx = floori(local_target.x)
	var cy = floori(local_target.y)

	var placed := 0

	for y in range(cy + radius, cy - radius - 1, -1):

		for x in range(cx - radius, cx + radius + 1):

			if not terrain.is_inside(x, y):
				continue

			if Vector2(x, y).distance_to(
				local_target
			) > radius:
				continue

			# Nur freie Pixel auffuellen
			if terrain.is_solid(x, y):
				continue

			# Spieler nicht einmauern
			if overlaps_player(x, y):
				continue

			# Gegenstaende nicht einmauern
			if overlaps_item(x, y):
				continue

			# Material muss an festem Boden anliegen
			if not has_solid_neighbor(x, y):
				continue

			# Material bezahlen
			if not consume_material(material):

				if placed == 0:
					show_status("Material fehlt")

				return

			terrain.set_terrain_material(
				x,
				y,
				material
			)

			placed += 1

	if placed > 0:

		show_status(
			str(placed) + " Pixel platziert"
		)


# Pruefen, ob ein Pixel festen Kontakt hat
func has_solid_neighbor(x: int, y: int) -> bool:

	return (
		terrain.is_solid(x - 1, y)
		or terrain.is_solid(x + 1, y)
		or terrain.is_solid(x, y - 1)
		or terrain.is_solid(x, y + 1)
	)


# Spieler vor Einmauern schuetzen
func overlaps_player(x: int, y: int) -> bool:

	var local_player = terrain.to_local(
		player.global_position
	)

	var player_x = floori(local_player.x)
	var player_y = floori(local_player.y)

	return (
		x >= player_x - player.HALF_WIDTH - 1
		and x <= player_x + player.HALF_WIDTH + 1
		and y >= player_y - player.BODY_HEIGHT - 1
		and y < player_y
	)


# Gegenstaende vor Einmauern schuetzen
func overlaps_item(x: int, y: int) -> bool:

	for item in get_tree().get_nodes_in_group("items"):

		if item.is_queued_for_deletion():
			continue

		var pos = terrain.to_local(
			item.global_position
		)

		if absf(pos.x - x) <= 6.0:
			if absf(pos.y - y) <= 6.0:
				return true

	return false


# Material verbrauchen
func consume_material(material: int) -> bool:

	match material:

		terrain.MaterialType.ERDE:

			if player.collected_earth <= 0:
				return false

			player.collected_earth -= 1

			return true

		terrain.MaterialType.STEIN:

			if stone_buffer <= 0:

				if not take_from_warehouse(0):
					return false

				stone_buffer += PIXELS_PER_ITEM

			stone_buffer -= 1

			return true

		terrain.MaterialType.ZIEGEL:

			if brick_buffer <= 0:

				if not take_from_warehouse(4):
					return false

				brick_buffer += PIXELS_PER_ITEM

			brick_buffer -= 1

			return true

	return false


# Material aus dem naechsten Lager entnehmen
func take_from_warehouse(type: int) -> bool:

	var nearest: Node2D = null
	var nearest_distance := INF

	for warehouse in get_tree().get_nodes_in_group(
		"warehouses"
	):

		if warehouse.is_queued_for_deletion():
			continue

		if warehouse.get_stock(type) <= 0:
			continue

		var distance = player.global_position.distance_to(
			warehouse.global_position
		)

		if distance < nearest_distance:

			nearest_distance = distance
			nearest = warehouse

	if not is_instance_valid(nearest):
		return false

	nearest.change_stock(type, -1)

	nearest.queue_redraw()

	return true


func show_status(content: String):

	status_text = content
	status_timer = 1.5


# Vorschau und Materialanzeige
func _draw():
	if is_instance_valid(player.inside):
		return

	if show_preview:

		var pos = to_local(preview_position)

		var color = Color("#D6A579")

		if player.selected_slot == 4:

			if Input.is_mouse_button_pressed(
				MOUSE_BUTTON_RIGHT
			):
				color = Color("#D68A6B")
			else:
				color = Color("#BFC3C9")

		draw_circle(
			pos,
			float(preview_radius),
			Color(color.r, color.g, color.b, 0.15)
		)

		draw_arc(
			pos,
			float(preview_radius),
			0.0,
			TAU,
			32,
			color,
			1.0
		)

	if player.selected_slot == 4 and not player.is_dead:

		var pos = to_local(
			player.global_position
		)

		draw_rect(
			Rect2(
				pos + Vector2(-60, -65),
				Vector2(120, 27)
			),
			Color("#202830EE")
		)

		draw_string(
			ThemeDB.fallback_font,
			pos + Vector2(-55, -54),
			"Stein: " + str(stone_buffer) + " px",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			9,
			Color("#BFC3C9")
		)

		draw_string(
			ThemeDB.fallback_font,
			pos + Vector2(-55, -43),
			"Ziegel: " + str(brick_buffer) + " px",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			9,
			Color("#D68A6B")
		)

	if status_timer > 0.0 and not player.is_dead:

		var pos = to_local(
			player.global_position
		)

		draw_string(
			ThemeDB.fallback_font,
			pos + Vector2(-40, -76),
			status_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			9,
			Color.WHITE
		)

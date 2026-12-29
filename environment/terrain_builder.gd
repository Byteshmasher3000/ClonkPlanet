
extends Node2D

const BUILD_REACH = 32.0

const EARTH_RADIUS = 9
const STONE_RADIUS = 6
const BRICK_RADIUS = 6

const PLACE_INTERVAL = 0.12
const PIXELS_PER_ITEM = 100

var place_timer := 0.0
var pour_time := 0.0
var pour_start := Vector2.ZERO
var pour_end := Vector2.ZERO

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


var planting_spot := Vector2i(-1, -1)


func planting_target(pointer: Vector2) -> Vector2i:
	var invalid := Vector2i(-1, -1)
	var mouse := Vector2i(terrain.to_local(pointer).floor())
	var origin: Vector2 = terrain.to_local(player.global_position) + Vector2(0, -12)
	for offset in range(13):
		for sign_y in [1, -1]:
			var p := mouse + Vector2i(0, offset * sign_y)
			if terrain.get_terrain_material(p.x, p.y) not in [terrain.MaterialType.GRAS, terrain.MaterialType.ERDE]:
				continue
			if terrain.is_solid(p.x, p.y - 1) or origin.distance_to(Vector2(p)) > BUILD_REACH:
				continue
			for h in range(1, 41):
				if terrain.is_solid(p.x, p.y - h):
					return invalid
			var root_pos: Vector2 = terrain.to_global(Vector2(p))
			for tree in get_tree().get_nodes_in_group("trees"):
				if not tree.is_cut and tree.global_position.distance_to(root_pos) < 22:
					return invalid
			for group in ["buildings", "wind_turbines", "coal_power_plants", "water_pumps", "batteries"]:
				for building in get_tree().get_nodes_in_group(group):
					var delta_pos: Vector2 = building.global_position - root_pos
					if absf(delta_pos.x) < 55 and absf(delta_pos.y) < 75:
						return invalid
			return p
	return invalid


func _unhandled_input(event):
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_RIGHT:
		return
	if player.inventory_open or player.is_dead or is_instance_valid(player.inside) or build_manager.build_mode:
		return
	if not player.carried_item or player.carried_item.item_type != player.ITEM_SAPLING:
		return
	get_viewport().set_input_as_handled()
	plant_seedling(get_global_mouse_position())


func plant_seedling(pointer: Vector2):
	if not player.carried_item or player.carried_item.item_type != player.ITEM_SAPLING:
		return
	var p := planting_target(pointer)
	if p.x < 0:
		show_status("Freie Erde in Reichweite erforderlich")
		return
	var tree = world.spawn_tree(p.x, p.y)
	tree.growth = 0.15
	player.consume_slot(player.hand)
	show_status("Setzling gepflanzt")


func _physics_process(delta):
	planting_spot = Vector2i(-1, -1)
	pour_time = maxf(0, pour_time - delta)

	place_timer = maxf(
		0.0,
		place_timer - delta
	)

	status_timer = maxf(
		0.0,
		status_timer - delta
	)

	show_preview = false

	if player.inventory_open or player.is_dead or is_instance_valid(player.inside) or get_viewport().gui_get_hovered_control() != null:
		queue_redraw()
		return

	if build_manager.build_mode:
		queue_redraw()
		return

	if player.carried_item and player.carried_item.item_type == player.ITEM_SAPLING:
		planting_spot = planting_target(get_global_mouse_position())
		queue_redraw()
		return

	if player.carried_item and player.carried_item.item_type != player.ITEM_EARTH:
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
	if player.selected_slot == 0 or player.carried_item:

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
	var center := Vector2.ZERO

	for y in range(cy + radius, cy - radius - 1, -1):

		for index in range(radius * 2 + 1):
			# Erde von der Mitte nach aussen aufschuetten.
			var x: int = cx - radius + index
			if material == terrain.MaterialType.ERDE:
				var offset: int = (index + 1) >> 1
				x = cx + (offset if index % 2 else -offset)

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
					show_status("Keine Erde im Inventar" if material == terrain.MaterialType.ERDE else "Material fehlt")
				elif material == terrain.MaterialType.ERDE:
					start_pour(center / placed)
				return

			terrain.set_terrain_material(
				x,
				y,
				material
			)

			placed += 1
			if material == terrain.MaterialType.ERDE:
				center += Vector2(x, y)
				if placed >= 60:
					start_pour(center / placed)
					return

	if material == terrain.MaterialType.ERDE:
		if placed > 0:
			start_pour(center / placed)
		return
	if placed > 0:

		show_status(
			str(placed) + " Pixel platziert"
		)


func start_pour(center: Vector2):
	status_timer = 0.0
	pour_time = PLACE_INTERVAL
	pour_start = player.global_position + Vector2(0, -13)
	pour_end = terrain.to_global(center)
	player.facing = 1 if pour_end.x >= pour_start.x else -1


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
	var guest = world.get_node_or_null("Partner")
	if guest and absf(guest.position.x-x) <= guest.HALF_WIDTH+1 and y < guest.position.y and y >= guest.position.y-guest.BODY_HEIGHT-1:
		return true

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

		if item.is_queued_for_deletion() or item.carrier:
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
	if world.rules.mode == world.rules.SANDBOX:
		return material in [terrain.MaterialType.ERDE,terrain.MaterialType.STEIN,terrain.MaterialType.ZIEGEL]

	match material:

		terrain.MaterialType.ERDE:

			if player.fill_pixels <= 0:
				if not player.consume_items(player.ITEM_EARTH, 1):
					return false
				player.fill_pixels = player.EARTH_PIXELS
			player.fill_pixels -= 1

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

	if pour_time > 0.0 and not player.is_dead:
		var start := to_local(pour_start)
		var finish := to_local(pour_end)
		for i in 6:
			var t := clampf((1.0 - pour_time / PLACE_INTERVAL) * 1.5 - i * 0.1, 0, 1)
			var chip := start.lerp(finish, t)
			chip.y -= 4.0 * t * (1.0 - t) * (6 + i)
			chip.x += (i - 2.5) * 2.0 * t
			draw_rect(Rect2(chip.round(), Vector2(2, 2)), Color("#e0a468") if i % 2 else Color("#99552a"))

	if planting_spot.x >= 0:
		var root := to_local(terrain.to_global(Vector2(planting_spot)))
		draw_line(root - Vector2(6, 0), root + Vector2(6, 0), Color("#bafa80"), 2)
		draw_line(root, root - Vector2(0, 9), Color("#bafa80"), 2)
		draw_circle(root - Vector2(0, 10), 4, Color("#91dc56cc"))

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

	if player.selected_slot == 4 and not player.is_dead and not player.carried_item:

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

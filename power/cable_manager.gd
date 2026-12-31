
extends Node2D

const MAX_CABLE_LENGTH = 300.0
const INTERACTION_REACH = 40.0
const CONNECTION_RADIUS = 18.0
const CABLE_SLOT = 5

var cables: Array[Dictionary] = []
var wire_layers: Array[Node2D] = []
var endpoints := PackedVector2Array()
var post_columns := {}
var preview_visible := false

var selected_connection: Node2D = null

var status_text := ""
var status_timer := 0.0

var network_timer := 0.0

@onready var world = get_parent()
@onready var player = $"../Player"
@onready var terrain = $"../Terrain"
@onready var power = $"../PowerManager"


func _ready():

	z_index = 1

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	terrain.solidity_changed.connect(on_support_changed)


func on_support_changed(cell: Vector2i, _solid: bool):
	if post_columns.has(cell.x):
		for layer in wire_layers:
			layer.queue_redraw()


func refresh_wires(force := false):
	# Auch verschobene Geräte, geladene und synchronisierte Kabel erkennen.
	var changed := endpoints.size() != cables.size() * 2
	if changed:
		endpoints.resize(cables.size() * 2)
	# Getrennte CanvasItems erlauben Godot, unsichtbare Leitungen auszulassen.
	while wire_layers.size() > cables.size():
		var old: Node2D = wire_layers.pop_back()
		old.queue_free()
	while wire_layers.size() < cables.size():
		var layer := Node2D.new()
		layer.show_behind_parent = true
		layer.draw.connect(draw_wire.bind(wire_layers.size()))
		wire_layers.append(layer)
		add_child(layer)
	var i := 0
	for cable in cables:
		var a: Vector2 = get_connection_position(cable.a) if is_instance_valid(cable.a) else Vector2.INF
		var b: Vector2 = get_connection_position(cable.b) if is_instance_valid(cable.b) else Vector2.INF
		if endpoints[i] != a or endpoints[i+1] != b:
			endpoints[i] = a
			endpoints[i+1] = b
			changed = true
		i += 2
	if changed or force:
		post_columns.clear()
		for layer in wire_layers:
			layer.queue_redraw()


func _process(delta):

	status_timer = maxf(
		0.0,
		status_timer - delta
	)

	if player.is_dead or player.selected_slot != CABLE_SLOT:

		selected_connection = null

	network_timer += delta

	if network_timer >= 0.2:

		network_timer = 0.0

		remove_invalid_cables()
		update_networks()

	refresh_wires()
	var preview: bool = player.selected_slot == CABLE_SLOT
	if preview or preview_visible:
		queue_redraw()
	preview_visible = preview


# Alle Stromanschluesse finden
func get_connections() -> Array:

	var connections: Array = []

	for node in get_tree().get_nodes_in_group(
		"power_producers"
	):

		if is_instance_valid(node):
			if not node.is_queued_for_deletion():
				connections.append(node)

	for node in get_tree().get_nodes_in_group(
		"power_consumers"
	):

		if is_instance_valid(node):
			if not node.is_queued_for_deletion():
				if node not in connections:
					connections.append(node)

	for node in get_tree().get_nodes_in_group(
		"power_storages"
	):

		if is_instance_valid(node):
			if not node.is_queued_for_deletion():
				if node not in connections:
					connections.append(node)

	for pole in get_tree().get_nodes_in_group("power_poles"):
		if not pole.is_queued_for_deletion():
			connections.append(pole)
	return connections


# Position eines Stromanschlusses
func get_connection_position(node: Node2D) -> Vector2:

	if node.is_in_group("power_poles"):
		return node.global_position + Vector2(0, -34)
	if node.is_in_group("devices"):
		return node.global_position + Vector2(0, -9 if node.is_in_group("batteries") else -8)
	return node.global_position + Vector2(0, -16)


# Anschluss unter der Maus finden
func find_connection(mouse_pos: Vector2) -> Node2D:

	var nearest: Node2D = null
	var nearest_distance = CONNECTION_RADIUS

	for node in get_connections():

		var pos = get_connection_position(node)

		var distance = mouse_pos.distance_to(pos)

		if distance < nearest_distance:

			nearest = node
			nearest_distance = distance

	return nearest


# Eingaben
func _input(event):
	if is_instance_valid(player.inside):
		return
	if event is InputEventMouseButton and get_viewport().gui_get_hovered_control() != null:
		return

	if player.is_dead:
		return

	if player.selected_slot != CABLE_SLOT:
		return

	if is_instance_valid(player.carried_item):
		return

	if not event is InputEventMouseButton:
		return

	if not event.pressed:
		return

	if event.button_index == MOUSE_BUTTON_LEFT:

		connect_cable()

	elif event.button_index == MOUSE_BUTTON_RIGHT:

		if is_instance_valid(selected_connection):

			selected_connection = null
			show_status("Abgebrochen")

		else:

			remove_nearest_cable()


# Kabel verlegen
func connect_cable(mouse_pos: Vector2 = get_global_mouse_position()):
	var target = find_connection(mouse_pos)

	if target == null:

		show_status("Kein Stromanschluss")
		return

	var target_pos = get_connection_position(target)

	var player_pos = (
		player.global_position + Vector2(0, -12)
	)

	if player_pos.distance_to(target_pos) > INTERACTION_REACH:

		show_status("Anschluss zu weit entfernt")
		return

	if not is_instance_valid(selected_connection):

		selected_connection = target

		show_status("Ersten Anschluss gewaehlt")
		return

	if selected_connection == target:

		selected_connection = null
		return

	var start_pos = get_connection_position(
		selected_connection
	)

	if start_pos.distance_to(target_pos) > MAX_CABLE_LENGTH:

		show_status("Kabel zu kurz")
		return

	for cable in cables:

		if (
			cable["a"] == selected_connection
			and cable["b"] == target
		) or (
			cable["b"] == selected_connection
			and cable["a"] == target
		):

			show_status("Bereits verbunden")
			return

	cables.append({
		"a": selected_connection,
		"b": target
	})

	selected_connection = null

	update_networks()

	show_status("Kabel verbunden")


# Beschaedigte oder ungueltige Kabel entfernen
func remove_invalid_cables():

	for i in range(cables.size() - 1, -1, -1):

		var cable = cables[i]

		if not is_instance_valid(cable["a"]):

			cables.remove_at(i)
			continue

		if not is_instance_valid(cable["b"]):

			cables.remove_at(i)
			continue

		if (
			cable["a"].is_queued_for_deletion()
			or cable["b"].is_queued_for_deletion()
		):

			cables.remove_at(i)


# Kabelkurve berechnen
func get_cable_points(
	start: Vector2,
	end: Vector2,
	canvas: Node2D = null
) -> PackedVector2Array:
	var points := PackedVector2Array([start])
	var spans := clampi(ceili(absf(end.x - start.x) / 82.0), 1, 5)
	for i in range(1, spans):
		var anchor := start.lerp(end, float(i) / spans).round()
		var x := int(anchor.x)
		if canvas:
			post_columns[x] = true
		var y := int(anchor.y)
		# Follow the local floor, including excavated tunnels.
		while y > anchor.y - 36 and terrain.is_solid(x, y):
			y -= 1
		while y < anchor.y + 82 and not terrain.is_solid(x, y):
			y += 1
		if not terrain.is_solid(x, y) or terrain.is_solid(x, y - 1):
			continue
		var height := 42
		for h in range(2, 43):
			if terrain.is_solid(x, y - h):
				height = h - 2
				break
		if height < 16:
			continue
		var top := Vector2(x, y - height)
		points.append(top)
		if canvas:
			preload("res://power/pole.gd").draw_post(canvas, to_local(top), height)
	points.append(end)
	return points




# Kabel mit rechter Maustaste entfernen
func remove_nearest_cable():

	var mouse_pos = get_global_mouse_position()

	var player_pos = (
		player.global_position + Vector2(0, -12)
	)

	if player_pos.distance_to(mouse_pos) > INTERACTION_REACH:

		show_status("Kabel zu weit entfernt")
		return

	var nearest_index := -1
	var nearest_distance := 8.0

	for i in range(cables.size()):

		var cable = cables[i]

		if not is_instance_valid(cable["a"]):
			continue

		if not is_instance_valid(cable["b"]):
			continue

		var points = get_cable_points(
			get_connection_position(cable["a"]),
			get_connection_position(cable["b"])
		)

		for j in range(points.size() - 1):

			var closest = Geometry2D.get_closest_point_to_segment(
				mouse_pos,
				points[j],
				points[j + 1]
			)

			var distance = mouse_pos.distance_to(closest)

			if distance < nearest_distance:

				nearest_index = i
				nearest_distance = distance

	if nearest_index >= 0:

		cables.remove_at(nearest_index)

		update_networks()

		show_status("Kabel entfernt")


# Zusammenhaengende Stromnetze berechnen
func update_networks():

	var connections = get_connections()

	var visited: Dictionary = {}

	var network_id := 0

	for node in connections:

		if visited.has(node):
			continue

		network_id += 1

		var pending: Array = [node]

		visited[node] = true

		while not pending.is_empty():

			var current = pending.pop_back()

			power.set_network(
				current,
				network_id
			)

			for cable in cables:

				var neighbor = null

				if cable["a"] == current:

					neighbor = cable["b"]

				elif cable["b"] == current:

					neighbor = cable["a"]

				if not is_instance_valid(neighbor):
					continue

				if visited.has(neighbor):
					continue

				visited[neighbor] = true

				pending.append(neighbor)

	power.update_power_networks()


func show_status(content: String):

	status_text = content
	status_timer = 2.0


# Kabel und Anschluesse zeichnen
func draw_wire(index: int):
	if index >= wire_layers.size():
		return
	var i := 2*index
	if not endpoints[i].is_finite() or not endpoints[i+1].is_finite():
		return
	var layer := wire_layers[index]
	var points := get_cable_points(endpoints[i],endpoints[i+1],layer)
	for j in points.size():
		points[j] = to_local(points[j])
	layer.draw_polyline(points,Color("#34383E"),2.0)
	layer.draw_polyline(points,Color("#92734d"),0.65)


func _draw():
	if player.selected_slot != CABLE_SLOT:
		return

	# Anschlusspunkte anzeigen
	for node in get_connections():

		var pos = to_local(
			get_connection_position(node)
		)

		draw_circle(
			pos,
			5.0,
			Color("#34383E")
		)

		draw_circle(
			pos,
			3.0,
			Color("#E7C56D")
		)

	# Kabelvorschau
	if is_instance_valid(selected_connection):

		var start = get_connection_position(
			selected_connection
		)

		var end = get_global_mouse_position()

		var color = Color("#4CAF50")

		if start.distance_to(end) > MAX_CABLE_LENGTH:

			color = Color("#D9534F")

		var points = get_cable_points(
			start,
			end
		)

		var local_points := PackedVector2Array()

		for point in points:

			local_points.append(to_local(point))

		draw_polyline(
			local_points,
			color,
			1.5
		)

	# Statusmeldung
	if status_timer > 0.0:

		draw_string(
			ThemeDB.fallback_font,
			to_local(
				player.global_position
				+ Vector2(-60, -40)
			),
			status_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			10,
			Color.WHITE
		)

extends Node2D

signal wet_changed(pos: Vector2i, wet: bool)

const CHUNK_SIZE = 128
const SIMULATION_INTERVAL = 0.04
const MAX_WATER_PIXELS = 1450000
const MAX_MOVES_PER_STEP = 2048
const STEP_BUDGET_USEC = 3000
const TEST_RADIUS = 12
const MAX_RAIN := 96
var rain := {}

# Oberer Rand fuer die Tiefenabfragen des Shaders am Chunk-Uebergang.
const DEPTH_ROWS := 16
var water_material := ShaderMaterial.new()
var water_quality := 1:
	set(value):
		water_quality = value
		if water_material.shader:
			water_material.set_shader_parameter("quality",value)

# Wasser kann aus genau diesen fuenf Nachbarpositionen
# in einen gerade frei gewordenen Pixel fliessen.
const INCOMING_OFFSETS = [
	Vector2i(-1, -1),
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(-1, 0),
	Vector2i(1, 0)
]

# Alle Wasserpixel bleiben fuer Spieler, Items, Lore und Generator erhalten.
const WaterPages = preload("res://environment/water_pages.gd")
var water_pixels := WaterPages.new()

# Nur Wasserpixel, deren Umgebung sich geaendert hat
# oder die sich gerade bewegen, werden erneut simuliert.
var active_pixels: Dictionary = {}

var chunk_images: Dictionary = {}
var chunk_textures: Dictionary = {}
var sprites := {}
var window := Rect2i()
var sleeping := {}
var last_focus := []
var last_window := Rect2i()
var dirty_chunks: Dictionary = {}

var work_batch := []
var simulation_timer := 0.0
var flow_direction := 1

@onready var nature = $"../Nature"
@onready var terrain = $"../Terrain"


func _ready():
	z_index = -1
	water_material.shader = preload("res://environment/water.gdshader")
	water_material.set_shader_parameter("quality",water_quality)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	terrain.solidity_changed.connect(_on_terrain_solidity_changed)


func _physics_process(delta):
	stream_view(get_canvas_transform().affine_inverse() * get_viewport_rect())
	simulation_timer += delta

	if simulation_timer >= SIMULATION_INTERVAL:
		simulation_timer = 0.0

		if not active_pixels.is_empty() or not sleeping.is_empty():
			simulate_water(nature.simulation_focus())

	# Auch beim Bauen oder Entfernen von ruhendem Wasser
	# muessen geaenderte Texturen aktualisiert werden.
	if not dirty_chunks.is_empty():
		update_chunks()


# Pruefen, ob Wasser vorhanden ist
func has_water(x: int, y: int) -> bool:
	return water_pixels.has(Vector2i(x, y))


# Wasserbelegung zuerst pruefen: gefuellte Pixel brauchen keine Terrain-Abfrage.
func can_flow_to(pos: Vector2i) -> bool:
	return not water_pixels.has(pos) and _passable(pos)


func _passable(pos: Vector2i) -> bool:
	return terrain.is_water_passable(pos.x, pos.y) and not nature.fluids.has(pos)


# Schlafende Abschnitte behalten ihre offenen Bewegungen, bis ein Spieler
# zurückkommt. Die Speicherdatei enthält weiterhin eine gemeinsame Liste.
func reset_activity():
	active_pixels.clear()
	sleeping.clear()
	last_focus.clear()

func pending_positions() -> Array:
	var result := active_pixels.keys()
	for group in sleeping.values():
		result.append_array(group.keys())
	return result

func pending(p: Vector2i) -> bool:
	var key := p/CHUNK_SIZE
	return active_pixels.has(p) or (sleeping.has(key) and sleeping[key].has(p))

func enqueue(p: Vector2i):
	var key := p/CHUNK_SIZE
	if sleeping.has(key):
		if not active_pixels.has(p):
			sleeping[key][p] = true
	else:
		active_pixels[p] = true

func forget(p: Vector2i):
	active_pixels.erase(p)
	var key := p/CHUNK_SIZE
	if sleeping.has(key):
		sleeping[key].erase(p)
		if sleeping[key].is_empty():
			sleeping.erase(key)

func in_range_of_player(key: Vector2i, centers: Array) -> bool:
	for center: Vector2i in centers:
		if key.distance_squared_to(center) <= 64:
			return true
	return centers.is_empty()

func wake_nearby(focus: Array[Vector2]):
	var centers := []
	for pos in focus:
		centers.append(Vector2i(pos)/CHUNK_SIZE)
	if last_focus == centers and last_window == window:
		return
	last_focus = centers
	last_window = window
	for key in sleeping.keys():
		if window.has_point(key) or in_range_of_player(key,centers):
			active_pixels.merge(sleeping[key])
			sleeping.erase(key)

# Einen vorhandenen Wasserpixel fuer die Simulation vormerken.
func activate_water(pos: Vector2i):
	if water_pixels.has(pos):
		enqueue(pos)


# Nur die Nachbarn aktivieren, die in diese Position fliessen koennen.
func activate_incoming(pos: Vector2i):
	if water_pixels.is_empty():
		return
	for offset: Vector2i in INCOMING_OFFSETS:
		var source := pos + offset
		if not water_pixels.has(source):
			continue
		# Auch die neue obere Kante eines Wasserrückens kann abfließen.
		if offset.y != 0 or water_pixels.has(source + Vector2i.UP) or water_pixels.has(source + Vector2i.DOWN):
			enqueue(source)


# Reaktion auf Graben, Bauen und andere Terrain-Aenderungen.
func _on_terrain_solidity_changed(pos: Vector2i, solid: bool):
	if water_pixels.is_empty():
		return

	if solid:
		# Neu gebautes Terrain verdraengt ueberlappendes Wasser,
		# wie in der bisherigen Simulation.
		remove_water(pos.x, pos.y)
	else:
		# Freier Raum kann ruhendes Wasser in Bewegung versetzen.
		activate_incoming(pos)


# Wasser hinzufuegen
func add_water(x: int, y: int, awake := true) -> bool:
	if water_pixels.size() >= MAX_WATER_PIXELS:
		return false

	var pos := Vector2i(x, y)

	if water_pixels.has(pos) or not _passable(pos):
		return false

	water_pixels.add(pos)
	if awake:
		enqueue(pos)
		activate_water(pos + Vector2i.DOWN)
	draw_water_pixel(pos, true)

	return true


func rainfall(x: int, height: int) -> bool:
	if rain.size() >= MAX_RAIN or water_pixels.size() >= MAX_WATER_PIXELS-1024:
		return false
	var y: int = nature.surface[x]
	if y < height or y > 740 or has_water(x,y-1):
		return false
	if not add_water(x,y-height):
		return false
	rain[Vector2i(x,y-height)] = true
	return true


# Nur Niederschlagswasser an der offenen Oberfläche verdunsten lassen.
func evaporate():
	var budget := 6
	for p in rain.keys():
		if not water_pixels.has(p):
			rain.erase(p)
			continue
		if p.y >= nature.surface[p.x]:
			continue
		var top: Vector2i = p
		while water_pixels.has(top+Vector2i.UP):
			top += Vector2i.UP
		# Bei gemischtem Wasser verdunstet oben die Regenmenge.
		if not can_flow_to(top+Vector2i.UP) or nature.temperature(p.x) <= 0:
			continue
		if not rain.has(top):
			rain.erase(p)
		remove_water(top.x,top.y)
		budget -= 1
		if budget == 0:
			break


# Wasser entfernen
func remove_water(x: int, y: int):
	var pos := Vector2i(x, y)

	if not water_pixels.has(pos):
		return

	water_pixels.erase(pos)
	rain.erase(pos)
	forget(pos)
	draw_water_pixel(pos, false)

	# Nachbarwasser kann in die freie Position nachruecken.
	activate_incoming(pos)


# Wasser verschieben. Das Ziel muss vorher mit can_flow_to geprueft werden.
func move_water(from: Vector2i, to: Vector2i):
	if not rain.is_empty() and rain.erase(from):
		rain[to] = true
	water_pixels.erase(from)
	forget(from)

	water_pixels.add(to)
	enqueue(to)
	activate_water(to + Vector2i.DOWN)

	draw_water_pixel(from, false)
	draw_water_pixel(to, true)

	# Nur die frei gewordene Position kann neue Fliesswege oeffnen.
	activate_incoming(from)


# Unter hohem Wasserstand kann der seitliche Strahl mehrere freie
# Pixel zurücklegen. Die durchquerte Strecke muss vollständig offen sein.
func pressure_outlet(pos: Vector2i, first: Vector2i) -> Vector2i:
	var step := first-pos
	var outlet := first
	for i in range(2,7):
		if not water_pixels.has(pos+Vector2i.UP*i):
			break
		var next := outlet+step
		if not can_flow_to(next):
			break
		outlet = next
	return outlet

# Verbundene Schächte: über einen gefüllten Querkanal einen höher
# gelegenen Wasserpixel umverteilen, ohne neues Wasser zu erzeugen.
func pressure_source(surface: Vector2i) -> Vector2i:
	var above := surface+Vector2i.UP
	if not can_flow_to(above):
		return surface
	# Ohne höheres Wasser im Suchbereich kann keine der 13 Tiefen
	# einen Druckausgleich liefern. Häufigster Fall bei flachen Seen.
	var source_y := surface.y - 2
	var higher := false
	for x in range(surface.x-48, surface.x+49):
		if water_pixels.has(Vector2i(x,source_y)):
			higher = true
			break
	if not higher:
		return surface
	for depth in range(0,13):
		var base := surface+Vector2i.DOWN*depth
		if not water_pixels.has(base):
			break
		for side in [-1,1]:
			for distance in range(1,49):
				var bottom := base+Vector2i(side*distance,0)
				if not water_pixels.has(bottom):
					break
				var source := Vector2i(bottom.x,source_y)
				if not water_pixels.has(source):
					continue
				var connected := true
				for y in range(source.y+1,bottom.y):
					if not has_water(source.x,y):
						connected = false
						break
				if connected:
					return source
	return surface

# Über einen flachen Wasserrücken bis zur nächsten tieferen freien Stelle.
# Nur bergab verschieben, damit ein ruhiger Spiegel nicht hin und her pendelt.
func surface_outlet(pos: Vector2i, direction: int) -> Vector2i:
	for side in [direction,-direction]:
		var cursor := pos
		for distance in 48:
			cursor.x += side
			if not can_flow_to(cursor):
				break
			var below := cursor+Vector2i.DOWN
			if water_pixels.has(below):
				continue
			if can_flow_to(below):
				return below
			break
	return pos


# Belegte Ziele direkt überspringen, ohne Funktionsaufruf pro Nachbar.
func get_flow_target(pos: Vector2i) -> Vector2i:
	var target := pos + Vector2i.DOWN
	var water_below: bool = water_pixels.has(target)
	if not water_below and _passable(target):
		return target

	var direction := flow_direction if (pos.x + pos.y) & 1 else -flow_direction
	target = pos + Vector2i(direction, 1)
	if not water_pixels.has(target) and _passable(target):
		return target

	target = pos + Vector2i(-direction, 1)
	if not water_pixels.has(target) and _passable(target):
		return target

	# Ohne Druck von oben pendelt eine freie Oberfläche sonst endlos hin und her.
	if not water_pixels.has(pos + Vector2i.UP):
		if water_below:
			return surface_outlet(pos,direction)
		return pos
	target = pos + Vector2i(direction, 0)
	if not water_pixels.has(target) and _passable(target):
		return pressure_outlet(pos,target)

	target = pos + Vector2i(-direction, 0)
	if not water_pixels.has(target) and _passable(target):
		return pressure_outlet(pos,target)

	# Kein freier Nachbar: dieser Wasserpixel darf schlafen.
	return pos


# Nur aktive Wasserpixel simulieren.
func simulate_water(focus: Array[Vector2] = []):
	wake_nearby(focus)
	if active_pixels.is_empty():
		return

	# Snapshot nur der aktiven Menge, nicht aller Wasserpixel.
	# Nicht bearbeitete Eintraege bleiben fuer den naechsten Schritt erhalten.
	var deadline := Time.get_ticks_usec() + STEP_BUDGET_USEC
	var count := 0
	if active_pixels.size() <= MAX_MOVES_PER_STEP:
		# Bei kleinen Mengen kopiert Godot die Schlüssel direkt in nativem Code.
		work_batch = active_pixels.keys()
		count = work_batch.size()
	else:
		work_batch.resize(MAX_MOVES_PER_STEP)
		for cell: Vector2i in active_pixels:
			work_batch[count] = cell
			count += 1
			if count == MAX_MOVES_PER_STEP or (count % 128 == 0 and Time.get_ticks_usec() >= deadline):
				break

	flow_direction *= -1

	var pressure_budget := 4
	for i in count:
		if i > 0 and i % 8 == 0 and Time.get_ticks_usec() >= deadline:
			break
		var pos: Vector2i = work_batch[i]

		# Danach wird der Pixel nur bei Bewegung oder einer
		# relevanten Aenderung wieder eingetragen.
		active_pixels.erase(pos)

		if not water_pixels.has(pos):
			continue

		var key := pos/CHUNK_SIZE
		if not window.has_point(key) and not in_range_of_player(key,last_focus):
			if not sleeping.has(key):
				sleeping[key] = {}
			sleeping[key][pos] = true
			continue

		var target := get_flow_target(pos)

		if target != pos:
			move_water(pos, target)
		elif pressure_budget > 0 and not water_pixels.has(pos+Vector2i.UP) and water_pixels.has(pos+Vector2i.DOWN):
			pressure_budget -= 1
			var source := pressure_source(pos)
			if source != pos:
				move_water(source,pos+Vector2i.UP)


# Grafik-Chunk erstellen
func create_chunk(key: Vector2i):

	if chunk_images.has(key):
		return

	var image = Image.create(
		CHUNK_SIZE,
		CHUNK_SIZE + DEPTH_ROWS,
		false,
		Image.FORMAT_RGBA8
	)

	image.fill(Color.TRANSPARENT)
	image.blit_rect(water_pixels.image(key),Rect2i(0,0,CHUNK_SIZE,CHUNK_SIZE),Vector2i(0,DEPTH_ROWS))

	var above := key + Vector2i.UP
	if water_pixels.counts.has(above):
		image.blit_rect(water_pixels.image(above), Rect2i(0, CHUNK_SIZE-DEPTH_ROWS, CHUNK_SIZE, DEPTH_ROWS), Vector2i.ZERO)

	chunk_images[key] = image
	if window.has_point(key):
		show_chunk(key)

func stream_view(view: Rect2):
	var first := Vector2i((view.position/CHUNK_SIZE).floor())-Vector2i.ONE
	var last := Vector2i((view.end/CHUNK_SIZE).ceil())+Vector2i.ONE
	var next := Rect2i(first,last-first)
	water_pixels.stream(next)
	if next == window:
		return
	window = next
	for key in sprites.keys():
		if not window.has_point(key):
			sprites[key].queue_free()
			sprites.erase(key)
			chunk_textures.erase(key)
			chunk_images.erase(key)
			dirty_chunks.erase(key)
	for y in range(first.y,last.y):
		for x in range(first.x,last.x):
			var key := Vector2i(x,y)
			if water_pixels.counts.has(key) and not sprites.has(key):
				create_chunk(key)

func show_chunk(key: Vector2i):
	var tex := ImageTexture.create_from_image(chunk_images[key])

	var sprite = Sprite2D.new()

	sprite.centered = false
	sprite.texture = tex
	sprite.region_enabled = true
	sprite.region_rect = Rect2(0, DEPTH_ROWS, CHUNK_SIZE, CHUNK_SIZE)
	sprite.material = water_material

	sprite.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST
	)

	sprite.position = Vector2(
		key.x * CHUNK_SIZE,
		key.y * CHUNK_SIZE
	)

	add_child(sprite)

	sprites[key] = sprite
	chunk_textures[key] = tex


# Einzelnen Wasserpixel zeichnen
func draw_water_pixel(
	pos: Vector2i,
	visible_pixel: bool
):
	wet_changed.emit(pos,visible_pixel)

	var key := pos / CHUNK_SIZE

	var local_x := pos.x % CHUNK_SIZE
	var local_y := pos.y % CHUNK_SIZE
	var color := Color(0,0,0,1) if visible_pixel else Color.TRANSPARENT
	if window.has_point(key):
		if not chunk_images.has(key) and visible_pixel:
			create_chunk(key)
		if chunk_images.has(key):
			chunk_images[key].set_pixel(local_x,local_y+DEPTH_ROWS,color)
			dirty_chunks[key] = true
	var below := key + Vector2i.DOWN
	if local_y >= CHUNK_SIZE - DEPTH_ROWS and chunk_images.has(below):
		chunk_images[below].set_pixel(local_x, local_y + DEPTH_ROWS - CHUNK_SIZE, color)
		dirty_chunks[below] = true


var splash_pool := preload("res://gameplay/burst_pool.gd").new()

func splash(point: Vector2, speed: float):
	var drops := splash_pool.acquire(self)
	drops.one_shot = true
	drops.amount = maxi(1,roundi(clampi(roundi(speed / 12.0), 5, 24)*get_parent().particle_density))
	drops.lifetime = 0.42
	drops.explosiveness = 0.94
	drops.direction = Vector2.UP
	drops.spread = 65.0
	drops.gravity = Vector2(0, 410)
	drops.initial_velocity_min = 42
	drops.initial_velocity_max = clampf(speed * 0.55, 62, 115)
	drops.scale_amount_min = 1.0
	drops.scale_amount_max = 2.0
	drops.color = Color("#a3f6ff")
	if not drops.color_ramp:
		var foam := Gradient.new()
		foam.offsets = PackedFloat32Array([0,0.45,1])
		foam.colors = PackedColorArray([Color.WHITE, Color("#b5e9ff"), Color(0.4,0.72,1,0)])
		drops.color_ramp = foam
	drops.local_coords = false
	drops.z_index = 3
	drops.global_position = point
	drops.restart()


# Nur veraenderte Chunks aktualisieren
func update_chunks():

	for key in dirty_chunks:

		if not chunk_textures.has(key):
			continue
		var tex: ImageTexture = chunk_textures[key]
		var image: Image = chunk_images[key]

		tex.update(image)

	dirty_chunks.clear()


# Wasser in einem Kreis erzeugen
func create_water_circle(
	center: Vector2i,
	radius: int
):

	for x in range(
		center.x - radius,
		center.x + radius + 1
	):

		for y in range(
			center.y - radius,
			center.y + radius + 1
		):

			var pos = Vector2i(x, y)

			if pos.distance_to(center) <= radius:

				add_water(x, y)


# Wasser in einem Kreis entfernen
func remove_water_circle(
	center: Vector2i,
	radius: int
):

	for x in range(
		center.x - radius,
		center.x + radius + 1
	):

		for y in range(
			center.y - radius,
			center.y + radius + 1
		):

			var pos = Vector2i(x, y)

			if pos.distance_to(center) <= radius:

				remove_water(x, y)


# Teststeuerung
func _input(event):
	if not event is InputEventKey or get_viewport().gui_get_focus_owner() is LineEdit:
		return

	if not event.pressed or event.echo:
		return

	var mouse_pos = terrain.to_local(
		get_global_mouse_position()
	)

	var center = Vector2i(
		floori(mouse_pos.x),
		floori(mouse_pos.y)
	)

	match event.keycode:

		KEY_F7:

			create_water_circle(
				center,
				TEST_RADIUS
			)

		KEY_DELETE:

			remove_water_circle(
				center,
				TEST_RADIUS
			)


# Erst alle Positionen pruefen, dann die Belegung austauschen.
func restore_water_positions(positions: Array[Vector2i], wake_all := true) -> bool:
	if positions.size() > MAX_WATER_PIXELS:
		return false
	var target := WaterPages.new()
	for pos in positions:
		if target.has(pos) or not terrain.is_water_passable(pos.x, pos.y):
			return false
		target.add(pos)

	var previous := water_pixels
	water_pixels = target
	# Nur geaenderte Pixel zeichnen; bestehende Chunks wiederverwenden.
	for key in previous.counts:
		for pos in previous.positions(key):
			if not target.has(pos):
				draw_water_pixel(pos, false)
	for pos in positions:
		if not previous.has(pos):
			draw_water_pixel(pos, true)

	rain.clear()
	reset_activity()
	if wake_all:
		# Legacy saves have no activity list. Enclosed cells sleep until
		# a neighbour leaves or terrain changes.
		for pos in positions:
			if get_flow_target(pos) != pos:
				enqueue(pos)
	simulation_timer = 0.0
	flow_direction = 1
	update_chunks()
	return true

extends Node2D

var CAPACITY: int:
	get: return 45 if model == Model.TRAIN else (24 if model == Model.LOADER else 15)
const SPEED = 75.0
const GRAVITY = 600.0
const MAX_FALL_SPEED = 500.0

const HALF_WIDTH = 18
const BODY_HEIGHT = 18
const STEP_HEIGHT = 6

const INTERACTION_REACH = 36.0
const MAX_HANDLE_DISTANCE = 42.0

# Die ersten 13 Frachtplätze bleiben mit alten Spielständen kompatibel.
const CARGO_TYPES = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 20, 21, 22, 23, 24, 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,15,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70]
const ITEM_NAMES = [
	"Stein",
	"Gold",
	"Holz",
	"Brett",
	"Ziegel",
	"Goldbarren",
	"Kohle", "Erde", "Setzling", "Eisenerz", "Eisenbarren", "Werkzeug", "Bauteil", "Silber", "Kupfer", "Schwefel", "Silberbarren", "Kupferbarren", "Lehm", "Kalkstein", "Zinnerz", "Quarz", "Bauxit", "Diamant", "Holzkohle", "Zinnbarren", "Bronze", "Stahl", "Kupferdraht", "Glas", "Zement", "Beton", "Aluminium", "Silizium", "Zahnrad", "Stahlrohr", "Sand", "Treibstoff", "Kunststoff", "Gummi", "Elektromotor", "Lithium", "Lithiumzelle", "Lithiumakku", "Platine", "Steuerchip", "Computer", "Papier", "Basispaket", "Mechanikpaket", "Industriepaket", "Elektropaket", "Technikpaket", "Biopaket", "Beeren", "Getreide", "Heilkraut", "Leuchtpilz", "Mehl", "Brot", "Pilzeintopf", "Medizin", "Lichtkristall", "Sternkristall", "Elixier"
]

const ITEM_COLORS = [
	Color("#777B80"),
	Color("#DCB74A"),
	Color("#98663C"),
	Color("#D6A579"),
	Color("#B75E43"),
	Color("#FFE394"),
	Color("#303238"), Color("#b17a50"), Color("#afe869"), Color("#d28b6a"), Color("#a5c4db"), Color("#ecad56"), Color("#88a1ad"),
	Color("#d3eaff"), Color("#ef8747"), Color("#ddec46"), Color("#f0fbff"), Color("#cf673d"), Color("#b95f42"),Color("#e7d6a5"),Color("#78a19f"),Color("#d997ed"),Color("#a33c27"),Color("#36ebfa"),Color("#49424b"),Color("#abc8c8"),Color("#da963b"),Color("#7094ac"),Color("#ee7940"),Color("#87e1ec"),Color("#cab681"),Color("#999288"),Color("#dce7f1"),Color("#6965b8"),Color("#eec477"),Color("#87a1b2"), Color("#f3cc78"), Color("#faab36"), Color("#56d7bd"), Color("#6a7080"), Color("#56b9dc"), Color("#d0a6ff"), Color("#9dd4e4"), Color("#69de9d"), Color("#32966c"), Color("#8882ab"), Color("#58cadd"), Color("#f4e7ca"), Color("#86df60"), Color("#f4ab4e"), Color("#f06956"), Color("#52bbff"), Color("#c981ff"), Color("#f9db63"), Color("#e74e66"), Color("#f9c054"), Color("#79de85"), Color("#61def3"), Color("#f4e7ca"), Color("#e8a250"), Color("#f5ab4f"), Color("#f86372"), Color("#66f5da"), Color("#e6a2ff"), Color("#a793ff")
]

var cargo: Array[int] = []

func _init():
	cargo.resize(CARGO_TYPES.size())

enum Model { HAND, MOTOR, BOAT, DIGGER, LOADER, BORER, TRAIN, AIRSHIP, BALLOON, SUB }
const MODEL_NAMES := ["Lore","Motorlore","Boot","Bagger","Radlader","Tunnelbohrer","Dampflok","Luftschiff","Heißluftballon","U-Boot"]
const SPEEDS := [75,145,105,48,82,32,132,95,39,68]
var fuel := 60.0
var heading := 1
var work_timer := 0.0
var working := false
var model := 0
var automatic := false
var transfer_timer := 0.0

func rail_at(point: Vector2, drop: float) -> Node2D:
	if model == Model.BOAT or model >= Model.AIRSHIP:
		return null
	for rail in get_tree().get_nodes_in_group("rails"):
		var offset: Vector2 = rail.global_position - point
		if not rail.is_queued_for_deletion() and absf(offset.x) <= 24 and offset.y >= -1 and offset.y <= drop:
			return rail
	return null

func powered() -> bool:
	return model == Model.MOTOR or model >= Model.DIGGER

func refuel():
	if not powered() or fuel >= 60:
		return
	var product := preload("res://gameplay/item.gd").ItemType.TREIBSTOFF
	var slot := CARGO_TYPES.find(product)
	if cargo[slot] > 0 or player.consume_items(product,1):
		if cargo[slot] > 0:
			cargo[slot] -= 1
		fuel = 60.0
		show_status("Vollgetankt")
		return
	if cargo[6] > 0:
		cargo[6] -= 1
	elif not player.consume_items(6,1):
		show_status("Treibstoff oder Kohle fehlt")
		return
	fuel = minf(60, fuel + 30)
	show_status("Kohle nachgelegt")

static func train_supported(point: Vector2, rails: Array) -> bool:
	if point.x < 92 + HALF_WIDTH:
		return false
	var edge := point.x
	# Each rail is 48 pixels long. Follow touching sections to the last wagon.
	for i in rails.size():
		var previous := edge
		for rail in rails:
			var center: Vector2 = rail.global_position
			if rail.is_queued_for_deletion() or absf(center.y-point.y-5) > 1:
				continue
			if center.x + 24 >= edge and center.x - 24 < edge:
				edge = center.x - 24
				if edge <= point.x - 92:
					return true
		if edge == previous:
			break
	return false

func track_clear(point: Vector2) -> bool:
	if not train_supported(point,get_tree().get_nodes_in_group("rails")):
		return false
	for offset in [46,92]:
		if collides(point - Vector2(offset,0)):
			return false
	return true

func drive(delta: float, direction: int, wet: float) -> bool:
	working = false
	work_timer = maxf(0, work_timer - delta)
	if not powered() or not grabbed:
		return false
	if player.inventory_open:
		velocity.x = 0
		direction = 0
	if direction and model != Model.TRAIN:
		heading = direction
	if fuel <= 0:
		velocity.x = 0
		return false
	if model >= Model.DIGGER:
		velocity.x = direction * SPEEDS[model]
	if model == Model.TRAIN and direction and not track_clear(global_position + Vector2(velocity.x * delta,0)):
		velocity.x = 0
		if direction:
			show_status("Gleis für Lok und beide Wagen nötig")
	if model == Model.SUB and wet <= 0:
		velocity.x = 0
	var steering := model in [Model.AIRSHIP, Model.BALLOON] or (model == Model.SUB and wet > 0)
	if model in [Model.DIGGER, Model.LOADER, Model.BORER] and not player.inventory_open and Bindings.held(KEY_SPACE):
		working = true
		if work_timer <= 0:
			work_timer = 0.18
			operate()
	if steering or working or velocity.x != 0:
		fuel = maxf(0, fuel - delta * (2 if working else 1) * (0.75 if world.research.has("gear") else 1.0))
	return steering

func operate():
	var ground = terrain.MaterialType
	var base := Vector2i(terrain.to_local(global_position).round())
	if model == Model.LOADER:
		for item in get_tree().get_nodes_in_group("items"):
			if item.is_queued_for_deletion() or is_instance_valid(item.carrier):
				continue
			var slot := CARGO_TYPES.find(item.item_type)
			if slot < 0 or item.global_position.distance_to(global_position + Vector2(heading*24,-7)) > 23:
				continue
			var amount := mini(item.stack_count,CAPACITY-get_total_cargo())
			if amount <= 0:
				break
			cargo[slot] += amount
			item.stack_count -= amount
			if item.stack_count == 0:
				item.queue_free()
		return
	var allowed := [ground.ERDE,ground.GRAS,ground.STEIN,ground.KOHLE,ground.EISEN,ground.GOLD,ground.SAND,ground.EIS,ground.SCHNEE,ground.KUPFER,ground.SILBER,ground.SCHWEFEL,ground.ZIEGEL,ground.LEHM,ground.KALKSTEIN,ground.ZINNERZ,ground.QUARZ,ground.BAUXIT,ground.DIAMANT,ground.LITHIUM]
	var removed: Dictionary
	if model == Model.BORER:
		var cut := Rect2i(base + Vector2i(16 if heading > 0 else -35,-39),Vector2i(19,39))
		removed = terrain.cut_tunnel(cut.intersection(Rect2i(0,0,terrain.WIDTH,terrain.HEIGHT)), allowed)
	elif model == Model.DIGGER:
		removed = terrain.dig(base + Vector2i(heading*29,arm_height()),12,allowed)
	else:
		return
	if not removed.is_empty():
		player.credit_mining(int(removed.get(ground.ERDE,0))+int(removed.get(ground.GRAS,0)),removed,player)

func arm_height() -> int:
	if not grabbed:
		return -8
	return -8 + 14 * int(Bindings.held(KEY_DOWN)) - 16 * int(Bindings.held(KEY_UP))

func riding() -> bool:
	return grabbed and (model != Model.HAND or rail_at(global_position, 6) != null)

func transfer():
	# Die Station übernimmt am Ladeplatz, damit die Automatik nicht zurückbucht.
	for loader in get_tree().get_nodes_in_group("loaders"):
		if not loader.is_queued_for_deletion() and loader.docked(self):
			return
	for depot in get_tree().get_nodes_in_group("warehouses"):
		if depot.is_queued_for_deletion() or global_position.distance_to(depot.global_position) > 48:
			continue
		for i in cargo.size():
			if cargo[i] > 0 and depot.change_stock(CARGO_TYPES[i], 1):
				cargo[i] -= 1
				depot.queue_redraw()
				return
		return
	for item in get_tree().get_nodes_in_group("items"):
		if item.is_queued_for_deletion() or is_instance_valid(item.carrier):
			continue
		if global_position.distance_to(item.global_position) > 26:
			continue
		var slot := CARGO_TYPES.find(item.item_type)
		if slot < 0:
			continue
		var amount := mini(CAPACITY - get_total_cargo(), item.stack_count)
		cargo[slot] += amount
		item.stack_count -= amount
		if item.stack_count == 0:
			item.queue_free()
		return

var selected_cargo := 0

var velocity := Vector2.ZERO
var grounded := false

var wheel_rotation := 0.0

var grabbed := false
var cargo_open := false
var player_nearby := false

var status_text := ""
var status_timer := 0.0

@onready var world = get_parent()
@onready var player = world.get_node("Player")
@onready var terrain = world.get_node("Terrain")


func _ready():

	add_to_group("vehicles")
	add_to_group("carts")

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	queue_redraw()



func _physics_process(delta):

	status_timer = maxf(
		0.0,
		status_timer - delta
	)

	player_nearby = is_active_cart()
	transfer_timer -= delta
	if automatic and not cargo_open and transfer_timer <= 0:
		transfer_timer = 0.25
		transfer()

	if grabbed:

		if player.is_dead or is_instance_valid(player.inside):

			grabbed = false

		elif player.global_position.distance_to(
			global_position
		) > MAX_HANDLE_DISTANCE:

			grabbed = false

	var water_fraction = get_water_fraction()

	var direction := 0

	if grabbed and not player.inventory_open:

		if Bindings.held(KEY_A):
			direction -= 1

		if Bindings.held(KEY_D):
			direction += 1

		var movement_speed = lerpf(
			SPEED,
			40.0,
			water_fraction
		)

		if model == Model.MOTOR:
			movement_speed = 145.0
		elif model == Model.BOAT:
			movement_speed = 105.0 if water_fraction > 0 else 0.0
		if rail_at(global_position, 6):
			movement_speed = 185.0 if model == Model.MOTOR else 112.0
		velocity.x = direction * movement_speed

	else:

		velocity.x = move_toward(
			velocity.x,
			0.0,
			200.0 * delta
		)

	var vertical_control := drive(delta, direction, water_fraction)
	# Schwerkraft
	velocity.y += GRAVITY * delta

	# Auftrieb
	if water_fraction > 0.0:

		velocity.y -= (
			get_buoyancy()
			* water_fraction
			* delta
		)

		velocity.y *= exp(
			-4.0 * water_fraction * delta
		)

		if not grabbed:

			velocity.x *= exp(
				-4.0 * water_fraction * delta
			)

	if vertical_control:
		velocity.y = 56.0 * (int(Bindings.held(KEY_DOWN)) - int(Bindings.held(KEY_UP)))
		if player.inventory_open:
			velocity.y = 0
		if model == Model.SUB and water_fraction < 0.4:
			velocity.y = maxf(0,velocity.y)
		if global_position.y <= 80:
			velocity.y = maxf(0,velocity.y)
	elif model == Model.SUB and water_fraction > 0.4:
		velocity.y = -24
	velocity.y = clampf(
		velocity.y,
		-80.0,
		MAX_FALL_SPEED
	)

	var old_x = global_position.x

	move_axis(velocity.x * delta, true)
	var rail := rail_at(global_position, 6 + velocity.y*delta) if velocity.y >= 0 else null
	if rail and not collides(Vector2(global_position.x, rail.global_position.y-5)):
		global_position.y = rail.global_position.y-5
		velocity.y = 0
		grounded = true
	else:
		move_axis(velocity.y * delta, false)
		grounded = collides(global_position + Vector2(0, 1))

	wheel_rotation += (
		global_position.x - old_x
	) / 5.0 * (1.0 - water_fraction)

	global_position.x = clampf(
		global_position.x,
		HALF_WIDTH,
		terrain.WIDTH - HALF_WIDTH - 1
	)

	if riding():
		var seat := position - Vector2(0, 9)
		if player.collides(seat):
			grabbed = false
		else:
			player.position = seat
			player.velocity = Vector2.ZERO

	if global_position.y > terrain.HEIGHT + 50:

		queue_free()
		return

	queue_redraw()



# Nur die naechste Lore reagiert
func is_active_cart() -> bool:

	if player.is_dead or is_instance_valid(player.inside):
		return false

	for vehicle in get_tree().get_nodes_in_group("carts"):
		if vehicle.grabbed:
			return vehicle == self
	var nearest: Node2D = null
	var nearest_distance := INTERACTION_REACH

	for cart in get_tree().get_nodes_in_group("carts"):

		if cart.is_queued_for_deletion():
			continue

		var distance = player.global_position.distance_to(
			cart.global_position
		)

		if distance <= INTERACTION_REACH:

			if nearest == null or distance < nearest_distance:

				nearest = cart
				nearest_distance = distance

	return nearest == self


func _input(event):
	if player.inventory_open:
		return

	if player.is_dead or is_instance_valid(player.inside):
		return

	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	# Bereits gegriffene Lore loslassen
	if Bindings.logical(event) == KEY_L and grabbed:

		grabbed = false
		show_status("Losgelassen")
		return

	if not is_active_cart():
		return

	match Bindings.logical(event):

		KEY_L:
			toggle_grab()

		KEY_INSERT:
			refuel()
		KEY_M:
			automatic = not automatic
		KEY_P:
			load_item()

	# Deutsche Sondertasten
	if event.unicode == 246 or event.unicode == 214:

		unload_item()

	elif event.unicode == 228 or event.unicode == 196:

		selected_cargo = (
			selected_cargo + 1
		) % ITEM_NAMES.size()
		show_status(ITEM_NAMES[selected_cargo])


func toggle_grab():

	if grabbed:

		grabbed = false
		show_status("Losgelassen")
		return

	if is_instance_valid(player.carried_item):

		show_status("Inventar voll")
		return

	for cart in get_tree().get_nodes_in_group("carts"):

		cart.grabbed = false

	grabbed = true

	show_status("Eingestiegen" if riding() else "Lore gegriffen")


# Terrain-Kollision
func collides(pos: Vector2) -> bool:

	var local_pos = terrain.to_local(pos)

	var px = floori(local_pos.x)
	var py = floori(local_pos.y)

	for x in range(
		px - HALF_WIDTH,
		px + HALF_WIDTH
	):

		for y in range(
			py - BODY_HEIGHT,
			py
		):

			if terrain.is_solid(x, y):
				return true

	return false


func move_axis(amount: float, horizontal: bool):

	if is_zero_approx(amount):
		return

	var steps = ceili(absf(amount))
	var step = amount / steps

	for i in range(steps):

		var next_pos = global_position

		if horizontal:
			next_pos.x += step
		else:
			next_pos.y += step

		if collides(next_pos):

			if horizontal:

				if velocity.y >= 0.0:

					if collides(
						global_position + Vector2(0, 1)
					):

						if try_step_up(step):
							continue

				velocity.x = 0.0

			else:

				velocity.y = 0.0

			return

		global_position = next_pos


func try_step_up(horizontal_step: float) -> bool:

	for height in range(1, STEP_HEIGHT + 1):

		var up_pos = global_position + Vector2(
			0,
			-height
		)

		if collides(up_pos):
			return false

		var next_pos = up_pos + Vector2(
			horizontal_step,
			0
		)

		if not collides(next_pos):

			global_position = next_pos
			return true

	return false


# Ladekapazitaet
func get_total_cargo() -> int:

	var total := 0

	for amount in cargo:
		total += amount

	return total


# Gegenstand einladen
func load_item():

	if not is_instance_valid(player.carried_item):

		show_status("Kein Gegenstand")
		return

	if get_total_cargo() >= CAPACITY:

		show_status("Fracht voll")
		return

	var item = player.carried_item
	var type := CARGO_TYPES.find(item.item_type)

	if type < 0 or type >= cargo.size():
		return

	cargo[type] += 1

	player.consume_slot(player.hand)

	show_status(ITEM_NAMES[type] + " eingeladen")


# Gegenstand ausladen
func unload_item():

	if player.slot_for(CARGO_TYPES[selected_cargo]) < 0:

		show_status("Inventar voll")
		return

	if cargo[selected_cargo] <= 0:

		show_status("Material nicht vorhanden")
		return

	var spawn_pos = player.global_position + Vector2(
		player.facing * 12,
		-14
	)

	var item = world.spawn_item(
		CARGO_TYPES[selected_cargo],
		spawn_pos
	)

	if not is_instance_valid(item):
		return

	player.store_item(item, true)

	cargo[selected_cargo] -= 1

	show_status(
		ITEM_NAMES[selected_cargo] + " ausgeladen"
	)


func show_status(content: String):

	status_text = content
	status_timer = 2.0


# Lore zeichnen
func _draw():

	if model >= Model.DIGGER:
		preload("res://gameplay/machine_art.gd").paint(self)
	else:
		draw_cart()
	if player_nearby and not player.inventory_open:
		if status_timer > 0:
			draw_info_line(status_text, -32, Color.WHITE)
		elif powered():
			draw_info_line("%s · %d%% · Einfg tanken" % [MODEL_NAMES[model],ceili(fuel*100/60)], -35, Color("#ffde83"))

func draw_cart():
	# Ladung sichtbar darstellen
	draw_cargo()

	# Holzkasten
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-18, -23),
			Vector2(18, -23),
			Vector2(13, -7),
			Vector2(-13, -7)
		]),
		Color("#98663C")
	)

	# Holzbretter
	draw_line(
		Vector2(-17, -18),
		Vector2(17, -18),
		Color("#67462F"),
		1.0
	)

	draw_line(
		Vector2(-15, -12),
		Vector2(15, -12),
		Color("#67462F"),
		1.0
	)

	# Oberkante
	draw_rect(
		Rect2(-19, -24, 38, 3),
		Color("#D6A579")
	)

	# Metallverstaerkungen
	draw_line(
		Vector2(-12, -23),
		Vector2(-9, -7),
		Color("#50555B"),
		3.0
	)

	draw_line(
		Vector2(12, -23),
		Vector2(9, -7),
		Color("#50555B"),
		3.0
	)

	# Fahrgestell
	draw_rect(
		Rect2(-15, -9, 30, 4),
		Color("#50555B")
	)

	# Griffe
	draw_line(
		Vector2(-17, -16),
		Vector2(-24, -16),
		Color("#777B80"),
		2.0
	)

	draw_line(
		Vector2(17, -16),
		Vector2(24, -16),
		Color("#777B80"),
		2.0
	)

	preload("res://environment/theme_skins.gd").cart(self,terrain.profile)
	# Raeder
	if model == Model.BOAT:
		draw_colored_polygon(PackedVector2Array([Vector2(-24,-15), Vector2(24,-15), Vector2(13,0), Vector2(-13,0)]), Color("#2e6577"))
		draw_line(Vector2(-24,-15), Vector2(24,-15), Color("#ffd179"), 3)
	else:
		draw_wheel(Vector2(-11, -5))
		draw_wheel(Vector2(11, -5))
		if model == Model.MOTOR:
			draw_rect(Rect2(-10,-21,20,13), Color("#354754"))
			for x in [-6,0,6]:
				draw_rect(Rect2(x-1,-18,2,7), Color("#efad52"))

	# Verbindung zum Spieler
	if grabbed and not riding():

		var hand = to_local(
			player.global_position
			+ Vector2(0, -13)
		)

		var handle_x := -24.0

		if hand.x > 0.0:
			handle_x = 24.0

		draw_line(
			Vector2(handle_x, -16),
			hand,
			Color("#98663C"),
			1.5
		)




func draw_wheel(pos: Vector2):

	draw_circle(
		pos,
		5.0,
		Color("#292B30")
	)

	draw_arc(
		pos,
		4.0,
		0.0,
		TAU,
		16,
		Color("#777B80"),
		1.0
	)

	for i in range(4):

		var angle = wheel_rotation + i * PI / 2.0

		var endpoint = pos + Vector2(
			cos(angle),
			sin(angle)
		) * 4.0

		draw_line(
			pos,
			endpoint,
			Color("#777B80"),
			1.0
		)

	draw_circle(
		pos,
		1.5,
		Color("#BFC3C9")
	)


# Ladung im Kasten zeichnen
func draw_cargo():

	var index := 0

	for type in range(cargo.size()):

		for i in range(cargo[type]):

			var px = -12 + (index % 5) * 6
			var py = -26 - floori(
				float(index) / 5.0
			) * 4

			draw_rect(
				Rect2(px, py, 6, 5),
				ITEM_COLORS[type]
			)

			index += 1


func draw_info_line(
	content: String,
	y: float,
	color: Color
):

	var width := ThemeDB.fallback_font.get_string_size(content,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x
	draw_rect(Rect2(-width/2-3,y-9,width+6,12),Color("#101e2be6"))
	draw_string(
		ThemeDB.fallback_font,
		Vector2(-width/2, y),
		content,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		8,
		color
	)


func get_cargo_weight() -> float:

	var weights = [
		3.0,  # Stein
		5.0,  # Gold
		1.0,  # Holz
		0.5,  # Brett
		2.0,  # Ziegel
		6.0,  # Goldbarren
		1.5,  # Kohle
		1.0,  # Erde
		0.5,  # Setzling
		4.0, 3.0, 2.0, 2.0, 4.0, 3.5, 1.5, 5.0, 4.5,  # Erz, Barren, Werkzeug, Bauteil
		1.5, 2.5, 3.5, 2.0, 3.0, 1.0,  # Lehm bis Diamant
		0.8, 3.0, 3.5, 4.0, 0.5, 1.5, 2.0, 4.0, 1.5, 1.0, 1.5, 2.5, 1.0,  # Produkte und Sand
		1.0, 0.5, 0.8, 4.0,  # Treibstoff, Kunststoff, Gummi, Motor
		1.5, 0.5, 2.0, 0.5, 0.2, 2.0, 0.1, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5,
		0.2,0.5,0.1,0.2,0.5,0.5,0.8,0.3,1.0,1.0,0.5
	]

	var total := 0.0

	for i in range(cargo.size()):

		total += cargo[i] * weights[i]

	return total


func get_buoyancy() -> float:

	if model == Model.BOAT:
		return 1800.0 - get_cargo_weight() * 8.0
	return 1200.0 / (
		1.0 + get_cargo_weight() / 20.0
	)


func get_water_fraction() -> float:

	var water = world.get_node_or_null("Water")

	if water == null:
		return 0.0

	var wet_pixels := 0
	var total_pixels := 0

	for x in range(-16, 17, 4):

		for y in range(-18, 1, 3):

			var pos = terrain.to_local(
				global_position + Vector2(x, y)
			)

			total_pixels += 1

			if water.has_water(
				floori(pos.x),
				floori(pos.y)
			):

				wet_pixels += 1

	return float(wet_pixels) / float(total_pixels)

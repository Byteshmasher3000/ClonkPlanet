extends Node2D

const SPEED = 120.0
const SWIM_SPEED = 65.0
const MAX_OXYGEN = 20.0
var oxygen := MAX_OXYGEN
var swimming := false
var head_underwater := false
var drowning_timer := 0.0
const GRAVITY = 600.0
const JUMP_FORCE = 250.0

const HALF_WIDTH = 6
const BODY_HEIGHT = 24
const STEP_HEIGHT = 6

const DIG_REACH = 32.0

const SHOVEL_RADIUS = 9
const SHOVEL_INTERVAL = 0.12

const PICKAXE_RADIUS = 5
const PICKAXE_INTERVAL = 0.30

# Lebenssystem
const MAX_HEALTH = 100
const SAFE_FALL_SPEED = 330.0
const MAX_FALL_SPEED = 800.0
const INVULNERABLE_TIME = 1.0
const RESPAWN_TIME = 3.0

var health := MAX_HEALTH
var is_dead := false
var invulnerable_timer := 0.0
var respawn_timer := 0.0
var spawn_position := Vector2(100, 500)

var velocity := Vector2.ZERO
var grounded := false
var jump_was_pressed := false

var facing := 1
var animation_time := 0.0
var is_walking := false

var is_digging := false
var dig_timer := 0.0
var dig_animation := 0.0
var dig_target := Vector2.ZERO

var selected_slot := 0
var active_radius := SHOVEL_RADIUS

var collected_earth := 0
var collected_stone := 0
var collected_gold := 0


const PICKUP_REACH = 24.0
const THROW_SPEED = 260.0

var inventory := [null, null, null]
var hand := 0
var inside: Node2D
var carried_item: Node2D:
	get:
		return inventory[hand]
	set(item):
		inventory[hand] = item


func select_hand(index: int):
	hand = index
	for i in inventory.size():
		if is_instance_valid(inventory[i]):
			inventory[i].visible = i == hand and visible


func use_hand():
	if is_dead or is_instance_valid(inside):
		return
	var previous := hand
	if is_instance_valid(carried_item):
		var empty := inventory.find(null)
		if empty < 0:
			drop_item()
			return
		select_hand(empty)
	pickup_item()
	if not is_instance_valid(carried_item):
		select_hand(previous)
		drop_item()


const PIXELS_PER_ITEM = 100

const ITEM_STONE = 0
const ITEM_GOLD = 1
const ITEM_COAL = 6

var stone_buffer := 0
var gold_buffer := 0
var coal_buffer := 0

@onready var world = get_parent()

@onready var terrain = $"../Terrain"


func _ready():
	position = spawn_position


# Werkzeug auswaehlen

var touch_keys: Array = []


func _input(event):
	if is_instance_valid(inside):
		return
	if is_dead:
		return

	if event is InputEventKey:
		if event.pressed and not event.echo:

			match event.physical_keycode:
				KEY_1:
					selected_slot = 0

				KEY_2:
					selected_slot = 1

				KEY_3:
					selected_slot = 2

				KEY_4:
					selected_slot = 3

				KEY_5:
					selected_slot = 4

				KEY_6:
					selected_slot = 5

				KEY_K:
					take_damage(25)

				KEY_H:
					heal(25)

				KEY_E:
					use_hand()

				KEY_Q:
					throw_item()



func _physics_process(delta):
	if is_instance_valid(inside):
		return
	# Wiederbelebung
	if is_dead:
		respawn_timer -= delta

		if respawn_timer <= 0.0:
			respawn()

		queue_redraw()
		return

	# Unverwundbarkeit
	invulnerable_timer = maxf(
		0.0,
		invulnerable_timer - delta
	)

	var direction = 0

	if (KEY_A in touch_keys or Input.is_physical_key_pressed(KEY_A)):
		direction -= 1

	if (KEY_D in touch_keys or Input.is_physical_key_pressed(KEY_D)):
		direction += 1

	velocity.x = direction * get_movement_speed()

	if direction != 0:
		facing = direction

	update_water_state(delta)
	if is_dead:
		return

	if swimming:
		velocity.x = direction * minf(SWIM_SPEED, get_movement_speed())
		var swim_target := -25.0
		if (KEY_S in touch_keys or Input.is_physical_key_pressed(KEY_S)):
			swim_target = 55.0
		elif Input.is_physical_key_pressed(KEY_W) or (KEY_SPACE in touch_keys or Input.is_physical_key_pressed(KEY_SPACE)):
			swim_target = -75.0
		velocity.y = move_toward(velocity.y, swim_target, 450.0 * delta)
	else:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	# Springen
	var jump_pressed = KEY_SPACE in touch_keys or Input.is_physical_key_pressed(
		KEY_SPACE
	)

	if jump_pressed and not jump_was_pressed and grounded and not swimming:
		velocity.y = -JUMP_FORCE

	jump_was_pressed = jump_pressed

	# Werkzeuge benutzen
	handle_digging(delta)

	# Bewegung
	move_axis(velocity.x * delta, true)

	# Fallgeschwindigkeit vor Kollision speichern
	var impact_speed = velocity.y

	move_axis(velocity.y * delta, false)

	grounded = collides(
		position + Vector2(0, 1)
	)

	# Fallschaden
	if grounded and not swimming and impact_speed > SAFE_FALL_SPEED:
		if velocity.y == 0.0:
			var damage = ceili(
				(impact_speed - SAFE_FALL_SPEED) * 0.2
			)

			take_damage(damage)

	if is_dead:
		queue_redraw()
		return

	# Animation
	is_walking = grounded and not swimming and absf(velocity.x) > 0

	if is_walking or swimming:
		animation_time += delta * 14.0
	else:
		animation_time = 0.0

	queue_redraw()

	# Weltgrenzen
	position.x = clampf(
		position.x,
		HALF_WIDTH,
		terrain.WIDTH - HALF_WIDTH - 1
	)

	# Tod beim Herausfallen
	if position.y > terrain.HEIGHT + 50:
		die()


# Schaden erhalten
func take_damage(amount: int):
	if is_dead:
		return

	if invulnerable_timer > 0.0:
		return

	if amount <= 0:
		return

	health = maxi(0, health - amount)

	invulnerable_timer = INVULNERABLE_TIME

	if health <= 0:
		die()


# Heilung
func heal(amount: int):
	if is_dead:
		return

	if amount <= 0:
		return

	health = mini(
		MAX_HEALTH,
		health + amount
	)


# Tod

func die():
	if is_dead:
		return

	for index in inventory.size():
		select_hand(index)
		drop_item()
	select_hand(0)

	health = 0
	is_dead = true

	velocity = Vector2.ZERO
	is_digging = false
	is_walking = false

	respawn_timer = RESPAWN_TIME

	queue_redraw()



# Wiederbelebung
func respawn():
	oxygen = MAX_OXYGEN
	swimming = false
	head_underwater = false
	drowning_timer = 0.0
	position = spawn_position

	health = MAX_HEALTH
	is_dead = false
	grounded = false

	velocity = Vector2.ZERO

	invulnerable_timer = INVULNERABLE_TIME

	dig_timer = 0.0
	dig_animation = 0.0
	animation_time = 0.0

	jump_was_pressed = Input.is_physical_key_pressed(
		KEY_SPACE
	)

	# Kamera sofort zuruecksetzen
	$Camera2D.reset_smoothing()

	queue_redraw()


# Werkzeuge und Rohstoffabbau

func handle_digging(delta: float):
	dig_timer = maxf(0.0, dig_timer - delta)
	is_digging = false

	if is_instance_valid(carried_item):
		dig_animation = 0.0
		return

	var origin = global_position + Vector2(0, -12)
	var mouse_pos = get_global_mouse_position()

	dig_target = origin + (
		mouse_pos - origin
	).limit_length(DIG_REACH)

	# Leere Werkzeugplaetze
	if selected_slot > 2:
		dig_animation = 0.0
		return

	if get_viewport().gui_get_hovered_control() != null or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		dig_animation = 0.0
		return

	is_digging = true

	if mouse_pos.x < origin.x:
		facing = -1
	else:
		facing = 1

	# Axt
	if selected_slot == 2:
		active_radius = 6
		dig_animation += delta * 16.0

		if dig_timer > 0.0:
			return

		dig_timer = 0.45

		for tree in get_tree().get_nodes_in_group("trees"):
			if tree.can_chop_at(dig_target):
				tree.chop(facing)
				break

		return

	var allowed_materials: Array = []
	var interval: float

	# Schaufel
	if selected_slot == 0:
		active_radius = SHOVEL_RADIUS
		interval = SHOVEL_INTERVAL
		allowed_materials = [
			terrain.MaterialType.ERDE,
			terrain.MaterialType.GRAS
		]
		dig_animation += delta * 25.0

	# Spitzhacke
	else:
		active_radius = PICKAXE_RADIUS
		interval = PICKAXE_INTERVAL
		allowed_materials = [
			terrain.MaterialType.STEIN,
			terrain.MaterialType.GOLD,
			terrain.MaterialType.ZIEGEL,
			terrain.MaterialType.KOHLE
		]
		dig_animation += delta * 12.0

	if dig_timer > 0.0:
		return

	dig_timer = interval

	var removed: Dictionary = terrain.dig(
		terrain.to_local(dig_target),
		active_radius,
		allowed_materials
	)

	# Erde speichern
	collected_earth += int(
		removed.get(terrain.MaterialType.ERDE, 0)
	)

	collected_earth += int(
		removed.get(terrain.MaterialType.GRAS, 0)
	)

	# Stein und Gold zwischenspeichern
	stone_buffer += int(
		removed.get(terrain.MaterialType.STEIN, 0)
	)

	gold_buffer += int(
		removed.get(terrain.MaterialType.GOLD, 0)
	)

	coal_buffer += int(removed.get(terrain.MaterialType.KOHLE, 0))
	create_mined_items()
	create_mined_bricks(
		int(removed.get(terrain.MaterialType.ZIEGEL, 0))
	)




# Pixelweise Bewegung
func move_axis(amount: float, horizontal: bool):
	if is_zero_approx(amount):
		return

	var steps = ceili(absf(amount))
	var step = amount / steps

	for i in range(steps):
		var next_pos = position

		if horizontal:
			next_pos.x += step
		else:
			next_pos.y += step

		if collides(next_pos):

			if horizontal and velocity.y >= 0:
				if collides(position + Vector2(0, 1)):
					if try_step_up(step):
						continue

			if horizontal:
				velocity.x = 0
			else:
				velocity.y = 0

			return

		position = next_pos


# Terrain-Kollision
func collides(pos: Vector2) -> bool:
	var local_pos = terrain.to_local(
		get_parent().to_global(pos)
	)

	var px = int(floor(local_pos.x))
	var py = int(floor(local_pos.y))

	for x in range(px - HALF_WIDTH, px + HALF_WIDTH):
		for y in range(py - BODY_HEIGHT, py):

			if terrain.is_solid(x, y):
				return true

	return false


# Steighilfe
func try_step_up(horizontal_step: float) -> bool:
	for height in range(1, STEP_HEIGHT + 1):

		var up_pos = position + Vector2(0, -height)

		if collides(up_pos):
			return false

		var next_pos = up_pos + Vector2(
			horizontal_step, 0
		)

		if not collides(next_pos):
			position = next_pos
			return true

	return false


# Spielfigur zeichnen
func _draw():
	# Blinken nach einem Treffer
	if invulnerable_timer > 0.0 and not is_dead:
		if int(invulnerable_timer * 12.0) % 2 == 0:
			return

	var leg_offset = 0
	var arm_offset = 0
	var leg_height = 6
	var arm_height = -14
	var body_offset = 0

	if is_walking:
		leg_offset = roundi(
			sin(animation_time) * 4.0
		)

		arm_offset = -leg_offset

		body_offset = -roundi(
			absf(sin(animation_time))
		)

	if not grounded and velocity.y < 0:
		leg_height = 3
		arm_height = -18
		leg_offset = 2

	elif not grounded:
		arm_height = -19
		leg_offset = 1

	if swimming and not is_dead:
		leg_offset = roundi(sin(animation_time) * 3.0)
		arm_offset = roundi(cos(animation_time) * 4.0)
		arm_height = -14 + roundi(sin(animation_time) * 4.0)
		leg_height = 5

	# Tote Figur liegt am Boden
	if is_dead:
		draw_set_transform(
			Vector2(0, -6),
			PI / 2.0,
			Vector2.ONE
		)

	else:
		draw_set_transform(
			Vector2(0, body_offset),
			0.0,
			Vector2(facing, 1)
		)

	# Hinterer Arm
	draw_rect(
		Rect2(-8 + arm_offset, arm_height, 3, 8),
		Color("#C99669")
	)

	# Beine
	draw_rect(
		Rect2(-5 + leg_offset, -6, 4, leg_height),
		Color("#292B30")
	)

	draw_rect(
		Rect2(1 - leg_offset, -6, 4, leg_height),
		Color("#43464D")
	)

	# Oberkoerper
	draw_rect(
		Rect2(-6, -15, 12, 9),
		Color("#3D65AD")
	)

	# Guertel
	draw_rect(
		Rect2(-6, -8, 12, 2),
		Color("#66452D")
	)

	# Kopf
	draw_rect(
		Rect2(-5, -24, 10, 9),
		Color("#EDBC8E")
	)

	# Haare
	draw_rect(
		Rect2(-6, -25, 12, 4),
		Color("#66452D")
	)

	# Auge
	draw_rect(
		Rect2(2, -21, 2, 2),
		Color.BLACK
	)

	# Vorderer Arm und Werkzeug
	if is_digging and not is_dead:
		var swing = sin(dig_animation) * 4.0

		var hand = Vector2(
			12, -10 + swing
		)

		draw_line(
			Vector2(5, -13),
			hand,
			Color("#EDBC8E"),
			3.0
		)

		draw_tool(hand)

	else:
		draw_rect(
			Rect2(5 - arm_offset, arm_height, 3, 8),
			Color("#EDBC8E")
		)

	draw_set_transform(Vector2.ZERO)

	# Abbauziel
	if is_digging and not is_dead:
		draw_arc(
			to_local(dig_target),
			float(active_radius),
			0.0,
			TAU,
			32,
			Color(1, 1, 1, 0.7),
			1.0
		)


# Werkzeug zeichnen

func draw_tool(hand: Vector2):
	var tool_end = hand + Vector2(9, -9)

	# Holzstiel
	draw_line(
		hand,
		tool_end,
		Color("#98663C"),
		2.0
	)

	# Schaufel
	if selected_slot == 0:
		draw_rect(
			Rect2(
				tool_end + Vector2(-3, -3),
				Vector2(6, 7)
			),
			Color("#BFC3C9")
		)

	# Spitzhacke
	elif selected_slot == 1:
		draw_line(
			tool_end + Vector2(-5, -5),
			tool_end + Vector2(5, 5),
			Color("#BFC3C9"),
			3.0
		)

	# Axt
	elif selected_slot == 2:
		draw_colored_polygon(
			PackedVector2Array([
				tool_end + Vector2(-2, -3),
				tool_end + Vector2(6, -6),
				tool_end + Vector2(8, 2),
				tool_end + Vector2(0, 3)
			]),
			Color("#BFC3C9")
		)

		draw_line(
			tool_end + Vector2(6, -6),
			tool_end + Vector2(8, 2),
			Color("#E5E7EB"),
			1.0
		)


# Gegenstand aufheben
func pickup_item():
	if is_dead:
		return

	if is_instance_valid(carried_item):
		return

	var nearest_item: Node2D = null
	var nearest_distance = PICKUP_REACH

	var origin = global_position + Vector2(0, -12)

	for item in get_tree().get_nodes_in_group("items"):

		if is_instance_valid(item.carrier):
			continue

		if item.pickup_timer > 0.0:
			continue

		var distance = origin.distance_to(
			item.global_position
		)

		if distance < nearest_distance:
			nearest_distance = distance
			nearest_item = item

	if nearest_item != null:
		carried_item = nearest_item
		carried_item.pick_up(self)


# Gegenstand ablegen
func drop_item():
	if not is_instance_valid(carried_item):
		return

	var origin = global_position + Vector2(0, -12)

	carried_item.global_position = origin
	carried_item.release(Vector2.ZERO)

	carried_item = null


# Gegenstand werfen
func throw_item():
	if not is_instance_valid(carried_item):
		return

	var origin = global_position + Vector2(0, -14)

	var direction = (
		get_global_mouse_position() - origin
	).normalized()

	if direction.is_zero_approx():
		direction = Vector2(facing, 0)

	carried_item.global_position = origin

	carried_item.release(
		direction * THROW_SPEED
		+ Vector2(0, -80)
	)

	carried_item = null

# Abgebaute Rohstoffe in Gegenstaende umwandeln
func create_mined_items():

	while stone_buffer >= PIXELS_PER_ITEM:

		if not spawn_mined_item(ITEM_STONE):
			break

		stone_buffer -= PIXELS_PER_ITEM

	while gold_buffer >= PIXELS_PER_ITEM:

		if not spawn_mined_item(ITEM_GOLD):
			break

		gold_buffer -= PIXELS_PER_ITEM

	while coal_buffer >= PIXELS_PER_ITEM:

		if not spawn_mined_item(ITEM_COAL):
			break

		coal_buffer -= PIXELS_PER_ITEM


# Gegenstand an einer freien Position erzeugen
func spawn_mined_item(type: int) -> bool:
	var origin = global_position + Vector2(0, -12)

	var offsets = [
		Vector2(facing * 12, 0),
		Vector2(0, -12),
		Vector2(-facing * 12, 0),
		Vector2.ZERO
	]

	for offset in offsets:
		var spawn_pos: Vector2 = origin + offset

		var local_pos = terrain.to_local(spawn_pos)

		var px = floori(local_pos.x)
		var py = floori(local_pos.y)

		var blocked := false

		for x in range(px - 5, px + 6):
			for y in range(py - 5, py + 6):

				if terrain.is_solid(x, y):
					blocked = true
					break

			if blocked:
				break

		if blocked:
			continue

		world.spawn_item(
			type,
			spawn_pos,
			Vector2(
				randf_range(-35.0, 35.0),
				-60.0
			)
		)

		return true

	return false
var brick_mining_buffer := 0


func create_mined_bricks(amount: int):

	brick_mining_buffer += amount

	while brick_mining_buffer >= 100:

		if not spawn_mined_item(4):
			break

		brick_mining_buffer -= 100


func get_movement_speed() -> float:

	for cart in get_tree().get_nodes_in_group("carts"):

		if cart.grabbed:
			return cart.SPEED

	return SPEED


func water_at_height(height: int) -> bool:
	var water = world.get_node_or_null("Water")
	if water == null:
		return false
	var sample = terrain.to_local(global_position + Vector2(0, height))
	var wet := 0
	for dx in range(-3, 4):
		if water.has_water(floori(sample.x) + dx, floori(sample.y)):
			wet += 1
	return wet >= 3


func update_water_state(delta: float):
	swimming = water_at_height(-10) or water_at_height(-18)
	head_underwater = water_at_height(-21)
	if head_underwater:
		oxygen = maxf(0.0, oxygen - delta)
		if oxygen <= 0.0:
			drowning_timer += delta
			if drowning_timer >= 1.0:
				drowning_timer = 0.0
				take_damage(10)
	else:
		oxygen = minf(MAX_OXYGEN, oxygen + delta * 5.0)
		drowning_timer = 0.0

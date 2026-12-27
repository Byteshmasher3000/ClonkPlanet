
extends Node2D

enum ItemType {
	STEIN,
	GOLD,
	HOLZ,
	BRETT,
	ZIEGEL,
	GOLDBARREN,
	KOHLE
}

const GRAVITY = 600.0
const MAX_FALL_SPEED = 500.0
const RADIUS = 5
const BOUNCE = 0.35
const FRICTION = 220.0

@export var item_type: ItemType = ItemType.STEIN

var velocity := Vector2.ZERO
var grounded := false
var carrier: Node2D = null
var pickup_timer := 0.0

var terrain: Node2D


func _ready():
	terrain = get_parent().get_node("Terrain")

	add_to_group("items")

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	queue_redraw()



func _physics_process(delta):

	pickup_timer = maxf(
		0.0,
		pickup_timer - delta
	)

	if is_instance_valid(carrier):

		global_position = (
			carrier.global_position
			+ Vector2(carrier.facing * 12, -14)
		)

		velocity = Vector2.ZERO
		return

	var water_fraction = get_water_fraction()

	# Schwerkraft
	velocity.y += GRAVITY * delta

	# Auftrieb und Wasserwiderstand
	if water_fraction > 0.0:

		velocity.y -= (
			get_buoyancy()
			* water_fraction
			* delta
		)

		velocity *= exp(
			-5.0 * water_fraction * delta
		)

	velocity.y = clampf(
		velocity.y,
		-100.0,
		MAX_FALL_SPEED
	)

	# Bodenreibung
	if grounded:

		velocity.x = move_toward(
			velocity.x,
			0.0,
			FRICTION * delta
		)

	# Bewegung
	move_axis(velocity.x * delta, true)
	move_axis(velocity.y * delta, false)

	grounded = collides(
		global_position + Vector2(0, 1)
	)

	if global_position.y > terrain.HEIGHT + 50:

		queue_free()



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
				velocity.x *= -BOUNCE

			else:
				if absf(velocity.y) > 60.0:
					velocity.y *= -BOUNCE
				else:
					velocity.y = 0.0

			return

		global_position = next_pos


func collides(pos: Vector2) -> bool:

	var local_pos = terrain.to_local(pos)

	var px = floori(local_pos.x)
	var py = floori(local_pos.y)

	for x in range(px - RADIUS, px + RADIUS + 1):
		for y in range(py - RADIUS, py + RADIUS + 1):

			if terrain.is_solid(x, y):
				return true

	return false


func pick_up(player: Node2D):

	if is_instance_valid(carrier):
		return

	carrier = player
	velocity = Vector2.ZERO


func release(throw_velocity: Vector2):

	carrier = null
	show()
	velocity = throw_velocity
	pickup_timer = 0.4


func _draw():

	match item_type:

		ItemType.STEIN:

			draw_colored_polygon(
				PackedVector2Array([
					Vector2(-5, 1),
					Vector2(-3, -4),
					Vector2(2, -5),
					Vector2(5, -1),
					Vector2(4, 4),
					Vector2(-3, 5)
				]),
				Color("#777B80")
			)

			draw_rect(
				Rect2(-3, -3, 5, 2),
				Color("#AEB3B8")
			)

			draw_rect(
				Rect2(0, 2, 4, 2),
				Color("#50555B")
			)

		ItemType.GOLD:

			draw_colored_polygon(
				PackedVector2Array([
					Vector2(-5, 0),
					Vector2(-2, -5),
					Vector2(3, -4),
					Vector2(5, 1),
					Vector2(2, 5),
					Vector2(-4, 3)
				]),
				Color("#DCB74A")
			)

			draw_rect(
				Rect2(-2, -3, 4, 2),
				Color("#FFE394")
			)

			draw_rect(
				Rect2(1, 2, 3, 2),
				Color("#A9842E")
			)

		ItemType.HOLZ:

			draw_rect(
				Rect2(-5, -4, 10, 8),
				Color("#98663C")
			)

			draw_rect(
				Rect2(-4, -2, 7, 1),
				Color("#67462F")
			)

			draw_rect(
				Rect2(-3, 1, 6, 1),
				Color("#67462F")
			)

			draw_rect(
				Rect2(3, -4, 2, 8),
				Color("#D6A579")
			)

		ItemType.BRETT:

			draw_rect(
				Rect2(-5, -3, 10, 6),
				Color("#D6A579")
			)

			draw_rect(
				Rect2(-5, 1, 10, 2),
				Color("#98663C")
			)

			draw_line(
				Vector2(-4, -1),
				Vector2(4, -1),
				Color("#A57849"),
				1.0
			)

		ItemType.ZIEGEL:

			draw_rect(
				Rect2(-5, -3, 10, 6),
				Color("#B75E43")
			)

			draw_rect(
				Rect2(-5, -3, 10, 2),
				Color("#D68A6B")
			)

			draw_rect(
				Rect2(-5, 2, 10, 1),
				Color("#85432E")
			)

		ItemType.GOLDBARREN:

			draw_colored_polygon(
				PackedVector2Array([
					Vector2(-5, 3),
					Vector2(-3, -3),
					Vector2(3, -3),
					Vector2(5, 3)
				]),
				Color("#EAC65B")
			)

			draw_rect(
				Rect2(-3, -3, 6, 2),
				Color("#FFE394")
			)

			draw_rect(
				Rect2(-5, 2, 10, 1),
				Color("#A9842E")
			)

		ItemType.KOHLE:

			draw_colored_polygon(
				PackedVector2Array([
					Vector2(-5, 0),
					Vector2(-3, -4),
					Vector2(1, -5),
					Vector2(5, -2),
					Vector2(4, 3),
					Vector2(0, 5),
					Vector2(-4, 3)
				]),
				Color("#303238")
			)

			draw_rect(
				Rect2(-3, -3, 4, 2),
				Color("#62666E")
			)

			draw_rect(
				Rect2(1, 1, 3, 2),
				Color("#181A1E")
			)


func get_water_fraction() -> float:

	var water = get_parent().get_node_or_null("Water")

	if water == null:
		return 0.0

	var wet_pixels := 0
	var total_pixels := 0

	for x in range(-4, 5, 2):

		for y in range(-4, 5, 2):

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


func get_buoyancy() -> float:

	match item_type:

		ItemType.HOLZ:
			return 1100.0

		ItemType.BRETT:
			return 1400.0

		ItemType.STEIN:
			return 250.0

		ItemType.GOLD:
			return 80.0

		ItemType.ZIEGEL:
			return 350.0

		ItemType.GOLDBARREN:
			return 50.0

		ItemType.KOHLE:
			return 450.0

	return 0.0

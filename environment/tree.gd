
extends Node2D

const MAX_HEALTH = 5
const GROWTH_TIME = 30.0
const REGROW_TIME = 60.0
const FALL_TIME = 0.8
const WOOD_AMOUNT = 3

var health := MAX_HEALTH
var growth := 1.0

var is_cut := false
var is_falling := false

var fall_progress := 0.0
var fall_direction := 1

var regrow_timer := 0.0
var hit_timer := 0.0

@onready var world = get_parent()


func _ready():
	add_to_group("trees")

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	queue_redraw()


func _process(delta):
	hit_timer = maxf(0.0, hit_timer - delta)

	# Baum faellt um
	if is_falling:
		fall_progress += delta / FALL_TIME

		if fall_progress >= 1.0:
			finish_felling()

	# Nachwachsen
	elif is_cut:
		regrow_timer -= delta

		if regrow_timer <= 0.0:
			is_cut = false
			health = MAX_HEALTH
			growth = 0.15

	# Baumwachstum
	elif growth < 1.0:
		growth = minf(
			1.0,
			growth + delta / GROWTH_TIME
		)

	queue_redraw()


# Baum mit Axt treffen
func chop(direction: int):
	if is_cut or is_falling:
		return

	if growth < 1.0:
		return

	health -= 1
	hit_timer = 0.15

	if health <= 0:
		fall_direction = direction
		fall_progress = 0.0
		is_falling = true


# Pruefen, ob die Axt den Stamm trifft
func can_chop_at(target: Vector2) -> bool:
	if is_cut or is_falling:
		return false

	if growth < 1.0:
		return false

	var local_target = to_local(target)

	return (
		absf(local_target.x) <= 8.0
		and local_target.y >= -40.0
		and local_target.y <= 2.0
	)


# Baumfaellung abschliessen
func finish_felling():
	is_falling = false
	is_cut = true

	regrow_timer = REGROW_TIME

	for i in range(WOOD_AMOUNT):
		var spawn_pos = global_position + Vector2(
			fall_direction * (8 + i * 10),
			-16
		)

		world.spawn_item(
			2,
			spawn_pos,
			Vector2(
				fall_direction * (30 + i * 15),
				-60
			)
		)


# Baum zeichnen
func _draw():

	# Baumstumpf
	if is_cut:
		draw_rect(
			Rect2(-4, -7, 8, 7),
			Color("#805333")
		)

		draw_rect(
			Rect2(-4, -7, 8, 2),
			Color("#D6A579")
		)

		return

	var angle := 0.0

	if is_falling:
		angle = (
			clampf(fall_progress, 0.0, 1.0)
			* PI / 2.0
			* fall_direction
		)

	elif hit_timer > 0.0:
		angle = sin(hit_timer * 80.0) * 0.04

	draw_set_transform(
		Vector2.ZERO,
		angle,
		Vector2(growth, growth)
	)

	# Baumstamm
	draw_rect(
		Rect2(-4, -43, 8, 43),
		Color("#805333")
	)

	draw_rect(
		Rect2(-3, -40, 2, 39),
		Color("#A57849")
	)

	# Rinde
	for y in range(-38, 0, 7):
		draw_rect(
			Rect2(1, y, 2, 4),
			Color("#67462F")
		)

	# Aeste
	draw_line(
		Vector2(0, -25),
		Vector2(-14, -43),
		Color("#805333"),
		4.0
	)

	draw_line(
		Vector2(0, -32),
		Vector2(14, -48),
		Color("#805333"),
		4.0
	)

	# Baumkrone
	draw_rect(
		Rect2(-23, -57, 46, 22),
		Color("#38763A")
	)

	draw_rect(
		Rect2(-16, -65, 32, 30),
		Color("#43883E")
	)

	draw_rect(
		Rect2(-25, -51, 15, 12),
		Color("#38763A")
	)

	draw_rect(
		Rect2(10, -53, 16, 15),
		Color("#38763A")
	)

	# Helle Blaetter
	draw_rect(
		Rect2(-14, -61, 20, 8),
		Color("#579B42")
	)

	draw_rect(
		Rect2(-19, -51, 12, 6),
		Color("#4C913C")
	)

	draw_rect(
		Rect2(8, -56, 10, 7),
		Color("#579B42")
	)

	# Beschaedigter Stamm
	if health < MAX_HEALTH:
		draw_rect(
			Rect2(
				-4,
				-14,
				float(MAX_HEALTH - health),
				3
			),
			Color("#D6A579")
		)

	draw_set_transform(Vector2.ZERO)

	# Lebensanzeige des Baumes
	if health < MAX_HEALTH and not is_falling:
		draw_rect(
			Rect2(-15, -73, 30, 4),
			Color("#333333")
		)

		draw_rect(
			Rect2(
				-15,
				-73,
				30.0 * health / MAX_HEALTH,
				4
			),
			Color("#4CAF50")
		)

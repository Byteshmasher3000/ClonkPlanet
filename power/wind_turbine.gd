
extends Node2D

const MAX_POWER = 100.0
const TOWER_HEIGHT = 64
const BLADE_LENGTH = 25.0
const WIND_CHANGE_INTERVAL = 8.0

var wind_strength := 0.65
var target_wind := 0.65
var wind_timer := 0.0

var rotor_angle := 0.0
var current_power := 0.0

var power_manager: Node2D


func _ready():

	add_to_group("wind_turbines")
	add_to_group("power_producers")

	z_index = -1

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	power_manager = get_parent().get_node_or_null(
		"PowerManager"
	)

	if is_instance_valid(power_manager):

		power_manager.register_producer(
			self,
			0.0,
			0
		)

	queue_redraw()


func _physics_process(delta):

	# Windstaerke veraendern
	wind_timer += delta

	if wind_timer >= WIND_CHANGE_INTERVAL:

		wind_timer = 0.0

		target_wind = randf_range(
			0.0,
			1.0
		)

	# Sanfter Windwechsel
	wind_strength = move_toward(
		wind_strength,
		target_wind,
		delta * 0.08
	)

	# Rotor drehen
	rotor_angle += (
		wind_strength * 5.0 * delta
	)

	rotor_angle = fposmod(
		rotor_angle,
		TAU
	)

	# Strom erzeugen
	current_power = (
		MAX_POWER * wind_strength
	)

	if is_instance_valid(power_manager):

		power_manager.set_production(
			self,
			current_power
		)

	queue_redraw()


func _exit_tree():

	if is_instance_valid(power_manager):

		power_manager.unregister_object(self)


func _draw():

	draw_foundation()
	draw_tower()
	draw_generator()
	draw_rotor()
	draw_power_display()


# Fundament
func draw_foundation():

	draw_rect(
		Rect2(-13, -5, 26, 5),
		Color("#777B80")
	)

	draw_rect(
		Rect2(-11, -7, 22, 3),
		Color("#AEB3B8")
	)


# Turm
func draw_tower():

	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-7, -5),
			Vector2(-3, -TOWER_HEIGHT),
			Vector2(3, -TOWER_HEIGHT),
			Vector2(7, -5)
		]),
		Color("#BFC3C9")
	)

	draw_line(
		Vector2(-3, -TOWER_HEIGHT),
		Vector2(-7, -5),
		Color("#777B80"),
		2.0
	)

	draw_line(
		Vector2(3, -TOWER_HEIGHT),
		Vector2(7, -5),
		Color("#E5E7EB"),
		2.0
	)

	# Wartungstuer
	draw_rect(
		Rect2(-3, -15, 6, 10),
		Color("#50555B")
	)


# Generator
func draw_generator():

	draw_rect(
		Rect2(-7, -70, 18, 12),
		Color("#777B80")
	)

	draw_rect(
		Rect2(-6, -70, 16, 3),
		Color("#BFC3C9")
	)

	draw_rect(
		Rect2(7, -66, 3, 5),
		Color("#50555B")
	)


# Rotorblaetter
func draw_rotor():

	var center = Vector2(
		0,
		-TOWER_HEIGHT
	)

	for i in range(3):

		var angle = (
			rotor_angle
			+ i * TAU / 3.0
		)

		var direction = Vector2(
			cos(angle),
			sin(angle)
		)

		var side = Vector2(
			-direction.y,
			direction.x
		)

		var tip = (
			center
			+ direction * BLADE_LENGTH
		)

		draw_colored_polygon(
			PackedVector2Array([
				center + side * 2.0,
				center + direction * 8.0
					+ side * 4.0,
				tip + side * 1.0,
				tip - side * 1.0,
				center - side * 2.0
			]),
			Color("#E5E7EB")
		)

	draw_circle(
		center,
		4.0,
		Color("#50555B")
	)

	draw_circle(
		center,
		2.0,
		Color("#BFC3C9")
	)


# Leistungsanzeige
func draw_power_display():
	if not preload("res://ui/building_display.gd").place(self, Rect2(-48, -123, 96, 29)):
		return

	draw_rect(
		Rect2(-48, -123, 96, 29),
		Color("#202830EE")
	)

	draw_rect(
		Rect2(-48, -123, 96, 29),
		Color("#E7C56D"),
		false,
		1.0
	)

	draw_string(
		ThemeDB.fallback_font,
		Vector2(-40, -112),
		"Windkraftanlage",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		9,
		Color.WHITE
	)

	draw_string(
		ThemeDB.fallback_font,
		Vector2(-40, -100),
		"Leistung: "
		+ str(roundi(current_power))
		+ " E",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		9,
		Color("#E7C56D")
	)

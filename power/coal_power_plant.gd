extends Node2D

const MAX_POWER = 150.0
const BURN_DURATION = 30.0
const CAPACITY = 10
const ITEM_COAL = 6
const INTERACTION_REACH = 48.0
const WIDTH = 80
const HEIGHT = 68

var stored_coal := 0
var burn_remaining := 0.0
var current_power := 0.0
var smoke_timer := 0.0
var smoke: Array[Dictionary] = []
var flame_time := 0.0
var power_manager: Node2D

@onready var player = get_parent().get_node("Player")

func _ready():
	add_to_group("buildings")
	add_to_group("coal_power_plants")
	add_to_group("power_producers")
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	power_manager = get_parent().get_node_or_null("PowerManager")
	if is_instance_valid(power_manager):
		power_manager.register_producer(self, 0.0, 0)
	queue_redraw()

func _exit_tree():
	if is_instance_valid(power_manager):
		power_manager.unregister_object(self)

func is_active_plant() -> bool:
	if player.is_dead:
		return false
	var nearest: Node2D = null
	var distance := INTERACTION_REACH
	for plant in get_tree().get_nodes_in_group("coal_power_plants"):
		if plant.is_queued_for_deletion():
			continue
		var d: float = player.global_position.distance_to(plant.global_position)
		if d <= distance and (nearest == null or d < distance):
			nearest = plant
			distance = d
	return nearest == self

func _input(event):
	if not event is InputEventKey:
		return
	if not event.pressed or event.echo or event.keycode != KEY_F:
		return
	if not is_active_plant():
		return
	if not is_instance_valid(player.carried_item):
		return
	var item = player.carried_item
	if item.item_type != ITEM_COAL or stored_coal >= CAPACITY:
		return
	stored_coal += 1
	player.carried_item = null
	item.carrier = null
	item.queue_free()

func _physics_process(delta):
	if burn_remaining > 0.0:
		burn_remaining -= delta
	while burn_remaining <= 0.0 and stored_coal > 0:
		stored_coal -= 1
		burn_remaining += BURN_DURATION
	burn_remaining = maxf(0.0, burn_remaining)
	current_power = MAX_POWER if burn_remaining > 0.0 else 0.0
	if is_instance_valid(power_manager):
		power_manager.set_production(self, current_power)
	if current_power > 0.0:
		flame_time += delta
		smoke_timer += delta
		while smoke_timer >= 0.18:
			smoke_timer -= 0.18
			smoke.append({"pos": Vector2(28, -70), "life": 2.4, "drift": randf_range(5.0, 14.0)})
	else:
		smoke_timer = 0.0
	for i in range(smoke.size() - 1, -1, -1):
		var p: Dictionary = smoke[i]
		p["life"] -= delta
		if p["life"] <= 0.0:
			smoke.remove_at(i)
			continue
		p["pos"] += Vector2(p["drift"], -22.0) * delta
	queue_redraw()

func _draw():
	# Rauch
	for p in smoke:
		var life: float = p["life"]
		var color := Color("#777B80")
		color.a = clampf(life / 2.4, 0.0, 1.0) * 0.7
		draw_circle(p["pos"], 3.0 + (2.4 - life) * 3.0, color)
	# Schornstein und Ziegelwand
	draw_rect(Rect2(21, -68, 14, 68), Color("#85432E"))
	draw_rect(Rect2(21, -68, 4, 68), Color("#B75E43"))
	for y in range(-65, 0, 7):
		draw_line(Vector2(21, y), Vector2(35, y), Color("#67462F"))
	draw_rect(Rect2(18, -71, 20, 5), Color("#50555B"))
	draw_rect(Rect2(-40, -36, 80, 36), Color("#B75E43"))
	for y in range(-36, 0, 6):
		draw_line(Vector2(-40, y), Vector2(40, y), Color("#85432E"))
		for x in range(-36 + (absi(floori(float(y) / 6.0)) % 2) * 5, 40, 10):
			draw_line(Vector2(x, y), Vector2(x, y + 6), Color("#85432E"))
	draw_colored_polygon(PackedVector2Array([Vector2(-44,-36), Vector2(-30,-49), Vector2(30,-49), Vector2(44,-36)]), Color("#50555B"))
	draw_rect(Rect2(-40,-4,80,4), Color("#777B80"))
	# Feuerkammer
	draw_rect(Rect2(-32,-26,24,22), Color("#303238"))
	draw_rect(Rect2(-29,-23,18,16), Color("#181A1E"))
	if current_power > 0.0:
		var h := 9.0 + sin(flame_time * 12.0) * 3.0
		draw_colored_polygon(PackedVector2Array([Vector2(-28,-8), Vector2(-26,-15), Vector2(-22,-12), Vector2(-20,-8-h), Vector2(-16,-14), Vector2(-12,-8)]), Color("#F09A35"))
		draw_colored_polygon(PackedVector2Array([Vector2(-24,-8), Vector2(-20,-15), Vector2(-16,-8)]), Color("#FFE394"))
	# Generator und Anschluss
	draw_rect(Rect2(-5,-28,25,24), Color("#50555B"))
	draw_circle(Vector2(10,-16), 7, Color("#777B80"))
	draw_circle(Vector2(10,-16), 4, Color("#EAC65B") if current_power > 0.0 else Color("#303238"))
	draw_circle(Vector2(0,-16), 4, Color("#34383E"))
	draw_circle(Vector2(0,-16), 2, Color("#E7C56D"))
	# Kohlevorrat
	for i in range(stored_coal):
		draw_rect(Rect2(23 + (i % 3) * 5, -6 - floori(float(i)/3.0)*4, 5, 4), Color("#303238"))
	draw_display()

func draw_display():
	if not preload("res://ui/building_display.gd").place(self, Rect2(-65, -132, 130, 54)):
		return
	draw_rect(Rect2(-65,-132,130,54), Color("#202830EE"))
	draw_rect(Rect2(-65,-132,130,54), Color("#E7C56D"), false, 1.0)
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(-59,-121), "Kohlekraftwerk", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
	draw_string(font, Vector2(-59,-110), "Leistung: " + str(roundi(current_power)) + " E", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#E7C56D"))
	draw_string(font, Vector2(-59,-99), "F: Kohle " + str(stored_coal) + "/" + str(CAPACITY), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#A0A4AC"))
	draw_string(font, Vector2(-59,-88), "Brenndauer: " + str(ceili(burn_remaining)) + " s", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)

extends Node2D



enum Product {
	BRETTER,
	ZIEGEL,
	GOLDBARREN,
	LORE
}

const INPUTS := [{2:1}, {7:2}, {1:2}, {3:4, 0:2}]
const OUTPUTS := [3,4,5]
const AMOUNTS := [2,2,1]

var stored_planks := 0
var stored_bricks := 0
var stored_bars := 0

var production_active := false:
	set(value):
		production_active = value
		if is_node_ready():
			set_process(true)
var production_type := Product.BRETTER
# Saved progress includes powered time accumulated between background ticks.
var work_credit := 0.0
var production_timer := 0.0:
	get:
		return maxf(0.0,production_timer-work_credit)
	set(value):
		production_timer = value
		work_credit = 0.0
var production_duration := 1.0

var status_text := "Bereit"

@onready var world = get_parent()
@onready var player = world.get_node("Player")
@onready var power_manager = world.get_node("PowerManager")

var production_powered := false



func _ready():

	add_to_group("buildings")
	add_to_group("workshops")
	add_to_group("power_consumers")

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	power_manager.register_consumer(self, 0.0)

	queue_redraw()



func _exit_tree():
	if is_instance_valid(power_manager):
		power_manager.unregister_object(self)


func get_power_demand() -> float:
	if not production_active:
		return 0.0
	match production_type:
		Product.BRETTER:
			return 20.0
		Product.ZIEGEL:
			return 30.0
		Product.GOLDBARREN:
			return 50.0
		Product.LORE:
			return 60.0
	return 0.0


func refresh_power():
	power_manager.set_demand(self, get_power_demand())
	var cables = world.get_node_or_null("CableManager")
	if is_instance_valid(cables):
		cables.update_networks()
	else:
		power_manager.update_power_networks()
	production_powered = production_active and power_manager.has_power(self)


func hand_operation() -> bool:
	return production_active and not production_powered and player.inside == self

var last_visual_state := -1

func _process(delta):
	if not production_active:
		queue_redraw()
		set_process(false)
		return
	update_work(delta,1.0,world.simulation_tier(position))

func update_work(delta: float, speed: float, tier: int):
	production_powered = production_active and power_manager.has_power(self)
	var manual := hand_operation()
	if production_powered or manual:
		work_credit += delta * (0.5 if manual else speed)
		if tier > 0 and last_visual_state == -1 and work_credit < (0.1 if tier == 1 else 0.5) and production_timer > 0.0:
			return
		var remaining := production_timer
		production_timer = remaining
		if production_timer <= 0.0:
			finish_production()
	# Ruhende Betriebe nur bei Zustandswechseln neu zeichnen.
	if tier > 0:
		if last_visual_state != -1:
			last_visual_state = -1
			queue_redraw()
		return
	var running := production_powered or hand_operation()
	var visual_state := int(production_active) + 2*int(running) + 4*int(world.research.level >= 7)
	refresh_visuals(running,visual_state != last_visual_state)
	last_visual_state = visual_state

func refresh_visuals(running: bool, changed: bool):
	if running or changed:
		queue_redraw()


func start_production(type: int):

	if production_active:
		return

	match type:

		Product.BRETTER:
			if not consume_recipe(INPUTS[type]):
				status_text = "Holz fehlt"
				return

			production_duration = 3.0
			status_text = "Bretter werden hergestellt"

		Product.ZIEGEL:
			if not consume_recipe(INPUTS[type]):
				status_text = "Erde fehlt"
				return

			production_duration = 4.0
			status_text = "Ziegel werden hergestellt"

		Product.GOLDBARREN:
			if not consume_recipe(INPUTS[type]):
				status_text = "Gold fehlt"
				return

			production_duration = 6.0
			status_text = "Gold wird verarbeitet"

		_:
			return

	production_type = type
	production_timer = production_duration
	production_active = true
	refresh_power()


# Erst alle Zutaten prüfen, dann aus Inventar und Lagern abbuchen.
func consume_recipe(inputs: Dictionary) -> bool:
	return preload("res://gameplay/materials.gd").new(player, global_position).consume(inputs)


# Produktion abschliessen
func finish_production():

	if production_type == Product.LORE:
		finish_cart_production()
	else:
		var type: int = OUTPUTS[production_type]
		var amount: int = AMOUNTS[production_type]
		var delivered := 0
		while delivered < amount and not player.is_dead and player.slot_for(type) >= 0:
			var item = world.spawn_item(type, player.global_position)
			if not player.store_item(item):
				item.queue_free()
				break
			delivered += 1
		var remaining := amount - delivered
		match production_type:
			Product.BRETTER:
				stored_planks += remaining
			Product.ZIEGEL:
				stored_bricks += remaining
			Product.GOLDBARREN:
				stored_bars += remaining
		var name_text = preload("res://buildings/warehouse.gd").ITEM_NAMES[type]
		world.get_node("HUD").journal.record(name_text,amount)
		status_text = "%s × %d im Inventar" % [name_text, delivered]
		if remaining:
			status_text += " · %d in der Werkstatt" % remaining

	production_active = false
	production_timer = 0.0
	refresh_power()


# Produktionsfortschritt
func get_progress() -> float:

	if not production_active:
		return 0.0

	return clampf(
		1.0 - production_timer / production_duration,
		0.0,
		1.0
	)


# Fertige Waren entnehmen
func withdraw_product(type: int):

	if player.slot_for(type) < 0:

		status_text = "Inventar voll"
		return

	match type:

		3:

			if stored_planks <= 0:
				return

			stored_planks -= 1

		4:

			if stored_bricks <= 0:
				return

			stored_bricks -= 1

		5:

			if stored_bars <= 0:
				return

			stored_bars -= 1

		_:
			return

	var spawn_pos = (
		player.global_position
		+ Vector2(player.facing * 12, -14)
	)

	var item = world.spawn_item(
		type,
		spawn_pos
	)

	player.store_item(item, true)

	status_text = "Ware entnommen"

	queue_redraw()


# Lore herstellen
func start_cart_production():

	if production_active:
		return

	if not consume_recipe(INPUTS[Product.LORE]):
		status_text = "4 Bretter / 2 Stein fehlen"
		return

	production_type = Product.LORE
	production_duration = 8.0
	production_timer = 8.0
	production_active = true
	refresh_power()

	status_text = "Lore wird gebaut"


# Fertige Lore erzeugen
func finish_cart_production():

	var local_pos = world.terrain.to_local(
		global_position
	)

	var cart = world.spawn_cart(
		roundi(local_pos.x) + 35
	)

	if is_instance_valid(cart):

		status_text = "Lore fertig"

	else:

		status_text = "Kein Untergrund"


# Werkstatt zeichnen
func _draw():
	if world.terrain.profile in Worlds.THEMES:
		preload("res://environment/theme_skins.gd").facade(self,world.terrain.profile,true)
		if production_powered:
			draw_smoke()
		return

	# Holzwand
	draw_rect(
		Rect2(-36, -36, 72, 36),
		Color("#A57849")
	)

	for y in range(-36, 0, 5):

		draw_line(
			Vector2(-36, y),
			Vector2(36, y),
			Color("#805333"),
			1.0
		)

	# Stuetzbalken
	draw_rect(
		Rect2(-36, -36, 4, 36),
		Color("#67462F")
	)

	draw_rect(
		Rect2(32, -36, 4, 36),
		Color("#67462F")
	)

	# Schornstein
	draw_rect(
		Rect2(19, -63, 9, 30),
		Color("#777B80")
	)

	draw_rect(
		Rect2(17, -65, 13, 4),
		Color("#50555B")
	)

	# Dach
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-42, -34),
			Vector2(0, -58),
			Vector2(42, -34)
		]),
		Color("#67462F")
	)

	draw_line(
		Vector2(-42, -34),
		Vector2(0, -58),
		Color("#98663C"),
		3.0
	)

	draw_line(
		Vector2(0, -58),
		Vector2(42, -34),
		Color("#98663C"),
		3.0
	)

	# Werkstatteingang
	draw_rect(
		Rect2(-12, -27, 24, 27),
		Color("#44352A")
	)

	# Werkbank
	draw_rect(
		Rect2(-10, -13, 20, 4),
		Color("#98663C")
	)

	draw_rect(
		Rect2(-8, -9, 3, 9),
		Color("#67462F")
	)

	draw_rect(
		Rect2(5, -9, 3, 9),
		Color("#67462F")
	)

	# Amboss
	draw_rect(
		Rect2(-6, -17, 12, 4),
		Color("#777B80")
	)

	draw_rect(
		Rect2(-3, -13, 6, 3),
		Color("#50555B")
	)

	# Fenster
	draw_window(Vector2(-28, -25))
	draw_window(Vector2(18, -25))

	# Schild
	draw_rect(
		Rect2(-24, -35, 48, 9),
		Color("#D6A579")
	)

	draw_string(
		ThemeDB.fallback_font,
		Vector2(-20, -28),
		"WERKSTATT",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		7,
		Color("#44352A")
	)

	if production_powered:

		draw_smoke()


func draw_window(pos: Vector2):

	draw_rect(
		Rect2(pos, Vector2(10, 12)),
		Color("#67462F")
	)

	draw_rect(
		Rect2(
			pos + Vector2(2, 2),
			Vector2(6, 8)
		),
		Color("#7098AA")
	)

	draw_line(
		pos + Vector2(5, 2),
		pos + Vector2(5, 10),
		Color("#67462F"),
		1.0
	)

	draw_line(
		pos + Vector2(2, 6),
		pos + Vector2(8, 6),
		Color("#67462F"),
		1.0
	)


# Rauch waehrend der Produktion
func draw_smoke():

	var time = Time.get_ticks_msec() / 1000.0

	for i in range(3):

		var progress = fposmod(
			time * 0.7 + i / 3.0,
			1.0
		)

		var pos = Vector2(
			23 + progress * 10,
			-68 - progress * 22
		)

		var size = 3.0 + progress * 4.0

		var color = Color(
			0.65,
			0.65,
			0.65,
			1.0 - progress
		)

		draw_rect(
			Rect2(pos, Vector2(size, size)),
			color
		)


# Produktionsmenue

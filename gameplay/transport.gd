extends Node2D

enum Mode { LIFT, WINCH, BELT }
var mode := 0
var depth := 0.0
var direction := 1
var phase := 0.0
@onready var player = get_parent().get_node("Player")
@onready var power = get_parent().get_node("PowerManager")
@onready var terrain = get_parent().get_node("Terrain")

func _ready():
	add_to_group("transport")
	# Resolve contact after gravity, including vehicles added later.
	process_physics_priority = 10
	if mode == Mode.LIFT:
		add_to_group("power_consumers")
		power.register_consumer(self, 15.0, -1)

func _exit_tree():
	if mode == Mode.LIFT and is_instance_valid(power):
		power.unregister_object(self)

func controls_enabled() -> bool:
	return not player.is_dead and not is_instance_valid(player.inside) and not player.inventory_open

func _input(event):
	if mode != Mode.BELT or not controls_enabled():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_J:
		var nearest = self
		var distance = player.global_position.distance_to(global_position)
		for rig in get_tree().get_nodes_in_group("transport"):
			if rig.mode == Mode.BELT and player.global_position.distance_to(rig.global_position) < distance:
				nearest = rig
				break
		if nearest == self and distance <= 28:
			direction *= -1

func _physics_process(delta):
	queue_redraw()
	if mode == Mode.BELT:
		phase = fposmod(phase + direction * delta * 60, 12)
		for item in get_tree().get_nodes_in_group("items"):
			if is_instance_valid(item.carrier) or item.is_queued_for_deletion():
				continue
			var offset := to_local(item.global_position)
			if absf(offset.x) <= 24 and offset.y >= -11 and offset.y <= 1 and item.velocity.y >= 0:
				item.move_axis(-9 - offset.y, false)
				item.velocity.y = 0
				item.grounded = true
				item.velocity.x = direction * 60.0
		return

	var end := global_position + Vector2.DOWN * depth
	var nearby = player.global_position.distance_to(global_position) <= 34
	var rider = null
	if mode == Mode.LIFT:
		if not player.is_dead and not is_instance_valid(player.inside) and absf(player.global_position.x - end.x) <= 17 and absf(player.global_position.y - end.y) <= 9 and player.velocity.y >= 0:
			rider = player
			for cart in get_tree().get_nodes_in_group("carts"):
				if cart.riding():
					rider = null
	else:
		for cart in get_tree().get_nodes_in_group("carts"):
			if not cart.grabbed and cart.global_position.distance_to(end) <= 18:
				rider = cart
				break

	var axis := 0
	if controls_enabled() and (nearby or rider == player) and (mode == Mode.WINCH or power.has_power(self)):
		axis = int(Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_UP))
	advance(axis, delta, rider)

func advance(axis: int, delta: float, rider):
	var speed := 72.0 if mode == Mode.LIFT else 40.0
	var limit := maxf(0, terrain.HEIGHT - terrain.to_local(global_position).y - 1)
	var target := clampf(depth + axis * speed * delta, 0, limit)
	for i in ceili(absf(target - depth)):
		var next := move_toward(depth, target, 1)
		var point := Vector2i(terrain.to_local(global_position + Vector2.DOWN * next))
		if terrain.is_solid(point.x, point.y - 1):
			break
		if rider and rider.collides(rider.position + Vector2.DOWN * (global_position.y + next - rider.global_position.y)):
			break
		depth = next
	if rider:
		rider.move_axis(global_position.y + depth - rider.global_position.y, false)
		rider.velocity.y = 0
		rider.grounded = true

func _draw():
	var steel := Color("#405367")
	var brass := Color("#ffc05a")
	var label := ""
	if mode == Mode.BELT:
		draw_rect(Rect2(-24,-5,48,5), steel)
		for i in 4:
			var p := Vector2(-18 + i * 12, -3)
			draw_circle(p, 3, Color("#96a7ad"))
			draw_circle(p, 1, steel)
			draw_line(Vector2(-24+i*12+phase,-6), Vector2(-24+i*12+phase,-4), brass, 2)
		label = "J  Band " + ("→" if direction > 0 else "←")
	else:
		draw_rect(Rect2(-16,-24,32,8), steel)
		var lift := mode == Mode.LIFT
		var width := 17 if lift else 4
		for side in [-1,1]:
			draw_line(Vector2(side*12,-20), Vector2(side*width,depth), Color("#b9b7a6"))
		draw_rect(Rect2(-width,depth-2,width*2,3), brass)
		draw_circle(Vector2(0,-19), 6, brass)
		draw_line(Vector2(0,-19), Vector2(0,-19)+Vector2.RIGHT.rotated(depth/6)*5, steel, 2)
		label = "↑ ↓  Winde" if not lift else ("↑ ↓  Aufzug" if power.has_power(self) else "Strom fehlt · 15")
	if global_position.distance_to(player.global_position) <= 34:
		draw_string(ThemeDB.fallback_font, Vector2(-35,-32), label, HORIZONTAL_ALIGNMENT_CENTER, 70, 8)


extends Node2D

enum Mode { LIFT, WINCH, BELT, LINING, TRACK }
var mode := 0
var depth := 0.0
var direction := 1
var phase := 0.0
@onready var player = get_parent().get_node("Player")
@onready var power = get_parent().get_node("PowerManager")
@onready var terrain = get_parent().get_node("Terrain")

func _ready():
	add_to_group("transport")
	if mode in [Mode.LINING, Mode.TRACK]:
		add_to_group("mine_sections")
		if mode == Mode.TRACK:
			add_to_group("rails")
		z_index = -2 if mode == Mode.LINING else -1
		set_physics_process(false)
		set_process_input(false)
		return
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

func control_distance() -> float:
	var offset := to_local(player.global_position)
	return minf(offset.length(), offset.distance_to(Vector2.DOWN * depth))

func _input(event):
	if mode == Mode.LIFT and controls_enabled() and event is InputEventKey and event.pressed and not event.echo and Bindings.logical(event) == KEY_W:
		var closest = null
		var distance := 34.0
		for rig in get_tree().get_nodes_in_group("transport"):
			if rig.mode == Mode.LIFT and rig.control_distance() <= distance:
				closest = rig
				distance = rig.control_distance()
		if closest == self:
			var active = get_tree().get_first_node_in_group("selected_lift")
			if active:
				active.remove_from_group("selected_lift")
			if active != self:
				add_to_group("selected_lift")
			get_viewport().set_input_as_handled()
		return
	if mode != Mode.BELT or not controls_enabled():
		return
	if event is InputEventKey and event.pressed and not event.echo and Bindings.logical(event) == KEY_J:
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
	if is_in_group("selected_lift") and (not controls_enabled() or control_distance() > 34):
		remove_from_group("selected_lift")
	var enabled = nearby and not get_tree().get_first_node_in_group("selected_lift") if mode == Mode.WINCH else is_in_group("selected_lift") and power.has_power(self)
	if controls_enabled() and enabled:
		axis = int(Bindings.held(KEY_DOWN)) - int(Bindings.held(KEY_UP))
	advance(axis, delta, rider)

func clear_row(point: Vector2i) -> bool:
	var types = terrain.MaterialType
	for x in range(point.x - 17, point.x + 17):
		if not terrain.is_inside(x, point.y) or terrain.get_terrain_material(x, point.y) not in [types.LUFT, types.ERDE, types.GRAS, types.SAND, types.SCHNEE]:
			return false
	for x in range(point.x - 17, point.x + 17):
		if terrain.is_solid(x, point.y):
			terrain.set_terrain_material(x, point.y, types.LUFT)
	return true

func advance(axis: int, delta: float, rider):
	var speed := 72.0 if mode == Mode.LIFT else 40.0
	var limit := maxf(0, terrain.HEIGHT - terrain.to_local(global_position).y - 1)
	var target := clampf(depth + axis * speed * delta, 0, limit)
	for i in ceili(absf(target - depth)):
		var next := move_toward(depth, target, 1)
		var point := Vector2i(terrain.to_local(global_position + Vector2.DOWN * next))
		if mode == Mode.LIFT and axis > 0 and not clear_row(point + Vector2i.UP):
			break
		if terrain.is_solid(point.x, point.y - 1):
			break
		if rider and rider.collides(rider.position + Vector2.DOWN * (global_position.y + next - rider.global_position.y)):
			break
		depth = next
	if rider:
		rider.move_axis(global_position.y + depth - rider.global_position.y, false)
		rider.velocity.y = 0
		rider.grounded = true

static func draw_section(canvas: Node2D, track: bool):
	var wood := Color("#995b32")
	var edge := Color("#dc9954")
	var iron := Color("#39414d")
	if track:
		for x in range(-22, 24, 8):
			canvas.draw_rect(Rect2(x,-3,5,4), wood)
			canvas.draw_rect(Rect2(x,-2,5,1), edge)
			canvas.draw_rect(Rect2(x+2,-3,1,2), iron)
		canvas.draw_rect(Rect2(-24,-5,48,3), iron)
		canvas.draw_rect(Rect2(-24,-5,48,1), Color("#e5f2fa"))
		canvas.draw_rect(Rect2(-24,-4,48,1), Color("#8296a0"))
		return
	for i in 5:
		canvas.draw_rect(Rect2(-24,-25+i*5,48,4), Color("#53342a") if i%2 else Color("#452d29"))
	for side in [-1,1]:
		var x: int = side*20
		canvas.draw_rect(Rect2(x-2,-24,5,24), wood)
		canvas.draw_rect(Rect2(x-2,-24,1,24), edge)
		canvas.draw_line(Vector2(x,-12), Vector2(x-side*10,-24), wood, 3)
		canvas.draw_rect(Rect2(x-3,-5,7,5), iron)
	canvas.draw_rect(Rect2(-24,-26,48,4), wood)
	canvas.draw_rect(Rect2(-24,-26,48,1), edge)
	for x in [-20,20]:
		canvas.draw_circle(Vector2(x,-24),1,iron)
	var lamp := Vector2(-10,-17)
	for i in 6:
		canvas.draw_circle(lamp, 17-i*2.4, Color(1,0.59,0.14,0.055))
	canvas.draw_line(lamp-Vector2(0,6),lamp,iron,1)
	canvas.draw_rect(Rect2(lamp-Vector2(3,4), Vector2(6,8)),iron)
	canvas.draw_rect(Rect2(lamp-Vector2(2,3), Vector2(4,5)),Color("#ffb037"))
	canvas.draw_rect(Rect2(lamp-Vector2(1,2), Vector2(2,4)),Color("#fff6af"))

func draw_headframe():
	var timber := Color("#734126")
	var oak := Color("#c47e3d")
	var iron := Color("#374250")
	for side in [-1,1]:
		var foot := Vector2(side*20,0)
		var top := Vector2(side*12,-52)
		draw_line(foot,top,timber,6)
		draw_line(foot-Vector2(1,0),top-Vector2(1,0),oak,2)
		draw_line(Vector2(side*16,-25),Vector2(-side*13,-47),timber,3)
		draw_rect(Rect2(foot-Vector2(4,6),Vector2(8,6)),iron)
		draw_line(Vector2(side*11,-52),Vector2(side*16,depth),Color("#d0b384"),1.5)
	for y in [-54,-30]:
		draw_rect(Rect2(-19,y,38,5),timber)
		draw_rect(Rect2(-19,y,38,1),oak)
		for x in [-13,13]:
			draw_circle(Vector2(x,y+2),1,Color("#bcc6ca"))
	var hub := Vector2(0,-51)
	draw_circle(hub,13,iron)
	draw_circle(hub,11,Color("#36271f"))
	for i in 8:
		draw_line(hub, hub+Vector2.RIGHT.rotated(depth/11+i*PI/4)*10,oak,2)
	draw_arc(hub,10,0,TAU,32,Color("#e4a857"),2,true)
	draw_circle(hub,3,Color("#98aab1"))
	draw_circle(hub,1,iron)
	for x in [-15,15]:
		draw_line(Vector2(x,depth-10),Vector2(x,depth),iron,2)
	draw_rect(Rect2(-17,depth-4,34,5),timber)
	draw_rect(Rect2(-17,depth-4,34,2),oak)
	draw_rect(Rect2(-17,depth,34,2),iron)

func _draw():
	if mode in [Mode.LINING, Mode.TRACK]:
		draw_section(self, mode == Mode.TRACK)
		return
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
	elif mode == Mode.LIFT:
		draw_headframe()
		label = "↑ ↓  Aufzug" if power.has_power(self) else "Strom fehlt · 15"
	else:
		draw_rect(Rect2(-16,-24,32,8), steel)
		var width := 4
		for side in [-1,1]:
			draw_line(Vector2(side*12,-20), Vector2(side*width,depth), Color("#b9b7a6"))
		draw_rect(Rect2(-width,depth-2,width*2,3), brass)
		draw_circle(Vector2(0,-19), 6, brass)
		draw_line(Vector2(0,-19), Vector2(0,-19)+Vector2.RIGHT.rotated(depth/6)*5, steel, 2)
		label = "↑ ↓  Winde"
	if mode == Mode.LIFT and control_distance() <= 34:
		var key := Bindings.caption(KEY_W)
		label = key + "  Aufzug" if not is_in_group("selected_lift") else label + " · " + key + " Ende"
		var y := depth if absf(to_local(player.global_position).y - depth) < 20 else 0.0
		draw_string(ThemeDB.fallback_font, Vector2(-60,y-32 if y > 45 else -69), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 8)
	elif global_position.distance_to(player.global_position) <= 34:
		draw_string(ThemeDB.fallback_font, Vector2(-35,-32), label, HORIZONTAL_ALIGNMENT_CENTER, 70, 8)


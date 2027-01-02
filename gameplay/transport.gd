extends Node2D

enum Mode { LIFT, WINCH, BELT, LINING, TRACK, SORTER, LOADER }
const Cart = preload("res://gameplay/cart.gd")
const Item = preload("res://gameplay/item.gd")
var filter_slot := -1
var transfer_delay := 0.0
var mode := 0
var depth := 0.0
var shaft_depth := 0.0
var automatic_axis := 0
var last_arrow := 0
var last_press := 0
var braking := false
var passengers := []
var direction := 1
var phase := 0.0
@onready var player = get_parent().get_node("Player")
@onready var power = get_parent().get_node("PowerManager")
@onready var terrain = get_parent().get_node("Terrain")

func _ready():
	add_to_group("transport")
	if mode in [Mode.BELT, Mode.SORTER, Mode.LOADER]:
		add_to_group("conveyors")
		if mode == Mode.LOADER:
			add_to_group("loaders")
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
	if is_in_group("selected_lift") and controls_enabled() and event is InputEventKey and event.pressed and not event.echo:
		var key := Bindings.logical(event)
		if key in [KEY_UP,KEY_DOWN]:
			var now := Time.get_ticks_msec()
			if automatic_axis:
				automatic_axis = 0
				braking = true
				last_arrow = 0
			elif last_arrow == key and now - last_press <= 330:
				automatic_axis = 1 if key == KEY_DOWN else -1
				last_arrow = 0
			else:
				last_arrow = key
				last_press = now
			return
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
				active.reset_drive()
				active.remove_from_group("selected_lift")
			if active != self:
				add_to_group("selected_lift")
			get_viewport().set_input_as_handled()
		return
	if not is_in_group("conveyors") or not controls_enabled():
		return
	if event is InputEventKey and event.pressed and not event.echo and Bindings.logical(event) in [KEY_J,KEY_U]:
		if not nearest_belt():
			return
		if Bindings.logical(event) == KEY_J:
			direction *= -1
		else:
			var step := -1 if event.shift_pressed else 1
			filter_slot = posmod(filter_slot+1+step,Cart.CARGO_TYPES.size()+1)-1
		get_viewport().set_input_as_handled()

func nearest_belt() -> bool:
	var best = null
	var distance := 32.0
	for rig in get_tree().get_nodes_in_group("conveyors"):
		var d: float = player.global_position.distance_to(rig.global_position)
		if d < distance and not rig.is_queued_for_deletion():
			distance = d
			best = rig
	return best == self

func docked(cart) -> bool:
	var offset := to_local(cart.global_position)
	return not cart.is_queued_for_deletion() and cart.model != Cart.Model.BOAT and absf(offset.y) <= 23 and absf(offset.x-28*direction) <= 32

func receiving_cart():
	for cart in get_tree().get_nodes_in_group("carts"):
		if docked(cart) and not cart.cargo_open and cart.get_total_cargo() < cart.CAPACITY:
			return cart
	return null

func local_depot(id: int, withdraw: bool):
	var best = null
	var distance := 96.0
	for depot in get_tree().get_nodes_in_group("warehouses"):
		var d: float = global_position.distance_to(depot.global_position)
		if d > distance or depot.is_queued_for_deletion():
			continue
		if (withdraw and depot.get_stock(id) <= 0) or (not withdraw and (not depot.accepts(id) or depot.get_total_stock() >= depot.CAPACITY)):
			continue
		best = depot
		distance = d
	return best

func feed_cart():
	var cart = receiving_cart()
	if not cart:
		return
	var id: int = Cart.CARGO_TYPES[filter_slot]
	var depot = local_depot(id,true)
	if depot and depot.change_stock(id,-1):
		cart.cargo[filter_slot] += 1
		transfer_delay = 0.5

func feed_belt():
	transfer_delay = 0.75
	var id: int = Cart.CARGO_TYPES[filter_slot]
	var depot = local_depot(id, true)
	if not depot:
		return
	var outlet := global_position + Vector2(-14 * direction, -9)
	var cell := Vector2i(terrain.to_local(outlet))
	if terrain.is_solid(cell.x, cell.y):
		return
	if depot.change_stock(id, -1):
		var item = get_parent().spawn_item(id, outlet, Vector2(60 * direction, 0))
		item.pickup_timer = 0.6

func route_stack(item, slot: int):
	var amount := 0
	if mode == Mode.SORTER:
		var depot = local_depot(item.item_type,false)
		if depot:
			amount = mini(item.stack_count,depot.CAPACITY-depot.get_total_stock())
			if not depot.change_stock(item.item_type,amount):
				return
	else:
		var cart = receiving_cart()
		if cart:
			amount = mini(item.stack_count,cart.CAPACITY-cart.get_total_cargo())
			cart.cargo[slot] += amount
	if amount > 0:
		item.stack_count -= amount
		transfer_delay = 0.25
		if item.stack_count == 0:
			item.queue_free()

func reset_drive():
	automatic_axis = 0
	last_arrow = 0
	braking = false

func _physics_process(delta):
	if is_in_group("conveyors"):
		var tier: int = get_parent().simulation_tier(position)
		if tier == 0:
			queue_redraw()
		transfer_delay = maxf(0,transfer_delay-delta)
		var occupied := false
		phase = fposmod(phase + direction * delta * 60, 12)
		for item in get_tree().get_nodes_in_group("items"):
			if is_instance_valid(item.carrier) or item.is_queued_for_deletion():
				continue
			var offset := to_local(item.global_position)
			if absf(offset.x) <= 24 and offset.y >= -11 and offset.y <= 1 and item.velocity.y >= 0:
				occupied = true
				item.move_axis(-9 - offset.y, false)
				item.velocity.y = 0
				item.grounded = true
				item.velocity.x = direction * 60.0
				if mode != Mode.BELT and absf(offset.x) <= 5:
					var slot := Cart.CARGO_TYPES.find(item.item_type)
					if slot >= 0 and (filter_slot == -1 or slot == filter_slot):
						item.velocity.x = 0
						if transfer_delay <= 0:
							route_stack(item,slot)
		if mode == Mode.BELT and not occupied and filter_slot >= 0 and transfer_delay <= 0:
			feed_belt()
		if mode == Mode.LOADER and filter_slot >= 0 and transfer_delay <= 0:
			feed_cart()
			if transfer_delay <= 0 and tier > 0:
				transfer_delay = 0.1 if tier == 1 else 0.25
		return

	queue_redraw()
	var end := global_position + Vector2.DOWN * depth
	var nearby = player.global_position.distance_to(global_position) <= 34
	var rider = null
	if mode == Mode.LIFT:
		passengers.clear()
		var seated := false
		for cart in get_tree().get_nodes_in_group("carts"):
			var gap: Vector2 = cart.global_position - end
			if cart.model in [cart.Model.HAND,cart.Model.MOTOR] and absf(gap.x) <= 3 and absf(gap.y) <= 8:
				passengers.append(cart)
				seated = seated or cart.riding()
		for person in [player,get_parent().get_node_or_null("Partner")]:
			if not person or person.is_dead or is_instance_valid(person.inside):
				continue
			var gap: Vector2 = person.global_position - end
			if absf(gap.x) <= 17 and absf(gap.y) <= 9 and person.velocity.y >= 0 and not (person == player and seated):
				passengers.append(person)
	else:
		for cart in get_tree().get_nodes_in_group("carts"):
			if not cart.grabbed and cart.global_position.distance_to(end) <= 18:
				rider = cart
				break

	var axis := 0
	if is_in_group("selected_lift") and (not controls_enabled() or control_distance() > 34):
		reset_drive()
		remove_from_group("selected_lift")
	var enabled = nearby and not get_tree().get_first_node_in_group("selected_lift") if mode == Mode.WINCH else is_in_group("selected_lift") and (power.has_power(self) or get_parent().research.level >= 3)
	if controls_enabled() and enabled:
		axis = int(Bindings.held(KEY_DOWN)) - int(Bindings.held(KEY_UP))
	if mode == Mode.LIFT:
		if not enabled:
			reset_drive()
		if braking:
			braking = axis != 0
			axis = 0
		elif automatic_axis:
			axis = automatic_axis
		elif not is_in_group("selected_lift") and (power.has_power(self) or get_parent().research.level >= 3):
			var destination := 0.0
			var nearest := INF
			for person in [player,get_parent().get_node_or_null("Partner")]:
				if not person or person.is_dead or is_instance_valid(person.inside):
					continue
				var offset := to_local(person.global_position)
				if absf(offset.x) <= 34 and offset.y >= -9 and offset.y <= shaft_depth + 9 and absf(offset.y-depth) < nearest:
					nearest = absf(offset.y-depth)
					destination = depth if person in passengers else clampf(offset.y,0,shaft_depth)
			axis = int(signf(destination-depth))
			delta = minf(delta,absf(destination-depth)/drive_speed())
	var before := depth
	advance(axis, delta, rider)
	passengers.clear()
	if automatic_axis and depth == before:
		reset_drive()

func clear_row(point: Vector2i) -> bool:
	var types = terrain.MaterialType
	for x in range(point.x - 17, point.x + 17):
		if not terrain.is_inside(x, point.y) or terrain.get_terrain_material(x, point.y) not in [types.LUFT, types.ERDE, types.GRAS, types.SAND, types.SCHNEE]:
			return false
	for x in range(point.x - 17, point.x + 17):
		if terrain.is_solid(x, point.y):
			terrain.set_terrain_material(x, point.y, types.LUFT)
	return true

func drive_speed() -> float:
	var speed := 72.0 if mode == Mode.LIFT else 40.0
	if get_parent().research.level >= 3:
		speed *= 0.5 if mode == Mode.LIFT and not power.has_power(self) else 1.25
	return speed

func advance(axis: int, delta: float, rider):
	var limit := maxf(0, terrain.HEIGHT - terrain.to_local(global_position).y - 1)
	var target := clampf(depth + axis * drive_speed() * delta, 0, limit)
	for i in ceili(absf(target - depth)):
		var next := move_toward(depth, target, 1)
		var point := Vector2i(terrain.to_local(global_position + Vector2.DOWN * next))
		if mode == Mode.LIFT and axis > 0 and not clear_row(point + Vector2i.UP):
			break
		if terrain.is_solid(point.x, point.y - 1):
			break
		if rider and rider.collides(rider.position + Vector2.DOWN * (global_position.y + next - rider.global_position.y)):
			break
		var blocked := false
		for body in passengers:
			if body.collides(body.position + Vector2.DOWN * (global_position.y + next - body.global_position.y)):
				blocked = true
				break
		if blocked:
			break
		depth = next
		shaft_depth = maxf(shaft_depth,depth)
	for body in passengers:
		body.move_axis(global_position.y + depth - body.global_position.y, false)
		body.velocity.y = 0
		body.grounded = true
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
	if is_in_group("conveyors"):
		draw_rect(Rect2(-24,-5,48,5), steel)
		for i in 4:
			var p := Vector2(-18 + i * 12, -3)
			draw_circle(p, 3, Color("#96a7ad"))
			draw_circle(p, 1, steel)
			draw_line(Vector2(-24+i*12+phase,-6), Vector2(-24+i*12+phase,-4), brass, 2)
		if player.global_position.distance_to(global_position) > 32 or not nearest_belt():
			label = ""
		else:
			label = Bindings.caption(KEY_J)+"  Band "+ ("→" if direction > 0 else "←")
		if mode == Mode.BELT and not label.is_empty():
			label += "  " + Bindings.caption(KEY_U) + " Ausgabe: " + ("Aus" if filter_slot < 0 else Cart.ITEM_NAMES[filter_slot])
		if mode != Mode.BELT:
			var accent := Color("#63e2bb") if mode == Mode.SORTER else brass
			for side in [-1,1]:
				draw_rect(Rect2(side*13-2,-26,4,21),steel)
				draw_rect(Rect2(side*13-2,-22,2,12),accent)
			draw_rect(Rect2(-17,-30,34,8),steel)
			draw_rect(Rect2(-16,-29,32,2),accent)
			draw_circle(Vector2(-10,-25),1.6,Color.LIME_GREEN if transfer_delay > 0 else accent)
			if mode == Mode.LOADER:
				draw_line(Vector2(12*direction,-26),Vector2(29*direction,-26),steel,4)
				draw_line(Vector2(28*direction,-26),Vector2(28*direction,-18),brass,2)
			if filter_slot >= 0:
				draw_set_transform(Vector2(0,-18))
				Item.draw_icon(self,Cart.CARGO_TYPES[filter_slot])
				draw_set_transform(Vector2.ZERO)
			if not label.is_empty():
				label += "  "+Bindings.caption(KEY_U)+" "+("Alle" if filter_slot < 0 else Cart.ITEM_NAMES[filter_slot])
	elif mode == Mode.LIFT:
		draw_headframe()
		label = "↑ ↓ Stopp" if automatic_axis else "↑ ↓ doppelt · Autofahrt"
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
	elif not label.is_empty() and global_position.distance_to(player.global_position) <= 34:
		var font := ThemeDB.fallback_font
		var width := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x+10
		draw_rect(Rect2(-width/2,-44,width,13),Color("#0b1c29e8"))
		draw_string(font, Vector2(-width/2,-35), label, HORIZONTAL_ALIGNMENT_CENTER, width, 8)


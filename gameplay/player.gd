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
const JUMP_BUFFER_TIME := 0.12

const HALF_WIDTH = 6
const BODY_HEIGHT = 24
const STEP_HEIGHT = 8
const PRECISION_RADIUS := 3
var landing_time := 0.0
var tunnel_preview := Rect2i()

const DIG_REACH = 32.0

const SHOVEL_RADIUS = 10
const SHOVEL_INTERVAL = 0.24

const PICKAXE_RADIUS = 8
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
var fall_jump_used := false
var jump_buffer := 0.0

var facing := 1
var animation_time := 0.0
var is_walking := false

var is_digging := false
var dig_timer := 0.0
var dig_animation := 0.0
var dig_target := Vector2.ZERO

var selected_slot := 0
var active_radius := SHOVEL_RADIUS

var fill_pixels := 0
var collected_stone := 0
var collected_gold := 0


const PICKUP_REACH = 24.0
const THROW_SPEED = 260.0

const INVENTORY_SIZE := 20
const STACK_LIMIT := 47
var inventory: Array = []
var hand := -1
var inventory_open := false
var pickup_exclusions := {}
var inside: Node2D
var carried_item: Node2D:
	get:
		return inventory[hand] if hand >= 0 else null
	set(item):
		if hand < 0:
			hand = inventory.find(null)
		if hand >= 0:
			inventory[hand] = item


func _init():
	inventory.resize(INVENTORY_SIZE)


func select_hand(index: int):
	hand = index
	for i in inventory.size():
		if is_instance_valid(inventory[i]):
			inventory[i].visible = i == hand and visible


const Goods = preload("res://gameplay/item.gd").ItemType
const BUCKETS = [Goods.EIMER, Goods.WASSEREIMER, Goods.LAVAEIMER]
const BUCKET_SIZE := 16
const BATTERY = preload("res://gameplay/item.gd").ItemType.BATTERIE
const PUMP = preload("res://gameplay/item.gd").ItemType.WASSERPUMPE

func slot_for(type: int) -> int:
	if type == BATTERY or type in BUCKETS:
		return inventory.find(null)
	for i in inventory.size():
		var stack = inventory[i]
		if stack and stack.item_type == type and stack.stack_count < STACK_LIMIT:
			return i
	return inventory.find(null)


func store_item(item, equip := false) -> bool:
	if item.is_queued_for_deletion() or item.carrier:
		return false
	while item.stack_count > 0:
		var slot := slot_for(item.item_type)
		if slot < 0:
			return false
		var stack = inventory[slot]
		if not stack:
			inventory[slot] = item
			item.pick_up(self)
			world.get_node("HUD").finds.collected(item.item_type,item.stack_count)
			item.visible = slot == hand and visible
			if equip:
				select_hand(slot)
			return true
		var amount := mini(STACK_LIMIT - stack.stack_count, item.stack_count)
		stack.stack_count += amount
		item.stack_count -= amount
		world.get_node("HUD").finds.collected(item.item_type,amount)
		if equip:
			select_hand(slot)
	world.recycle_item(item)
	return true


func count_items(type: int) -> int:
	var total := 0
	for stack in inventory:
		if stack and stack.item_type == type:
			total += stack.stack_count
	return total


func consume_slot(slot: int):
	var stack = inventory[slot]
	stack.stack_count -= 1
	if stack.stack_count == 0:
		inventory[slot] = null
		world.recycle_item(stack)
		if slot == hand:
			hand = -1


func consume_items(type: int, amount: int) -> bool:
	if world.rules.mode == world.rules.SANDBOX:
		return true
	if count_items(type) < amount:
		return false
	for i in inventory.size():
		while amount > 0 and inventory[i] and inventory[i].item_type == type:
			consume_slot(i)
			amount -= 1
	return true


const HEALING := {Goods.MILCH:8, Goods.KAESE:20, Goods.OMELETT:25, Goods.HONIG:12, Goods.RAEUCHERFISCH:22, Goods.PROVIANT:45, Goods.BRATEN:30, Goods.BEEREN:8, Goods.BROT:20, Goods.PILZEINTOPF:35, Goods.MEDIZIN:50, Goods.ELIXIER:100}

const SATIETY := {Goods.MILCH:12, Goods.KAESE:36, Goods.OMELETT:40, Goods.HONIG:15, Goods.RAEUCHERFISCH:40, Goods.PROVIANT:90, Goods.BRATEN:55, Goods.BEEREN:15, Goods.BROT:40, Goods.PILZEINTOPF:60}

func use_food(kind: int):
	var hud = world.get_node("HUD")
	var rules = world.rules
	var meal: int = SATIETY.get(kind,0) if rules.mode == rules.SURVIVAL else 0
	if health >= MAX_HEALTH and (meal == 0 or rules.hunger >= 100):
		hud.notification.text = "Gesund und satt" if meal else "Gesundheit bereits voll"
	elif not consume_items(kind,1):
		hud.notification.text = "Keine Medizin im Inventar"
	else:
		var before := health
		var amount: int = HEALING[kind]
		if kind == Goods.MEDIZIN and world.research.has("medicine"):
			amount = 75
		heal(amount)
		hud.notification.text = "%s · +%d Leben" % [hud.rooms.ITEMS[kind],health-before]
		if meal > 0:
			rules.hunger = minf(100,rules.hunger+meal)
			rules.refresh()
			hud.notification.text += " · %d %% satt" % ceili(rules.hunger)
	hud.notification_time = 2.5

func use_hand():
	if is_dead or is_instance_valid(inside):
		return
	if carried_item and HEALING.has(carried_item.item_type):
		use_food(carried_item.item_type)
	elif carried_item and carried_item.item_type in BUCKETS:
		var origin := global_position + Vector2.UP * 12
		var point := get_global_mouse_position()
		var display = world.get_node("TerrainBuilder")
		if origin.distance_to(point) > 48:
			display.show_status("Ziel zu weit entfernt")
		elif not use_bucket(Vector2i(terrain.to_local(point))):
			display.show_status("Zu wenig Wasser oder Lava" if carried_item.item_type == Goods.EIMER else "Kein Platz zum Ausgießen")
	elif carried_item and carried_item.item_type in [BATTERY, PUMP]:
		deploy_device()
	elif carried_item:
		drop_item()
	else:
		if not partner and not world.get_node("Coop").joining:
			var rooms = world.get_node("HUD").rooms
			var device = rooms.quick_target("devices")
			if device:
				rooms.pack_device(device)
				return
		var found: String = world.get_node("Nature").caves.collect(position + Vector2.UP * 12)
		if found.is_empty():
			pickup_item()
			if not carried_item and not world.get_node("Coop").joining:
				found = world.get_node("Nature").forage.gather(self)
				if found.is_empty():
					found = world.get_node("Nature").wildlife.interact(false)
		if not found.is_empty():
			var hud = world.get_node("HUD")
			hud.notification.text = found
			hud.notification_time = 4.0


func use_bucket(target: Vector2i) -> bool:
	var water = world.get_node("Water")
	var nature = world.get_node("Nature")
	var kind: int = carried_item.item_type
	var filling := kind == Goods.EIMER
	var lava: bool = nature.fluids.get(target) == nature.LAVA if filling else kind == Goods.LAVAEIMER
	if not filling:
		if lava and nature.fluids.size() + BUCKET_SIZE > nature.MAX_FLUIDS:
			return false
		if not lava and water.water_pixels.size() + BUCKET_SIZE > water.MAX_WATER_PIXELS:
			return false
	# Erst eine zusammenhängende Menge reservieren, dann vollständig übertragen.
	var cells: Array[Vector2i] = []
	var pending: Array[Vector2i] = [target]
	var seen := {target: true}
	while not pending.is_empty() and cells.size() < BUCKET_SIZE:
		var p: Vector2i = pending.pop_front()
		if filling:
			if lava and nature.fluids.get(p) != nature.LAVA:
				continue
			if not lava and not water.has_water(p.x,p.y):
				continue
		elif not water.can_flow_to(p):
			continue
		cells.append(p)
		for d in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			var q: Vector2i = p + d
			if not seen.has(q):
				seen[q] = true
				pending.append(q)
	if cells.size() < BUCKET_SIZE:
		return false
	for p in cells:
		if filling and lava:
			nature.erase_fluid(p)
			nature.wake_fluids(p)
			water.activate_incoming(p)
		elif filling:
			water.remove_water(p.x,p.y)
		elif lava:
			nature.fluids[p] = nature.LAVA
			nature.register_fluid(p)
		else:
			water.add_water(p.x,p.y)
	carried_item.item_type = (Goods.LAVAEIMER if lava else Goods.WASSEREIMER) if filling else Goods.EIMER
	carried_item.queue_redraw()
	return true


func device_space_free(base: Vector2i) -> bool:
	for x in range(base.x - 8, base.x + 8):
		for y in range(base.y - 16, base.y):
			if not terrain.is_inside(x,y) or terrain.is_solid(x,y):
				return false
	return true

func deploy_device():
	var base := Vector2i(terrain.to_local(global_position).floor())
	var rise := 0
	while rise <= STEP_HEIGHT and not device_space_free(base + Vector2i.UP * rise):
		rise += 1
	var display = world.get_node("TerrainBuilder")
	if rise > STEP_HEIGHT:
		display.show_status("Zu wenig Platz für das Gerät")
		return
	var spot := global_position + Vector2.UP * rise
	for other in get_tree().get_nodes_in_group("devices"):
		if not other.is_queued_for_deletion() and other.global_position.distance_to(spot) < 20:
			display.show_status("Mehr Abstand zum anderen Gerät nötig")
			return
	var battery = carried_item.item_type == BATTERY
	var device = (world.BATTERY_SCENE if battery else world.WATER_PUMP_SCENE).instantiate()
	device.position = world.to_local(spot)
	world.add_child(device)
	if battery:
		device.power_manager.storages[device].energy = carried_item.charge
	consume_slot(hand)


const PIXELS_PER_ITEM = 100

const ITEM_STONE = 0
const ITEM_GOLD = 1
const ITEM_EARTH = 7
const ITEM_SAPLING = preload("res://gameplay/item.gd").ItemType.SETZLING
const EARTH_PIXELS = 300
var earth_buffer := 0
var sand_buffer := 0
var snow_buffer := 0
var streak := 0
var hit_flash := 0.0
var hit_position := Vector2.ZERO
var hit_color := Color.WHITE
var swing_slot := -1
var aim := Vector2.RIGHT
const ITEM_COAL = 6

var stone_buffer := 0
var gold_buffer := 0
var iron_buffer := 0
var silber_buffer := 0
var kupfer_buffer := 0
const VEIN_GOODS := [Goods.LEHM,Goods.KALKSTEIN,Goods.ZINNERZ,Goods.QUARZ,Goods.BAUXIT,Goods.DIAMANT,Goods.LITHIUM]
var ore_pixels: Array[int] = [0,0,0,0,0,0,0]
var schwefel_buffer := 0
const ITEM_IRON = preload("res://gameplay/item.gd").ItemType.EISEN
var coal_buffer := 0

@onready var world = get_parent()

@onready var terrain = $"../Terrain"


func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = spawn_position


# Werkzeug auswaehlen

var touch_keys: Array = []
var partner := false
var command := 0
var pointer := Vector2.ZERO

func held(key: int) -> bool:
	if not partner:
		return Bindings.held(key)
	return (command & int({KEY_A:1,KEY_D:2,KEY_SPACE:4,KEY_W:8,KEY_S:16}.get(key,0))) != 0



func _input(event):
	if event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if partner:
		return
	if is_instance_valid(inside):
		return
	if is_dead:
		return

	if event is InputEventMouseButton and event.pressed and not inventory_open:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if world.get_node("BuildManager").build_mode or get_viewport().gui_get_hovered_control():
				return
			var up: bool = event.button_index == MOUSE_BUTTON_WHEEL_UP
			if event.shift_pressed:
				select_hand(-1)
				selected_slot = posmod(selected_slot + (-1 if up else 1), 6)
			else:
				world.get_node("HUD").minimap.scroll_zoom((1.0 if up else -1.0) * (event.factor if event.factor > 0 else 1.0))
			get_viewport().set_input_as_handled()

	if event is InputEventKey:
		if event.pressed and not event.echo and not inventory_open:
			if Bindings.logical(event) in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]:
				select_hand(-1)

			match Bindings.logical(event):
				KEY_T:
					if not world.get_node("BuildManager").build_mode and not world.get_node("Coop").joining:
						world.get_node("Nature").atmosphere.toggle_torch(self)
				KEY_COMMA:
					world.switch_worker()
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
					use_food(Goods.MEDIZIN)

				KEY_E:
					if event.shift_pressed and not world.get_node("Coop").joining:
						var hud = world.get_node("HUD")
						hud.notification.text = world.get_node("Nature").wildlife.interact(true)
						hud.notification_time = 2.0
					else:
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

	for vehicle in get_tree().get_nodes_in_group("carts"):
		if not partner and vehicle.riding():
			update_water_state(delta, vehicle.model == vehicle.Model.SUB)
			queue_redraw()
			return

	var direction = 0

	if (KEY_A in touch_keys or held(KEY_A)):
		direction -= 1

	if (KEY_D in touch_keys or held(KEY_D)):
		direction += 1

	var working := wants_tool()
	if inventory_open or (working and selected_slot == 2):
		direction = 0
	var speed := get_movement_speed()
	if world.journey.mud() or world.journey.dust():
		speed *= 0.52
	if world.get_node("Nature").season() == 3 and count_items(Goods.WINTERKLEID) > 0:
		speed *= 1.2
	if working:
		speed = minf(speed, 32.0)
	var braking := direction == 0 or direction * velocity.x < 0
	var acceleration := 2000.0 if braking else (1400.0 if grounded else 850.0)
	if grounded and terrain.get_terrain_material(int(position.x),int(position.y)+1) == terrain.MaterialType.EIS:
		acceleration *= 0.085
	velocity.x = move_toward(velocity.x, direction * speed, acceleration * delta)
	if inventory_open or (working and selected_slot == 2):
		velocity.x = 0.0
	elif working:
		velocity.x = clampf(velocity.x, -speed, speed)

	if direction != 0:
		facing = direction

	update_water_state(delta)
	if is_dead:
		return

	if swimming:
		velocity.x = direction * minf(SWIM_SPEED, speed)
		var swim_target := -25.0
		if working:
			swim_target = 0.0
		elif (KEY_S in touch_keys or held(KEY_S)):
			swim_target = 55.0
		elif held(KEY_W) or (KEY_SPACE in touch_keys or held(KEY_SPACE)):
			swim_target = -75.0
		velocity.y = move_toward(velocity.y, swim_target, 450.0 * delta)
	else:
		velocity.y = minf(velocity.y + GRAVITY * world.journey.gravity() * delta, MAX_FALL_SPEED)

	var jump_pressed := KEY_SPACE in touch_keys or held(KEY_SPACE)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if inventory_open or swimming:
		jump_buffer = 0.0
	elif jump_pressed and not jump_was_pressed:
		jump_buffer = JUMP_BUFFER_TIME
	jump_was_pressed = jump_pressed

	# Einmal pro Flugphase aus dem Fall abspringen, auch nach einem Bodensprung.
	if jump_buffer > 0.0 and (grounded or (velocity.y > 0.0 and not fall_jump_used)):
		fall_jump_used = not grounded
		velocity.y = -JUMP_FORCE
		jump_buffer = 0.0

	# Werkzeuge benutzen
	handle_digging(delta)

	# Auch nach Geländeänderungen im laufenden Spiel aus eingebetteten Pixeln lösen.
	var old_x := position.x
	move_axis(velocity.x * delta, true)
	if direction != 0 and position.x == old_x and velocity.x == 0 and collides(position):
		recover_position()

	# Fallgeschwindigkeit vor Kollision speichern
	var impact_speed = velocity.y

	move_axis(velocity.y * delta, false)

	var was_grounded := grounded
	grounded = collides(
		position + Vector2(0, 1)
	)

	landing_time = maxf(0.0, landing_time - delta)
	if grounded:
		if not was_grounded and impact_speed > 95.0 and not swimming:
			landing_time = 0.13
		fall_jump_used = false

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
		animation_time += delta * (14.0 if swimming else absf(velocity.x) * 0.12)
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

	if world.research.has("barrier"):
		amount = maxi(1,amount/2)
	if world.research.regional(Worlds.KNIGHTS):
		amount = maxi(1,roundi(amount*0.75))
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
		drop_item(true)
	select_hand(-1)

	health = 0
	is_dead = true

	velocity = Vector2.ZERO
	is_digging = false
	is_walking = false

	respawn_timer = RESPAWN_TIME

	queue_redraw()



# Wiederbelebung
func respawn():
	if not partner and world.rules.mode == world.rules.SURVIVAL:
		world.rules.hunger = maxf(35,world.rules.hunger)
	oxygen = MAX_OXYGEN
	swimming = false
	head_underwater = false
	drowning_timer = 0.0
	position = spawn_position

	health = MAX_HEALTH
	is_dead = false
	grounded = false
	fall_jump_used = false
	jump_buffer = 0.0

	velocity = Vector2.ZERO

	invulnerable_timer = INVULNERABLE_TIME

	dig_timer = 0.0
	dig_animation = 0.0
	animation_time = 0.0

	jump_was_pressed = KEY_SPACE in touch_keys or held(KEY_SPACE)

	recover_position()
	# Kamera sofort zuruecksetzen
	if not partner:
		$Camera2D.reset_smoothing()

	queue_redraw()


# Werkzeuge und Rohstoffabbau

func wants_tool() -> bool:
	if partner:
		return (command & 32) != 0 and selected_slot < 3
	return (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and selected_slot < 3
		and not inventory_open and not carried_item and not world.get_node("BuildManager").build_mode
		and get_viewport().gui_get_hovered_control() == null)


func handle_digging(delta: float):
	hit_flash = maxf(0, hit_flash - delta)
	if not wants_tool():
		streak = 0
		is_digging = false
		dig_timer = 0.0
		dig_animation = 0.0
		return

	swing_at(delta, global_position + pointer if partner else get_global_mouse_position())


func swing_at(delta: float, pointer: Vector2):
	var origin := global_position + Vector2(0, -12)
	var ray := origin.direction_to(pointer)
	if ray.is_zero_approx():
		ray = Vector2(facing, 0)
	if not is_digging or swing_slot != selected_slot:
		dig_timer = 0.0
		aim = Vector2(facing, 0)
		swing_slot = selected_slot
		streak = 0
	if ray.dot(aim) < 0.65:
		streak = 0
	aim = ray
	if absf(ray.x) > 0.1:
		facing = 1 if ray.x > 0 else -1
	is_digging = true
	var direction := Vector2(roundf(ray.x), roundf(ray.y))
	var precise := selected_slot < 2 and ((command & 64) != 0 if partner else Input.is_key_pressed(KEY_SHIFT))
	tunnel_preview = Rect2i()
	var tunneling := not precise and direction.x != 0 and (held(KEY_D if direction.x > 0 else KEY_A))
	var hit_tree = null
	var cut := Rect2i()
	if selected_slot == 2 or not tunneling:
		var trees: Array = get_tree().get_nodes_in_group("trees") if selected_slot == 2 else []
		var reach := clampi(ceili(origin.distance_to(pointer)), 1, int(DIG_REACH))
		for distance in range(1, reach + 1):
			dig_target = origin + aim * distance
			var cell := Vector2i(terrain.to_local(dig_target).floor())
			if terrain.is_solid(cell.x, cell.y):
				break
			for tree in trees:
				if tree.can_chop_at(dig_target):
					hit_tree = tree
					break
			if hit_tree:
				break
	else:
		# Der Schnitt umfasst den Koerper und den naechsten Schritt.
		var feet := Vector2i(terrain.to_local(global_position).floor())
		var body := Rect2i(feet - Vector2i(HALF_WIDTH, BODY_HEIGHT), Vector2i(2 * HALF_WIDTH, BODY_HEIGHT))
		var depth := 9 if selected_slot == 0 else 6
		var step := Vector2i(direction) * depth
		cut = body.merge(Rect2i(body.position + step, body.size))
		if step.x != 0 and step.y < 0:
			# Eine halbe Stufe stehen lassen, auf die try_step_up steigen kann.
			cut.size.y -= depth >> 1
		dig_target = origin + direction * Vector2(HALF_WIDTH + depth / 2.0, BODY_HEIGHT / 2.0 + depth / 2.0)
		tunnel_preview = cut
	active_radius = PICKAXE_RADIUS if selected_slot == 1 else SHOVEL_RADIUS
	if precise:
		active_radius = PRECISION_RADIUS
	var interval: float = [SHOVEL_INTERVAL, PICKAXE_INTERVAL, 0.45][selected_slot]
	if world.research.level >= 7 and selected_slot == 1:
		interval *= 0.2 if world.research.has("laser") else 0.4
	elif world.research.level >= 2:
		interval *= 0.8
	if selected_slot < 2:
		interval *= terrain.hardness_at(Vector2i(terrain.to_local(dig_target).floor()))
	if selected_slot < 2 and world.research.has("tools"):
		interval *= 0.8
	interval *= 1.0 - 0.05 * streak
	# Der Treffer liegt bei 70 Prozent, danach federt das Werkzeug zurueck.
	var before := dig_timer
	dig_timer += delta
	dig_animation = fmod(dig_timer, interval) / interval
	var impact := interval * 0.7
	var strike := before < impact and dig_timer >= impact
	dig_timer = fmod(dig_timer, interval)
	if not strike:
		return
	if selected_slot == 2:
		if hit_tree:
			hit_tree.chop(facing)
			impact_effect(Color("#c58b52"))
		return

	var allowed_materials: Array = []
	if selected_slot == 0:
		allowed_materials = [terrain.MaterialType.ERDE, terrain.MaterialType.GRAS, terrain.MaterialType.SAND, terrain.MaterialType.SCHNEE, terrain.MaterialType.LEHM]
	else:
		allowed_materials = [terrain.MaterialType.STEIN, terrain.MaterialType.GOLD,
			terrain.MaterialType.ZIEGEL, terrain.MaterialType.KOHLE, terrain.MaterialType.EISEN, terrain.MaterialType.EIS,
			terrain.MaterialType.SILBER, terrain.MaterialType.KUPFER, terrain.MaterialType.SCHWEFEL,terrain.MaterialType.LEHM,terrain.MaterialType.KALKSTEIN,terrain.MaterialType.ZINNERZ,terrain.MaterialType.QUARZ,terrain.MaterialType.BAUXIT,terrain.MaterialType.DIAMANT,terrain.MaterialType.LITHIUM]
	var removed: Dictionary
	if tunneling:
		removed = terrain.cut_tunnel(cut, allowed_materials)
	else:
		var point: Vector2 = terrain.to_local(dig_target)
		var surface: int = terrain.get_terrain_material(floori(point.x), floori(point.y))
		if surface != terrain.MaterialType.LUFT and surface not in allowed_materials:
			streak = 0
			return
		removed = terrain.dig(point, active_radius, allowed_materials)
	if removed.is_empty():
		streak = 0
		return
	streak = mini(4, streak + 1)
	var material_id: int = removed.keys()[0]
	for id in removed:
		if removed[id] > removed[material_id] or id == terrain.MaterialType.GOLD:
			material_id = id
		if material_id == terrain.MaterialType.GOLD:
			break
	world.get_node("HUD").finds.mined(terrain.MaterialType.find_key(material_id).capitalize())
	var colors := {
		terrain.MaterialType.ERDE: Color("#ac6c40"), terrain.MaterialType.GRAS: Color("#91ad46"),
		terrain.MaterialType.EIS: Color("#84d8fa"), terrain.MaterialType.SAND: Color("#f3cc78"), terrain.MaterialType.SCHNEE: Color("#e0f4ff"),
		terrain.MaterialType.EISEN: Color("#d28b6a"),
		terrain.MaterialType.SILBER: Color("#d3eaff"),
		terrain.MaterialType.KUPFER: Color("#ef8747"),
		terrain.MaterialType.SCHWEFEL: Color("#ddec46"),
		terrain.MaterialType.STEIN: Color("#aeb6c5"), terrain.MaterialType.GOLD: Color("#ffca43"),
		terrain.MaterialType.ZIEGEL: Color("#d37551"), terrain.MaterialType.KOHLE: Color("#454353")
	}
	var soil := int(removed.get(terrain.MaterialType.ERDE, 0)) + int(removed.get(terrain.MaterialType.GRAS, 0))
	impact_effect(colors.get(material_id, terrain.material_base_color(material_id,0,0)), material_id == terrain.MaterialType.GOLD,
		removed.has(terrain.MaterialType.GRAS), soil)
	var team = world.get_node("Player") if partner else self
	team.credit_mining(soil,removed,self)

func credit_mining(soil: int, removed: Dictionary, miner):
	mining_actor = miner
	earth_buffer += soil
	sand_buffer += int(removed.get(terrain.MaterialType.SAND, 0))
	snow_buffer += int(removed.get(terrain.MaterialType.SCHNEE, 0)) + int(removed.get(terrain.MaterialType.EIS, 0))

	for i in ore_pixels.size():
		ore_pixels[i] += int(removed.get(terrain.MaterialType.LEHM+i,0))
	# Rohstoffe zwischenspeichern
	silber_buffer += int(removed.get(terrain.MaterialType.SILBER, 0))
	kupfer_buffer += int(removed.get(terrain.MaterialType.KUPFER, 0))
	schwefel_buffer += int(removed.get(terrain.MaterialType.SCHWEFEL, 0))
	iron_buffer += int(removed.get(terrain.MaterialType.EISEN, 0))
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
	mining_actor = null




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
# Gebäude und Geräte sind begehbar. Nur festes Gelände blockiert den Körper.
# Freie Positionen (auch im Sprung oder auf dem Aufzug) bleiben unverändert.
func recover_position():
	if is_dead or is_instance_valid(inside) or not collides(position):
		return
	var origin := Vector2i(terrain.to_local(global_position).floor())
	# Zuerst über die Unebenheit heben, dann nahe Standflächen prüfen.
	for rise in range(1,BODY_HEIGHT+1):
		if try_recovery_spot(origin + Vector2i.UP * rise):
			return
	for radius in range(1,97):
		for dx in range(-radius,radius+1):
			var dy := radius - absi(dx)
			if try_recovery_spot(origin + Vector2i(dx,-dy)):
				return
			if dy and try_recovery_spot(origin + Vector2i(dx,dy)):
				return

func try_recovery_spot(feet: Vector2i) -> bool:
	if feet.x < HALF_WIDTH or feet.x >= terrain.WIDTH-HALF_WIDTH or feet.y < BODY_HEIGHT or feet.y >= terrain.HEIGHT:
		return false
	if not terrain.is_solid(feet.x,feet.y) or terrain.is_solid(feet.x,feet.y-1):
		return false
	var target: Vector2 = world.to_local(terrain.to_global(feet))
	if collides(target):
		return false
	var nature = world.get_node("Nature")
	for x in range(feet.x-HALF_WIDTH,feet.x+HALF_WIDTH):
		for y in range(feet.y-BODY_HEIGHT,feet.y):
			if nature.fluids.get(Vector2i(x,y)) == nature.LAVA:
				return false
	position = target
	velocity = Vector2.ZERO
	grounded = true
	fall_jump_used = false
	jump_buffer = 0.0
	return true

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


# Einzelteile auf dem Pixelraster. Die Fußposition bleibt der Kollisionsanker.
const TRAVELER = preload("res://gameplay/miner.png")
const CAP_AND_FACE := Rect2(0, 0, 18, 15)
const JACKET := Rect2(0, 16, 18, 8)
const BOOT := Rect2(20, 0, 7, 7)
const SLEEVE := Rect2(28, 0, 5, 8)
const HAND_SPRITE := Rect2(34, 0, 5, 5)
const SCARF := Rect2(20, 10, 9, 6)


func draw_part(region: Rect2, x: int, y: int, tint := Color.WHITE):
	draw_texture_rect_region(TRAVELER, Rect2(Vector2(x, y), region.size), region, tint)


func _draw():
	if partner:
		draw_colored_polygon(PackedVector2Array([Vector2(-4,-34),Vector2(4,-34),Vector2(0,-29)]), Color("#5befff"))
	if invulnerable_timer > 0.0 and not is_dead and int(invulnerable_timer * 12.0) % 2 == 0:
		return

	var step := 0
	var bob := 0
	var arm_y := -11
	var back_lift := 0
	var front_lift := 0
	var swing := 0
	if is_dead:
		draw_set_transform(Vector2(-12, -7), PI / 2.0, Vector2.ONE)
	else:
		draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
		if swimming:
			step = roundi(sin(animation_time) * 2)
			swing = roundi(cos(animation_time) * 4)
			arm_y -= 4 + step
			front_lift = 2 + step
			back_lift = 2 - step
		elif not grounded:
			var descent := smoothstep(-JUMP_FORCE, JUMP_FORCE, velocity.y)
			step = roundi(3.0 - 2.0 * descent)
			swing = roundi(5.0 * descent - 3.0)
			arm_y -= roundi(4.0 + 4.0 * sin(PI * descent))
			front_lift = roundi(4.0 * (1.0 - descent))
			back_lift = roundi(1.0 + 2.0 * descent)
		elif is_walking:
			step = roundi(sin(animation_time) * 3)
			swing = step
			bob = -1 if absi(step) >= 2 else 0
			front_lift = maxi(0, roundi(cos(animation_time) * 2))
			back_lift = maxi(0, roundi(-cos(animation_time) * 2))

		if grounded and landing_time > 0.0:
			bob += roundi(2.0 * sin(PI * landing_time / 0.13))

	var shadow := Color("#bac1d1")
	draw_part(SLEEVE, 2 - swing, arm_y - 1 + bob, shadow)
	draw_part(BOOT, -5 - step, -7 - back_lift, shadow)
	draw_part(BOOT, step, -7 - front_lift)
	draw_part(SCARF, -13, -13 + bob * 2)
	draw_part(CAP_AND_FACE, -9, -26 + bob)
	draw_part(JACKET, -9, -13 + bob)
	# Vorderer Arm und Werkzeug
	if is_digging and not is_dead:
		var phase := floorf(dig_animation * 16.0) / 16.0
		var angle := Vector2(aim.x * facing, aim.y).angle()
		var arc := lerpf(-0.45, -1.15, phase / 0.4)
		if phase >= 0.4:
			arc = lerpf(-1.15, 0.0, smoothstep(0.4, 0.7, phase))
		if phase >= 0.7:
			arc = -0.45 * smoothstep(0.7, 1.0, phase)
		var shoulder := Vector2(-2, -10 + bob)
		var reach := clampf((global_position + Vector2(0, -12)).distance_to(dig_target) - 12, 2, 17)
		var grip := shoulder + Vector2.from_angle(angle + arc) * lerpf(reach, 5, absf(arc) / 1.15)
		grip = grip.round()
		var cuff := shoulder.lerp(grip, 0.6).round()
		draw_line(shoulder, grip, Color("#211c25"), 5.0)
		draw_line(shoulder, cuff, Color("#d2b37d"), 3.0)
		draw_line(cuff, grip, Color("#ffc083"), 3.0)
		draw_rect(Rect2(cuff - Vector2(2, 1), Vector2(4, 2)), Color("#f8e5bb"))
		draw_part(HAND_SPRITE, int(grip.x) - 2, int(grip.y) - 2)
		draw_set_transform(Vector2(grip.x * facing, grip.y), (angle + arc + PI / 4) * facing, Vector2(facing, 1))
		draw_tool(Vector2.ZERO)

	else:
		draw_part(SLEEVE, -5 + swing, arm_y + bob)

	draw_set_transform(Vector2.ZERO)

	if is_digging and not is_dead:
		var target := to_local(dig_target).round()
		if tunnel_preview.has_area():
			var corner := to_local(terrain.to_global(Vector2(tunnel_preview.position)))
			draw_rect(Rect2(corner, Vector2(tunnel_preview.size)), Color("#ffda83bb"), false, 1.0)
		elif selected_slot < 2:
			draw_arc(to_local(dig_target), active_radius, 0, TAU, 32, Color("#ffda83bb"), 1.0)
		for i in (0 if tunnel_preview.has_area() else 4):
			var axis := Vector2.from_angle(PI * 0.5 * i)
			var mark := target + axis * (active_radius + 2 - floorf(dig_animation * 3))
			draw_rect(Rect2(mark - Vector2.ONE, Vector2(2, 2)), Color("#ffda83"))
	if hit_flash > 0.0:
		var center := to_local(hit_position).round()
		var radius := 3.0 + 65.0 * (0.1 - hit_flash)
		for i in 6:
			var ray := Vector2.from_angle(i * TAU / 6)
			draw_line(center + (ray * radius).round(), center + (ray * (radius + hit_flash * 48)).round(), hit_color, 1.0)


# Werkzeug zeichnen

func draw_tool(hand: Vector2):
	var head := Color("#efb479") if world.research.level == 1 else Color("#BFC3C9")
	var tool_end = hand + Vector2(9, -9)
	if selected_slot == 1 and world.research.level >= 7:
		draw_line(hand, tool_end, Color("#374757"), 6)
		draw_line(hand + Vector2(1,-1), tool_end, Color("#efb542"), 4)
		draw_line(tool_end, tool_end + Vector2(5,-5), head, 2)
		return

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
			head
		)

	# Spitzhacke
	elif selected_slot == 1:
		draw_line(
			tool_end + Vector2(-5, -5),
			tool_end + Vector2(5, 5),
			head,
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
			head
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

		if item.is_queued_for_deletion() or is_instance_valid(item.carrier):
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
		store_item(nearest_item, true)


func release_item(origin: Vector2, speed: Vector2, entire := false):
	if not carried_item:
		return
	var item = carried_item
	if item.stack_count > 1 and not entire:
		item.stack_count -= 1
		item = world.spawn_item(item.item_type, origin)
	else:
		inventory[hand] = null
		hand = -1
	item.visible = true
	item.global_position = origin
	item.release(speed)
	item.pickup_timer = 0.9


func drop_item(entire := false):
	release_item(global_position + Vector2(0, -12), Vector2.ZERO, entire)


func throw_item():
	var origin := global_position + Vector2(0, -14)
	var direction := origin.direction_to(get_global_mouse_position())
	if direction.is_zero_approx():
		direction = Vector2(facing, 0)
	release_item(origin, direction * THROW_SPEED + Vector2(0, -80))


# Abgebaute Rohstoffe in Gegenstaende umwandeln
func impact_effect(tint: Color, gold := false, grassy := false, soil := 0):
	hit_flash = 0.10
	hit_position = dig_target
	hit_color = tint.lightened(0.55)
	play_impact(gold, grassy, soil)
	var dust: CPUParticles2D = world.dust_pool.acquire(world)
	var sparks := selected_slot == 1
	dust.one_shot = true
	dust.lifetime = 0.32 if sparks else 0.65
	dust.explosiveness = 0.95
	dust.amount = maxi(1,roundi((8 if sparks else 5)*world.particle_density))
	dust.direction = (-aim + Vector2.UP).normalized()
	dust.spread = 63
	dust.gravity = Vector2(0,240 if sparks else -24)
	dust.initial_velocity_min = 55 if sparks else 8
	dust.initial_velocity_max = 115 if sparks else 24
	dust.scale_amount_min = 1 if sparks else 3
	dust.scale_amount_max = 2 if sparks else 6
	dust.color = Color("#ffce52") if sparks else Color(tint,0.32)
	if not dust.color_ramp:
		var trail := Gradient.new()
		trail.colors = PackedColorArray([Color.WHITE, Color(1,0.85,0.62,0)])
		dust.color_ramp = trail
	dust.z_index = 19
	dust.global_position = dig_target
	dust.restart()

	var chips: CPUParticles2D = world.chip_pool.acquire(world)
	chips.one_shot = true
	chips.amount = maxi(1,roundi((22 if gold else 10 + streak * 2)*world.particle_density))
	chips.lifetime = 0.36
	chips.explosiveness = 1.0
	chips.direction = (-aim + Vector2.UP * 1.4).normalized()
	chips.spread = 68
	chips.gravity = Vector2(0, 290)
	chips.initial_velocity_min = 32
	chips.initial_velocity_max = 94
	chips.scale_amount_min = 1
	chips.scale_amount_max = 3
	chips.color = tint
	if not chips.color_ramp:
		var fade := Gradient.new()
		fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(0.5, 0.5, 0.5, 0)])
		fade.offsets = PackedFloat32Array([0, 0.45, 1])
		chips.color_ramp = fade
		var shader_material := ShaderMaterial.new()
		shader_material.shader = preload("res://gameplay/chips.gdshader")
		chips.material = shader_material
	chips.z_index = 20
	chips.global_position = dig_target
	chips.restart()


func create_mined_items():
	for i in ore_pixels.size():
		while ore_pixels[i] >= PIXELS_PER_ITEM and spawn_mined_item(VEIN_GOODS[i]):
			ore_pixels[i] -= PIXELS_PER_ITEM
	while sand_buffer >= EARTH_PIXELS and spawn_mined_item(Goods.SAND):
		sand_buffer -= EARTH_PIXELS
	while snow_buffer >= EARTH_PIXELS and spawn_mined_item(Goods.SCHNEE):
		snow_buffer -= EARTH_PIXELS
	while earth_buffer >= EARTH_PIXELS:
		if not spawn_mined_item(ITEM_EARTH):
			break
		earth_buffer -= EARTH_PIXELS

	while stone_buffer >= PIXELS_PER_ITEM:

		if not spawn_mined_item(ITEM_STONE):
			break

		stone_buffer -= PIXELS_PER_ITEM

	while silber_buffer >= PIXELS_PER_ITEM and spawn_mined_item(Goods.SILBER):
		silber_buffer -= PIXELS_PER_ITEM
	while kupfer_buffer >= PIXELS_PER_ITEM and spawn_mined_item(Goods.KUPFER):
		kupfer_buffer -= PIXELS_PER_ITEM
	while schwefel_buffer >= PIXELS_PER_ITEM and spawn_mined_item(Goods.SCHWEFEL):
		schwefel_buffer -= PIXELS_PER_ITEM
	while iron_buffer >= PIXELS_PER_ITEM:
		if not spawn_mined_item(ITEM_IRON):
			break
		iron_buffer -= PIXELS_PER_ITEM

	while gold_buffer >= PIXELS_PER_ITEM:

		if not spawn_mined_item(ITEM_GOLD):
			break

		gold_buffer -= PIXELS_PER_ITEM

	while coal_buffer >= PIXELS_PER_ITEM:

		if not spawn_mined_item(ITEM_COAL):
			break

		coal_buffer -= PIXELS_PER_ITEM


# Gegenstand an einer freien Position erzeugen
var mining_actor: Node2D
func spawn_mined_item(type: int) -> bool:
	if mining_actor and mining_actor != self:
		return mining_actor.spawn_mined_item(type)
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

		if not partner and cart.grabbed:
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


func update_water_state(delta: float, sealed_cabin := false):
	var was_swimming := swimming
	swimming = water_at_height(-10) or water_at_height(-18)
	if swimming != was_swimming and absf(velocity.y) > 25.0:
		world.get_node("Water").splash(global_position + Vector2(0, -10), absf(velocity.y))
	head_underwater = water_at_height(-21)
	if (head_underwater or world.journey.vacuum()) and not sealed_cabin and not world.research.in_dome(global_position):
		oxygen = maxf(0.0, oxygen - delta * (0.25 if world.combat.gear[4] else 1.0) * (0.5 if world.research.regional(Worlds.OCEAN) else 1.0))
		if oxygen <= 0.0:
			drowning_timer += delta
			if drowning_timer >= 1.0:
				drowning_timer = 0.0
				take_damage(10)
	else:
		oxygen = minf(MAX_OXYGEN, oxygen + delta * 5.0)
		drowning_timer = 0.0


# Kurze synthetische Geraeusche: dumpfer Schlag, Scharren und Metallklang.
var impact_sounds := {}
var sound_rng := RandomNumberGenerator.new()

const SHOVEL_TAKES := 6
var last_shovel := -1


func shovel_clip(take: int, grassy: bool) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 22050
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	samples.resize(9000)
	var pitch := sound_rng.randf_range(78, 114)
	var filter := sound_rng.randf_range(0.13, 0.26) + (0.12 if grassy else 0.0)
	var decay := sound_rng.randf_range(18, 30)
	var scrape := sound_rng.randf_range(0.014, 0.035)
	var grit := sound_rng.randf_range(0.075, 0.115)
	var low := 0.0
	for i in 4500:
		var t := float(i) / clip.mix_rate
		low = lerpf(low, sound_rng.randf_range(-1, 1), filter)
		# Dumpfer Einstich, nachziehendes Blatt und nachrieselnde Kruemel.
		var sample := 0.38 * sin(TAU * pitch * t * exp(-3 * t)) * exp(-39 * t)
		var texture_gain := 0.64 * exp(-decay * t)
		if t > scrape:
			var u := (t - scrape) * decay
			texture_gain += 1.3 * u * exp(-1.5 * u)
		if t > grit:
			texture_gain += (0.32 if take % 2 else 0.16) * exp(-65 * (t - grit))
		sample += low * texture_gain
		sample *= minf(1, i / 65.0) * minf(1, (4499 - i) / 400.0)
		samples.encode_s16(2 * i, int(sample * 18500))
	clip.data = samples
	return clip


func play_impact(gold: bool, grassy := false, soil := 0):
	var kind := 3 if gold else selected_slot
	if kind == 0:
		last_shovel = (last_shovel + sound_rng.randi_range(1, SHOVEL_TAKES if last_shovel < 0 else SHOVEL_TAKES - 1)) % SHOVEL_TAKES
		kind = 4 + last_shovel + (SHOVEL_TAKES if grassy else 0)
		if not impact_sounds.has(kind):
			impact_sounds[kind] = shovel_clip(last_shovel, grassy)
	if not impact_sounds.has(kind):
		var clip := AudioStreamWAV.new()
		clip.mix_rate = 22050
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		var samples := PackedByteArray()
		samples.resize(10000)
		var noise := 0.0
		var pitch: float = [85, 155, 115, 190][kind]
		for i in 5000:
			var t := float(i) / clip.mix_rate
			noise = lerpf(noise, sound_rng.randf_range(-1, 1), 0.42)
			var sample := 0.42 * sin(TAU * pitch * t * exp(-4 * t)) * exp(-38 * t)
			sample += noise * exp(-t * 48)
			if kind == 1 or gold:
				var ring := 1960.0 if gold else 1180.0
				sample += 0.22 * sin(TAU * ring * t) * exp(-t * (20 if gold else 42))
			samples.encode_s16(i * 2, int(sample * 18000))
		clip.data = samples
		impact_sounds[kind] = clip
	var sound := AudioStreamPlayer2D.new()
	sound.bus = GameAudio.EFFECTS
	sound.stream = impact_sounds[kind]
	sound.volume_db = -8
	sound.pitch_scale = sound_rng.randf_range(0.96, 1.04) + streak * 0.025
	if selected_slot == 0:
		sound.pitch_scale = sound_rng.randf_range(0.92, 1.07)
		sound.volume_db = -12.0 + 4.0 * clampf(soil / 150.0, 0, 1) - streak * 0.45 + sound_rng.randf_range(-0.7, 0.7)
	world.add_child(sound)
	sound.global_position = dig_target
	sound.finished.connect(sound.queue_free)
	sound.play()

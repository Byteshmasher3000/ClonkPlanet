
extends Node2D

const Catalog = preload("res://data/goods.gd")
const ItemType = Catalog.ItemType
const GRAVITY = 600.0
const MAX_FALL_SPEED = 500.0
const RADIUS = 5
const BOUNCE = 0.35
const FRICTION = 220.0

@export var item_type: Catalog.ItemType = ItemType.STEIN

var velocity := Vector2.ZERO
var grounded := false
var charge := 0.0
var stack_count := 1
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

	# Resting cargo remains addressable by storage and save systems.
	if grounded and velocity.is_zero_approx() and terrain.previous_window.has_area() and not terrain.previous_window.has_point(Vector2i(global_position)/128):
		var partner = get_parent().get_node_or_null("Partner")
		if not partner or partner.global_position.distance_squared_to(global_position) > 1024*1024:
			return

	if pickup_timer <= 0.0:
		var player = get_parent().get_node_or_null("Player")
		if player and not player.is_dead and not is_instance_valid(player.inside):
			var offset: Vector2 = global_position - player.global_position
			if absf(offset.x) <= 13 and offset.y >= -27 and offset.y <= 5:
				if item_type not in player.pickup_exclusions and player.store_item(self):
					return

		var guest = get_parent().get_node_or_null("Partner")
		if guest and not guest.is_dead and player and not player.is_dead:
			var diff: Vector2 = global_position - guest.global_position
			if absf(diff.x) <= 13 and diff.y >= -27 and diff.y <= 5 and item_type not in player.pickup_exclusions and player.store_item(self):
				return

	var water_fraction = get_water_fraction()

	# Schwerkraft
	velocity.y += GRAVITY * get_parent().journey.gravity() * delta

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

	draw_icon(self, item_type)


static func draw_icon(canvas: CanvasItem, kind: int):
	if kind >= ItemType.LEHM and kind <= ItemType.ENERGIEKRISTALL:
		var col: Color = Catalog.DATA[kind].color
		var dark := col.darkened(0.48)
		match kind:
			ItemType.WOLLE, ItemType.EI:
				for i in (4 if kind == ItemType.WOLLE else 1):
					canvas.draw_circle(Vector2(sin(i*2),cos(i*2))*2,4 if i else 5,dark)
					canvas.draw_circle(Vector2(sin(i*2),cos(i*2))*2-Vector2.ONE,4,col)
			ItemType.STOFF, ItemType.HAUT, ItemType.LEDER, ItemType.PROVIANT:
				canvas.draw_rect(Rect2(-6,-4,12,10),dark)
				canvas.draw_rect(Rect2(-5,-5,10,8),col)
				canvas.draw_line(Vector2(-3,-4),Vector2(-3,4),Color.BEIGE,2)
				canvas.draw_line(Vector2(3,-4),Vector2(3,4),dark,1)
			ItemType.WINTERKLEID:
				canvas.draw_rect(Rect2(-4,-5,8,11),col)
				canvas.draw_rect(Rect2(-7,-4,14,5),col)
				canvas.draw_line(Vector2(-4,-5),Vector2(4,-5),Color.WHITE,3)
				canvas.draw_line(Vector2(0,-5),Vector2(0,5),dark,1)
			ItemType.FISCH, ItemType.RAEUCHERFISCH:
				canvas.draw_colored_polygon([Vector2(-7,-5),Vector2(1,0),Vector2(-7,5)],dark)
				canvas.draw_circle(Vector2(2,0),4.6,col)
				canvas.draw_circle(Vector2(4,-1),1.2,Color.BLACK)
			ItemType.KAESE:
				canvas.draw_colored_polygon([Vector2(-6,4),Vector2(-4,-5),Vector2(6,-1),Vector2(6,5)],col)
				for p in [Vector2(-2,1),Vector2(3,2)]:
					canvas.draw_circle(p,1.5,dark)
			ItemType.FROSTBLUME:
				for i in 6:
					canvas.draw_circle(Vector2.RIGHT.rotated(i*TAU/6)*4,2.5,col)
				canvas.draw_circle(Vector2.ZERO,2,Color.WHITE)
			ItemType.FLEISCH, ItemType.BRATEN, ItemType.OMELETT:
				canvas.draw_circle(Vector2.ZERO,6,dark)
				canvas.draw_circle(Vector2.ZERO,5,col)
				canvas.draw_circle(Vector2(-1,-1),2,Color.BEIGE)
			ItemType.LITHIUM:
				for x in [-3,0,3]:
					var y := -6 if x == 0 else -3
					canvas.draw_rect(Rect2(x-2,y,4,5-y),dark)
					canvas.draw_rect(Rect2(x-2,y,2,3-y),col)
			ItemType.LITHIUMZELLE, ItemType.LITHIUMAKKU:
				for x in ([-3,2] if kind == ItemType.LITHIUMAKKU else [0]):
					canvas.draw_rect(Rect2(x-2,-4,5,10),dark)
					canvas.draw_rect(Rect2(x-2,-4,3,7),col)
					canvas.draw_rect(Rect2(x-1,-6,3,2),Color.SILVER)
			ItemType.PLATINE, ItemType.STEUERCHIP:
				for x in [-4,0,4]:
					canvas.draw_line(Vector2(x,-6),Vector2(x,6),Color.GOLD,1.5)
				canvas.draw_rect(Rect2(-6,-4,12,8),col)
				canvas.draw_rect(Rect2(-3,-3,6,6),dark)
				canvas.draw_circle(Vector2(-1,-1),1,Color.WHITE)
			ItemType.COMPUTER:
				canvas.draw_rect(Rect2(-6,-6,12,10),dark)
				canvas.draw_rect(Rect2(-5,-5,10,7),col)
				canvas.draw_rect(Rect2(-4,4,8,2),Color.SILVER)
			ItemType.PAPIER:
				canvas.draw_rect(Rect2(-5,-6,10,12),col)
				for y in [-3,0,3]:
					canvas.draw_line(Vector2(-3,y),Vector2(3,y),dark,1)
			ItemType.BEEREN:
				canvas.draw_line(Vector2(-4,-5),Vector2(3,-2),Color.LIME_GREEN,2)
				for center in [Vector2(-3,0),Vector2(3,-1),Vector2(0,3)]:
					canvas.draw_circle(center,3,col)
					canvas.draw_circle(center-Vector2.ONE,1,Color.PINK)
			ItemType.GETREIDE, ItemType.HEILKRAUT:
				canvas.draw_line(Vector2(0,6),Vector2(0,-6),col,1.5)
				for y in [-3,0,3]:
					for side in [-1,1]:
						canvas.draw_line(Vector2(0,y),Vector2(4*side,y-3),col,2)
			ItemType.LEUCHTPILZ:
				canvas.draw_rect(Rect2(-2,-1,4,7),Color.BEIGE)
				canvas.draw_arc(Vector2.ZERO,4,PI,TAU,12,col,4)
				canvas.draw_circle(Vector2(-2,-4),1,Color.WHITE)
			ItemType.MEHL, ItemType.BROT, ItemType.PILZEINTOPF:
				canvas.draw_circle(Vector2.ZERO,5,col)
				canvas.draw_rect(Rect2(-6,0,12,4),dark)
				for x in [-3,0,3]:
					canvas.draw_line(Vector2(x,-1),Vector2(x+1,-4),Color.BEIGE,1.4)
			ItemType.LICHTKRISTALL, ItemType.STERNKRISTALL:
				for i in 3:
					var v := Vector2.UP.rotated(i*PI/3)*6
					canvas.draw_line(-v,v,col,2)
				canvas.draw_circle(Vector2.ZERO,2,Color.WHITE)
			ItemType.MEDIZIN, ItemType.ELIXIER:
				canvas.draw_rect(Rect2(-3,-6,6,3),Color.BEIGE)
				canvas.draw_rect(Rect2(-5,-3,10,9),col)
				canvas.draw_line(Vector2(0,-2),Vector2(0,5),Color.WHITE,2)
				canvas.draw_line(Vector2(-3,1),Vector2(3,1),Color.WHITE,2)
			_ when kind >= ItemType.BASISPAKET:
				canvas.draw_rect(Rect2(-3,-6,6,2),Color.WHITE)
				canvas.draw_rect(Rect2(-2,-4,4,5),col)
				canvas.draw_circle(Vector2(0,2),5,dark)
				canvas.draw_circle(Vector2(0,1),4,col)
				canvas.draw_circle(Vector2(-1,0),1,Color.WHITE)
			ItemType.TREIBSTOFF:
				canvas.draw_rect(Rect2(-4,-4,8,10),dark)
				canvas.draw_rect(Rect2(-3,-3,6,8),col)
				canvas.draw_rect(Rect2(-3,-6,3,2),Color.SILVER)
				canvas.draw_line(Vector2(-2,3),Vector2(2,-1),dark,2)
			ItemType.KUNSTSTOFF:
				for x in [-3,0,3]:
					canvas.draw_rect(Rect2(x-2,x-3,5,6),dark)
					canvas.draw_rect(Rect2(x-2,x-3,4,4),col)
			ItemType.GUMMI:
				canvas.draw_arc(Vector2.ZERO,4,0,TAU,16,Color("#202734"),5)
				canvas.draw_arc(Vector2.ZERO,4,0,TAU,16,col,2)
			ItemType.ELEKTROMOTOR:
				canvas.draw_rect(Rect2(-5,-4,9,9),dark)
				for x in [-4,-1,2]:
					canvas.draw_rect(Rect2(x,-4,2,7),col)
				canvas.draw_rect(Rect2(4,-1,3,3),Color.SILVER)
				canvas.draw_rect(Rect2(-4,-6,5,2),Color.ORANGE)
			ItemType.QUARZ, ItemType.DIAMANT:
				canvas.draw_colored_polygon([Vector2(-6,-1),Vector2(-3,-5),Vector2(3,-5),Vector2(6,-1),Vector2(0,6)],col)
				canvas.draw_line(Vector2(-5,-1),Vector2(5,-1),Color.WHITE,1.4)
				canvas.draw_line(Vector2(3,-4),Vector2(0,5),dark,1.5)
			ItemType.KUPFERDRAHT, ItemType.STAHLROHR:
				for x in range(-4,5,2):
					canvas.draw_line(Vector2(x,-4),Vector2(x,4),col if x%4 else dark,2)
				canvas.draw_circle(Vector2(4,0),4,col)
				canvas.draw_circle(Vector2(4,0),2,dark)
			ItemType.ZAHNRAD:
				for i in 4:
					var v := Vector2.RIGHT.rotated(i*PI/4)*6
					canvas.draw_line(-v,v,col,2.5)
				canvas.draw_circle(Vector2.ZERO,4,col)
				canvas.draw_circle(Vector2.ZERO,2,dark)
			ItemType.GLAS, ItemType.SILIZIUM:
				canvas.draw_rect(Rect2(-5,-5,10,10),col)
				canvas.draw_line(Vector2(-4,2),Vector2(2,-4),Color.WHITE,1.5)
			_:
				var h := 5 if kind <= ItemType.HOLZKOHLE else 3
				canvas.draw_colored_polygon([Vector2(-6,1),Vector2(-3,-h),Vector2(3,-h),Vector2(6,1),Vector2(4,4),Vector2(-5,4)],dark)
				canvas.draw_colored_polygon([Vector2(-6,1),Vector2(-3,-h),Vector2(3,-h),Vector2(6,1)],col)
				canvas.draw_line(Vector2(-3,-h),Vector2(2,-h),col.lightened(0.6),1.5)
		return
	match kind:
		ItemType.SAND, ItemType.SCHNEE:
			var tint := Color("#f3cc78") if kind == ItemType.SAND else Color("#e0f4ff")
			canvas.draw_circle(Vector2(-2,1), 3, tint)
			canvas.draw_circle(Vector2(2,1), 3, tint)
			canvas.draw_circle(Vector2(0,-2), 3, tint.lightened(0.2))
		ItemType.EIMER, ItemType.WASSEREIMER, ItemType.LAVAEIMER:
			canvas.draw_arc(Vector2.ZERO, 5, PI, TAU, 10, Color.SILVER)
			canvas.draw_rect(Rect2(-4,-2,8,7), Color("#8396ab"))
			var fill := Color("#243445")
			if kind == ItemType.WASSEREIMER:
				fill = Color("#42bfff")
			elif kind == ItemType.LAVAEIMER:
				fill = Color("#ff641d")
			canvas.draw_rect(Rect2(-5,-2,10,2), fill)
		ItemType.BATTERIE:
			canvas.draw_rect(Rect2(-5,-5,10,10), Color("#697f91"))
			canvas.draw_rect(Rect2(-3,-3,6,6), Color("#90d97c"))
			canvas.draw_rect(Rect2(-2,-7,4,2), Color("#efbf67"))
		ItemType.WASSERPUMPE:
			canvas.draw_rect(Rect2(-6,-4,12,8), Color("#63899f"))
			canvas.draw_circle(Vector2.ZERO, 4, Color("#243445"))
			canvas.draw_line(Vector2(-2,2),Vector2(2,-2),Color("#77defa"),2)

		ItemType.STEIN:

			canvas.draw_colored_polygon(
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

			canvas.draw_rect(
				Rect2(-3, -3, 5, 2),
				Color("#AEB3B8")
			)

			canvas.draw_rect(
				Rect2(0, 2, 4, 2),
				Color("#50555B")
			)

		ItemType.SILBERBARREN, ItemType.KUPFERBARREN:
			var metal := Color("#d3eaff") if kind == ItemType.SILBERBARREN else Color("#ee884e")
			canvas.draw_colored_polygon([Vector2(-6,3),Vector2(-4,-3),Vector2(4,-3),Vector2(6,3)],metal.darkened(0.35))
			canvas.draw_rect(Rect2(-4,-3,8,4),metal)
			canvas.draw_line(Vector2(-4,-3),Vector2(4,-3),metal.lightened(0.65),1.5)
		ItemType.EISENBARREN:
			canvas.draw_rect(Rect2(-5,-3,10,6), Color("#63819a"))
			canvas.draw_rect(Rect2(-4,-3,8,2), Color("#dcecf4"))
		ItemType.WERKZEUG:
			canvas.draw_line(Vector2(-4,5), Vector2(2,-3), Color("#ecad56"), 2)
			canvas.draw_line(Vector2(-1,-5), Vector2(5,-1), Color("#bdd3de"), 4)
		ItemType.BAUTEIL:
			for i in 4:
				var v = Vector2.RIGHT.rotated(i * PI / 4) * 5
				canvas.draw_line(-v, v, Color("#88a1ad"), 3)
			canvas.draw_circle(Vector2.ZERO, 2, Color("#273342"))
		ItemType.SILBER, ItemType.KUPFER, ItemType.SCHWEFEL:
			var mineral: Color = [Color("#d3eaff"), Color("#ef8747"), Color("#ddec46")][kind - ItemType.SILBER]
			canvas.draw_colored_polygon([Vector2(-6, 2), Vector2(-3, -4), Vector2(3, -5), Vector2(6, 2), Vector2(1, 5)], mineral.darkened(0.35))
			canvas.draw_colored_polygon([Vector2(-5, 1), Vector2(-3, -4), Vector2(3, -5), Vector2(1, 2)], mineral)
			canvas.draw_line(Vector2(-3, -3), Vector2(2, -4), mineral.lightened(0.6), 1.5)
		ItemType.EISEN:
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), Vector2(-2, -5),
				Vector2(4, -3), Vector2(5, 2), Vector2(1, 5), Vector2(-4, 3)]), Color("#ac6148"))
			canvas.draw_rect(Rect2(-2, -3, 5, 2), Color("#efb68e"))
			canvas.draw_rect(Rect2(0, 1, 4, 2), Color("#75473d"))

		ItemType.GOLD:

			canvas.draw_colored_polygon(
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

			canvas.draw_rect(
				Rect2(-2, -3, 4, 2),
				Color("#FFE394")
			)

			canvas.draw_rect(
				Rect2(1, 2, 3, 2),
				Color("#A9842E")
			)

		ItemType.HOLZ:

			canvas.draw_rect(
				Rect2(-5, -4, 10, 8),
				Color("#98663C")
			)

			canvas.draw_rect(
				Rect2(-4, -2, 7, 1),
				Color("#67462F")
			)

			canvas.draw_rect(
				Rect2(-3, 1, 6, 1),
				Color("#67462F")
			)

			canvas.draw_rect(
				Rect2(3, -4, 2, 8),
				Color("#D6A579")
			)

		ItemType.BRETT:

			canvas.draw_rect(
				Rect2(-5, -3, 10, 6),
				Color("#D6A579")
			)

			canvas.draw_rect(
				Rect2(-5, 1, 10, 2),
				Color("#98663C")
			)

			canvas.draw_line(
				Vector2(-4, -1),
				Vector2(4, -1),
				Color("#A57849"),
				1.0
			)

		ItemType.ZIEGEL:

			canvas.draw_rect(
				Rect2(-5, -3, 10, 6),
				Color("#B75E43")
			)

			canvas.draw_rect(
				Rect2(-5, -3, 10, 2),
				Color("#D68A6B")
			)

			canvas.draw_rect(
				Rect2(-5, 2, 10, 1),
				Color("#85432E")
			)

		ItemType.GOLDBARREN:

			canvas.draw_colored_polygon(
				PackedVector2Array([
					Vector2(-5, 3),
					Vector2(-3, -3),
					Vector2(3, -3),
					Vector2(5, 3)
				]),
				Color("#EAC65B")
			)

			canvas.draw_rect(
				Rect2(-3, -3, 6, 2),
				Color("#FFE394")
			)

			canvas.draw_rect(
				Rect2(-5, 2, 10, 1),
				Color("#A9842E")
			)

		ItemType.SETZLING:
			canvas.draw_rect(Rect2(-3, 2, 6, 3), Color("#945932"))
			canvas.draw_line(Vector2(0, 3), Vector2(0, -4), Color("#c9e279"), 2)
			canvas.draw_rect(Rect2(-5, -4, 5, 3), Color("#79ba45"))
			canvas.draw_rect(Rect2(0, -6, 5, 4), Color("#afe869"))

		ItemType.ERDE:
			canvas.draw_rect(Rect2(-5, -2, 10, 6), Color("#704127"))
			canvas.draw_rect(Rect2(-3, -4, 6, 6), Color("#ae7045"))
			canvas.draw_rect(Rect2(-2, -3, 3, 2), Color("#deaa70"))
			canvas.draw_rect(Rect2(1, 1, 3, 2), Color("#8d5433"))

		ItemType.KOHLE:

			canvas.draw_colored_polygon(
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

			canvas.draw_rect(
				Rect2(-3, -3, 4, 2),
				Color("#62666E")
			)

			canvas.draw_rect(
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

		ItemType.HOLZ, ItemType.SETZLING:
			return 1100.0

		ItemType.BRETT:
			return 1400.0

		ItemType.STEIN, ItemType.EISEN, ItemType.SILBER, ItemType.KUPFER, ItemType.SCHWEFEL:
			return 250.0

		ItemType.GOLD:
			return 80.0

		ItemType.ZIEGEL:
			return 350.0

		ItemType.GOLDBARREN, ItemType.SILBERBARREN, ItemType.KUPFERBARREN:
			return 50.0

		ItemType.ERDE: return 300.0
		ItemType.KOHLE:
			return 450.0

	return 0.0

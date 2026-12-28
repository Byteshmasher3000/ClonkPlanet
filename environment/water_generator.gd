
extends Node2D

const LAKE_COUNT = 6
const RESERVOIR_COUNT = 15
const CAVE_COUNT = 18

const SAFE_START_X = 700
const WATER_BUDGET = 36000

var generated := false
var rng := RandomNumberGenerator.new()

@onready var world = get_parent()
@onready var terrain = $"../Terrain"
@onready var water = $"../Water"


func _ready():

	call_deferred("generate_water_world")


# Natuerliche Wasservorkommen erzeugen
func generate_water_world():

	if generated:
		return

	generated = true
	rng = Worlds.generator(terrain.map_seed,terrain.profile,2)

	if not Worlds.pending.is_empty():
		var state := Worlds.pending
		Worlds.pending = {}
		if not SaveManager.Snapshot.restore(world,state):
			Worlds.error = "Spielstand konnte nicht geladen werden."
			Worlds.return_to_menu()
		return

	# Trockene Stollen vor dem Wasser ausheben. Keine Flussprüfung pro Pixel.
	terrain.track_terrain_changes = false
	generate_caves()
	terrain.track_terrain_changes = true
	if terrain.profile == Worlds.OCEAN:
		generate_ocean()
	else:
		generate_lakes()
		generate_reservoirs()
	generate_pools()
	$"../Nature".populate()

	terrain.update_chunks()
	water.update_chunks()

	print(
		"Weltgenerierung abgeschlossen. Wasserpixel: ",
		water.water_pixels.size()
	)


# Seen erzeugen
func generate_ocean():
	for x in terrain.WIDTH:
		var bottom: int = world.find_surface(x)
		for y in range(Worlds.SEA_LEVEL,bottom):
			water.add_water(x,y)
	# Die zusammenhängende Wasserfläche ruht bis zur ersten Änderung.
	water.active_pixels.clear()
	var boat = world.CART_SCENE.instantiate()
	boat.model = 2
	boat.position = Vector2(247,Worlds.SEA_LEVEL-2)
	world.add_child(boat)

func generate_lakes():

	var section_width = (
		terrain.WIDTH - SAFE_START_X - 150
	) / float(LAKE_COUNT)

	for i in range(LAKE_COUNT):
		if terrain.profile in [Worlds.DESERT,Worlds.WEST] and i not in [1,5]:
			continue

		var x = roundi(
			SAFE_START_X
			+ section_width * (i + 0.5)
		)

		if i == 1:
			x = 1860 if terrain.profile != Worlds.WEST else 1610
		if i == 3:
			x = 3650 if terrain.profile != Worlds.WEST else 3860
		var half_width = rng.randi_range(30, 45)
		var depth = rng.randi_range(18, 30)
		if terrain.profile == Worlds.MIXED and i == 2:
			x = 2780
			half_width = 100
			depth = 48

		if i > 0:
			x += rng.randi_range(-50,50)
		for landmark in terrain.landmarks:
			if abs(x-landmark) < 225:
				x = landmark-240 if terrain.profile == Worlds.WEST else landmark+190
		create_lake(
			x,
			half_width,
			depth
		)


func create_lake(
	center_x: int,
	half_width: int,
	depth: int
):

	var water_level := 0

	# Tiefsten Oberflaechenpunkt ermitteln
	for x in range(
		center_x - half_width,
		center_x + half_width + 1
	):

		var surface = world.find_surface(x)

		if surface < 0:
			return

		water_level = maxi(
			water_level,
			surface
		)

	water_level += 2

	# Seebecken ausheben
	for x in range(
		center_x - half_width,
		center_x + half_width + 1
	):

		var relative_x = (
			float(x - center_x)
			/ float(half_width)
		)

		var bowl = sqrt(
			maxf(
				0.0,
				1.0 - relative_x * relative_x
			)
		)

		var bottom = (
			water_level
			+ roundi(bowl * depth)
		)

		var surface = world.find_surface(x)

		if surface < 0:
			continue

		for y in range(surface, bottom):

			terrain.set_terrain_material(
				x,
				y,
				terrain.MaterialType.LUFT
			)

		# Becken mit Wasser fuellen
		for y in range(water_level, bottom):

			if water.water_pixels.size() >= WATER_BUDGET:
				break

			water.add_water(x, y)

	# Baeume im Seebecken entfernen
	for tree in get_tree().get_nodes_in_group("trees"):

		var tree_pos = terrain.to_local(
			tree.global_position
		)

		if absf(tree_pos.x - center_x) <= half_width:

			tree.queue_free()


# Unterirdische Wasserreservoirs
func generate_reservoirs():

	for i in range(RESERVOIR_COUNT):

		var x = rng.randi_range(
			SAFE_START_X,
			terrain.WIDTH - 100
		)

		var surface = world.find_surface(x)

		if surface < 0:
			continue

		var y = rng.randi_range(
			surface + 100,
			terrain.HEIGHT - 150
		)

		var radius_x = rng.randi_range(18, 32)
		var radius_y = rng.randi_range(12, 22)

		create_underground_cavity(
			Vector2i(x, y),
			radius_x,
			radius_y,
			true
		)


# Kurvige Stollen mit Kammern und Seitenarmen. Erz und Gestein bleiben stehen.
func generate_caves():
	for i in CAVE_COUNT:
		var x := 240 + (i % 6) * 960
		var y: int = [870, 1530, 2310][floori(i/6.0)] + rng.randi_range(-65,65)
		var phase := rng.randf_range(0, TAU)
		for step in 92:
			var p := Vector2i(x + step * 9, y + roundi(52 * sin(step * 0.075 + phase) + 10 * sin(step * 0.2)))
			carve(p, 8, 15 + roundi(4 * sin(step * 0.33)))
			if step % 30 == 12:
				carve(p, 47, rng.randi_range(27,44))
				var sign_y := -1 if step == 42 else 1
				for j in 24:
					carve(p + Vector2i(j * 5, sign_y * j * 5), 10, 12)

func generate_pools():
	for i in 12:
		var kind := 1 if i % 2 else 2
		var y := (2670 if i % 4 == 3 else 1860) if kind == 1 else 1150
		for attempt in 40:
			var p := Vector2i(250 + i * 480 + rng.randi_range(-150,150), y + rng.randi_range(-80,80))
			if terrain.ore_bounds.any(func(r): return r.intersects(Rect2i(p - Vector2i(43,26),Vector2i(86,52)))):
				continue
			if not sealed(p):
				continue
			carve(p, 38, 21)
			var nature = $"../Nature"
			for dx in range(-31,32):
				for dy in range(13,22):
					var cell := p + Vector2i(dx,dy)
					if not terrain.is_solid(cell.x,cell.y):
						nature.fluids[cell] = kind
			break

func sealed(p: Vector2i) -> bool:
	for x in range(p.x-40,p.x+41):
		for y in range(p.y-23,p.y+24):
			if not terrain.is_solid(x,y):
				return false
	return true

func carve(center: Vector2i, rx: int, ry: int):
	for dx in range(-rx,rx+1):
		var h := roundi(ry * sqrt(1.0 - pow(float(dx)/rx,2)))
		for y in range(center.y-h,center.y+h+1):
			var x := center.x + dx
			if terrain.get_terrain_material(x,y) == terrain.MaterialType.ERDE:
				terrain.set_terrain_material(x,y,terrain.MaterialType.LUFT)

# Elliptische Hoehle ausheben
func create_underground_cavity(
	center: Vector2i,
	radius_x: int,
	radius_y: int,
	fill_with_water: bool
):

	# Hoehlen seitlich versetzen, damit sie keine Lagerstaette zerschneiden.
	var radius := Vector2i(radius_x, radius_y)
	var origin := center
	for attempt in 24:
		var area := Rect2i(center - radius, radius * 2 + Vector2i.ONE)
		if not terrain.ore_bounds.any(func(other: Rect2i): return area.intersects(other)):
			break
		if attempt == 23:
			return
		center.x = rng.randi_range(SAFE_START_X, terrain.WIDTH - 100)
		center.y = maxi(origin.y, terrain.surface_height(center.x) + 60)

	for x in range(
		center.x - radius_x,
		center.x + radius_x + 1
	):

		for y in range(
			center.y - radius_y,
			center.y + radius_y + 1
		):

			if not terrain.is_inside(x, y):
				continue

			var dx = (
				float(x - center.x)
				/ float(radius_x)
			)

			var dy = (
				float(y - center.y)
				/ float(radius_y)
			)

			if dx * dx + dy * dy > 1.0:
				continue

			terrain.set_terrain_material(
				x,
				y,
				terrain.MaterialType.LUFT
			)

			if fill_with_water:

				if y >= center.y:

					if water.water_pixels.size() < WATER_BUDGET:

						water.add_water(x, y)




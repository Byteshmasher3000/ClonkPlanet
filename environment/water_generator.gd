
extends Node2D

const LAKE_COUNT = 4
const RESERVOIR_COUNT = 10
const CAVE_COUNT = 12

const SAFE_START_X = 700
const WATER_BUDGET = 24000

var generated := false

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

	generate_lakes()
	generate_reservoirs()
	generate_caves()

	terrain.update_chunks()
	water.update_chunks()

	print(
		"Weltgenerierung abgeschlossen. Wasserpixel: ",
		water.water_pixels.size()
	)


# Seen erzeugen
func generate_lakes():

	var section_width = (
		terrain.WIDTH - SAFE_START_X - 150
	) / float(LAKE_COUNT)

	for i in range(LAKE_COUNT):

		var x = roundi(
			SAFE_START_X
			+ section_width * (i + 0.5)
		)

		var half_width = randi_range(30, 45)
		var depth = randi_range(18, 30)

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

		var x = randi_range(
			SAFE_START_X,
			terrain.WIDTH - 100
		)

		var surface = world.find_surface(x)

		if surface < 0:
			continue

		var y = randi_range(
			surface + 100,
			terrain.HEIGHT - 150
		)

		var radius_x = randi_range(18, 32)
		var radius_y = randi_range(12, 22)

		create_underground_cavity(
			Vector2i(x, y),
			radius_x,
			radius_y,
			true
		)


# Trockene Hoehlen erzeugen
func generate_caves():

	for i in range(CAVE_COUNT):

		var x = randi_range(
			SAFE_START_X,
			terrain.WIDTH - 100
		)

		var surface = world.find_surface(x)

		if surface < 0:
			continue

		var y = randi_range(
			surface + 60,
			terrain.HEIGHT - 120
		)

		create_underground_cavity(
			Vector2i(x, y),
			randi_range(20, 45),
			randi_range(10, 25),
			false
		)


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
		center.x = randi_range(SAFE_START_X, terrain.WIDTH - 100)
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

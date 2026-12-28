
extends Node2D

const LAKE_COUNT = 6
const BEACH_WIDTH := 112
const RESERVOIR_COUNT = 15
const CAVE_COUNT = 18

const SAFE_START_X = 700
const WATER_BUDGET = 180000

var generated := false
var cave_paths := []
var lake_centers := []
var dives: Array[Vector2i] = []
var sea := Rect2i()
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
	terrain.track_terrain_changes = false
	generate_cave_lakes()
	generate_dives()
	terrain.track_terrain_changes = true
	generate_pools()
	# Generated basins are at rest. Digging and pumps wake their neighbours.
	water.active_pixels.clear()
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
			x = 1900 if terrain.profile != Worlds.WEST else 1610
		if i == 3:
			x = 3650 if terrain.profile != Worlds.WEST else 3860
			if terrain.profile == Worlds.MIXED:
				x = 3710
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
		if terrain.profile == Worlds.MIXED and i == 4:
			# Keep both beaches clear of the starting village and neighbouring lakes.
			x = rng.randi_range(4740, 4810)
			half_width = rng.randi_range(340, 405)
			depth = rng.randi_range(84, 121)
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

	var ocean := half_width >= 300
	var phase := rng.randf_range(0, TAU) if ocean else 0.0
	if ocean:
		water_level = 495 + roundi(6*sin(phase))
		sea = Rect2i(center_x - half_width, water_level, half_width * 2, depth)
	var bank := BEACH_WIDTH if ocean else 0
	# Seebecken ausheben
	for x in range(
		center_x - half_width - bank,
		center_x + half_width + bank + 1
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

		var inland := absi(x-center_x) - half_width
		if ocean:
			# Both sides meet at the same shallow beach slope at the waterline.
			var beach := water_level - 0.23*inland
			if inland >= 0:
				bottom = roundi(lerpf(beach, surface, smoothstep(25, bank, inland)))
			else:
				var deep := water_level + depth*(0.78 + 0.13*sin(x*0.024+phase) + 0.05*sin(x*0.065))
				bottom = roundi(lerpf(beach, deep, smoothstep(22, 185, -inland)))
			# Remove the previous turf before raising the beach.
			if bottom < surface:
				for y in range(surface, surface + 5):
					if terrain.get_terrain_material(x,y) == terrain.MaterialType.GRAS:
						terrain.set_terrain_material(x,y,terrain.MaterialType.ERDE)
			for y in range(bottom, surface):
				terrain.set_terrain_material(x, y, terrain.MaterialType.ERDE)
		for y in range(surface, bottom):
			var material: int = terrain.get_terrain_material(x, y)
			if material not in [terrain.MaterialType.ERDE, terrain.MaterialType.GRAS, terrain.MaterialType.SCHNEE, terrain.MaterialType.SAND]:
				bottom = y
				break
			terrain.set_terrain_material(
				x,
				y,
				terrain.MaterialType.LUFT
			)

		if ocean:
			var beach_end := 39 + roundi(5*sin(x*0.09+phase))
			var sand := inland <= beach_end
			var cap := clampi(2 + (beach_end-inland)/3, 2, 7) if sand else 4
			for y in range(bottom, bottom + cap):
				if terrain.get_terrain_material(x,y) in [terrain.MaterialType.ERDE, terrain.MaterialType.GRAS, terrain.MaterialType.SAND]:
					terrain.set_terrain_material(x, y, terrain.MaterialType.SAND if sand else terrain.MaterialType.GRAS)
			if inland >= 0:
				continue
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

		if absf(tree_pos.x - center_x) <= half_width + bank:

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
		var x := 240 + (i % 6) * 960 + rng.randi_range(-65, 65)
		var y: int = [870, 1530, 2310][floori(i/6.0)] + rng.randi_range(-125,125)
		var phase := rng.randf_range(0, TAU)
		var amplitude := rng.randf_range(24, 80)
		var frequency := rng.randf_range(0.055, 0.115)
		var chamber := rng.randi_range(9, 21)
		var path := PackedVector2Array()
		var slope := rng.randf_range(-100, 100)
		var length := rng.randi_range(72, 101)
		x = mini(x, terrain.WIDTH - length * 9 - 60)
		var height := rng.randi_range(14, 23)
		var drift := 0.0
		var velocity := 0.0
		for step in length:
			velocity = clampf(velocity * 0.88 + rng.randf_range(-2, 2), -4, 4)
			drift = clampf(drift + velocity, -65, 65)
			var dy := amplitude * sin(step * frequency + phase) + 12 * sin(step * 0.23 + phase)
			var p := Vector2i(x + step * 9, y + roundi(dy + drift + slope * (float(step)/length - 0.5)))
			path.append(p)
			carve(p, 11, height + roundi(5 * sin(step * 0.33 + phase)))
			if step != chamber:
				continue
			chamber += rng.randi_range(22, 38)
			var width := rng.randi_range(38, 85)
			match rng.randi_range(0, 3):
				3: # Aufsteigende Gabel mit unregelmäßigen Felskammern
					for sign_x in [-1, 1]:
						var tip := p
						for j in rng.randi_range(10, 24):
							tip += Vector2i(sign_x * rng.randi_range(3, 8), rng.randi_range(-7, 1))
							carve(tip, 12, 13)
						for j in 5:
							carve(tip + Vector2i(rng.randi_range(-22, 22), rng.randi_range(-12, 12)), 26, rng.randi_range(18, 38))
				0: # Hoher Dom mit seitlichen Nischen
					carve(p, width, rng.randi_range(55, 92))
					carve(p + Vector2i(width, -28), 36, 24)
				1: # Zwei Galerien um einen natürlichen Pfeiler
					for side in [-1, 1]:
						carve(p + Vector2i(side * width, -26), 22, 43)
					carve(p + Vector2i(0, -55), width + 10, 18)
				2: # Schräger Schacht mit tiefer Kammer
					var direction := rng.randi_range(0, 1) * 2 - 1
					var end := p
					for j in rng.randi_range(15, 29):
						end = p + Vector2i(direction * j * 4, j * 5)
						carve(end, 14, 14)
					carve(end, width, 34)
		cave_paths.append(path)


func generate_cave_lakes():
	# Je zwei Seen pro Tiefenstufe, die heißesten in der untersten Ebene.
	for layer in 3:
		var first := rng.randi_range(0, 5)
		var placed := 0
		for sector in 6:
			var path = cave_paths[layer * 6 + (first + sector) % 6]
			if try_cave_lake(path, layer == 2):
				placed += 1
				if placed == 2:
					break


func try_cave_lake(path: PackedVector2Array, hot: bool) -> bool:
	var radius := rng.randi_range(44, 54) if hot else rng.randi_range(84, 137)
	var depth := rng.randi_range(8, 10) if hot else rng.randi_range(32, 54)
	for attempt in 44:
		if attempt == 22 and not hot:
			radius = 66
			depth = 27
		var index := rng.randi_range(13, path.size() - 14)
		var center := Vector2i(path[index])
		for j in range(index - 10, index + 11):
			center.y = maxi(center.y, int(path[j].y))
		center.y += 30 + (0 if hot else rng.randi_range(4, 56))
		var basin := Rect2i(center - Vector2i(radius + 5, 2), Vector2i(radius * 2 + 11, depth + 8))
		if basin.position.x < 0 or basin.end.x >= terrain.WIDTH or terrain.ore_bounds.any(func(r): return r.intersects(basin)):
			continue
		if not solid_basin(basin):
			continue
		var nature = $"../Nature"
		# Verbindung zwischen Hauptgang und Uferhalle.
		for y in range(int(path[index].y), center.y - 20, 10):
			carve(Vector2i(center.x, y), 13, 12)
		var height := rng.randi_range(55, 85)
		var phase := rng.randf_range(0, TAU)
		for dx in range(-radius - 14, radius + 15):
			var x := center.x + dx
			var arch := sqrt(maxf(0, 1.0 - pow(float(dx) / (radius + 14), 2)))
			var roof := roundi(arch * (height + 9 * sin(dx * 0.14 + phase) - 16 * pow(absf(sin(dx * 0.19)), 12)))
			var bottom := roundi(depth * maxf(0, 1.0 - pow(float(dx) / radius, 2)))
			for y in range(center.y - roof, center.y + bottom):
				if terrain.get_terrain_material(x,y) != terrain.MaterialType.ERDE:
					continue
				terrain.set_terrain_material(x,y,terrain.MaterialType.LUFT)
				if y >= center.y:
					if hot:
						nature.fluids[Vector2i(x,y)] = nature.LAVA
					else:
						water.add_water(x,y)
		lake_centers.append(center)
		return true
	return false


func solid_basin(area: Rect2i) -> bool:
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			if not terrain.is_solid(x,y):
				return false
	return true

# Two air-filled entrances lead into a submerged gallery below the main trail.
func generate_dives():
	for layer in 2:
		var first := rng.randi_range(0, 5)
		for j in 6:
			var path: PackedVector2Array = cave_paths[layer*6 + (first+j)%6]
			if try_dive(path):
				break
		# Dense ore fields may block every shaft. Look between the main galleries
		# for a separate pair of air chambers connected by a submerged passage.
		if dives.size() == layer * 2:
			for attempt in 16:
				var path := PackedVector2Array()
				var start := Vector2(rng.randi_range(100, 5100), rng.randi_range(980, 1150) + layer*660)
				for k in 86:
					path.append(start + Vector2(k*9, 0))
				if try_dive(path, true):
					break

func try_dive(path: PackedVector2Array, isolated := false) -> bool:
	for attempt in 120:
		var steps := rng.randi_range(16, 29) if attempt < 60 else rng.randi_range(10, 15)
		var index := rng.randi_range(4, path.size() - steps - 5)
		var a := Vector2i(path[index])
		var b := Vector2i(path[index + steps])
		var level := maxi(a.y, b.y) + (44 if isolated else rng.randi_range(55, 246))
		var basin := Rect2i(a.x - 26, level - 5, b.x - a.x + 53, 121)
		if basin.position.x < 0 or basin.end.x >= terrain.WIDTH or terrain.ore_bounds.any(func(r): return r.intersects(basin)):
			continue
		var clear := true
		for mouth in [a, b]:
			var shaft := Rect2i(mouth.x - 19, mouth.y, 39, level - mouth.y)
			if terrain.ore_bounds.any(func(r): return r.intersects(shaft)):
				clear = false
			for lake in lake_centers:
				if abs(lake.x-mouth.x) < 110 and lake.y >= mouth.y-40 and lake.y <= level+10:
					clear = false
		if not clear or not solid_basin(basin):
			continue
		var phase := rng.randf_range(0, TAU)
		for x in range(a.x - 20, b.x + 21):
			var t := clampf(float(x-a.x)/(b.x-a.x), 0, 1)
			var mid := level + 58 + roundi(12*sin(t*TAU+phase))
			var radius := 21 + roundi(13*pow(sin(t*PI), 2))
			var roof := mid - radius
			if absi(x-a.x) <= 17:
				roof = a.y - 6
			elif absi(x-b.x) <= 17:
				roof = b.y - 6
			for y in range(roof, mid + radius):
				if terrain.get_terrain_material(x,y) == terrain.MaterialType.ERDE:
					terrain.set_terrain_material(x,y,terrain.MaterialType.LUFT)
				if y >= level:
					water.add_water(x,y)
		if isolated:
			carve(a, 47, 28)
			carve(b, 47, 28)
		dives.append(Vector2i(a.x, level))
		dives.append(Vector2i(b.x, level))
		return true
	return false

func generate_pools():
	for i in 12:
		# Große Lavaseen ersetzen drei kleine Taschen. So bleibt Platz für Eimer.
		if i in [3, 5, 11]:
			continue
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




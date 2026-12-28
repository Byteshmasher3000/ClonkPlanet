extends Sprite2D

# Meldet nur Wechsel zwischen Luft und festem Terrain.
signal excavated(point: Vector2i)
signal pixel_changed(pos: Vector2i, material: int)
signal solidity_changed(pos: Vector2i, solid: bool)

const WIDTH = 6000
const HEIGHT = 3000
const DIG_RADIUS = 9
const CHUNK_SIZE = 128
const ORE_COUNT := 120
const STONE_COUNT := 360

enum MaterialType { LUFT, ERDE, GRAS, STEIN, GOLD, ZIEGEL, KOHLE, EISEN, SAND, SCHNEE, EIS, SILBER, KUPFER, SCHWEFEL }

var map_seed: int = Worlds.map_seed
var deposits := RandomNumberGenerator.new()
var landmarks: Array[int] = []
var islands: Array[int] = []
var profile: int = Worlds.selected
var variation: int = Worlds.variation
var materials := PackedByteArray()
var chunk_images: Dictionary = {}
var chunk_textures: Dictionary = {}
var dirty_chunks: Dictionary = {}
var ore_bounds: Array[Rect2i] = []

# Die initiale Weltgenerierung soll keine Millionen Signale ausloesen.
var track_terrain_changes := false

func _ready():
	# Auch beim direkten Start der Spielszene im Editor eine neue Karte würfeln.
	if map_seed < 0 and Worlds.pending.is_empty():
		map_seed = randi() & Worlds.MAX_SEED
		variation = Worlds.generator(map_seed,profile,4).randi_range(0,9999)
	centered = false
	texture = null
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	materials.resize(WIDTH * HEIGHT)
	create_chunks()
	generate_terrain()
	update_chunks()
	track_terrain_changes = true

func create_chunks():
	var count_x = ceili(float(WIDTH) / CHUNK_SIZE)
	var count_y = ceili(float(HEIGHT) / CHUNK_SIZE)
	for cy in range(count_y):
		for cx in range(count_x):
			var key = Vector2i(cx, cy)
			var image = Image.create(CHUNK_SIZE, CHUNK_SIZE, false, Image.FORMAT_RGBA8)
			image.fill(Color.TRANSPARENT)
			var tex = ImageTexture.create_from_image(image)
			var sprite = Sprite2D.new()
			sprite.centered = false
			sprite.texture = tex
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.position = Vector2(cx * CHUNK_SIZE, cy * CHUNK_SIZE)
			add_child(sprite)
			chunk_images[key] = image
			chunk_textures[key] = tex

const BIOMES = ["Wiesen", "Mischwald", "Dünen", "Schneeberge"]
const TOP = [Color("#78ad46"),Color("#388250"),Color("#f9d889"),Color("#eefaff")]
const SOIL = [Color("#805333"),Color("#644431"),Color("#ce9350"),Color("#79859d")]

func configure_map():
	var layout := Worlds.generator(map_seed,profile,0)
	deposits = Worlds.generator(map_seed,profile,1)
	landmarks.clear()
	islands.assign([320,450,600,800])
	if profile == Worlds.OCEAN:
		for x in [1360,2010,2730,3490,4150,4860,5540]:
			islands.append(x + (layout.randi_range(-160,160) if map_seed >= 0 else 0))
	if profile in [Worlds.KNIGHTS,Worlds.WEST]:
		for x in (Worlds.KEEPS if profile == Worlds.KNIGHTS else Worlds.MINES):
			landmarks.append(x + (layout.randi_range(-42,42) if map_seed >= 0 else 0))

func biome(x: int) -> int:
	match profile:
		Worlds.SNOW: return 3
		Worlds.DESERT, Worlds.WEST: return 2
		Worlds.OCEAN: return 0
		Worlds.KNIGHTS: return 1
	if x >= 4250:
		return 1 if x < 5160 else 0
	return int(x >= 1000) + int(x >= 2200) + int(x >= 3040)

func surface_height(x: int) -> int:
	var t := float(x + variation)
	match profile:
		Worlds.SNOW:
			return roundi(505 - smoothstep(690,1100,x)*145*absf(sin(t*0.008)) + 11*sin(t*0.04))
		Worlds.DESERT:
			return roundi(512 + 24*sin(t*0.017) + 7*sin(t*0.041))
		Worlds.OCEAN:
			var floor_y := 557 + 19*sin(t*0.014) + 7*sin(t*0.053)
			var shore := 1.0 - smoothstep(180,245,x)
			for center in islands:
				shore = maxf(shore, 1.0-smoothstep(42,95,absf(x-center)))
			return roundi(lerpf(floor_y,467+4*sin(t*0.03),shore))
		Worlds.WEST:
			var mesa := smoothstep(0.1,0.65,sin(t*0.012)) * smoothstep(690,1020,x)
			return roundi(517 - mesa*104 + sin(t*0.035)*4)
		Worlds.KNIGHTS:
			return roundi(494 + 26*sin(t*0.009) + 8*sin(t*0.023))
	var base := 500 + sin(t * 0.006) * 62 + sin(t * 0.025) * 10
	var dunes := 526 + 18 * sin(t * 0.021) + 8 * sin(t * 0.041)
	var peaks := 440 - 145 * absf(sin(t * 0.008)) + 12 * sin(t * 0.045)
	var mixed := lerpf(lerpf(base, dunes, smoothstep(2140,2260,x)), peaks, smoothstep(3000,3250,x))
	return roundi(lerpf(mixed, 491 + 45*sin(t*0.008) + 10*sin(t*0.03), smoothstep(4000,4360,x)))


func generate_terrain():
	configure_map()
	# Die tiefe Erdschicht wird als Texturblock kopiert. Erze folgen separat.
	var deep := Image.create_empty(CHUNK_SIZE, CHUNK_SIZE, false, Image.FORMAT_RGBA8)
	for y in CHUNK_SIZE:
		for x in CHUNK_SIZE:
			deep.set_pixel(x,y,get_material_color(MaterialType.ERDE,x,768+y))
	materials.fill(MaterialType.ERDE)
	var air := PackedByteArray()
	air.resize(768 * WIDTH)
	materials = air + materials.slice(768 * WIDTH)
	for key in chunk_images:
		if key.y >= 6:
			chunk_images[key].blit_rect(deep,Rect2i(0,0,CHUNK_SIZE,CHUNK_SIZE),Vector2i.ZERO)
			dirty_chunks[key] = true
	for x in range(WIDTH):
		var surface := surface_height(x)
		# Luft ist bereits transparent und hat die Material-ID null.
		for y in range(surface,768):
			var layer := MaterialType.GRAS if y < surface+5 else MaterialType.ERDE
			if profile == Worlds.WEST and y < surface + 6:
				layer = MaterialType.SAND
			elif profile == Worlds.OCEAN and y >= Worlds.SEA_LEVEL and y < surface+12:
				layer = MaterialType.SAND
			elif profile == Worlds.DESERT and y < surface+88:
				layer = MaterialType.SAND
			elif profile == Worlds.MIXED and biome(x) == 2 and y < surface + 60:
				layer = MaterialType.SAND
			elif biome(x) == 3 and y < surface + 30:
				var snow_depth := 30 if profile != Worlds.MIXED else roundi(30*smoothstep(0, 76, 4250-x))
				if y < surface + snow_depth:
					layer = MaterialType.SCHNEE
			set_terrain_material(x,y,layer)
		for y in range(HEIGHT-44,HEIGHT):
			set_terrain_material(x,y,MaterialType.STEIN)

	# Ein Drittel der Erze liegt in den oberen 330 Pixeln unter der Oberfläche.
	ore_bounds.clear()
	for i in ORE_COUNT:
		var ore := [MaterialType.EISEN, MaterialType.KOHLE, MaterialType.GOLD,
			MaterialType.EISEN, MaterialType.KOHLE][i % 5] as int
		place_deposit(ore, i < 40)
	if profile == Worlds.WEST:
		for i in 12:
			place_deposit(MaterialType.GOLD,true)
	for ore in [MaterialType.SILBER, MaterialType.KUPFER, MaterialType.SCHWEFEL]:
		for i in 24:
			place_deposit(ore, i < 6)
	for i in STONE_COUNT:
		place_deposit(MaterialType.STEIN, i < 104)
	if profile == Worlds.KNIGHTS:
		for x in landmarks:
			build_keep(x)
	elif profile == Worlds.WEST:
		for x in landmarks:
			build_mine(x)


func build_mine(start: int):
	var base := surface_height(start)
	for dx in 180:
		var x := start + dx
		var floor_y := base + mini(65,roundi(dx*0.52))
		for y in range(floor_y-36,floor_y):
			set_terrain_material(x,y,MaterialType.LUFT)
		if dx >= 155:
			for y in range(floor_y,floor_y+6):
				set_terrain_material(x,y,MaterialType.GOLD)

func build_keep(center: int):
	var base := surface_height(center)
	for dx in range(-65,66):
		var tower := absi(dx) > 46
		var height := 58 if tower else 30
		var top := base-height
		for y in range(top-6,maxi(base+1,surface_height(center)+1)):
			var solid := y >= base or (y < top and (dx+65)%10 < 5) or (y >= top and y < top+5)
			if absi(dx) >= 61 or absi(absi(dx)-46) < 3:
				solid = solid or (y >= top and y < base-29)
			set_terrain_material(center+dx,y,MaterialType.ZIEGEL if solid else MaterialType.LUFT)


func place_deposit(material: int, shallow: bool):
	var stone := material == MaterialType.STEIN
	var rx := deposits.randi_range(27, 46) if stone else deposits.randi_range(35, 46)
	var ry := deposits.randi_range(13, 23) if stone else deposits.randi_range(12, 16)
	var slope := deposits.randf_range(-0.4, 0.4)
	var phase := deposits.randf_range(0, TAU)
	var padding := Vector2i(rx + 3, ry + ceili(absf(slope) * rx) + 10)
	for attempt in 300:
		var x := deposits.randi_range(60, WIDTH - 60)
		var surface := surface_height(x)
		var y := surface + deposits.randi_range(100, 330) if shallow and attempt < 150 else deposits.randi_range(surface + 350, HEIGHT - 110)
		var bounds := Rect2i(Vector2i(x, y) - padding, padding * 2 + Vector2i.ONE)
		if ore_bounds.any(func(other: Rect2i): return bounds.intersects(other)):
			continue
		ore_bounds.append(bounds)
		# Gefuellte, ueberlappende Spalten verhindern isolierte Erzpixel.
		for dx in range(-rx, rx + 1):
			var u := float(dx) / rx
			var mid := y + roundi(slope * dx + 3 * sin(phase + dx * 0.09))
			var thickness := ry * sqrt(1.0 - u * u) * (1.0 + 0.15 * sin(phase + dx * 0.17))
			var half := maxi(2, roundi(thickness))
			for py in range(mid - half, mid + half + 1):
				set_terrain_material(x + dx, py, material)
		return


func get_material_color(material: int, x := 0, y := 0) -> Color:
	var color: Color
	match material:
		MaterialType.LUFT:
			return Color.TRANSPARENT
		MaterialType.ERDE:
			color = SOIL[biome(x)] if y < 680 else Color("#684336")
			if profile == Worlds.MIXED and y < 680 and x >= 4170 and x <= 4330:
				color = SOIL[3].lerp(SOIL[1], smoothstep(4170, 4330, x))
			if profile == Worlds.WEST and y < 720:
				color = Color("#a95135") if y%32 < 23 else Color("#d57744")
		MaterialType.EIS:
			color = Color("#84d8fa")
		MaterialType.SAND:
			color = Color("#f3cc78")
		MaterialType.SCHNEE:
			color = Color("#e0f4ff")
		MaterialType.GRAS:
			color = TOP[biome(x)]
		MaterialType.STEIN:
			color = Color("#777B80")
		MaterialType.SILBER:
			color = Color("#d3eaff")
		MaterialType.KUPFER:
			color = Color("#ef8747")
		MaterialType.SCHWEFEL:
			color = Color("#ddec46")
		MaterialType.GOLD:
			color = Color("#DCB74A")
		MaterialType.ZIEGEL:
			color = Color("#B75E43")
		MaterialType.EISEN:
			color = Color("#c17c60")
		MaterialType.KOHLE:
			color = Color("#303238")
		_:
			return Color.MAGENTA
	color = color * (0.85 + 0.3 * float(hash(Vector3i(x,y,map_seed)) & 255) / 255.0)
	color.a = 1.0
	return color

func set_terrain_material(x: int, y: int, material: int):
	if not is_inside(x, y):
		return
	var index := y * WIDTH + x
	var was_solid := false
	if track_terrain_changes:
		was_solid = materials[index] != MaterialType.LUFT
	materials[index] = material
	if chunk_images.is_empty():
		return
	var key = Vector2i(floori(float(x) / CHUNK_SIZE), floori(float(y) / CHUNK_SIZE))
	var local_x = x % CHUNK_SIZE
	var local_y = y % CHUNK_SIZE
	var image: Image = chunk_images[key]
	image.set_pixel(local_x, local_y, get_material_color(material, x, y))
	dirty_chunks[key] = true

	if track_terrain_changes:
		pixel_changed.emit(Vector2i(x,y),material)
		var now_solid := material != MaterialType.LUFT
		if was_solid != now_solid:
			solidity_changed.emit(Vector2i(x, y), now_solid)

func update_chunks():
	for key in dirty_chunks:
		var tex: ImageTexture = chunk_textures[key]
		var image: Image = chunk_images[key]
		tex.update(image)
	dirty_chunks.clear()

func get_terrain_material(x: int, y: int) -> int:
	if not is_inside(x, y):
		return MaterialType.LUFT
	return materials[y * WIDTH + x]

func is_solid(x: int, y: int) -> bool:
	# Bisheriges Verhalten am Weltrand beibehalten.
	if x < 0 or x >= WIDTH or y < 0 or y >= HEIGHT:
		return false
	return materials[y * WIDTH + x] != MaterialType.LUFT

# Wasser benoetigt beides: innerhalb der Welt und freies Terrain.
# Nur eine Terrain-Funktion pro Abfrage, kein doppelter Bounds-Check.
func is_water_passable(x: int, y: int) -> bool:
	if x < 0 or x >= WIDTH or y < 0 or y >= HEIGHT:
		return false
	return materials[y * WIDTH + x] == MaterialType.LUFT

func is_inside(x: int, y: int) -> bool:
	return x >= 0 and x < WIDTH and y >= 0 and y < HEIGHT

func _process(_delta):
	if not dirty_chunks.is_empty():
		update_chunks()

# Nur zum Werkzeug passende Pixel im Schrittbereich entfernen.
func cut_tunnel(area: Rect2i, allowed: Array) -> Dictionary:
	var removed := {}
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var id := get_terrain_material(x, y)
			if id not in allowed:
				continue
			set_terrain_material(x, y, MaterialType.LUFT)
			if y >= 1250:
				excavated.emit(Vector2i(x,y))
			removed[id] = removed.get(id, 0) + 1
	return removed


func dig(pos: Vector2, radius: int, allowed_materials: Array) -> Dictionary:
	var cx = int(pos.x)
	var cy = int(pos.y)
	var removed: Dictionary = {}
	for x in range(cx - radius, cx + radius + 1):
		for y in range(cy - radius, cy + radius + 1):
			if not is_inside(x, y):
				continue
			if Vector2(x, y).distance_to(pos) > radius:
				continue
			var material = get_terrain_material(x, y)
			if material not in allowed_materials:
				continue
			set_terrain_material(x, y, MaterialType.LUFT)
			if y >= 1250:
				excavated.emit(Vector2i(x,y))
			removed[material] = removed.get(material, 0) + 1
	return removed


# Uebernimmt zuvor gepruefte Materialdaten und aktualisiert nur Aenderungen.
func restore_materials(data: PackedByteArray, recolor := false) -> int:
	if data.size() != WIDTH * HEIGHT or materials.size() != data.size():
		return -1
	# Auch direkte Aufrufe duerfen keine ungueltigen Materialien setzen.
	for material in data:
		if material >= MaterialType.size():
			return -1
	var changed: int = 0
	for y in range(HEIGHT):
		var row_start: int = y * WIDTH
		for x in range(WIDTH):
			var index: int = row_start + x
			if materials[index] != data[index] or (recolor and y < 768 and data[index] != MaterialType.LUFT):
				set_terrain_material(x, y, data[index])
				changed += 1
	update_chunks()
	return changed



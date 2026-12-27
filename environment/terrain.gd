extends Sprite2D

# Meldet nur Wechsel zwischen Luft und festem Terrain.
signal solidity_changed(pos: Vector2i, solid: bool)

const WIDTH = 4000
const HEIGHT = 2000
const DIG_RADIUS = 9
const CHUNK_SIZE = 128

enum MaterialType { LUFT, ERDE, GRAS, STEIN, GOLD, ZIEGEL, KOHLE }

var materials := PackedByteArray()
var chunk_images: Dictionary = {}
var chunk_textures: Dictionary = {}
var dirty_chunks: Dictionary = {}
var noise := FastNoiseLite.new()
var coal_noise := FastNoiseLite.new()

# Die initiale Weltgenerierung soll keine Millionen Signale ausloesen.
var track_terrain_changes := false

func _ready():
	centered = false
	texture = null
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	materials.resize(WIDTH * HEIGHT)
	noise.seed = randi()
	noise.frequency = 0.035
	coal_noise.seed = randi()
	coal_noise.frequency = 0.025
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

func generate_terrain():
	for x in range(WIDTH):
		var surface = int(500 + sin(x * 0.006) * 100 + sin(x * 0.025) * 25)
		for y in range(HEIGHT):
			var material = MaterialType.ERDE
			if y < surface:
				material = MaterialType.LUFT
			elif y < surface + 5:
				material = MaterialType.GRAS
			elif y > HEIGHT - 45:
				material = MaterialType.STEIN
			elif y > surface + 30:
				var n = noise.get_noise_2d(x, y)
				if n > 0.5:
					material = MaterialType.GOLD
				elif n > 0.22:
					material = MaterialType.STEIN
				elif y >= surface + 45 and coal_noise.get_noise_2d(x, y * 1.5) > 0.32:
					material = MaterialType.KOHLE
			set_terrain_material(x, y, material)

func get_material_color(material: int) -> Color:
	var color: Color
	match material:
		MaterialType.LUFT:
			return Color("#87CEEB")
		MaterialType.ERDE:
			color = Color("#805333")
		MaterialType.GRAS:
			color = Color("#4C913C")
		MaterialType.STEIN:
			color = Color("#777B80")
		MaterialType.GOLD:
			color = Color("#DCB74A")
		MaterialType.ZIEGEL:
			color = Color("#B75E43")
		MaterialType.KOHLE:
			color = Color("#303238")
		_:
			return Color.MAGENTA
	color = color * randf_range(0.85, 1.15)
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
	var key = Vector2i(floori(float(x) / CHUNK_SIZE), floori(float(y) / CHUNK_SIZE))
	var local_x = x % CHUNK_SIZE
	var local_y = y % CHUNK_SIZE
	var image: Image = chunk_images[key]
	image.set_pixel(local_x, local_y, get_material_color(material))
	dirty_chunks[key] = true

	if track_terrain_changes:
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
			removed[material] = removed.get(material, 0) + 1
	return removed


# Uebernimmt zuvor gepruefte Materialdaten und aktualisiert nur Aenderungen.
func restore_materials(data: PackedByteArray) -> int:
	if data.size() != WIDTH * HEIGHT or materials.size() != data.size():
		return -1
	# Auch direkte Aufrufe duerfen keine ungueltigen Materialien setzen.
	for material in data:
		if material > MaterialType.KOHLE:
			return -1
	var changed: int = 0
	for y in range(HEIGHT):
		var row_start: int = y * WIDTH
		for x in range(WIDTH):
			var index: int = row_start + x
			if materials[index] != data[index]:
				set_terrain_material(x, y, data[index])
				changed += 1
	update_chunks()
	return changed

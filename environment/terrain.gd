extends Sprite2D

# Meldet nur Wechsel zwischen Luft und festem Terrain.
signal excavated(point: Vector2i)
signal pixel_changed(pos: Vector2i, material: int)
signal solidity_changed(pos: Vector2i, solid: bool)

const WIDTH = 6000
const PREVIOUS_HEIGHT := 3000
const HEIGHT := 6144
var depths = preload("res://environment/underworld.gd").new()
const DIG_RADIUS = 9
const CHUNK_SIZE = 128
const ORE_COUNT := 120
const STONE_COUNT := 360
const EXTRA_STONE_COUNT := 168
const EXTRA_ORE_COUNT := 30
const MID_START := 600
const MID_END := 1250
const DEEP_START := 1400

enum MaterialType { LUFT, ERDE, GRAS, STEIN, GOLD, ZIEGEL, KOHLE, EISEN, SAND, SCHNEE, EIS, SILBER, KUPFER, SCHWEFEL, LEHM,KALKSTEIN,ZINNERZ,QUARZ,BAUXIT,DIAMANT,LITHIUM }

# Relative Abbauzeit je Material, in der Reihenfolge von MaterialType.
const HARDNESS := [1.0,0.85,0.8,1.3,1.6,1.15,1.0,1.8,0.7,0.55,0.9,1.55,1.4,0.95,0.8,1.25,1.35,1.6,1.5,2.2,1.7]

func hardness_at(point: Vector2i) -> float:
	var mat := get_terrain_material(point.x,point.y)
	if mat in [MaterialType.STEIN,MaterialType.ERDE]:
		return HARDNESS[mat] * (1.0 + 0.18 * floori(point.y/1250.0))
	return HARDNESS[mat]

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
var mineral_shades := {}

# Die initiale Weltgenerierung soll keine Millionen Signale ausloesen.
var track_terrain_changes := false

func _ready():
	if materials.is_empty():
		await prepare()

func prepare(screen = null):
	# Auch beim direkten Start der Spielszene im Editor eine neue Karte würfeln.
	if map_seed < 0 and Worlds.pending.is_empty():
		map_seed = randi() & Worlds.MAX_SEED
		variation = Worlds.generator(map_seed,profile,4).randi_range(0,9999)
	centered = false
	texture = null
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	materials.resize(WIDTH * HEIGHT)
	create_chunks()
	await generate_terrain(screen)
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

var soil_colors := PackedColorArray()
var grass_colors := PackedColorArray()
const BORDERS := [1000,2200,3040,4250,5160]

func blended_color(x: int, palette: Array) -> Color:
	if profile == Worlds.MIXED:
		for edge in BORDERS:
			if absi(x-edge) <= 120:
				var t := smoothstep(edge-120,edge+120,x)
				return palette[biome(edge-1)].lerp(palette[biome(edge)],t)
	return palette[biome(x)]

var base_heights := PackedInt32Array()

func configure_map():
	depths.layout(self)
	soil_colors.resize(WIDTH)
	grass_colors.resize(WIDTH)
	for x in WIDTH:
		soil_colors[x] = blended_color(x, SOIL)
		grass_colors[x] = blended_color(x, TOP)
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
	# Das ursprüngliche Felsprofil bleibt auch beim Graben unverändert.
	base_heights.resize(WIDTH)
	for x in WIDTH:
		base_heights[x] = calculate_height(x)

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
	if x >= 0 and x < base_heights.size():
		return base_heights[x]
	return calculate_height(x)

func calculate_height(x: int) -> int:
	var t := float(x + variation)
	match profile:
		Worlds.SNOW:
			return roundi(505 - smoothstep(690,1100,x)*145*absf(sin(t*0.008)) + 11*sin(t*0.04))
		Worlds.DESERT:
			return roundi(512 + 24*sin(t*0.017) + 7*sin(t*0.041))
		Worlds.OCEAN:
			var floor_y := 557 + 19*sin(t*0.014) + 7*sin(t*0.053)
			var distance := x - 180
			for center in islands:
				distance = mini(distance, absi(x-center)-42)
			var beach := Worlds.SEA_LEVEL + (distance-20)*0.32
			if distance < 20:
				return roundi(lerpf(467+4*sin(t*0.03),beach,smoothstep(-18,15,distance)))
			return roundi(lerpf(beach,floor_y,smoothstep(24,83,distance)))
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


func soil_tile(top: int) -> Image:
	var deep := Image.create_empty(CHUNK_SIZE, CHUNK_SIZE, false, Image.FORMAT_RGBA8)
	for y in CHUNK_SIZE:
		for x in CHUNK_SIZE:
			deep.set_pixel(x,y,get_material_color(MaterialType.ERDE,x,top+y))
	return deep

func generate_terrain(screen = null):
	configure_map()
	mineral_shades.clear()
	var tiles := {}
	if not chunk_images.is_empty():
		for top in [768,2048,3072,3840,4480,5248]:
			tiles[top] = soil_tile(top)
	materials.fill(MaterialType.ERDE)
	var air := PackedByteArray()
	air.resize(768 * WIDTH)
	materials = air + materials.slice(768 * WIDTH)
	for key in chunk_images:
		if key.y >= 6:
			var top := 768
			for start in tiles:
				if key.y*CHUNK_SIZE >= start:
					top = start
			chunk_images[key].blit_rect(tiles[top],Rect2i(0,0,CHUNK_SIZE,CHUNK_SIZE),Vector2i.ZERO)
			dirty_chunks[key] = true
	for x in range(WIDTH):
		if screen and x % 120 == 0:
			await screen.advance(8 + int(32.0*x/WIDTH), "Berge und Täler formen")
		var surface := surface_height(x)
		var sand_depth := 0
		var snow_depth := 30 if profile == Worlds.SNOW else 0
		if profile == Worlds.MIXED:
			var edge := 6*sin(x*0.093)+3*sin(x*0.28)
			sand_depth = roundi(60*smoothstep(2130,2310,x+edge)*(1-smoothstep(2890,3050,x+edge)))
			snow_depth = roundi(30*smoothstep(3015,3150,x+edge)*(1-smoothstep(4140,4320,x+edge)))
		if profile == Worlds.WEST:
			sand_depth = 6
		elif profile == Worlds.OCEAN and surface >= Worlds.SEA_LEVEL-10:
			sand_depth = 12
		elif profile == Worlds.DESERT:
			sand_depth = 88
		var snow_end := surface + snow_depth
		var sand_end := maxi(snow_end, surface + sand_depth)
		var grass_end := maxi(sand_end, surface + 5)
		generate_column(x, surface, snow_end, MaterialType.SCHNEE)
		generate_column(x, snow_end, sand_end, MaterialType.SAND)
		generate_column(x, sand_end, grass_end, MaterialType.GRAS)
		generate_column(x, grass_end, 768, MaterialType.ERDE)
		generate_column(x, HEIGHT-44, HEIGHT, MaterialType.STEIN)

	# Erzstufen relativ zur örtlichen Oberfläche. Stein bleibt in allen Tiefen.
	ore_bounds.clear()
	for i in ORE_COUNT:
		if screen and i % 20 == 0:
			await screen.advance(40 + int(i*0.05), "Erzadern verteilen")
		var ore := [MaterialType.EISEN, MaterialType.KOHLE, MaterialType.GOLD,
			MaterialType.EISEN, MaterialType.KOHLE][i % 5] as int
		place_deposit(ore)
	if profile == Worlds.WEST:
		for i in 12:
			place_deposit(MaterialType.GOLD)
	for ore in [MaterialType.SILBER, MaterialType.KUPFER, MaterialType.SCHWEFEL]:
		for i in 24:
			place_deposit(ore)
	for i in STONE_COUNT:
		if screen and i % 24 == 0:
			await screen.advance(48 + int(i*0.025), "Gestein schichten")
		place_deposit(MaterialType.STEIN, i < 104)
	# The new layers have their own stream so earlier veins keep their positions.
	deposits = Worlds.generator(map_seed, profile, 6)
	for ore in [MaterialType.GOLD, MaterialType.SILBER, MaterialType.SCHWEFEL]:
		for i in EXTRA_ORE_COUNT:
			place_deposit(ore, false, true)
	for i in EXTRA_STONE_COUNT:
		if screen and i % 24 == 0:
			await screen.advance(59 + int(i*0.03), "Tiefe Schichten formen")
		place_deposit(MaterialType.STEIN, false, true)
	deposits = Worlds.generator(map_seed, profile, 47)
	for ore in range(MaterialType.LEHM, MaterialType.LITHIUM+1):
		for i in [24,32,28,22,22,12,24][ore-MaterialType.LEHM]:
			place_deposit(ore)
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
				set_terrain_material(x,y,MaterialType.KOHLE)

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


# Benachbarte Adern dürfen sich an den Flanken überlagern. Die Kerne bleiben getrennt.
func contact_partner(material: int, extension: bool) -> Rect2i:
	var matches: Array[Rect2i] = []
	for area in ore_bounds:
		var p := area.get_center()
		if (p.y >= PREVIOUS_HEIGHT) != extension:
			continue
		var other := get_terrain_material(p.x,p.y)
		if other == material or other == MaterialType.STEIN:
			continue
		if material == MaterialType.KUPFER and other == MaterialType.EISEN:
			matches.append(area)
		elif material in [MaterialType.SILBER,MaterialType.SCHWEFEL] and other in [MaterialType.GOLD,MaterialType.SILBER]:
			matches.append(area)
	return matches[deposits.randi_range(0,matches.size()-1)] if not matches.is_empty() else Rect2i()


func place_deposit(material: int, shallow := false, extension := false):
	var stone := material == MaterialType.STEIN
	var rx := deposits.randi_range(25,48) if stone else deposits.randi_range(26,54)
	var ry := deposits.randi_range(12,24) if stone else roundi(deposits.randf_range(525,645)/rx)
	var slope := deposits.randf_range(-0.72,0.72)
	var phase := deposits.randf_range(0,TAU)
	var bend := deposits.randf_range(2,8)
	var fork := deposits.randf_range(0.12,0.46)
	var arms := deposits.randi_range(0,3) if not stone else 0
	var padding := Vector2i(rx+1,ry+ceili(absf(slope)*rx)+14)
	var partner := Rect2i()
	if material < MaterialType.LEHM and not stone and deposits.randf() < 0.4:
		partner = contact_partner(material,extension)
	for attempt in 300:
		var x := deposits.randi_range(60, WIDTH - 60)
		var joined := partner.has_area() and attempt < 8
		if joined:
			var offset := rx+partner.size.x/2-deposits.randi_range(11,15)
			x = partner.get_center().x+offset*(1 if attempt%2 else -1)
			if x < 60 or x >= WIDTH-60:
				continue
		var surface := surface_height(x)
		var low := surface + 145
		var high := PREVIOUS_HEIGHT - 110
		match material:
			MaterialType.STEIN:
				if shallow and attempt < 150:
					high = surface + 470
			MaterialType.KOHLE:
				high = surface + 465
			MaterialType.EISEN, MaterialType.KUPFER:
				low = surface + MID_START + 90
				high = surface + MID_END - 90
			MaterialType.GOLD, MaterialType.SILBER, MaterialType.SCHWEFEL:
				low = surface + DEEP_START + 90
		if material >= MaterialType.LEHM:
			var band: Vector2i = [Vector2i(90,400),Vector2i(350,1100),Vector2i(510,1120),Vector2i(1450,2450),Vector2i(820,1750),Vector2i(2750,3600),Vector2i(1850,2950)][material-MaterialType.LEHM]
			low = surface + band.x
			high = mini(surface + band.y, HEIGHT-110)
		if extension:
			low = PREVIOUS_HEIGHT + 60
			high = HEIGHT - 110
		var y := deposits.randi_range(low, high)
		if joined:
			y = partner.get_center().y+roundi(slope*(x-partner.get_center().x)*0.45)+deposits.randi_range(-5,5)
			if y < low or y > high:
				continue
		var bounds := Rect2i(Vector2i(x, y) - padding, padding * 2 + Vector2i.ONE)
		if ore_bounds.any(func(other: Rect2i): return bounds.intersects(other) and (not joined or other != partner)):
			continue
		# Check the whole vein against the hills on both sides, not only its centre.
		if not stone and not fits_stratum(material, bounds):
			continue
		ore_bounds.append(bounds)
		# Auch die dünnen Nebenarme spaltenweise verbinden.
		var last_tip := 0
		var last_branch := 0
		for dx in range(-rx, rx + 1):
			var u := float(dx) / rx
			var wave := bend*sin(u*4.2+phase)+2*sin(dx*0.31+phase)
			var mid := y+roundi(slope*dx+wave*absf(u))
			var thickness := ry*sqrt(1.0-u*u)*(1.0+0.18*sin(phase+dx*0.19)+0.09*sin(dx*0.47))
			var half := clampi(roundi(thickness),2,padding.y-absi(mid-y)-1)
			# Split one flank into a tapering branch without changing the ore budget.
			if (arms & (1 if dx < 0 else 2)) and absf(u) > fork and half >= 5:
				var side := 1 if sin(phase+signf(u)) > 0 else -1
				var separation := mini(padding.y-absi(mid-y)-half,roundi(10*smoothstep(fork,0.76,absf(u))*smoothstep(3,8,half)))
				var branch := maxi(2,roundi(half*0.43))
				var edge := mid+side*half
				var tip := edge+side*separation
				if last_branch > 0:
					# Beide Spalten müssen sich mindestens in einem Pixel berühren.
					var delta := (tip-last_tip)*side
					if delta >= branch:
						tip -= side*(delta-branch+1)
					elif delta <= -last_branch:
						tip += side*(-delta-last_branch+1)
				tip = clampi(tip,y-padding.y,y+padding.y)
				last_tip = tip
				last_branch = branch
				for k in branch:
					set_terrain_material(x+dx,tip-side*k,material)
				for k in range(branch,2*half+1):
					set_terrain_material(x+dx,edge-side*k,material)
				continue
			last_branch = 0
			generate_column(x + dx, mid - half, mid + half + 1, material)
		if joined:
			trim_contact(partner,signi(x-partner.get_center().x))
		return


# Eine kreuzende Ader kann die Spitze der älteren abschneiden.
# Nur die betroffene Flanke vom Kern aus prüfen.
func trim_contact(area: Rect2i, side: int):
	var core := area.get_center()
	var ore := get_terrain_material(core.x,core.y)
	var prev := Vector2i(core.y,core.y)
	for dx in range(1,area.size.x/2):
		var x := core.x+dx*side
		var first := area.end.y
		var last := -1
		for y in range(area.position.y,area.end.y):
			if get_terrain_material(x,y) == ore:
				first = mini(first,y)
				last = y
		if first > prev.y or last < prev.x:
			for y in range(first,last+1):
				if get_terrain_material(x,y) == ore:
					set_terrain_material(x,y,MaterialType.ERDE)
			prev = Vector2i(-1,-1)
		else:
			prev = Vector2i(first,last)


func fits_stratum(material: int, bounds: Rect2i) -> bool:
	for x in range(bounds.position.x, bounds.end.x):
		var surface := surface_height(x)
		var top := bounds.position.y - surface
		var bottom := bounds.end.y - surface
		if material >= MaterialType.LEHM:
			if top < 35:
				return false
		elif material == MaterialType.KOHLE:
			if top < 65 or bottom > MID_START:
				return false
		elif material in [MaterialType.EISEN, MaterialType.KUPFER]:
			if top < MID_START or bottom > MID_END:
				return false
		elif top < DEEP_START:
			return false
	return true

# Nur für die Erzeugung vor Spielbeginn. Bild und Änderungsmarkierung
# werden einmal pro Chunk statt für jeden einzelnen Pixel nachgeschlagen.
func generate_column(x: int, top: int, bottom: int, material: int):
	if x < 0 or x >= WIDTH or bottom <= top:
		return
	var y := maxi(0, top)
	bottom = mini(HEIGHT, bottom)
	if chunk_images.is_empty():
		for row in range(y, bottom):
			materials[row*WIDTH+x] = material
		return
	var local_x := x % CHUNK_SIZE
	# Bei Stein und Erzen hängt nur die Helligkeit vom Ort ab.
	var shades: PackedColorArray = mineral_shades.get(material, PackedColorArray())
	if shades.is_empty() and material not in [MaterialType.STEIN, MaterialType.GRAS, MaterialType.SAND, MaterialType.SCHNEE, MaterialType.ERDE]:
		var base := material_base_color(material, x, y)
		for i in 256:
			shades.append(shade_color(base, i))
		mineral_shades[material] = shades
	while y < bottom:
		var key := Vector2i(x / CHUNK_SIZE, y / CHUNK_SIZE)
		var image: Image = chunk_images[key]
		dirty_chunks[key] = true
		var end := mini(bottom, (key.y+1)*CHUNK_SIZE)
		# Die Deckschicht wechselt bei y=680 die Farbe. Im Westen gibt
		# es zusätzlich horizontale Streifen, deren Farbe pro Zeile variiert.
		if y < 680:
			end = mini(end, 680)
		var base_color := material_base_color(material,x,y)
		for row in range(y, end):
			materials[row*WIDTH+x] = material
			var brightness := hash(Vector3i(x,row,map_seed)) & 255
			if profile == Worlds.WEST and material == MaterialType.ERDE:
				base_color = material_base_color(material,x,row)
			var color := shade_color(base_color, brightness) if shades.is_empty() else shades[brightness]
			image.set_pixel(local_x, row % CHUNK_SIZE, color)
		y = end


# Überlappende Ellipsen räumen nur Erde aus. Fels und Erze unterbrechen
# den transparenten Streifen, bereits leere Abschnitte brauchen kein Update.
func carve_column(x: int, top: int, bottom: int, through_rock := false):
	if x < 0 or x >= WIDTH:
		return
	var y := maxi(0, top)
	bottom = mini(HEIGHT, bottom)
	if track_terrain_changes:
		for row in range(y, bottom):
			if through_rock or materials[row*WIDTH+x] == MaterialType.ERDE:
				set_terrain_material(x,row,MaterialType.LUFT)
		return
	while y < bottom:
		var key := Vector2i(x / CHUNK_SIZE, y / CHUNK_SIZE)
		var end := mini(bottom, (key.y+1)*CHUNK_SIZE)
		var start := -1
		for row in range(y, end):
			var index := row*WIDTH+x
			var material := materials[index]
			if through_rock or material == MaterialType.ERDE:
				materials[index] = MaterialType.LUFT
				if start < 0:
					start = row
			elif material != MaterialType.LUFT and start >= 0:
				clear_strip(key, x, start, row)
				start = -1
		if start >= 0:
			clear_strip(key, x, start, end)
		y = end


func clear_strip(key: Vector2i, x: int, start: int, end: int):
	if not chunk_images.is_empty():
		var image: Image = chunk_images[key]
		image.fill_rect(Rect2i(x % CHUNK_SIZE, start % CHUNK_SIZE, 1, end-start), Color.TRANSPARENT)
		dirty_chunks[key] = true


func get_material_color(material: int, x := 0, y := 0) -> Color:
	if material == MaterialType.LUFT:
		return Color.TRANSPARENT
	return shade_color(material_base_color(material,x,y), hash(Vector3i(x,y,map_seed)) & 255)

func shade_color(color: Color, brightness: int) -> Color:
	color = color * (0.85 + 0.3 * float(brightness) / 255.0)
	color.a = 1.0
	return color

func material_base_color(material: int, x: int, y: int) -> Color:
	var color: Color
	match material:
		MaterialType.LUFT:
			return Color.TRANSPARENT
		MaterialType.ERDE:
			color = soil_colors[x] if y < 680 else Color("#684336")
			if y >= 5248:
				color = Color("#46282b") if y%23 > 2 else Color("#673734")
			elif y >= 4480:
				color = Color("#303144")
			elif y >= 3840:
				color = Color("#493343") if (y + roundi(4*sin(x*TAU/64.0)))%32 < 27 else Color("#563949")
			elif y >= 3072:
				color = Color("#634044")
			elif y >= 2048:
				color = Color("#534754")
			if profile == Worlds.WEST and y < 720:
				color = Color("#a95135") if y%32 < 23 else Color("#d57744")
		MaterialType.EIS:
			color = Color("#84d8fa")
		MaterialType.SAND:
			color = Color("#f3cc78")
			if profile == Worlds.MIXED and x >= 2100 and x <= 3100:
				color = grass_colors[x].lerp(color, smoothstep(2120,2250,x)*(1-smoothstep(2970,3060,x)))
		MaterialType.SCHNEE:
			color = Color("#e0f4ff")
			if profile == Worlds.MIXED and y < 680:
				color = grass_colors[x].lerp(color, smoothstep(3000,3090,x)*(1-smoothstep(4200,4320,x)))
		MaterialType.GRAS:
			color = grass_colors[x]
		MaterialType.STEIN:
			color = Color("#777B80")
			if y >= 5248:
				color = Color("#493c44")
			elif y >= 4480:
				color = Color("#505568")
			elif y >= 2048:
				color = Color("#89757d")
		MaterialType.SILBER:
			color = Color("#d3eaff")
		MaterialType.KUPFER:
			color = Color("#ef8747")
		MaterialType.LEHM: color = Color("#b95f42")
		MaterialType.KALKSTEIN: color = Color("#e7d6a5")
		MaterialType.ZINNERZ: color = Color("#78a19f")
		MaterialType.QUARZ: color = Color("#d997ed")
		MaterialType.BAUXIT: color = Color("#a33c27")
		MaterialType.DIAMANT: color = Color("#36ebfa")
		MaterialType.LITHIUM: color = Color("#d0a6ff")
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
	if dirty_chunks.size() <= 8:
		if not dirty_chunks.is_empty():
			update_chunks()
		return
	# Prioritize the camera and spread distant texture uploads across frames.
	# Collision and digging always use the current materials immediately.
	var view := (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(CHUNK_SIZE)
	var background := 0
	for key in dirty_chunks.keys():
		if not view.has_point(Vector2(key) * CHUNK_SIZE):
			if background >= 8:
				continue
			background += 1
		chunk_textures[key].update(chunk_images[key])
		dirty_chunks.erase(key)

# Nur zum Werkzeug passende Pixel im Schrittbereich entfernen.
func cut_tunnel(area: Rect2i, allowed: Array) -> Dictionary:
	var removed := {}
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var id := get_terrain_material(x, y)
			if id not in allowed:
				continue
			set_terrain_material(x, y, MaterialType.LUFT)
			if y >= 800:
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
			if y >= 800:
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
	return restore_rows(data,recolor,0,HEIGHT)

func restore_rows(data: PackedByteArray, recolor: bool, start: int, end: int) -> int:
	var changed: int = 0
	for y in range(start,end):
		var row_start: int = y * WIDTH
		for x in range(WIDTH):
			var index: int = row_start + x
			if materials[index] != data[index] or (recolor and y < 768 and data[index] != MaterialType.LUFT):
				set_terrain_material(x, y, data[index])
				changed += 1
	update_chunks()
	return changed



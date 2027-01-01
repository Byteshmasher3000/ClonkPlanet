extends RefCounted

# Die Weltgrenzen sind unabhängig vom Schlüssel einer Seite.
const WIDTH := 24000
const HEIGHT := 12288
const SIDE := 128
const CELLS := SIDE*SIDE
const CACHE := 768
const CODEC := FileAccess.COMPRESSION_ZSTD
const VERSION := 1
var seed_id := 0
var overview := {}
var pages := {}
var keep := Rect2i()
var remote := {}
var stored := {}
var dirty := {}
var last_key := Vector2i(-1,-1)
var last_page := PackedByteArray()

func reset(value: int, blocks := {}):
	seed_id = value
	overview.clear()
	pages.clear()
	keep = Rect2i()
	remote.clear()
	dirty.clear()
	stored = blocks.duplicate()
	last_key = Vector2i(-1,-1)
	last_page = PackedByteArray()

# Natürliches Gestein außerhalb des bisherigen Kerngebiets. Die Berechnung
# hängt nur von Seed und Koordinaten ab, nie von der Reihenfolge der Besuche.
func natural(key: Vector2i) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(CELLS)
	if key.y < 6:
		return data
	data.fill(1)
	if key.x < 47 and key.y < 48:
		return data
	var code := hash(Vector3i(key.x,key.y,seed_id))
	if code%3 != 1:
		var ore := ore_type(key.y,code)
		for x in SIDE:
			var span := vein(code,x)
			for y in range(span.x,span.y):
				data[y*SIDE+x] = ore
	var band := key.y/4
	var oy := key.y*SIDE
	for x in SIDE:
		var tunnel := gallery(key.x*SIDE+x,band)
		for y in range(maxi(0,tunnel.x-oy),mini(SIDE,tunnel.y-oy)):
			data[y*SIDE+x] = 0
	# Schräg verlaufende Schächte verbinden benachbarte Höhlenzüge.
	for y in SIDE:
		var shaft := fissure(oy+y,key.x/16)
		var center := shaft-key.x*SIDE
		for x in range(maxi(0,center-10),mini(SIDE,center+10)):
			data[y*SIDE+x] = 0
	return data


func ore_type(row: int, code: int) -> int:
	var ores := [3,6,14,15,16]
	if row >= 26:
		ores = [3,4,11,13,17,19,20]
	elif row >= 15:
		ores = [3,4,11,13,17,18,20]
	elif row >= 9:
		ores = [3,7,12,16,18]
	return ores[(code>>5)%ores.size()]

static func vein_radius(dx: int) -> int:
	return 3+roundi(10.0*(1.0-dx*dx/961.0))

func vein(code: int,x: int) -> Vector2i:
	var dx := x-36-(code>>8)%56
	if absi(dx)>31:
		return Vector2i.ZERO
	var radius := vein_radius(dx)
	var mid := 34+(code>>16)%60+roundi(dx*sin(code)*0.45)
	return Vector2i(mid-radius,mid+radius)

func gallery(x: int,band: int) -> Vector2i:
	var code := hash(Vector2i(seed_id,band))
	var phase := code%331
	var axis := 256+roundi(103*sin(x*(0.002+0.00006*(code%61))+phase)+47*sin(x*0.009+phase*1.3)+13*sin(x*0.038))
	var radius := 22+roundi(53*pow(maxf(0.0,sin(x*0.007+phase*1.7)),3)+12*sin(x*0.031+phase))
	var mid := band*512+axis
	return Vector2i(mid-radius,mid+radius)

func fissure(y: int,sector: int) -> int:
	var phase := seed_id%71+sector*47
	return sector*2048+1024+roundi(258*sin(y*0.003+phase)+46*sin(y*0.014+phase))

func page(key: Vector2i) -> PackedByteArray:
	if key == last_key:
		return last_page
	if not pages.has(key):
		if pages.size() >= CACHE:
			trim()
		pages[key] = stored[key].decompress(CELLS,CODEC) if stored.has(key) else natural(key)
	if keep.has_area() and not keep.has_point(key):
		remote[key] = true
	last_page = pages[key]
	last_key = key
	return last_page

func flush(key: Vector2i):
	if dirty.erase(key):
		stored[key] = pages[key].compress(CODEC)

# The renderer loads one chunk beyond the camera. Retain one more ring
# for reversals, plus a bounded working set for remote production and LAN.
func stream(window: Rect2i):
	if keep != window:
		keep = window
		remote.clear()
		for key in pages:
			if not keep.has_point(key):
				remote[key] = true
	if remote.size() <= 32:
		return
	var budget := 12
	for key in remote.keys():
		flush(key)
		pages.erase(key)
		remote.erase(key)
		if key == last_key:
			last_key = Vector2i(-1,-1)
			last_page = PackedByteArray()
		budget -= 1
		if budget == 0:
			break

func trim():
	# Ein Block wird bei der Verdrängung nur nach Änderungen komprimiert.
	var keys := pages.keys()
	for i in range(keys.size()/2):
		if keep.has_point(keys[i]):
			continue
		remote.erase(keys[i])
		flush(keys[i])
		pages.erase(keys[i])
	last_key = Vector2i(-1,-1)

func edit(key: Vector2i) -> PackedByteArray:
	var data := page(key)
	dirty[key] = true
	overview.erase(key)
	return data

func read(x: int,y: int) -> int:
	return page(Vector2i(x>>7,y>>7))[(y&127)*SIDE+(x&127)]

func put(x: int,y: int,value: int):
	var data := edit(Vector2i(x>>7,y>>7))
	data[(y&127)*SIDE+(x&127)] = value

func column(x: int,top: int,bottom: int,value: int,soil_only := false):
	while top < bottom:
		var key := Vector2i(x>>7,top>>7)
		var data := edit(key)
		var end := mini(bottom,(key.y+1)*SIDE)
		var offset := (top&127)*SIDE+(x&127)
		for y in range(top,end):
			if not soil_only or data[offset] == 1:
				data[offset] = value
			offset += SIDE
		top = end

func snapshot() -> Dictionary:
	for key in dirty.keys():
		flush(key)
	return {version=VERSION,blocks=stored.duplicate()}

static func valid(data, kinds: int) -> bool:
	if not data is Dictionary or data.get("version") != VERSION or not data.get("blocks") is Dictionary:
		return false
	for key in data.blocks:
		if not key is Vector2i or key.x < 0 or key.y < 0 or key.x*SIDE >= WIDTH or key.y*SIDE >= HEIGHT:
			return false
		var packed = data.blocks[key]
		if not packed is PackedByteArray or packed.is_empty() or packed.size() > CELLS+256:
			return false
		var raw: PackedByteArray = packed.decompress(CELLS,CODEC)
		if raw.size() != CELLS:
			return false
		var known := 0
		for i in kinds:
			known += raw.count(i)
			if known == CELLS:
				break
		if known != CELLS:
			return false
	return true

func keys_written() -> Array:
	var keys := stored.duplicate()
	keys.merge(dirty)
	return keys.keys()

# Nur für ältere binäre Layer-Dateien und die Migration kleinerer Karten.
func overlay(bytes: PackedByteArray, size: Vector2i):
	for y in size.y:
		for x in range(0,size.x,SIDE):
			var dst := edit(Vector2i(x>>7,y>>7))
			var start := (y&127)*SIDE
			var source := y*size.x+x
			for i in mini(SIDE,size.x-x):
				dst[start+i] = bytes[source+i]

func flatten(size := Vector2i(WIDTH,HEIGHT)) -> PackedByteArray:
	var result := PackedByteArray()
	for y in size.y:
		for x in range(0,size.x,SIDE):
			var start := (y&127)*SIDE
			result.append_array(page(Vector2i(x>>7,y>>7)).slice(start,start+mini(SIDE,size.x-x)))
	return result

func surface(x: int) -> int:
	for cy in range(HEIGHT/SIDE):
		var data := page(Vector2i(x>>7,cy))
		for y in SIDE:
			if data[y*SIDE+(x&127)] != 0:
				return cy*SIDE+y
	return -1

func sample(x: int,y: int) -> int:
	var key := Vector2i(x>>7,y>>7)
	var index := (y&127)*SIDE+(x&127)
	if not overview.has(key):
		overview[key] = {}
	var cells: Dictionary = overview[key]
	if cells.has(index):
		return cells[index]
	var value: int
	if stored.has(key) or dirty.has(key):
		value = read(x,y)
	elif y < 768:
		value = 0
	elif key.x < 47 and key.y < 48:
		value = 1
	else:
		var tunnel := gallery(x,y/512)
		var dx := x-fissure(y,x/2048)
		value = 0 if (y >= tunnel.x and y < tunnel.y) or (dx >= -10 and dx < 10) else 1
		if value == 1:
			var code := hash(Vector3i(key.x,key.y,seed_id))
			if code%3 != 1:
				var span := vein(code,x&127)
				if (y&127) >= span.x and (y&127) < span.y:
					value = ore_type(key.y,code)
	cells[index] = value
	return value

func count(kind: int) -> int:
	var total := 0
	for key in keys_written():
		total += page(key).count(kind)
	return total


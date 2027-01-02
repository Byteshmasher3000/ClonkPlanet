extends RefCounted

# Die Weltgrenzen sind unabhängig vom Schlüssel einer Seite.
const WIDTH := 24000
const HEIGHT := 12288
const SIDE := 128
const CELLS := SIDE*SIDE
const CACHE := 768
const CODEC := FileAccess.COMPRESSION_ZSTD
const VERSION := 1
# Plans contain ordered vertical runs. The low 21 bits encode local x,
# first y and inclusive last y (7 bits each), then material and soil mask.
const SOIL_ONLY := 1<<26
const PLAN_LIMIT := 32768
var planning := false
var plans := {}
var links := {}
var reactive := {}
var seed_id := 0
var pages := {}
var keep := Rect2i()
var remote := {}
var stored := {}
var dirty := {}
var last_key := Vector2i(-1,-1)
var last_page := PackedByteArray()

func reset(value: int, blocks := {}):
	seed_id = value
	pages.clear()
	keep = Rect2i()
	remote.clear()
	dirty.clear()
	planning = false
	plans.clear()
	links.clear()
	reactive.clear()
	stored.clear()
	for key in blocks:
		if blocks[key] is PackedInt32Array:
			plans[key] = blocks[key]
			for run in plans[key]:
				if run >= 0 and ((run>>21)&31) in [8,10]:
					reactive[key] = true
					break
		else:
			stored[key] = blocks[key]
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

# Lazily index just the columns requested by placement checks. No full
# pixel buffer is needed to test a lake floor, a mining site or a map pin.
func index_for(key: Vector2i) -> PackedInt32Array:
	if not links.has(key):
		var head := PackedInt32Array()
		if not planning and links.size() >= 256:
			links.clear()
		head.resize(SIDE+1)
		head.fill(-1)
		links[key] = head
	var index: PackedInt32Array = links[key]
	var runs: PackedInt32Array = plans[key]
	for i in range(index.size()-SIDE-1,runs.size()):
		var x := SIDE if runs[i]<0 else runs[i]&127
		index.append(index[x])
		index[x] = i
	return index

func plan_run(key: Vector2i, x: int, top: int, end: int, kind: int, soil: bool):
	if not plans.has(key):
		plans[key] = PackedInt32Array()
	var runs: PackedInt32Array = plans[key]
	var flags := (kind<<21) | (SOIL_ONLY if soil else 0)
	if not runs.is_empty() and (runs[-1]&127) == x and (runs[-1]>>21) == (flags>>21) and ((runs[-1]>>14)&127)+1 == top:
		runs[-1] += (end-top)<<14
	else:
		runs.append(flags | x | (top<<7) | ((end-1)<<14))
	if kind == 8 or kind == 10:
		reactive[key] = true
	if pages.erase(key) and last_key == key:
		last_key = Vector2i(-1,-1)

# Negative commands describe an entire hollow. Slot SIDE indexes these
# separately so point queries can merge them in original write order.
func plan_hollow(center: Vector2i, rx: int, ry: int):
	for cy in range((center.y-ry)>>7, ((center.y+ry)>>7)+1):
		for cx in range((center.x-rx)>>7, ((center.x+rx)>>7)+1):
			var key := Vector2i(cx,cy)
			if cx < 0 or cy < 0 or cx*SIDE >= WIDTH or cy*SIDE >= HEIGHT:
				continue
			var p := center-key*SIDE
			if not plans.has(key):
				plans[key] = PackedInt32Array()
			plans[key].append(-1-(p.x+96+320*(p.y+96+320*(rx+96*ry))))

static func hollow_height(code: int, x: int) -> int:
	var dx := x-(code%320-96)
	var rx := code/102400%96
	if absi(dx)>rx:
		return -1
	return roundi((code/9830400)*sqrt(1.0-pow(float(dx)/rx,2)))

func planned_cell(key: Vector2i,x: int,y: int) -> int:
	var runs: PackedInt32Array = plans[key]
	var index := index_for(key)
	var i := index[x&127]
	var row := y&127
	var soil := 1
	var shape := index[SIDE]
	while i >= 0 or shape >= 0:
		if shape > i:
			var code := -1-runs[shape]
			if absi(row-(code/320%320-96)) <= hollow_height(code,x&127):
				soil = 0
			shape = index[SIDE+1+shape]
			continue
		var run := runs[i]
		if row >= ((run>>7)&127) and row <= ((run>>14)&127):
			var kind := (run>>21)&31
			if not (run&SOIL_ONLY):
				return soil if kind == 1 else kind
			if kind != 1:
				soil = kind
		i = index[SIDE+1+i]
	var base := natural_cell(key,x,y)
	return soil if base == 1 else base

func build_page(key: Vector2i) -> PackedByteArray:
	var data := natural(key)
	if plans.has(key):
		for run: int in plans[key]:
			if run < 0:
				var code := -1-run
				var cy := code/320%320-96
				var cx := code%320-96
				var rx := code/102400%96
				for x in range(maxi(0,cx-rx),mini(mini(SIDE,WIDTH-key.x*SIDE),cx+rx+1)):
					var h := hollow_height(code,x)
					for y in range(maxi(0,cy-h),mini(SIDE,cy+h+1)):
						if data[y*SIDE+x] == 1:
							data[y*SIDE+x] = 0
				continue
			var kind := (run>>21)&31
			var offset := run&16383
			var stop := ((run>>14)&127)*SIDE+SIDE
			while offset < stop:
				if not (run&SOIL_ONLY) or data[offset] == 1:
					data[offset] = kind
				offset += SIDE
		links.erase(key)
	return data

func finish_planning():
	planning = false
	links.clear()

# Private builders share no writable state with the live terrain. Join before
# publishing pages, so edits, save/load and eviction remain main-thread only.
func build_batch(keys: Array[Vector2i]):
	for key in keys:
		pages[key] = build_page(key)

func prepare_window(window: Rect2i) -> int:
	if planning or window.get_area() > CACHE or OS.get_processor_count() < 3:
		return 0
	var pending: Array[Vector2i] = []
	for y in range(window.position.y,window.end.y):
		for x in range(window.position.x,window.end.x):
			var key := Vector2i(x,y)
			if pages.has(key) or stored.has(key):
				continue
			if plans.has(key) or (y >= 6 and (x >= 47 or y >= 48)):
				pending.append(key)
	if pending.size() < 4:
		return 0
	var count := mini(4,mini(OS.get_processor_count()-1,pending.size()/2))
	var builders := []
	var tasks := []
	for i in count:
		var builder = get_script().new()
		builder.seed_id = seed_id
		var keys: Array[Vector2i] = []
		for j in range(i,pending.size(),count):
			var key := pending[j]
			keys.append(key)
			if plans.has(key):
				builder.plans[key] = plans[key]
		builders.append(builder)
		tasks.append(WorkerThreadPool.add_task(builder.build_batch.bind(keys),true,"Terrain blocks"))
	for task in tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	for j in pending.size():
		var key := pending[j]
		if pages.size() >= CACHE:
			trim()
		pages[key] = builders[j%count].pages[key]
		links.erase(key)
	return pending.size()

func page(key: Vector2i) -> PackedByteArray:
	if key == last_key:
		return last_page
	if not pages.has(key):
		if pages.size() >= CACHE:
			trim()
		pages[key] = stored[key].decompress(CELLS,CODEC) if stored.has(key) else build_page(key)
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
	# Search the whole insertion order: the oldest half may all be visible.
	var keys := pages.keys()
	var budget := CACHE/2
	for key in keys:
		if keep.has_point(key):
			continue
		remote.erase(key)
		flush(key)
		pages.erase(key)
		budget -= 1
		if budget == 0:
			break
	# Even an oversized viewport must respect the hard limit.
	if pages.size() >= CACHE:
		flush(keys[0])
		pages.erase(keys[0])
	last_key = Vector2i(-1,-1)
	last_page = PackedByteArray()

func edit(key: Vector2i) -> PackedByteArray:
	var data := page(key)
	plans.erase(key)
	links.erase(key)
	dirty[key] = true
	return data

func read(x: int,y: int) -> int:
	var key := Vector2i(x>>7,y>>7)
	if key == last_key:
		return last_page[(y&127)*SIDE+(x&127)]
	if not pages.has(key) and plans.has(key):
		return planned_cell(key,x,y)
	if not pages.has(key) and not stored.has(key):
		return natural_cell(key,x,y)
	return page(key)[(y&127)*SIDE+(x&127)]

func put(x: int,y: int,value: int):
	if planning:
		column(x,y,y+1,value)
		return
	var data := edit(Vector2i(x>>7,y>>7))
	data[(y&127)*SIDE+(x&127)] = value

func column(x: int,top: int,bottom: int,value: int,soil_only := false):
	while top < bottom:
		var key := Vector2i(x>>7,top>>7)
		var end := mini(bottom,(key.y+1)*SIDE)
		if planning and not dirty.has(key) and not stored.has(key):
			plan_run(key,x&127,top&127,end-key.y*SIDE,value,soil_only)
			top = end
			continue
		var data := edit(key)
		var offset := (top&127)*SIDE+(x&127)
		for y in range(top,end):
			if not soil_only or data[offset] == 1:
				data[offset] = value
			offset += SIDE
		top = end

func snapshot() -> Dictionary:
	for key in dirty.keys():
		flush(key)
	var blocks := stored.duplicate()
	blocks.merge(plans)
	return {version=VERSION,blocks=blocks}

static func valid(data, kinds: int) -> bool:
	if not data is Dictionary or data.get("version") != VERSION or not data.get("blocks") is Dictionary:
		return false
	for key in data.blocks:
		if not key is Vector2i or key.x < 0 or key.y < 0 or key.x*SIDE >= WIDTH or key.y*SIDE >= HEIGHT:
			return false
		var packed = data.blocks[key]
		if packed is PackedInt32Array:
			if packed.is_empty() or packed.size() > PLAN_LIMIT:
				return false
			for run in packed:
				if run < 0:
					var code: int = -1-run
					if code/102400%96 == 0 or code/9830400 < 1 or code/9830400 >= 96:
						return false
					continue
				if run >= SOIL_ONLY*2 or ((run>>21)&31) >= kinds or ((run>>7)&127) > ((run>>14)&127) or key.x*SIDE+(run&127) >= WIDTH:
					return false
			continue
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

func keys_written(include_plans := true) -> Array:
	var keys := stored.duplicate()
	keys.merge(dirty)
	if include_plans:
		keys.merge(plans)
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
		var key := Vector2i(x>>7,cy)
		if not pages.has(key) and not stored.has(key):
			if not plans.has(key) and cy < 6:
				continue
			if plans.has(key) and cy < 6:
				var index := index_for(key)
				var i := index[x&127]
				var best := SIDE
				while i >= 0:
					var run: int = plans[key][i]
					var top := (run>>7)&127
					var end := ((run>>14)&127)+1
					if top < best and planned_cell(key,x,cy*SIDE+top) != 0:
						best = top
					if end < best and planned_cell(key,x,cy*SIDE+end) != 0:
						best = end
					i = index[SIDE+1+i]
				if best < SIDE:
					return cy*SIDE+best
				continue
		var data := page(key)
		for y in SIDE:
			if data[y*SIDE+(x&127)] != 0:
				return cy*SIDE+y
	return -1

func sample(x: int,y: int) -> int:
	# The minimap already retains its painted image and updates only dirty cells.
	return read(x,y)

func natural_cell(key: Vector2i,x: int,y: int) -> int:
	var value: int
	if y < 768:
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
	return value

func count(kind: int) -> int:
	var total := 0
	for key in keys_written():
		total += page(key).count(kind)
	return total


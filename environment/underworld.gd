extends RefCounted

enum { GEM, SPORE, MAGMA, ICE, JUNGLE, BONE, MINE, RUIN, SEA, GAS, POWER, PIT }
const NAMES := ["Kristallhöhle","Pilzwald","Magmakammer","Eishöhle","Unterirdischer Dschungel","Fossilienfeld","Verlassene Mine","Versunkene Ruinen","Unterirdischer Ozean","Gifthöhle","Energiekammer","Abgrund"]
const LEVELS := [1110,1840,2680,3570,4810,5610]
const PAIRS := [[MINE,BONE],[SPORE,JUNGLE],[GEM,ICE],[RUIN,GAS],[SEA,POWER],[MAGMA,PIT]]
var legacy_bottom := 0
var regional := true
var rooms := []
var grid := {}
var centers := preload("res://environment/spatial_index.gd").new()
var by_center := {}

func nearby(area: Rect2) -> Array:
	var result := []
	for p in centers.query(area):
		result.append(by_center[p])
	return result

func layout(t):
	rooms.clear()
	grid.clear()
	centers.cells.clear()
	by_center.clear()
	add_region(t,Vector2i.ZERO,81)
	if not regional:
		legacy_halls(t)
		return
	for left in range(0,t.WIDTH,6000):
		for top in range(0,t.HEIGHT,6144):
			var offset := Vector2i(left,top)
			if offset != Vector2i.ZERO:
				add_region(t,offset,hash(offset))

func add_region(t,offset: Vector2i,stream: int):
	var rng := Worlds.generator(t.map_seed,t.profile,stream)
	for row in LEVELS.size():
		var flip := rng.randi_range(0,1)
		for col in 6:
			var kind: int = PAIRS[row][(col+flip)%2]
			var p := offset+Vector2i(500+1000*col+rng.randi_range(-81,81),LEVELS[row]+rng.randi_range(-50,50))
			var w := rng.randi_range(156,264)
			var h := rng.randi_range(68,115)
			if kind in [PIT,SEA]:
				w = 372
				h = 204
			if kind == BONE:
				p.y += 230
			if p.y-h-10 < legacy_bottom:
				continue
			var room := {p=p,w=w,h=h,k=kind}
			rooms.append(room)
			centers.add(p)
			by_center[p] = room
			for y in range((p.y-h-65)/256,(p.y+h+65)/256+1):
				grid[Vector2i(p.x/1000,y)] = room

func legacy_halls(t):
	# Trockene Hallen in den äußeren Regionen. Jede Region erhält einen
	# eigenen Zufallsstrom, damit spätere Erweiterungen keine Halle verschieben.
	for col in range(t.WIDTH/1000):
		for level in [1792,3840,6912,8960,11008]:
			if col < 6 and level < 6144:
				continue
			var local := Worlds.generator(t.map_seed,t.profile,hash(Vector2i(col,level)))
			if local.randi()%3 != 0:
				continue
			var kind: int = [GEM,SPORE,MINE,BONE,POWER,GAS][local.randi()%6]
			var p := Vector2i(col*1000+local.randi_range(340,660),level+local.randi_range(-65,65))
			var room := {p=p,w=local.randi_range(164,290),h=local.randi_range(90,145),k=kind}
			rooms.append(room)
			centers.add(p)
			by_center[p] = room
			for y in range((p.y-room.h-65)/256,(p.y+room.h+65)/256+1):
				grid[Vector2i(col,y)] = room

func at(x: int,y: int) -> int:
	var r = grid.get(Vector2i(x/1000,y/256))
	if r == null or absi(x-r.p.x)>r.w:
		return -1
	var bottom: int = r.h if r.k == PIT else (90 if r.k == SEA else 25)
	return r.k if y >= r.p.y-r.h-10 and y <= r.p.y+bottom else -1

func intersects(area: Rect2i) -> bool:
	for r in nearby(Rect2(area).grow(440)):
		var bounds := Rect2i(r.p.x-r.w,r.p.y-r.h-10,r.w*2+1,r.h+110)
		if bounds.intersects(area):
			return true
	return false

func outer_veins(t):
	var m = t.MaterialType
	var ores := [m.KOHLE,m.STEIN,m.LEHM,m.KALKSTEIN]
	var rng := Worlds.generator(t.map_seed,t.profile,83)
	for start in range(6020,t.WIDTH-180,150):
		var x := start+rng.randi_range(0,35)
		var length := rng.randi_range(74,138)
		var depth := rng.randi_range(106,164)
		var ore: int = ores[rng.randi_range(0,ores.size()-1)]
		for dx in length:
			var mid: int = t.surface_height(x+dx)+depth+roundi(7*sin(dx*0.075))
			var radius := 2+roundi(11*sin(PI*dx/length))
			t.materials.column(x+dx,mid-radius,mid+radius,ore,true)

func veins(t):
	outer_veins(t)
	var m = t.MaterialType
	var rng := Worlds.generator(t.map_seed,t.profile,82)
	var bands := [[m.LEHM,m.SAND],[m.KALKSTEIN,m.KOHLE],[m.EISEN,m.KUPFER],[m.STEIN,m.SILBER],[m.GOLD,m.BAUXIT],[m.STEIN,m.DIAMANT],[m.STEIN,m.SCHWEFEL]]
	for i in bands.size():
		for j in 17:
			var x := rng.randi_range(30,5620)
			var y := (790 if i == 0 else int(LEVELS[i-1])) + rng.randi_range(-80,105)
			var big := j == 0 and i != 5
			var slope := rng.randf_range(-0.19,0.19)
			var drift := 0.0
			for dx in (350 if big else rng.randi_range(72,174)):
				drift += slope + rng.randf_range(-0.85,0.85)
				var mid := y+roundi(drift+6*sin(dx*0.058))
				var radius := (14 if big else 4)+roundi(2*sin(dx*0.11))
				t.generate_column(x+dx,mid-radius,mid+radius,bands[i][j%2])
	# Schräg verlaufende Bruchzonen mit versetzten Steinbändern.
	for j in 5:
		var x := rng.randi_range(200,5100)
		var y := rng.randi_range(1500,5100)
		for dx in 510:
			var a := y+dx+roundi(12*sin(dx*0.04))
			t.generate_column(x+dx,a-15,a+22,m.STEIN)
			t.carve_column(x+dx,a-5,a+9,true)

func carve(t):
	var m = t.MaterialType
	for level in [4790,5620]:
		for x in range(130,5870):
			var mid: int = level+roundi(34*sin(x*0.012)+11*sin(x*0.038))
			t.carve_column(x,mid-22,mid+14,true)
	for r in rooms:
		var p: Vector2i = r.p
		for dx in range(-r.w,r.w+1):
			var x := p.x+dx
			var arch := sqrt(maxf(0,1.0-pow(float(dx)/r.w,2)))
			var roof := p.y-roundi(arch*(r.h+6*sin(x*0.12)+4*sin(x*0.37)))
			var floor_y := p.y
			# Ein geschlossenes Bett verhindert, dass sich ältere Stollen und Seen überlagern.
			if r.k in [SEA,MAGMA,ICE,JUNGLE,RUIN]:
				t.generate_column(x,p.y-2,p.y+100,m.ERDE)
			elif r.k != PIT:
				t.generate_column(x,p.y,p.y+5,m.STEIN if r.k in [GEM,POWER] else m.ERDE)
			match r.k:
				SEA:
					# Flaches Schelf mit tiefem Tauchgraben in der Mitte.
					floor_y += roundi(30*arch+56*(1.0-smoothstep(12,104,absi(dx))))
				PIT: floor_y += roundi(arch*(192+10*sin(x*0.08)))
				MAGMA: floor_y += 3 if abs(dx)<24 else 0
				ICE,JUNGLE,RUIN: floor_y += 18 if abs(dx)<94 else 0
			t.carve_column(x,roof,floor_y,true)
			if r.k in [SEA,MAGMA,ICE,JUNGLE,RUIN]:
				t.generate_column(x,floor_y,floor_y+6,m.STEIN)
			if r.k == ICE and abs(dx)<94:
				t.generate_column(x,p.y,p.y+5,m.EIS)
			if r.k in [GEM,GAS,POWER] and abs(dx+65)<22:
				var ore: int = {GEM:m.DIAMANT,GAS:m.SCHWEFEL,POWER:m.LITHIUM}[r.k]
				t.generate_column(x,p.y,p.y+9,ore)
			if r.k == PIT:
				var bridge := p.y+roundi(15*sin(dx*0.012))
				t.generate_column(x,bridge,bridge+8,m.STEIN)
			if r.k in [PIT,GEM,SPORE] and abs(dx-112)<8:
				t.generate_column(x,roof,floor_y,m.STEIN)
			if r.k == MINE and abs(dx-95)<23:
				t.generate_column(x,p.y-32+abs(dx-95),p.y,m.LEHM)
		if r.k == BONE:
			t.generate_column(p.x,p.y,p.y+12,m.KALKSTEIN)
		if r.k == RUIN:
			for x in range(p.x+78,p.x+85):
				t.generate_column(x,p.y-48,p.y+18,m.LEHM)
		if r.k == SEA:
			for x in [p.x-r.w,p.x+r.w]:
				t.generate_column(x,p.y-5,p.y+15,m.STEIN)

func fill(world):
	var water = world.get_node("Water")
	var nature = world.get_node("Nature")
	var t = world.get_node("Terrain")
	for r in rooms:
		if r.k not in [SEA,MAGMA,JUNGLE,RUIN,ICE]:
			continue
		var span: int = r.w-1 if r.k == SEA else (23 if r.k == MAGMA else 93)
		for x in range(r.p.x-span,r.p.x+span+1):
			for y in range(r.p.y+(5 if r.k == ICE else 0),r.p.y+88):
				if t.is_solid(x,y):
					break
				if r.k == MAGMA:
					nature.fluids[Vector2i(x,y)] = nature.LAVA
				else:
					water.add_water(x,y,false)

extends Node2D

const LAVA := 1
const OIL := 2
const DAY := 480.0
const WEATHER = ["Klar", "Regen", "Gewitter"]
var hour := 8.0
var weather := 0
var remaining := 45.0
var flash := 0.0
var next_bolt := 4.0
var clock := 0.0
var tick := 0.0
var step := 0
var fluids := {}
var flowers: Array[Vector2i] = []
var animals: Array[Vector2] = []
var surface := PackedInt32Array()
var daylight := 1.0
var tint := CanvasModulate.new()
var sky := preload("res://environment/sky.gd").new()
@onready var caption = $"../HUD".climate
@onready var terrain = $"../Terrain"
@onready var water = $"../Water"
@onready var player = $"../Player"

func _ready():
	z_index = -1
	add_child(tint)
	add_child(sky)
	sky.z_as_relative = false
	sky.z_index = -10
	terrain.solidity_changed.connect(on_terrain)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_constant_override("outline_size", 4)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	update_light()

func populate():
	if surface.is_empty():
		surface.resize(terrain.WIDTH)
		var data: PackedByteArray = terrain.materials
		for x in terrain.WIDTH:
			var y := 0
			while y < terrain.HEIGHT and not data[y*terrain.WIDTH+x]:
				y += 1
			surface[x] = y
	flowers.clear()
	animals.clear()
	for x in range(24,terrain.WIDTH-20,13):
		var y := surface[x]
		if terrain.get_terrain_material(x,y) != terrain.MaterialType.GRAS:
			continue
		if x % 5 == 0 or terrain.biome(x) == 1 or x < 200:
			flowers.append(Vector2i(x,y))
	for x in range(84,terrain.WIDTH-100,167):
		animals.append(Vector2(x,surface[x]-40))
	queue_redraw()

func on_terrain(p: Vector2i, solid: bool):
	if solid:
		fluids.erase(p)
	if surface.is_empty():
		return
	if solid and p.y < surface[p.x]:
		surface[p.x] = p.y
	elif not solid and p.y == surface[p.x]:
		var y := p.y + 1
		while y < terrain.HEIGHT and not terrain.is_solid(p.x,y):
			y += 1
		surface[p.x] = y

func _process(delta):
	clock += delta
	hour = fposmod(hour + 24.0 * delta / DAY,24.0)
	remaining -= delta
	if remaining <= 0:
		weather = (weather + 1) % 3
		remaining = randf_range(24,42) if weather else randf_range(55,105)
	flash = maxf(0, flash-delta)
	if weather == 2:
		next_bolt -= delta
		if next_bolt <= 0:
			flash = 0.19
			next_bolt = randf_range(4,10)
	update_light()
	sky.queue_redraw()
	queue_redraw()

func update_light():
	daylight = smoothstep(-0.2,0.28,sin((hour-6)*TAU/24))
	var light := Color("#6979ac").lerp(Color.WHITE,daylight)
	if weather:
		light = light.lerp(Color("#737f99"),0.22 * weather)
	tint.color = light.lerp(Color.WHITE,flash*4)

	var x := clampi(int(player.position.x),0,terrain.WIDTH-1)
	caption.text = "%02d:%02d   ·   %s   ·   %s" % [int(hour),int(hour*60)%60,terrain.BIOMES[terrain.biome(x)],WEATHER[weather]]

func _physics_process(delta):
	tick += delta
	if tick < 0.12 or surface.is_empty():
		return
	tick = 0
	step += 1
	simulate()
	if weather and step % 3 == 0 and water.water_pixels.size() < 26000:
		var x := clampi(int(player.position.x)+randi_range(-240,240),1,terrain.WIDTH-2)
		water.add_water(x,surface[x]-2)
	check_lava(player)
	check_lava(get_node_or_null("../Partner"))

func check_lava(actor):
	if actor and not is_instance_valid(actor.inside):
		var foot := Vector2i(actor.position)
		for y in range(-23,1):
			for x in range(-5,6):
				if fluids.get(foot + Vector2i(x,y)) == LAVA:
					actor.take_damage(30)
					return

func simulate():
	var direction := 1 if step % 2 else -1
	for p in fluids.keys():
		var kind: int = fluids.get(p,0)
		if not kind:
			continue
		if kind == LAVA:
			for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				var q: Vector2i = p+d
				if water.water_pixels.has(q):
					water.remove_water(q.x,q.y)
					terrain.set_terrain_material(p.x,p.y,terrain.MaterialType.STEIN)
					break
			if not fluids.has(p) or step % 3:
				continue
		elif water.water_pixels.has(p+Vector2i.UP):
			var above: Vector2i = p+Vector2i.UP
			water.remove_water(above.x,above.y)
			fluids.erase(p)
			fluids[above] = kind
			water.add_water(p.x,p.y)
			continue
		for d in [Vector2i.DOWN,Vector2i(direction,1),Vector2i(-direction,1),Vector2i(direction,0),Vector2i(-direction,0)]:
			var q: Vector2i = p+d
			if not water.can_flow_to(q):
				continue
			if d.y == 0 and not fluids.has(p+Vector2i.UP) and not water.can_flow_to(q+Vector2i.DOWN):
				continue
			fluids.erase(p)
			fluids[q] = kind
			water.activate_incoming(p)
			break

func _draw():
	if surface.is_empty():
		return
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	view = view.grow(40)
	for p in fluids:
		if view.has_point(p):
			var hot: bool = fluids[p] == LAVA
			var edge := not fluids.has(p+Vector2i.UP)
			var color := Color("#ffc44d") if edge else Color("#ff5020")
			if not hot:
				color = Color("#9485bf") if edge else Color("#302741")
			draw_rect(Rect2(p,Vector2.ONE),color)
	for p in flowers:
		if not view.has_point(p) or surface[p.x] != p.y or water.has_water(p.x,p.y-1):
			continue
		var cactus: bool = terrain.biome(p.x) == 2
		var base := Vector2(p)
		var tip := base + Vector2(sin(clock*2+p.x),-16 if cactus else -5-p.x%5)
		var green := Color("#49845a")
		draw_line(base,tip,green,5 if cactus else 1)
		draw_line(base+Vector2(0,-3),base+Vector2(4,-7),green,3 if cactus else 1)
		draw_circle(tip,2,[Color("#ffce56"),Color("#ffe6ed"),Color("#f77d74")][p.x%3])
	for a in animals:
		var bird := int(a.x)%2 == 0
		var pos := a + Vector2(sin(clock*0.55+a.x)*62,sin(clock*1.6+a.x)*7)
		if not view.has_point(pos):
			continue
		if bird:
			pos.y = minf(pos.y,surface[int(pos.x)]-20)
			var wing := sin(clock*9+a.x)*4
			draw_polyline(PackedVector2Array([pos+Vector2(-6,wing),pos,pos+Vector2(6,wing)]),Color("#283149"),1.5)
		elif daylight > 0.25 and not weather:
			pos.y = surface[int(pos.x)]-13+sin(clock*3)*5
			var w := 1.0+absf(sin(clock*10))*2
			for side in [-1,1]:
				draw_circle(pos+Vector2(w*side,0),w,Color("#ffb246"))
			draw_line(pos-Vector2.DOWN*2,pos+Vector2.DOWN*2,Color("#492c38"),1)


func snapshot() -> Dictionary:
	return {"hour":hour,"weather":weather,"remaining":remaining,"clock":clock,
		"bolt":next_bolt,"flash":flash,"fluids":fluids.duplicate(),"step":step,"tick":tick}

func valid(data, ground: PackedByteArray, wet: Dictionary) -> bool:
	if not data is Dictionary or not data.get("fluids") is Dictionary or data.fluids.size() > 6000:
		return false
	for key in ["hour","remaining","clock","bolt","flash","tick"]:
		if not data.get(key) is float or not is_finite(data[key]) or data[key] < 0:
			return false
	if data.hour >= 24 or not data.get("weather") is int or data.weather not in [0,1,2]:
		return false
	if not data.get("step") is int or data.step < 0:
		return false
	for p in data.fluids:
		if not p is Vector2i or not terrain.is_inside(p.x,p.y) or wet.has(p):
			return false
		if ground[p.y*terrain.WIDTH+p.x] != 0 or data.fluids[p] not in [LAVA,OIL]:
			return false
	return true

func restore(data: Dictionary):
	hour = data.get("hour",8.0)
	weather = data.get("weather",0)
	remaining = data.get("remaining",45.0)
	clock = data.get("clock",0.0)
	next_bolt = data.get("bolt",4.0)
	flash = data.get("flash",0.0)
	step = data.get("step",0)
	tick = data.get("tick",0.0)
	fluids = data.get("fluids",{}).duplicate()
	populate()
	update_light()



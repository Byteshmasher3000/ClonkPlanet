
extends Node2D

const MAX_HEALTH = 5
const GROWTH_TIME = 30.0
const FALL_TIME = 0.8
const WOOD_AMOUNT = 3

var health := MAX_HEALTH
var burning := false
var growth := 1.0

var is_cut := false
var is_falling := false

var fall_progress := 0.0
var fall_direction := 1

var hit_timer := 0.0
var breeze_time := 4.0
var breeze_variant := 0.0
var wind_rng := RandomNumberGenerator.new()
var sway_phase := wind_rng.randf_range(0.0, TAU)
var sway_rate := wind_rng.randf_range(0.85, 1.25)
var breeze_rate := 1.0
var breeze_strength := 1.0
var leaf_delay := 0.0
var show_streaks := false
var shape := 0
var proportions := Vector2.ONE
@onready var trunk := Node2D.new()
@onready var foliage := Node2D.new()
var foliage_season := -1
var crown_mesh: ArrayMesh
var distant := false
@onready var streaks = $Streaks

@onready var world = get_parent()
@onready var nature = $"../Nature"


func _ready():
	add_to_group("trees")
	world.terrain.window_changed.connect(stream_tree)
	stream_tree(world.terrain.previous_window)
	shape = hash(Vector2i(roundi(position.x),world.terrain.map_seed))
	proportions = Vector2(0.84+0.04*(shape%9),0.84+0.035*((shape>>5)%10))

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Godot behält die Zeichenbefehle der beiden Ebenen bei, während sie sich bewegen.
	trunk.draw.connect(draw_trunk)
	foliage.draw.connect(draw_foliage)
	for layer in [trunk, foliage]:
		layer.show_behind_parent = true
		add_child(layer)

	queue_redraw()


# Keep the saveable trunk state. Hidden trees drop their canvas commands.
func stream_tree(bounds: Rect2i):
	var nearby := not bounds.has_area() or bounds.has_point(Vector2i(position)/128)
	if nearby == visible:
		return
	visible = nearby
	if visible:
		set_process(true)
		foliage_season = -1
		trunk.queue_redraw()
		foliage.queue_redraw()
		queue_redraw()

# Reject dry trunks by checking only the 64px fluid cells they overlap.
func near_fluid() -> bool:
	var root := Vector2i(position)
	var first := (root-Vector2i(4,16))/64
	var last := (root+Vector2i(4,0))/64
	var cells: Dictionary = nature.fluid_cells
	return cells.has(first) or cells.has(last) or cells.has(Vector2i(first.x,last.y)) or cells.has(Vector2i(last.x,first.y))

func check_fire(nature, water):
	# Bei Niederschlag erlischt das Feuer unabhängig von den Nachbarzellen.
	if is_cut or is_falling or nature.weather != 0:
		burning = false
		return
	var root := Vector2i(position)
	var hot := false
	for x in range(-4,5):
		for y in range(-16,1):
			var p := root + Vector2i(x,y)
			if water.water_pixels.has(p):
				burning = false
				return
			hot = hot or nature.fluids.get(p) == nature.LAVA
	burning = burning or hot
	if burning:
		health -= 1
		if health <= 0:
			burning = false
			is_cut = true
			set_process(true)
			nature.events.remember_tree(roundi(position.x))
	# Sichtbare Bäume werden bereits in _process neu gezeichnet.

func schedule_breeze(delay: float, strength: float):
	if breeze_time < 4.0 or is_cut or is_falling or growth < 1.0:
		return
	breeze_time = -delay
	breeze_variant = wind_rng.randf()
	breeze_rate = sway_rate * wind_rng.randf_range(0.85, 1.15)
	breeze_strength = strength * wind_rng.randf_range(0.75, 1.2)
	leaf_delay = wind_rng.randf_range(0.12, 0.62)
	show_streaks = wind_rng.randf() < 0.5 * breeze_strength


func _process(delta):
	if not visible and growth >= 1.0 and not is_falling and not is_cut:
		set_process(false)
		return
	sway_phase = fmod(sway_phase + delta * sway_rate, TAU)
	if breeze_time < 4.0:
		if breeze_time < 0.0:
			breeze_time += delta
		else:
			breeze_time += delta * breeze_rate
		if is_cut or is_falling or growth < 1.0:
			breeze_time = 4.0
		streaks.visible = show_streaks and breeze_time >= 0.0 and breeze_time < 1.8
		if streaks.visible:
			streaks.material.set_shader_parameter("phase", breeze_time / 1.8)

	hit_timer = maxf(0.0, hit_timer - delta)

	# Baum faellt um
	if is_falling:
		fall_progress += delta / FALL_TIME

		if fall_progress >= 1.0:
			finish_felling()

	elif is_cut:
		queue_free()
		return

	# Baumwachstum
	elif growth < 1.0:
		growth = minf(
			1.0,
			growth + delta / GROWTH_TIME * [1.2,1.0,0.65,0.1][nature.season()]
		)

	# Keep growth and felling active, but only rebuild visible foliage.
	if get_viewport_rect().grow(128*get_canvas_transform().get_scale().x).has_point(get_global_transform_with_canvas().origin):
		queue_redraw()


# Baum mit Axt treffen
func chop(direction: int):
	if is_cut or is_falling:
		return

	if growth < 1.0:
		return

	set_process(true)
	health -= 1
	hit_timer = 0.15

	if health <= 0:
		fall_direction = direction
		fall_progress = 0.0
		is_falling = true


# Pruefen, ob die Axt den Stamm trifft
func can_chop_at(target: Vector2) -> bool:
	if is_cut or is_falling:
		return false

	if growth < 1.0:
		return false

	var local_target = to_local(target)

	return (
		absf(local_target.x) <= 8.0
		and local_target.y >= -40.0
		and local_target.y <= 2.0
	)


# Baumfaellung abschliessen
func finish_felling():
	if is_cut:
		return
	is_falling = false
	is_cut = true
	nature.events.remember_tree(roundi(position.x))

	world.spawn_item(preload("res://gameplay/item.gd").ItemType.SETZLING,
		global_position + Vector2(0, -12), Vector2(0, -45))

	for i in range(WOOD_AMOUNT):
		var spawn_pos = global_position + Vector2(
			fall_direction * (8 + i * 10),
			-16
		)

		world.spawn_item(
			2,
			spawn_pos,
			Vector2(
				fall_direction * (30 + i * 15),
				-60
			)
		)


	queue_free()


# Baum zeichnen
func weather_angle() -> float:
	var gust: float = nature.wind_at(position.x)
	var bend := -0.048 + 0.025*sin(sway_phase*4) + 0.015*sin(sway_phase*9)
	return gust * bend

func _draw():
	if is_cut:
		return

	var angle := 0.0

	if is_falling:
		angle = (
			clampf(fall_progress, 0.0, 1.0)
			* PI / 2.0
			* fall_direction
		)

	elif hit_timer > 0.0:
		angle = sin(hit_timer * 80.0) * 0.04
	else:
		angle = weather_angle() + 0.006 * sin(sway_phase * 2.0) + 0.003 * sin(sway_phase * 3.0)
		if breeze_time > 0.0 and breeze_time < 2.2:
			var phase := breeze_time / 2.2
			angle += 0.014 * breeze_strength * sin(PI * phase) * sin(TAU * phase + 0.35)

	var size := proportions*growth
	trunk.transform = Transform2D(angle, size, 0, Vector2.ZERO)
	var crown := angle
	if not is_falling and nature.wind > 0.0:
		crown += weather_angle()*0.55
	var pivot := Vector2(0,-37)*size.y
	foliage.transform = Transform2D(crown, size, 0, pivot.rotated(angle)-pivot.rotated(crown))
	var zoom := get_canvas_transform().x.length()
	var overview := zoom < (0.85 if distant else 0.75)
	if foliage_season != nature.season() or overview != distant:
		distant = overview
		foliage_season = nature.season()
		foliage.queue_redraw()
	draw_set_transform(Vector2.ZERO, angle, size)
	if not is_spruce() and (shape >> 16)%12 == 0 and growth >= 1 and not is_falling and not burning:
		draw_songbird(angle,size)

	# Beschaedigter Stamm
	if health < MAX_HEALTH:
		draw_rect(
			Rect2(
				-4,
				-14,
				float(MAX_HEALTH - health),
				3
			),
			Color("#D6A579")
		)

	draw_set_transform(Vector2.ZERO)
	if burning:
		for i in 5:
			var base := Vector2(i * 3 - 6, -2)
			var tip := base + Vector2(sin(sway_phase * 10 + i) * 3, -16 + 6 * cos(sway_phase * 14 + i))
			draw_colored_polygon(PackedVector2Array([base - Vector2(4,0), tip, base + Vector2(4,0)]), Color("#f65b1e"))
			draw_circle(base + Vector2.UP * 4, 3, Color("#ffd451"))

	if not is_falling and breeze_time > 0.0 and breeze_time < 4.0:
		if breeze_variant < 0.85 * breeze_strength:
			draw_leaf(breeze_time - leaf_delay, breeze_variant, Color("#83B94B"))
		if breeze_variant < 0.24 * breeze_strength:
			draw_leaf(breeze_time - 0.65, breeze_variant + 0.6, Color("#B7CB59"))

	if not is_falling and growth >= 1.0 and nature.wind > 0.1:
		for i in ceili(nature.wind*3.0):
			var phase := fposmod(nature.clock*(0.48 + 0.07*i)+i*0.618+sway_rate*7,1.0)
			var origin := Vector2(-14+5*i,-54+4*sin(i)).rotated(angle)
			var drift := Vector2(-phase*(54+30*nature.wind),46*phase*phase+4*sin(phase*14+i))
			var tint := Color("#afcc61") if i%2 == 0 else Color("#66aa57")
			if is_spruce():
				tint = Color("#d5f3ff")
			tint.a = minf(1.0,nature.wind) * sin(phase*PI)
			draw_set_transform(origin+drift,phase*9+i)
			draw_rect(Rect2(-2,-1,4,2),tint)
		draw_set_transform(Vector2.ZERO)
	# Lebensanzeige des Baumes
	if health < MAX_HEALTH and not is_falling:
		draw_rect(
			Rect2(-15, (-84 if is_spruce() else -73)*proportions.y, 30, 4),
			Color("#333333")
		)

		draw_rect(
			Rect2(
				-15,
				(-84 if is_spruce() else -73)*proportions.y,
				30.0 * health / MAX_HEALTH,
				4
			),
			Color("#4CAF50")
		)


func is_spruce() -> bool:
	return world.terrain.biome(int(position.x)) == 3

func bird_disc(p: Vector2, radius: float, color: Color):
	var half_size := Vector2.ONE*radius
	draw_texture_rect(nature.sky.cloud_disc,Rect2(p-half_size,half_size*2),false,color)

func draw_songbird(angle: float, size: Vector2):
	if nature.weather or nature.daylight < 0.3 or nature.surface.is_empty():
		return
	var phase := fposmod(nature.clock+shape%17,19)
	var flight := clampf((phase-6)/13,0,1)
	var perch := -55-(10+((shape>>12)%4))-((shape>>10)%3)-5
	var p := (Vector2(8,perch)*size).rotated(angle)
	p += Vector2(58*sin(TAU*flight),-34*sin(PI*flight))
	var x := roundi(position.x+p.x)
	if x < 7 or x >= nature.surface.size()-7 or position.y+p.y >= nature.flight_height(x)-6:
		return
	var side := 1 if cos(TAU*flight) > 0 else -1
	draw_set_transform(p,0,Vector2(side,1))
	draw_line(Vector2(-2,0),Vector2(-6,-1),Color("#28354a"),1.8)
	bird_disc(Vector2.ZERO,3,Color("#344866"))
	bird_disc(Vector2(1,1),2,Color("#ffac57"))
	bird_disc(Vector2(2,-2),2.1,Color("#29334a"))
	bird_disc(Vector2(2.6,-2.5),0.55,Color.WHITE)
	draw_colored_polygon([Vector2(4,-2),Vector2(6,-1),Vector2(4,-0.5)],Color("#ffc95c"))
	var lift := sin(nature.clock*19)*5 if flight > 0 else 0.5
	draw_colored_polygon([Vector2(0,-1),Vector2(-5,lift),Vector2(-1,1.5)],Color("#7194a6"))
	draw_set_transform(Vector2.ZERO,angle,size)

func draw_trunk():
	# Baumstamm
	trunk.draw_rect(
		Rect2(-4, -43, 8, 43),
		Color("#805333")
	)

	trunk.draw_rect(
		Rect2(-3, -40, 2, 39),
		Color("#A57849")
	)

	# Rinde
	for y in range(-38, 0, 7):
		trunk.draw_rect(
			Rect2(1, y, 2, 4),
			Color("#67462F")
		)

const Batch = preload("res://environment/canvas_batch.gd")

func draw_foliage():
	var batch := Batch.new()
	if is_spruce():
		draw_spruce(batch)
	else:
		draw_deciduous(batch)

	# Canvas commands retain only a rendering handle. Keep the mesh alive.
	crown_mesh = batch.bake()
	foliage.draw_mesh(crown_mesh,nature.sky.cloud_disc)

func draw_spruce(batch: Batch):
	var variant := hash(Vector2i(int(position.x),world.terrain.map_seed))
	var breadth := 0.88 + 0.04*(variant%6)
	var tip := -65 + (variant>>5)%6
	var shade := Color("#123e40")
	var green := Color("#227063")
	var light := Color("#3d9480")
	# Overlapping boughs, with snow resting on the upper side of each branch.
	for layer in 5:
		var w := roundi((23-3*layer)*breadth)
		var y := tip+43-layer*10
		var apex := Vector2(0,y-12)
		for side in [-1,1]:
			var end := Vector2(side*w,y+9)
			var elbow := Vector2(side*roundi(w*0.55),y+3)
			batch.polygon([apex,end,Vector2(side*w*0.66,y+8),Vector2(side*w*0.72,y+11),
				Vector2(side*w*0.3,y+8),Vector2(0,y+12)],shade)
			batch.polygon([apex,end,elbow+Vector2(0,3),Vector2(0,y+7)],green if side == 1 else light)
			var crest := Vector2(side*w*0.42,y-1)
			batch.polygon([apex,crest,elbow,end,elbow+Vector2(0,4),
				Vector2(side*w*0.25,y+3),Vector2(0,y+5)],Color("#b5d8ed") if side==1 else Color("#e8faff"))
			batch.line(apex,crest,Color("#f5fdff"),1.5)
			batch.line(crest,end,Color("#e4f6ff"),1.4)
			if layer < 3 and (variant+side+layer)%3 == 0:
				batch.rect(Rect2(side*w*0.6,y+8,2,4),Color("#855137"))
	batch.line(Vector2(0,tip-8),Vector2(0,tip-13),Color("#f2ffff"),2)

func draw_deciduous(batch: Batch):
	# Aeste
	batch.line(
		Vector2(0, -25),
		Vector2(-14, -43),
		Color("#805333"),
		4.0
	)

	batch.line(
		Vector2(0, -32),
		Vector2(14, -48),
		Color("#805333"),
		4.0
	)

	var green: Color = [Color("#508f41"),Color("#3a905b"),Color("#779d37")][(shape>>9)%3]
	if nature.season() == 2:
		green = [Color("#da8834"),Color("#bc502e"),Color("#d1a739")][shape%3]
	elif nature.season() == 3:
		green = Color("#a5c2cf")
	var clusters := [Vector2(-14,-45),Vector2(13,-46),Vector2(0,-43),Vector2(-7,-55),Vector2(8,-55)]
	for i in clusters.size():
		var p: Vector2 = clusters[i]
		if i < 4:
			p.y += ((shape>>(i*4))%7)-3
		var r := 10+((shape>>(i*3))%4)
		if distant:
			var radius := Vector2.ONE*(r+3)
			batch.rect(Rect2(p-radius,2*radius),green.darkened(0.35),true)
			batch.rect(Rect2(p-radius+Vector2(1,0),2*radius-Vector2(3,4)),green,true)
			continue
		batch.disc(p,r+1,green.darkened(0.38))
		batch.disc(p+Vector2(-1,-2),r-1,green)
		for j in 8:
			var offset := Vector2.RIGHT.rotated(j*TAU/8)*(r-1)
			var tuft := (p+offset).round()
			var lit := clampf(0.35-(offset.x+offset.y)*0.065,0,1)
			var tint := green.darkened(0.3).lerp(green.lightened(0.12),lit)
			batch.disc(tuft,3+((shape>>(j+i))%3),tint)
			batch.rect(Rect2(tuft-Vector2(2,2),Vector2(3,2)),tint.lightened(0.14))
		for j in 7:
			var leaf := p+Vector2(-2,-3)+Vector2(cos(j*4+i)*6,sin(j*3.5+i)*4)
			batch.rect(Rect2(leaf.round(),Vector2(3,2)),green.lerp(Color("#dded74"),0.36))

func draw_leaf(age: float, variant: float, tint: Color):
	if age <= 0.0 or age >= 3.3:
		return
	var t := age / 3.3
	var flutter := age * 5.0 + variant * TAU
	var x := 12.0 + (70.0 + 34.0 * variant) * (1.0 - exp(-2.2 * t)) + 6.0 * sin(flutter)
	var y := -55.0 + 13.0 * variant + 39.0 * t * t + 3.0 * cos(flutter)
	if is_spruce():
		tint = Color("#d5f3ff")
	tint.a = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.68, 1.0, t))
	draw_set_transform(Vector2(x, y).round(), sin(flutter) * 0.85)
	draw_rect(Rect2(-2, -1, 4, 1), tint)
	draw_rect(Rect2(-1, 0, 2, 1), tint.darkened(0.2))
	draw_set_transform(Vector2.ZERO)

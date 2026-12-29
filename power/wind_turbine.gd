extends Node2D

const NAMES := ["Holzwindrad", "Verstärktes Windrad", "Windkraftanlage"]
const OUTPUT := [100.0, 150.0, 220.0]
const RESEARCH := [1, 3, 5]
const COST := [{3:4, 10:2}, {10:4, 12:2, 24:2}]
const HUB := Vector2(0,-64)
const DARK := Color("#39251f")
const OAK := Color("#95502e")
const HONEY := Color("#dc9451")
const IRON := Color("#405265")
const EDGE := Color("#afc3c4")

var level := 1
var wind_strength := 0.65
var target_wind := 0.65
var wind_timer := 0.0
var rotor_angle := 0.0
var current_power := 0.0
@onready var world = get_parent()
@onready var player = world.get_node("Player")
@onready var nature = world.get_node("Nature")
@onready var power_manager = world.get_node("PowerManager")

func _ready():
	for group in ["buildings","wind_turbines","power_producers"]:
		add_to_group(group)
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	power_manager.register_producer(self,0.0,0)
	update_output()

func update_output():
	current_power = OUTPUT[level-1] * wind_strength
	power_manager.set_production(self,current_power)
	queue_redraw()

func _physics_process(delta):
	# Der Grundwind reicht auch bei klarem Himmel für die Werkstatt.
	wind_timer = fposmod(wind_timer + delta, TAU * 4.0)
	var breeze := 0.48 + 0.12 * sin(wind_timer * 0.25 + position.x * 0.003)
	target_wind = clampf(breeze + nature.wind_at(position.x)*0.32,0.36,1.0)
	wind_strength = move_toward(wind_strength,target_wind,delta*0.18)
	rotor_angle = fposmod(rotor_angle + wind_strength * delta * (2.8 if level == 3 else 1.65),TAU)
	update_output()

func _exit_tree():
	if is_instance_valid(power_manager):
		power_manager.unregister_object(self)

func box(x: float,y: float,w: float,h: float,c: Color):
	draw_rect(Rect2(x,y,w,h),c)

func _draw():
	if level == 3:
		draw_modern()
	else:
		draw_mill()
	# Anschluss auf Höhe des Kabelnetzes
	box(-4,-19,8,6,IRON)
	box(-2,-18,4,3,Color("#86efd5"))
	box(-15,-5,30,5,Color("#48404a"))
	for x in [-14,-4,6]:
		box(x,-4,8,3,Color("#938778"))
		box(x,-5,8,1,Color("#d3bfa4"))

func draw_mill():
	var reinforced := level == 2
	var trim := IRON if reinforced else DARK
	var light := EDGE if reinforced else HONEY
	# Nach oben verjüngter Fachwerkturm
	for row in 11:
		var w := 9 + row * 0.5
		var y := -60 + row*5
		box(-w,y,w*2,5,DARK)
		box(1-w,y,w*2-2,4,OAK if row%2 else Color("#ae6637"))
		box(1-w,y,w*2-2,1,HONEY)
		box(2,y,w-3,4,Color("#411f2255"))
	for side in [-1,1]:
		var foot := Vector2(side*13,-5)
		var top := Vector2(side*8,-62)
		draw_line(foot,top,trim,4)
		draw_line(foot+Vector2.LEFT,top+Vector2.LEFT,light,1)
		draw_line(Vector2(side*11,-27),Vector2(-side*9,-47),trim,3)
		draw_line(Vector2(side*11,-27),Vector2(side*17,-39),trim,3)
	for y in [-49,-27]:
		box(-13,y,26,4,trim)
		box(-12,y,24,1,light)
		for x in [-10,9]:
			box(x,y+1,2,2,EDGE)
	box(-6,-21,12,16,DARK)
	for x in [-4,-1,2]:
		box(x,-20,2,14,OAK)
	box(-5,-10,10,2,trim)
	for x in [-6,1]:
		box(x,-56,5,6,Color("#ffce71"))
		box(x+2,-56,1,6,DARK)
	# Umlaufender Wartungssteg
	box(-19,-40,38,4,trim)
	box(-19,-40,38,1,light)
	for x in range(-18,19,6):
		box(x,-47,1,7,trim)
	box(-19,-47,38,1,light)
	for row in 5:
		var w := 4 + row*3
		box(-w,-75+row*3,2*w,4,DARK)
		box(1-w,-75+row*3,2*w-2,2,Color("#437477") if reinforced else Color("#b9472e"))
		box(1-w,-75+row*3,w,1,Color("#f5a35b") if not reinforced else EDGE)
	box(-16,-60,32,2,trim)
	for i in 4:
		draw_set_transform(HUB,rotor_angle+i*PI/2)
		box(-2,-39,3,40,DARK)
		box(-1,-39,1,38,light)
		box(1,-38,9,27,DARK)
		box(1,-37,8,25,Color("#fff0bf"))
		box(7,-37,2,25,Color("#d6aa73"))
		for y in range(-37,-11,5):
			box(0,y,10,1,Color("#aa7347"))
		box(1,-35,8,3,Color("#238485") if reinforced else Color("#c34a2b"))
	draw_set_transform(Vector2.ZERO)
	draw_circle(HUB,6,DARK)
	draw_circle(HUB,4,light)
	draw_circle(HUB,2,trim)

func draw_modern():
	draw_colored_polygon(PackedVector2Array([Vector2(-7,-5),Vector2(-3,-74),Vector2(3,-74),Vector2(7,-5)]),EDGE)
	draw_line(Vector2(5,-5),Vector2(2,-74),Color("#f6f8ef"),3)
	box(-6,-25,12,5,IRON)
	box(-8,-80,21,12,IRON)
	box(-7,-79,19,7,Color("#e2eeee"))
	box(7,-82,3,3,Color("#ff6448"))
	var hub := Vector2(0,-74)
	for i in 3:
		draw_set_transform(hub,rotor_angle+i*TAU/3)
		draw_colored_polygon(PackedVector2Array([Vector2(-2,0),Vector2(-3,-11),Vector2(0,-41),Vector2(2,-41),Vector2(3,-10),Vector2(1,0)]),Color("#f6f5e7"))
		draw_line(Vector2(-2,-10),Vector2(0,-40),EDGE,1)
		box(0,-39,2,5,Color("#e95039"))
	draw_set_transform(Vector2.ZERO)
	draw_circle(hub,5,IRON)
	draw_circle(hub,3,Color("#ecf3fa"))

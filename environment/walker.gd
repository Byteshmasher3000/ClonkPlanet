extends Node2D

enum { MERCHANT, VILLAGER, GUEST, HARE, FOX }
const NAMES := ["Mira","Oskar","Tilda","Fenn","Lene","Joris","Nora","Piet"]
const TASKS := [
	["Wagenbruch","Ein Rad ist gebrochen. Hast du zwei Bretter für die Reparatur?",3,2,16],
	["Kalte Nacht","Unser Feuer ist fast aus. Kannst du mir ein Stück Kohle geben?",6,1,16],
	["Steinschlag","Ich muss die Brücke abstützen. Bringst du mir drei Steine?",0,3,21],
	["Lagerfeuer","Wir schlagen hier unser Lager auf. Hast du zwei Stück Holz?",2,2,20]
]
var role := 0
var code := 0
var home := 0
var facing := 1
var departure := 0.0
var helped := false
var stride := 0.0
var heard := false
var walking := false
var pending_time := 0.0
@onready var town = get_parent()
@onready var world = town.world

func _ready():
	add_to_group("locals")
	if role < HARE:
		add_to_group("speakers")
	facing = 1 if code%2 else -1
	z_index = 0

func caption() -> String:
	var title: String = NAMES[code%NAMES.size()]
	if role == MERCHANT:
		return title+" · Handel"
	if role == GUEST:
		return TASKS[code%TASKS.size()][0]
	return title+" aus "+town.TOWNS[(code/2)%4]

func dialogue() -> String:
	if role == GUEST:
		if helped:
			return "Danke! Damit kommen wir weiter. Gute Reise!"
		return TASKS[code%TASKS.size()][1]
	if town.nature.weather:
		return "Bei diesem Wetter bleibe ich in der Nähe der Häuser."
	if town.nature.daylight < 0.3:
		return "Siehst du die Glühwürmchen? Gleich mache ich Feierabend."
	for house in town.houses:
		if house.zone == (code/2)%4 and house.shop:
			return house.greeting()
	return "An der gestreiften Markise findest du den Handel."

func help_guest():
	if role != GUEST or helped or town.player.inside != self or is_queued_for_deletion():
		return
	var task = TASKS[code%TASKS.size()]
	if preload("res://gameplay/materials.gd").new(town.player,position).consume({task[2]:task[3]}):
		helped = true
		world.market.coins += task[4]
		queue_redraw()

func can_stand(x: int) -> bool:
	if not town.dry(x):
		return false
	var ground: int = town.nature.surface[x]
	for dx in [-4,4]:
		if not town.dry(x+dx) or absi(town.nature.surface[x+dx]-ground)>6:
			return false
	return true

func advance(delta: float):
	if town.player.inside == self:
		return
	if role == GUEST and town.nature.clock >= departure:
		queue_free()
		return
	var x := roundi(position.x)
	if not can_stand(x) or absf(position.y-town.nature.surface[x])>8:
		visible = false
		for offset in range(0,81,4):
			for side in [-1,1]:
				var safe: int = home+offset*side
				if can_stand(safe):
					position = Vector2(safe,town.nature.surface[safe])
					visible = true
					return
		return
	visible = true
	var animal := role >= HARE
	var speed := 18.0 if role == MERCHANT else 10.0
	var radius := 240 if role == MERCHANT else (90 if animal else 18)
	var sheltered: bool = town.nature.weather == 2 or town.nature.daylight<0.24
	var near := position.distance_to(town.player.position)
	if near > 90:
		heard = false
	if animal and not heard and near < 55 and not town.player.inside and not town.player.is_dead:
		var fauna = town.nature.wildlife
		if town.nature.clock >= fauna.next_call:
			fauna.animal_call(fauna.HARE if role == HARE else fauna.FOX)
			heard = true
	var fleeing := animal and near < 46
	walking = fposmod(town.nature.clock+code*3.71,10)>1.8
	if role == GUEST:
		radius = 12
	if sheltered:
		walking = absi(x-home)>4
		facing = 1 if x<home else -1
	elif absf(position.x-home)>=radius:
		facing = 1 if x<home else -1
	if fleeing:
		walking = true
		speed = 42
		facing = 1 if position.x>=town.player.position.x else -1
	elif not animal and near < 23:
		walking = false
		facing = 1 if position.x<=town.player.position.x else -1
	if walking:
		var next := position.x+speed*facing*delta
		var nx := roundi(next)
		if nx == x or (can_stand(nx) and absi(town.nature.surface[nx]-town.nature.surface[x]) <= 3):
			position.x = next
			stride += speed*delta*0.52
		else:
			facing *= -1
			walking = false
	position.y = town.nature.surface[roundi(position.x)]
	if absf(position.x-town.player.position.x)<1300:
		queue_redraw()

func _draw():
	var step := sin(stride) if walking else 0.0
	var dark := Color("#392932")
	draw_rect(Rect2(-6,-1,12,2),Color(0,0,0,0.22))
	if role >= HARE:
		var fox := role == FOX
		var coat := Color("#d9672b") if fox else Color("#bc9673")
		if world.terrain.biome(roundi(position.x))==3:
			coat = Color("#d9e8ef")
		draw_set_transform(Vector2(0,-absf(step)*(1 if fox else 3)),0,Vector2(facing,1))
		if fox:
			draw_line(Vector2(-4,-6),Vector2(-13,-8+step*2),coat,5)
			draw_circle(Vector2(-13,-8+step*2),2,Color.WHITE)
		else:
			draw_circle(Vector2(-5,-4),2,Color.WHITE)
		for side in [-1,1]:
			draw_rect(Rect2(side*(3+step),-4,2,4),coat.darkened(0.35))
		draw_rect(Rect2(-5,-8,10,6),coat)
		draw_rect(Rect2(2,-11,6,7),coat)
		for i in 2:
			var ear := 3 if fox else 6
			draw_rect(Rect2(2+i*4,-10-ear,2,ear),coat)
		draw_rect(Rect2(6,-7,4,3),Color("#fff0d6"))
		draw_rect(Rect2(9,-7,1,1),dark)
		draw_rect(Rect2(6,-9,1.5,1.5),dark)
		return
	draw_set_transform(Vector2.ZERO,0,Vector2(facing,1))
	var cloth: Color = [Color("#8f4e99"),Color("#3a9784"),Color("#bd593b")][role]
	var skin := Color("#ffc18e") if code%2 else Color("#ce8659")
	for side in [-1,1]:
		draw_rect(Rect2(side*(2+step*1.6)-2,-7,4,7),dark)
		draw_rect(Rect2(side*(2+step*1.6)-2,-2,5,2),Color("#76402a"))
	draw_rect(Rect2(-6,-17,12,12),dark)
	draw_rect(Rect2(-5,-16,10,10),cloth)
	draw_rect(Rect2(-5,-9,10,2),Color("#582f29"))
	draw_rect(Rect2(1,-9,2,2),Color.GOLD)
	if role != VILLAGER:
		draw_rect(Rect2(-10,-19,6,13),Color("#804329"))
		draw_rect(Rect2(-11,-19,8,4),Color("#d19b54"))
		draw_line(Vector2(8,-18),Vector2(7,0),Color("#784026"),2)
	draw_rect(Rect2(-6,-26,13,11),dark)
	draw_rect(Rect2(-3,-24,10,8),skin)
	draw_rect(Rect2(4,-22,2,2),dark)
	draw_rect(Rect2(6,-20,3,2),skin)
	draw_rect(Rect2(-5,-16,11,2),Color("#ffce57"))
	draw_rect(Rect2(-3+step*2,-14,4,6),cloth.lightened(0.22))
	draw_rect(Rect2(-3+step*2,-10,4,3),skin)
	if role == MERCHANT:
		draw_rect(Rect2(-9,-27,19,3),Color("#f6bc52"))
		draw_rect(Rect2(-5,-32,11,6),Color("#cc803d"))
		draw_rect(Rect2(-5,-29,11,2),cloth)
		draw_circle(Vector2(3,-27),2,Color.GOLD)
	elif role == GUEST and not helped:
		draw_string(ThemeDB.fallback_font,Vector2(-2,-30),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.GOLD)
	else:
		draw_rect(Rect2(-6,-28,12,4),cloth)
		draw_rect(Rect2(-3,-30,6,2),cloth)

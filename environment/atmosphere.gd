extends Node2D

const TORCH := Color("#ffa14e")
const LANTERN := Color("#ffdf92")
const MAX_TORCHES := 96
var torches := {}
@onready var audio = preload("res://environment/weather_audio.gd").new()
@onready var nature = get_parent()
@onready var terrain = nature.terrain
@onready var world = nature.get_parent()

func _ready():
	add_child(audio)

func message(text: String):
	var hud = world.get_node("HUD")
	hud.notification.text = text
	hud.notification_time = 2.5

func toggle_torch(actor):
	var foot := Vector2i(actor.position.floor())
	for p in torches:
		if p.distance_squared_to(foot) <= 16*16:
			torches.erase(p)
			message("Fackel entfernt")
			return
	if torches.size() >= MAX_TORCHES:
		message("Zu viele Fackeln")
		return
	if not terrain.is_solid(foot.x,foot.y) or nature.water.has_water(foot.x,foot.y-12) or nature.fluids.has(foot+Vector2i.UP*12):
		message("Fester, trockener Boden nötig")
		return
	if not preload("res://gameplay/materials.gd").new(actor,actor.global_position).consume({2:1}):
		message("Fackel benötigt 1 Holz")
		return
	torches[foot] = true
	message("Fackel aufgestellt")

func valid(data) -> bool:
	if not data is Dictionary or data.size() > MAX_TORCHES:
		return false
	for p in data:
		if not p is Vector2i or not terrain.is_inside(p.x,p.y) or data[p] != true:
			return false
	return true

func _process(delta):
	audio.mix_weather(nature,delta)
	queue_redraw()

func _draw():
	if nature.surface.is_empty():
		return
	var view := (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(100)
	var time: float = nature.clock
	for p in torches:
		if not view.has_point(p):
			continue
		var flame := Vector2(p) + Vector2.UP*14
		draw_line(p,flame,Color("#4a2d23"),3)
		draw_line(p,flame,Color("#cc854b"),1)
		draw_rect(Rect2(flame-Vector2(3,0),Vector2(6,4)),Color("#433947"))
		if nature.water.has_water(p.x,p.y-14) or nature.fluids.has(p+Vector2i.UP*14):
			continue
		var flicker := sin(time*13+p.x)+0.4*sin(time*23+p.y)
		var tip := flame+Vector2(flicker+nature.wind,-7-flicker)
		draw_circle(flame,7+flicker,Color(TORCH,0.16))
		draw_colored_polygon([flame+Vector2(-3,1),tip,flame+Vector2(3,1)],Color("#ff8128"))
		draw_circle(flame+Vector2.UP,1.8,Color("#fffac0"))
		nature.request_light(flame,TORCH)
		for j in 3:
			var t := fposmod(time*0.9+j*0.33+p.x,1)
			draw_rect(Rect2(flame+Vector2(sin(j+t*8)*2+t*nature.wind*4,-4-t*14),Vector2.ONE),Color(LANTERN,1-t))
	for rig in get_tree().get_nodes_in_group("mine_sections"):
		if rig.mode != rig.Mode.LINING or not view.has_point(rig.global_position):
			continue
		var bulb: Vector2 = rig.global_position+Vector2(-10,-17)
		nature.request_light(bulb,LANTERN)
		beam(bulb,Vector2.DOWN,30,0.68,LANTERN)
	for factory in get_tree().get_nodes_in_group("factories"):
		if view.has_point(factory.position) and factory.production_active and factory.production_powered:
			industry(factory,time)
	var actor = nature.player
	if actor.position.y > 660 and not actor.is_dead and actor.visible:
		var axis := Vector2(actor.facing,0.17).normalized()
		if actor.is_digging:
			axis = actor.aim
		beam(actor.position + Vector2(0,-18),axis,118,0.25,Color("#ffefb5"))

# Each strip terminates at the first rock face. Vertex alpha fades to zero.
func beam(origin: Vector2, axis: Vector2, reach: int, spread: float, tint: Color):
	var previous := Vector2.ZERO
	for i in 17:
		var ray := axis.rotated((i/8.0-1.0)*spread)
		var length := reach
		for d in range(2,reach,3):
			var cell := Vector2i((origin+ray*d).floor())
			if terrain.is_solid(cell.x,cell.y):
				length = d
				break
		var end := origin + ray*length
		if i > 0 and absf((previous-origin).cross(end-origin)) > 0.25:
			var fade := sin((i-0.5)*PI/16.0)
			var intensity := fade*(0.25+0.07*sin(i*3.4+nature.clock*0.7))
			draw_polygon([origin,previous,end],[Color(tint,intensity),Color(tint,0),Color(tint,0)])
			if i%2 == 0:
				var u := fposmod(nature.clock*0.17+i*0.379,1)
				draw_rect(Rect2(origin.lerp(end,u),Vector2.ONE),Color(tint,0.6*sin(u*PI)))
		previous = end

func industry(factory,time: float):
	var base: Vector2 = factory.position
	var distant := get_canvas_transform().x.length() < 0.8
	if factory.model != 1:
		nature.request_light(base+Vector2(-13,-19),TORCH)
		# In der Übersicht genügt der Rauch direkt am Fabrikschornstein.
		if distant:
			return
		for i in 9:
			var t := fposmod(time*0.44+i/9.0,1.0)
			var drift: float = t*(9+nature.wind*19)+3*sin(6*t+base.x)
			var radius := Vector2.ONE*(2+7*t)
			draw_texture_rect(nature.sky.cloud_disc,Rect2(base+Vector2(20+drift,-55-42*t)-radius,2*radius),false,Color(0.61,0.60,0.58,0.48*(1-t)))
	if distant:
		return
	for i in 10:
		var t := fposmod(time*1.6+i*0.31,1)
		var point := base+Vector2(-13,-19)+Vector2((i-5)*4*t,-(12+i*3)*t+43*t*t)
		var color := Color("#ebc484") if factory.model == 1 else Color("#ffbc50")
		draw_line(point,point+Vector2(-0.8,1.4),Color(color,1-t),1.2)

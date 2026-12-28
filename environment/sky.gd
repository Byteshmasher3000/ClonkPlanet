extends Node2D

@onready var nature = get_parent()

func _draw():
	if nature.surface.is_empty():
		return
	var screen := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var start := screen.position
	var size := screen.size
	var time: float = nature.clock
	var sun: float = nature.daylight
	var storm: float = nature.weather * 0.32
	var top := Color("#233261").lerp(Color("#4da4de"),sun).lerp(Color("#41536e"),storm)
	var dusk := 1.0-absf(2*sun-1)
	var bottom := Color("#636194").lerp(Color("#c9f1fb"),sun).lerp(Color("#ff986b"),dusk)
	match nature.terrain.profile:
		Worlds.WEST, Worlds.DESERT:
			top = top.lerp(Color("#e5935a"),sun*0.55)
			bottom = bottom.lerp(Color("#ffdf9c"),sun*0.85)
		Worlds.SNOW:
			top = top.lerp(Color("#a9c7ef"),sun*0.7)
			bottom = bottom.lerp(Color("#effaff"),sun*0.9)
		Worlds.OCEAN:
			top = top.lerp(Color("#1eafb9"),sun*0.6)
	bottom = bottom.lerp(Color("#7587a3"),storm)
	for i in 48:
		draw_rect(Rect2(start+Vector2(0,size.y*i/48),Vector2(size.x,size.y/48+1)),top.lerp(bottom,i/47.0))
	if sun < 1:
		for i in 87:
			var star := start+size*Vector2(fposmod(i*0.618,1),fposmod(i*i*0.137,0.64))
			draw_circle(star,0.85,Color(1,1,1,1-sun))
	var arc := fposmod(nature.hour-6,12)/12
	var orb := start+size*Vector2(0.08+0.84*arc,0.65-0.47*sin(arc*PI))
	draw_circle(orb,24,Color(1,0.9,0.6,0.1))
	draw_circle(orb,13,Color("#fff1ac") if sun>0.5 else Color("#e8faff"))
	for i in 9:
		var cloud := start+Vector2(fposmod(i*151+time*(4+i%4)-start.x*0.1,size.x+120)-60, size.y*(0.12+0.07*(i%4)))
		for j in 5:
			draw_circle(cloud+Vector2(j*10,-sin(j*0.8)*6),8+j%3*3,Color("#ffffff").lerp(Color("#495673"),storm))
	for layer in 2:
		var points := PackedVector2Array()
		for x in range(-10,int(size.x)+12,8):
			var t := x+start.x*(0.12+0.16*layer)
			var y := size.y*(0.56+layer*0.13)+sin(t*0.024)*22+sin(t*0.053)*8
			points.append(start+Vector2(x,y))
		points.append(screen.end+Vector2(12,1))
		points.append(Vector2(start.x-10,screen.end.y+1))
		draw_colored_polygon(points,bottom.lerp(Color("#265667"),0.35+0.24*layer))
	var left := maxi(0,floori(start.x))
	var right := mini(nature.surface.size(),ceili(screen.end.x))
	if nature.flash > 0.08:
		var bolt := start+Vector2(size.x*0.63,0)
		for i in 16:
			var target := bolt+Vector2(sin(i*12.7)*11+3,size.y/20)
			draw_line(bolt,target,Color.WHITE,2)
			bolt = target
	if nature.weather and start.y < 800:
		draw_precipitation(screen,time)
	# Hinter dem Untergrund bleibt auch bei offenen Stollen ein Felsprofil.
	for x in range(left,right,3):
		var y: int = nature.terrain.surface_height(x)+9
		if y < screen.end.y:
			draw_rect(Rect2(x,y,3,screen.end.y-y+1),Color("#352c39"))

func draw_precipitation(view: Rect2, time: float):
	var snow: bool = nature.terrain.profile == Worlds.SNOW and nature.weather == 1
	var density := clampf(view.get_area()/225000.0,0.65,2.0)
	var count := roundi(density * (250 if nature.weather == 1 else 460))
	var breeze: float = nature.wind_at(view.get_center().x)
	for i in count:
		var depth := fposmod(i*0.75488,1.0)
		var speed := lerpf(28,66,depth) if snow else lerpf(185,350,depth)
		var y := view.position.y + fposmod(i*i*11.31 + time*speed-view.position.y,view.size.y)
		var drift: float = time*speed*(0.14+0.12*nature.weather)
		var x := view.position.x + fposmod(i*97.33-drift-view.position.x,view.size.x)
		if x < 0 or x >= nature.surface.size() or y >= nature.surface[int(x)]:
			continue
		if snow:
			draw_circle(Vector2(x+sin(time+i)*6,y),0.7+depth,Color(1,1,1,0.5+depth*0.5))
		else:
			var tail := Vector2(-0.15-0.12*breeze,1) * (4+7*depth)
			draw_line(Vector2(x,y),Vector2(x,y)+tail,Color(0.78,0.9,1,0.23+depth*0.52),0.7+depth*0.6)


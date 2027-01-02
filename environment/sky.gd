extends Node2D

@onready var nature = get_parent()

# Ein weicher Kreis für alle Wolken statt 270 neuer geglätteter Polygone pro Bild.
var cloud_disc: Texture2D

var ridges: Array[Node2D] = []
var ridge_views := [Rect2(),Rect2()]
var ridge_styles := [[],[]]

# Conservative bounds for the opaque rock backdrop. Columns around a
# sampled edge are included because the backdrop uses 3 or 6 px strips.
var cover := PackedInt32Array()
var hidden_view := Rect2()
var cloud_rects: Array[Rect2] = []
const MAX_DROPS := 460
const MAX_DENSITY := 1.6
var precipitation := preload("res://environment/precipitation.gd").new()
var stars := PackedVector2Array()
var bands := PackedVector2Array()

func reset_sky():
	cover.clear()
	hidden_view = Rect2()

func cover_limit(view: Rect2) -> int:
	if cover.is_empty():
		cover.resize(ceili(nature.surface.size()/128.0))
		for x in nature.surface.size():
			cover[x>>7] = maxi(cover[x>>7],nature.terrain.surface_height(x)+9)
		for bank in nature.generator.banks:
			for i in range(maxi(0,bank.position.x>>7),mini(cover.size(),1+(bank.end.x>>7))):
				cover[i] = maxi(cover[i],bank.position.y+9)
	var limit := 0
	for i in range(maxi(0,(floori(view.position.x)-6)>>7),mini(cover.size(),1+(ceili(view.end.x)>>7))):
		limit = maxi(limit,cover[i])
	return mini(limit,800)

func refresh():
	if hidden_view.has_area() and hidden_view == get_canvas_transform().affine_inverse()*get_viewport_rect():
		return
	queue_redraw()

func _ready():
	nature.map_reset.connect(reset_sky)
	for i in 48:
		var h := i/47.0
		bands.append(Vector2(smoothstep(0,0.68,h),0.46*exp(-48*(h-0.37)*(h-0.37))))
	for i in 87:
		stars.append(Vector2(fposmod(i*0.618,1),fposmod(i*i*0.137,0.64)))
	for id in 10:
		for band in 3:
			for j in range(-4,5):
				var r := 5+(1.0-absf(j)/5.0)*(15+8*sin(id*4.3+j*1.6))
				var offset := Vector2(j*11+band*1.2,-r*0.65-band*2.5)
				var half_size := Vector2.ONE*(r-band*0.9)
				cloud_rects.append(Rect2(offset-half_size,half_size*2))
	# Rain and snow share the same fixed slots, including during weather changes.
	precipitation.particles.resize(ceili(MAX_DROPS*MAX_DENSITY))
	for i in precipitation.particles.size():
		var depth := fposmod(i*0.75488,1.0)
		precipitation.particles[i] = Vector4(depth,lerpf(140,310,depth),fposmod(i*0.618034,1.0),fposmod(i*i*0.020947,1.0))
	for layer in 2:
		var strip := Node2D.new()
		strip.draw.connect(paint_ridges.bind(layer))
		add_child(strip)
		ridges.append(strip)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.96, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1,1,1,0)])
	var disc := GradientTexture2D.new()
	disc.width = 96
	disc.height = 96
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	disc.gradient = gradient
	cloud_disc = disc

func disc_at(center: Vector2, radius: float, color: Color):
	var half_size := Vector2.ONE * radius
	draw_texture_rect(cloud_disc, Rect2(center-half_size,half_size*2),false,color)

func _draw():
	if nature.surface.is_empty():
		for strip in ridges:
			strip.hide()
		return
	var screen := get_canvas_transform().affine_inverse() * get_viewport_rect()
	if screen.end.y <= 800:
		for strip in ridges:
			strip.hide()
	hidden_view = Rect2()
	var limit := 800 if screen.position.y >= 800 else cover_limit(screen)
	if screen.position.y >= 800 or (screen.position.y >= limit and nature.get_parent().journey.current not in [6,7,9]):
		hidden_view = screen
		nature.water.water_material.set_shader_parameter("sky_light",Vector4.ZERO)
		if screen.position.y < 800:
			draw_rect(screen,Color("#352c39"))
		if screen.end.y > 800:
			draw_cavern(screen)
		return
	var wet: bool = nature.weather_visible and nature.weather and screen.position.y < 800 and nature.get_parent().journey.current not in [6,7,9]
	if wet:
		start_precipitation(screen,nature.clock,limit)
	var start := screen.position
	var size := screen.size
	var time: float = nature.clock
	var sun: float = nature.daylight
	var storm: float = nature.wind * 0.38
	var top := Color("#233261").lerp(Color("#317fc6"),sun).lerp(Color("#41536e"),storm)
	var dusk := 4*sun*(1-sun)
	var dawn: bool = nature.hour < 12
	var amber := Color("#ffc481") if dawn else Color("#ff8552")
	var bottom := Color("#636194").lerp(Color("#c9f1fb"),sun).lerp(amber,dusk)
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
	top = top.lerp(Color("#776bb7") if dawn else Color("#58458e"),dusk*(1-storm))
	var route = nature.get_parent().journey
	if route.current:
		top = Color(route.D.SKY_COLORS[route.current]).darkened((1-sun)*0.45)
		bottom = top.lightened(0.12 if route.current in [7,9] else 0.52)
	for i in 48:
		var band := top.lerp(bottom,bands[i].x)
		band = band.lerp(Color("#ff899e") if dawn else Color("#f25770"),dusk*(1-storm)*bands[i].y)
		draw_rect(Rect2(start+Vector2(0,size.y*i/48),Vector2(size.x,size.y/48+1)),band)
	if route.current in [7,9]:
		sun = 0.0
	if sun < 1:
		for i in int([36,64,87][nature.graphics_quality]):
			var star := start+size*stars[i]
			disc_at(star,0.85,Color(1,1,1,1-sun))
	var arc := fposmod(nature.hour-6,12)/12
	var orb := start+size*Vector2(0.14+0.72*arc,0.39-0.21*sin(arc*PI))
	var scale_factor := clampf(size.y / 360.0, 0.65, 2.4)
	var daytime: bool = nature.hour >= 6 and nature.hour < 18
	var glow := Color("#ffd978").lerp(Color("#ff7946"), dusk) if daytime else Color("#abdfff")
	var radius := scale_factor * (17 if daytime else 12)
	var water: ShaderMaterial = nature.water.water_material
	water.set_shader_parameter("sky_light",Vector4(orb.x,1.0/radius,1.0-storm,dusk*0.10))
	water.set_shader_parameter("reflection",glow)
	for i in range(18, 0, -1):
		disc_at(orb, radius * (1 + i * 0.26), Color(glow, (0.055 - i*0.0025)*(1-storm)))
	draw_circle(orb, radius, glow.lerp(top, storm), true, -1, true)
	var core := Color("#fffde2") if daytime else Color("#e8faff")
	draw_circle(orb + Vector2.UP * radius * 0.06, radius * 0.89, core.lerp(top, storm), true, -1, true)
	if not daytime:
		draw_circle(orb + Vector2(-4, 3)*scale_factor, radius*0.19, Color("#b5cbe6"))
		draw_circle(orb + Vector2(3, -4)*scale_factor, radius*0.13, Color("#b5cbe6"))
	if route.current in [6,7,9]:
		return
	var span := size.x + 240 * scale_factor
	var shade := Color("#454974").lerp(Color("#b1cfe5"), sun).lerp(Color("#36455e"), storm)
	var light := Color("#868ab1").lerp(Color("#fffef6"), sun).lerp(Color("#ffbb93"), dusk*0.7).lerp(Color("#657892"), storm)
	for layer in 2:
		for i in int([2,4,5][nature.graphics_quality]):
			var id := i + layer * 5
			var x := fposmod(span*(i*0.2 + layer*0.11) - nature.cloud_drift*(3+layer*5+i%2) - start.x*(0.05+layer*0.07), span)
			var y := size.y * (0.09 + fposmod(id*0.137, 0.32))
			if start.y+y-100 >= limit:
				continue
			var zoom := scale_factor * (0.46 + layer*0.36 + 0.19*sin(id*7.1))
			var local_x := x-120*scale_factor
			if local_x+80*zoom >= 0 and local_x-80*zoom <= size.x:
				draw_cloud(start+Vector2(local_x,y),zoom,id,shade,light)
	draw_horizon(screen,bottom,sun,storm)
	for layer in 2:
		var baseline := size.y*(0.52+layer*0.12)
		if start.y+baseline-25 >= limit:
			break
		var points := PackedVector2Array()
		var spacing := maxi(8,ceili(6.0/get_canvas_transform().x.length()))
		for x in range(-10,int(size.x)+spacing+10,spacing):
			var t := x+start.x*(0.12+0.16*layer)
			var y := baseline+sin(t*0.024)*18+sin(t*0.053)*7
			points.append(start+Vector2(x,y))
		points.append(screen.end+Vector2(12,1))
		points.append(Vector2(start.x-10,screen.end.y+1))
		draw_colored_polygon(points,bottom.lerp(Color("#265667"),0.35+0.24*layer))
	draw_treeline(screen,bottom,limit)
	var left := maxi(0,floori(start.x))
	var right := mini(nature.surface.size(),ceili(screen.end.x))
	if nature.weather_visible and nature.flash > 0.08:
		var seed_id := int(nature.next_bolt*1000)
		var bolt := start+Vector2(size.x*(0.25+seed_id%50*0.01),0)
		for i in 16:
			var offset := hash(Vector2i(i,seed_id))%101-50
			var target := bolt+Vector2(offset*size.x*0.00072,size.y/23)
			draw_line(bolt,target,Color(0.68,0.79,1,0.24),6,true)
			draw_line(bolt,target,Color.WHITE,2)
			if i in [3,7,10]:
				var branch := bolt
				for k in 5:
					var fork := branch+Vector2((1 if i%2 else -1)*(5+4*sin(i+k)),size.y/34)
					draw_line(branch,fork,Color(0.8,0.9,1,1-k*0.16),1,true)
					branch = fork
			bolt = target
	if wet:
		draw_precipitation(screen,time,limit)
	# Hinter dem Untergrund bleibt auch bei offenen Stollen ein Felsprofil.
	var banks: Array = nature.generator.banks.filter(func(r): return r.position.x < right and r.end.x > left)
	var stride := 6 if get_canvas_transform().x.length() < 0.8 else 3
	for x in range(floori(float(left)/stride)*stride,right,stride):
		var y: int = nature.terrain.surface_height(x)+9
		for bank in banks:
			if x >= bank.position.x and x < bank.end.x:
				y = maxi(y, mini(nature.surface[x], bank.position.y)+9)
				break
		if y < screen.end.y:
			draw_rect(Rect2(x,y,stride,screen.end.y-y+1),Color("#352c39"))
	if screen.end.y > 800:
		draw_cavern(screen)

# Stable world-space silhouettes, scrolling at a fraction of camera speed.
const Batch = preload("res://environment/canvas_batch.gd")
var mountain_mesh: ArrayMesh
var mountain_style := []
var mountain_range := Vector2.ZERO
var forest_mesh: ArrayMesh
var forest_style := []
var forest_range := Vector2.ZERO

func draw_horizon(screen: Rect2, haze: Color, sun: float, storm: float):
	var shadow := haze.lerp(Color("#43557e"),0.38+storm*0.13)
	var face := shadow.lerp(haze,0.42)
	var frost := Color("#d9eff6").lerp(haze,0.42+storm*0.35)
	var shift := screen.position.x*0.065
	var style := [screen.size.y,nature.terrain.map_seed,nature.terrain.profile,nature.season(),
		shadow.to_rgba32(),face.to_rgba32(),frost.lerp(shadow,0.35*(1-sun)).to_rgba32()]
	if mountain_style != style or shift < mountain_range.x or shift+screen.size.x > mountain_range.y:
		mountain_style = style
		mountain_range = Vector2(shift-256,shift+screen.size.x+256)
		mountain_mesh = build_horizon(screen,shadow,face,frost,sun)
	draw_mesh(mountain_mesh,null,Transform2D(0,screen.position-Vector2(shift,0)))

func build_horizon(screen: Rect2,shadow: Color,face: Color,frost: Color,sun: float) -> ArrayMesh:
	var batch := Batch.new()
	var height := screen.size.y
	for j in range(floori(mountain_range.x/122)-2,ceili(mountain_range.y/122)+2):
		var code := hash(Vector2i(j,nature.terrain.map_seed))
		var foot := Vector2(j*122,height*0.75)
		var peak := foot+Vector2(code%43-21,-height*(0.27+(code%14)*0.01))
		var left := foot+Vector2.LEFT*126
		var right := foot+Vector2.RIGHT*143
		var ridge := peak.lerp(right,0.54)+Vector2(-46,0)
		batch.polygon([left,peak,right],shadow)
		batch.quad(left,peak,ridge,foot,face)
		if nature.season() == 3 or (code%3 == 0 and nature.terrain.profile not in [Worlds.DESERT,Worlds.WEST]):
			var cap := 0.34 if nature.season() == 3 else 0.17
			batch.polygon([left.lerp(peak,1-cap),peak,peak.lerp(right,cap),peak.lerp(ridge,cap),peak+Vector2(-7,height*cap*0.42)],frost.lerp(shadow,0.35*(1-sun)))

	return batch.bake()

func draw_treeline(screen: Rect2, haze: Color, limit: int):
	# Unterhalb der Felsabdeckung ist die ganze Silhouette verdeckt.
	if screen.position.y + screen.size.y*0.59 - 64 >= limit or nature.terrain.profile in [Worlds.DESERT,Worlds.WEST,Worlds.OCEAN]:
		return
	var shade := haze.lerp(Color("#163e49"),0.72)
	var season: int = nature.season()
	if season == 2:
		shade = shade.lerp(Color("#945732"),0.48)
	var shift := screen.position.x*0.46
	var distant := get_canvas_transform().x.length() < 0.8
	var style := [screen.size.y,nature.terrain.map_seed,season,distant,shade.to_rgba32(),haze.to_rgba32()]
	if forest_style != style or shift < forest_range.x or shift+screen.size.x > forest_range.y:
		forest_style = style
		forest_range = Vector2(shift-192,shift+screen.size.x+192)
		forest_mesh = build_forest(screen,shade,haze,season,distant)
	draw_mesh(forest_mesh,cloud_disc,Transform2D(0,screen.position-Vector2(shift,0)))

func build_forest(screen: Rect2,shade: Color,haze: Color,season: int,distant: bool) -> ArrayMesh:
	var batch := Batch.new()
	for j in range(floori(forest_range.x/13)-2,ceili(forest_range.y/13)+2):
		var code := hash(Vector2i(j,nature.terrain.map_seed))
		var x := j*13
		var y := screen.size.y*0.59+sin(j*0.23)*12+cos(j*0.37)*7
		var foot := Vector2(x,y)
		var h := 14+code%29
		batch.rect(Rect2(foot-Vector2(7,0),Vector2(14,maxf(0,screen.size.y-y))),shade)
		var crown := foot+Vector2((code>>6)%7-3,0)
		var ink := shade.lerp(haze,0.04*((code>>4)%3))
		if distant:
			if code%4 == 0 and season != 3:
				batch.disc(crown+Vector2(0,-h*0.36),h*0.45,ink)
			else:
				batch.polygon([crown+Vector2(0,-h),crown+Vector2(11,2),crown+Vector2(-11,2)],ink)
			continue
		if code%4 == 0 and season != 3:
			batch.disc(crown+Vector2(0,-h*0.4),h*0.42,ink)
			batch.disc(crown+Vector2(6,-h*0.32),h*0.34,ink)
			batch.disc(crown+Vector2(-5,-h*0.24),h*0.36,ink)
		else:
			var width := 7.0+(code>>8)%6
			var outline := PackedVector2Array([crown+Vector2(0,-h)])
			for side in [1,-1]:
				for k in range(3):
					var row: int = k if side == 1 else 2-k
					var edge := crown+Vector2(side*width*(0.6+row*0.2),-h*(2-row)*0.27+1)
					if side == -1 and row < 2:
						outline.append(edge+Vector2(4,0))
					outline.append(edge)
					if side == 1 and row < 2:
						outline.append(edge-Vector2(4,0))
			batch.polygon(outline,ink)
	return batch.bake()

# Distant limestone ridges move more slowly than the playable terrain.
func draw_cavern(screen: Rect2):
	var depth := smoothstep(900,4000,screen.get_center().y)
	var fade := smoothstep(750,990,screen.get_center().y)
	var base := Color("#352c39").lerp(Color("#27394d").lerp(Color("#462634"),depth),fade)
	var top := maxf(screen.position.y,800)
	draw_rect(Rect2(screen.position.x,top,screen.size.x,screen.end.y-top),base)
	# Ohne Kontrast sind die Felsrippen exakt gleichfarbig wie der Hintergrund.
	if fade == 0.0:
		for strip in ridges:
			strip.hide()
		return
	var segments := 6 if get_canvas_transform().x.length() < 0.8 else 16
	for layer in 2:
		var shift := screen.position * (0.78-layer*0.26)
		var shade := base.darkened((0.26+layer*0.23)*fade)
		# Lokale Geometrie verschiebt sich mit der Parallaxe. Erst am Rand
		# des Puffers oder bei Farb- und Zoomwechseln neu zeichnen.
		var strip := ridges[layer]
		strip.position = shift
		strip.show()
		var local := Rect2(screen.position-shift,screen.size)
		var cut := 800.0-shift.y if top < 1100 else -10000.0
		var style := [nature.terrain.map_seed,segments,shade.to_rgba32(),snappedf(fade,0.01),cut]
		if ridge_styles[layer] != style or not ridge_views[layer].encloses(local):
			ridge_views[layer] = local.grow(160)
			ridge_styles[layer] = style
			strip.queue_redraw()

func paint_ridges(layer: int):
	if ridge_styles[layer].is_empty():
		return
	var strip := ridges[layer]
	var screen: Rect2 = ridge_views[layer]
	var top := screen.position.y
	var style: Array = ridge_styles[layer]
	var segments: int = style[1]
	var shade := Color.hex(style[2])
	var fade: float = style[3]
	var cut: float = style[4]
	var spacing := 108+layer*48
	var first := floori(screen.position.x/spacing)-1
	var last := ceili(screen.end.x/spacing)
	for i in range(first,last):
		var code := hash(Vector3i(i,layer,nature.terrain.map_seed))
		var x := i*spacing
		var width := spacing*(0.14+(code%28)*0.01)
		var mid := floorf(screen.get_center().y/200)*200+code%193
		var bands := ceili(screen.size.y/400)+1
		for j in range(-bands,bands+1):
			var y := mid+j*200
			if y < top-100 or y > screen.end.y+100:
				continue
			var a := Vector2(x,maxf(cut,y-104))
			var b := Vector2(x,y+104)
			if y <= cut:
				continue
			var left := PackedVector2Array()
			var right := PackedVector2Array()
			var ridge := PackedVector2Array()
			for k in segments+1:
				var t := float(k)/segments
				var point := a.lerp(b,t)
				var phase := point.y
				var noise := sin(phase*0.19+i)+0.4*sin(phase*0.57)
				point.x += sin(phase*0.035+i)*width*0.31
				var span := width*(1.0-0.65*sin(t*PI)+0.10*noise)
				left.append(point-Vector2.RIGHT*span)
				right.append(point+Vector2.RIGHT*span*(0.88-0.14*noise))
				ridge.append(point-Vector2.RIGHT*span*0.56)
			right.reverse()
			ridge.reverse()
			strip.draw_colored_polygon(left+right,shade)
			strip.draw_colored_polygon(left+ridge,shade.lightened(0.045*fade))

func draw_cloud(origin: Vector2, zoom: float, id: int, shade: Color, light: Color):
	# Draw each entire silhouette before the next highlight to keep a shared shadow.
	draw_set_transform(origin,0,Vector2(zoom,zoom*0.76))
	for band in 3:
		var tint := shade.lerp(light,[0.0,0.55,1.0][band])
		var first := id*27+band*9
		for j in range(first,first+9):
			draw_texture_rect(cloud_disc,cloud_rects[j],false,tint)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func start_precipitation(view: Rect2, time: float, limit: int):
	var density := clampf(view.get_area()/225000.0,0.65,MAX_DENSITY)
	var count := roundi(density * (250 if nature.weather == 1 else MAX_DROPS)*minf(nature.wind,1)*nature.get_parent().particle_density)
	var breeze: float = nature.wind_at(view.get_center().x)
	nature.prepare_weather()
	var first := clampi(floori(view.position.x),0,nature.surface.size())
	var end := clampi(ceili(view.end.x),first,nature.surface.size())
	var work := precipitation.compute.bind(view,time,limit,count,breeze,nature.cloud_drift,first,
		nature.surface.slice(first,end),nature.weather_biomes.slice(first,end),nature.weather_snow.duplicate())
	if count >= 200 and OS.get_processor_count() >= 3:
		precipitation.task = WorkerThreadPool.add_task(work,true,"Precipitation")
	else:
		work.call()

func draw_precipitation(_view: Rect2, _time: float, _limit: int):
	# Horizon, trees and clouds were drawn while the pool computed the drops.
	precipitation.finish()
	for flake in precipitation.flakes:
		disc_at(Vector2(flake.x,flake.y),0.7+flake.z,Color(1,1,1,0.5+flake.z*0.5))
	if not precipitation.rain.is_empty():
		draw_multiline_colors(precipitation.rain,precipitation.rain_colors,1.0)

extends Node2D

# Einmal in dreifacher Auflösung zeichnen, danach nur die passenden
# Ausschnitte zusammensetzen. Die Varianten bleiben unabhängig vom Kartenseed.
const G = preload("res://data/goods.gd").ItemType
const CROPS := [G.BEEREN,G.GETREIDE,G.HEILKRAUT,G.ELIXIER,G.LEUCHTPILZ,G.FROSTBLUME]
const FLOWERS := [Color("#ff5262"),Color("#ff963e"),Color("#ff65a4")]
const CELL := Vector2(32,48)
const ROOT := Vector2(16,42)
const SCALE := 3
const TRUNK := 9
const ARM := TRUNK+15
const BLOOM := ARM+7
var sheet: Texture2D

func setup(parent: Node):
	var viewport := SubViewport.new()
	viewport.size = Vector2i(CELL*Vector2(8,5)*SCALE)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(viewport)
	viewport.add_child(self)
	sheet = viewport.get_texture()

func origin(index: int) -> Vector2:
	return Vector2(index%8,index/8)*CELL

func _draw():
	for i in BLOOM+FLOWERS.size():
		draw_set_transform((origin(i)+ROOT)*SCALE,0,Vector2.ONE*SCALE)
		if i < 3:
			draw_crop(-1,3+i*3)
		elif i < TRUNK:
			draw_crop(CROPS[i-3],12)
		elif i < ARM:
			cactus_stem(Vector2.ZERO,20+i-TRUNK,3)
		elif i < BLOOM:
			cactus_stem(Vector2.ZERO,9+i-ARM,2)
		else:
			draw_bloom(FLOWERS[i-BLOOM])

func stamp(canvas: Node2D, index: int, p: Vector2, extent: Rect2):
	var source := Rect2((origin(index)+ROOT+extent.position)*SCALE,extent.size*SCALE)
	canvas.draw_texture_rect_region(sheet,Rect2(p+extent.position,extent.size),source)

func plant(canvas: Node2D, p: Vector2, kind: int, stage: int):
	var index := stage if stage < 3 else 3+CROPS.find(kind)
	stamp(canvas,index,p,Rect2(-13,-21,26,27))

func draw_crop(kind: int,h: int):
	var base := Vector2.ZERO
	var ripe := kind >= 0
	for i in [-1,0,1]:
		var tip := base + Vector2(i*5,-h+absi(i)*3)
		draw_line(base,tip,Color("#376338"),2)
		draw_circle(tip+Vector2.DOWN*2,2.4,Color("#82ba45"))
		if not ripe:
			continue
		match kind:
			G.ELIXIER:
				for side in [-1,1]:
					draw_circle(tip+Vector2(side*2,-2),3,Color("#ce6be7"))
				draw_circle(tip,2,Color("#ffce60"))
			G.LEUCHTPILZ:
				draw_circle(tip,6,Color(0.1,1,0.9,0.24))
				draw_circle(tip,3,Color("#5fffe3"))
				draw_circle(tip+Vector2.UP,1,Color.WHITE)
			G.FROSTBLUME:
				for j in 6:
					draw_circle(tip+Vector2.RIGHT.rotated(j*TAU/6)*3,1.7,Color("#88e8ff"))
				draw_circle(tip,2,Color.WHITE)
			G.BEEREN:
				draw_circle(tip,3,Color("#8b2846"))
				draw_circle(tip-Vector2.ONE,2,Color("#ff6269"))
			G.GETREIDE:
				draw_line(tip,tip+Vector2(i,-6),Color("#f9bd40"),3)
				draw_line(tip,tip+Vector2(-2,-4),Color("#fff08b"),1)
			G.HEILKRAUT:
				for side in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
					draw_circle(tip+side*2,1.6,Color("#ecffeb"))
				draw_circle(tip,1.3,Color("#ffbb47"))

func draw_bloom(flower: Color):
	var bloom := Vector2.ZERO
	for i in 5:
		draw_circle(bloom+Vector2.RIGHT.rotated(i*TAU/5)*2,1.8,flower)
	draw_circle(bloom,1.4,Color("#ffe98c"))

func cactus_stem(base: Vector2, height: int, radius: int):
	var top := base-Vector2(0,height)
	draw_circle(top,radius+0.5,Color("#174b41"))
	draw_rect(Rect2(top-Vector2(radius,0),Vector2(radius*2+1,height)),Color("#174b41"))
	draw_rect(Rect2(top-Vector2(radius-1,1),Vector2(radius*2-1,height)),Color("#418854"))
	draw_line(top+Vector2(-1,-1),base+Vector2(-1,-1),Color("#9ad46b"),1.4)
	for j in range(2,height-1,4):
		var side := 1 if j%8 == 2 else -1
		var tip := top+Vector2(side*radius,j)
		draw_line(tip,tip+Vector2(side*1.6,-1.3),Color("#ffebaf"),0.8,true)
		draw_circle(top+Vector2(1,j),0.55,Color("#f9eb98"))

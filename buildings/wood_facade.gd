extends RefCounted

# Only two immutable meshes. Signs, smoke, expansions and themed skins stay separate.
static var facades := {}

static func get_mesh(workshop: bool) -> ArrayMesh:
	if facades.has(workshop):
		return facades[workshop]
	var batch := preload("res://environment/canvas_batch.gd").new()
	var timber := Color("#67462F")
	var plank := Color("#98663C")
	var width := 36 if workshop else 32
	if not workshop:
		batch.rect(Rect2(-34,-3,68,3),Color("#44352A"))
	batch.rect(Rect2(-width,-36,width*2,36),Color("#A57849"))
	for y in range(-36,0,5):
		batch.line(Vector2(-width,y),Vector2(width,y),Color("#805333"),1)
	for x in [-width,width-4]:
		batch.rect(Rect2(x,-36,4,36),timber)
	if workshop:
		batch.rect(Rect2(19,-63,9,30),Color("#777B80"))
		batch.rect(Rect2(17,-65,13,4),Color("#50555B"))
	var left := Vector2(-width-6,-34)
	var right := Vector2(width+6,-34)
	var peak := Vector2(0,-58)
	batch.polygon([left,peak,right],timber)
	batch.line(left,peak,plank,3)
	batch.line(peak,right,plank,3)
	if workshop:
		batch.rect(Rect2(-12,-27,24,27),Color("#44352A"))
		batch.rect(Rect2(-10,-13,20,4),plank)
		for x in [-8,5]:
			batch.rect(Rect2(x,-9,3,9),timber)
		batch.rect(Rect2(-6,-17,12,4),Color("#777B80"))
		batch.rect(Rect2(-3,-13,6,3),Color("#50555B"))
	else:
		batch.rect(Rect2(-11,-25,22,25),timber)
		batch.rect(Rect2(-8,-22,16,22),Color("#302820"))
	for x in ([-28,18] if workshop else [-25,15]):
		batch.rect(Rect2(x,-25,10,12),timber)
		batch.rect(Rect2(x+2,-23,6,8),Color("#7098AA"))
		batch.line(Vector2(x+5,-23),Vector2(x+5,-15),timber,1)
		batch.line(Vector2(x+2,-19),Vector2(x+8,-19),timber,1)
	var sign := 24 if workshop else 16
	batch.rect(Rect2(-sign,-35,sign*2,9),Color("#D6A579"))
	facades[workshop] = batch.bake()
	return facades[workshop]

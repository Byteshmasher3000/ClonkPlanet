extends SceneTree

const Pages = preload("res://environment/terrain_pages.gd")

func _initialize():
	var lazy = Pages.new()
	var eager = Pages.new()
	lazy.reset(4185)
	eager.reset(4185)
	lazy.planning = true
	var center := Vector2i(12800,8192)
	for dx in range(-40,41):
		for pages in [lazy,eager]:
			pages.column(center.x+dx,8160,8200,1)
			pages.column(center.x+dx,8180,8184,3)
	lazy.plan_hollow(center,63,45)
	for dx in range(-63,64):
		var h := roundi(45*sqrt(1.0-pow(float(dx)/63,2)))
		eager.column(center.x+dx,8192-h,8193+h,0,true)
	for pages in [lazy,eager]:
		pages.column(12800,8192,8210,3)
	lazy.finish_planning()
	var restored = Pages.new()
	restored.reset(4185,lazy.snapshot().blocks)
	var keys := [Vector2i(99,63),Vector2i(100,63),Vector2i(99,64),Vector2i(100,64)]
	for key in keys:
		var data = eager.page(key)
		for j in Pages.CELLS:
			assert(lazy.read(key.x*128+j%128,key.y*128+j/128) == data[j])
	assert(lazy.pages.is_empty())
	keys.reverse()
	for key in keys:
		assert(restored.page(key) == eager.page(key))
	print("PASS deferred terrain 65536 cells")
	quit()

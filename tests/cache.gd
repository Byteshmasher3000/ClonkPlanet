extends SceneTree

const Pages = preload("res://environment/terrain_pages.gd")

func _initialize():
	var pages = Pages.new()
	pages.reset(4185)
	var before := OS.get_static_memory_usage()
	for y in range(0,Pages.HEIGHT,64):
		for x in range(0,Pages.WIDTH,60):
			pages.sample(x,y)
	var delta := OS.get_static_memory_usage()-before
	print("map KiB=",delta/1024)
	pages.stream(Rect2i(0,0,24,16))
	for y in 16:
		for x in 24:
			pages.page(Vector2i(x,y))
	pages.put(0,2560,19)
	for i in 550:
		pages.page(Vector2i(i%100,20+i/100))
	print("resident=",pages.pages.size())
	assert(pages.pages.size() <= Pages.CACHE)
	assert(pages.read(0,2560) == 19)
	assert(delta < 1048576)
	var water = preload("res://environment/water_pages.gd").new()
	for i in 1500:
		var key := Vector2i(i%150,30+i/150)
		var window := Rect2i(key,Vector2i(12,8))
		pages.stream(window)
		water.stream(window)
		pages.page(key)
		water.add(key*128)
		assert(pages.pages.size() <= Pages.CACHE)
	for i in 80:
		pages.stream(Rect2i(0,0,12,8))
		water.stream(Rect2i(0,0,12,8))
	print("remote terrain=",pages.remote.size()," water=",water.remote.size())
	assert(pages.remote.size() <= 32 and water.remote.size() <= 8)
	assert(water.size() == 1500 and water.has(Vector2i(0,30*128)))
	assert(pages.read(0,2560) == 19)
	print("PASS cache")
	quit()

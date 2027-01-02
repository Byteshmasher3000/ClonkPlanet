extends SceneTree

const Pages = preload("res://environment/terrain_pages.gd")
const Rain = preload("res://environment/precipitation.gd")

func _initialize():
	var window := Rect2i(99,60,16,10)
	for seed_id in [4185,8913]:
		var serial = Pages.new()
		var parallel = Pages.new()
		for p in [serial,parallel]:
			p.reset(seed_id)
			p.planning = true
			p.column(12800,8100,8110,3)
			p.plan_hollow(Vector2i(12860,8192),50,45)
			p.finish_planning()
			p.put(12800,8192,19)
			p.stream(window.grow(1))
		var start := Time.get_ticks_usec()
		for y in range(60,70):
			for x in range(99,115):
				serial.page(Vector2i(x,y))
		var elapsed := Time.get_ticks_usec()-start
		start = Time.get_ticks_usec()
		var built = parallel.prepare_window(window)
		print("blocks=",built," serial_us=",elapsed," parallel_us=",Time.get_ticks_usec()-start)
		if OS.get_processor_count() >= 3:
			assert(built == 159)
		for key in serial.pages:
			assert(parallel.page(key) == serial.pages[key])
		assert(parallel.read(12800,8192) == 19)
		assert(parallel.prepare_window(window) == 0)
	var job := Rain.new()
	for i in 400:
		job.particles.append(Vector4(0.7,200,i/400.0,0.2))
	var ground := PackedInt32Array()
	ground.resize(960)
	ground.fill(450)
	var biomes := PackedByteArray()
	biomes.resize(960)
	biomes.fill(0)
	for i in range(480,960):
		biomes[i] = 1
	var work := job.compute.bind(Rect2(0,0,960,540),0,450,400,1,0,0,ground,biomes,PackedByteArray([0,1]))
	work.call()
	var rain := job.rain.duplicate()
	var snow := job.flakes.duplicate()
	assert(not rain.is_empty() and not snow.is_empty())
	job.rain.clear()
	job.flakes.clear()
	job.task = WorkerThreadPool.add_task(work)
	job.finish()
	assert(job.rain == rain and job.flakes == snow)
	print("PASS threads")
	quit()

extends "res://tests/fps_large.gd"

func run():
	assert(DisplayServer.get_name() != "headless")
	var file := FileAccess.open("res://build/frames.csv",FileAccess.WRITE)
	file.store_line("pid,sec,frames,elapsed_us,slow20,water,pages")
	var start := Time.get_ticks_usec()
	var prev := start
	var tick := start
	var frames := 0
	var slow := 0
	var second := 1
	while second <= 300:
		var t := (prev-start)/1000000.0
		var phase := fmod(t,60.0)
		var x := 100+int(780*clampf(phase-10,0,30))
		cam.zoom = Vector2.ONE*(0.65 if phase < 10 else 1.5)
		var point := Vector2(x,n.surface[x]-15)
		if phase >= 40 and phase < 50:
			point = Vector2(18529,7950)
		elif phase >= 50:
			point = Vector2(19150,460)
		place(point)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames += 1
		if now-prev > 20000:
			slow += 1
		prev = now
		if now-start >= second*1000000:
			file.store_line("%d,%d,%d,%d,%d,%d,%d" % [OS.get_process_id(),second,frames,now-tick,slow,water.water_pixels.size(),world.terrain.materials.pages.size()])
			file.flush()
			second += 1
			tick = now
			frames = 0
			slow = 0
	file.close()
	print("DONE 300 s")
	get_tree().quit()

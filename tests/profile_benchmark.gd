extends "res://tests/fps_large.gd"

var uncapped := "--uncapped" in OS.get_cmdline_user_args()
var reference := "--draw-reference" in OS.get_cmdline_user_args()
var prefix := "res://build/uncapped-" if uncapped else "res://build/profile-"
const DURATION := 4.0
@onready var saver = $"../HUD".power_saver

func _ready():
	call_deferred("run")

func mark(value: String):
	var file := FileAccess.open(prefix+"phase.txt",FileAccess.WRITE)
	file.store_string(value)
	file.close()

func drive(scene: String, seconds: float):
	var x := 300
	if scene == "Travel":
		x = 12300+int(900*seconds)
	elif scene == "Buildings":
		x = 6450
	place(Vector2(x,n.surface[x]-15))
	n.hour = 12.0

func trial(scene: String, level: int, repeat: int):
	saver.settings = saver.preset(level)
	saver.apply_graphics()
	saver.idle_time = 0.0
	n.weather = 2 if scene == "Storm" else 0
	n.remaining = 300
	n.wind = float(n.weather)
	n.next_bolt = 2.5
	cam.zoom = Vector2.ONE*(1.5 if scene == "Travel" else 0.65)
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec()-start < 1000000:
		drive(scene,0)
		await RenderingServer.frame_post_draw
	var key := "%s-%d-%d" % [scene,level,repeat]
	mark(key)
	var times := PackedInt64Array()
	var calls := 0
	var last := Time.get_ticks_usec()
	start = last
	while last-start < DURATION*1e6:
		drive(scene,(last-start)/1e6)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		times.append(now-last)
		last = now
	mark("idle")
	if uncapped and (Engine.max_fps != 0 or saver.is_processing() or DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED):
		push_error("Unexpected frame limiter in "+key)
		get_tree().quit(3)
		return
	times.sort()
	var fps := times.size()*1e6/(last-start)
	var p95 := times[ceili(times.size()*0.95)-1]/1000.0
	print("RESULT ",key," fps=",snappedf(fps,0.1)," p95=",p95," cap=",Engine.max_fps," state=",saver.state," buildings=",get_tree().get_nodes_in_group("buildings").size())
	readings.append("%s,%d,%d,%.3f,%.3f,%.3f,%d,%d,%.2f" % [key,level,repeat,fps,p95,times[-1]/1000.0,Engine.max_fps,get_tree().get_nodes_in_group("buildings").size(),float(calls)/times.size()])
	if level == 2 and repeat == 0:
		get_viewport().get_texture().get_image().save_png(prefix+scene+".png")

func run():
	if reference:
		prefix = "res://build/before-rendering/reference-"
	if DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if uncapped:
		saver.set_process(false)
		saver.restore()
		Engine.max_fps = 0
		saver.state = "uncapped"
	print("DEVICE ",RenderingServer.get_video_adapter_name()," viewport=",get_viewport().get_texture().get_size()," world=",world.terrain.WIDTH,"x",world.terrain.HEIGHT," seed=",world.terrain.map_seed)
	readings.append("key,profile,round,fps,p95_ms,max_ms,cap,buildings,draw_calls")
	for scene in ["Wide","Travel","Storm","Buildings"]:
		if scene == "Buildings":
			n.weather = 0
			for i in 80:
				if i%2:
					world.spawn_warehouse(2500+i*100)
				else:
					world.spawn_workshop(2500+i*100)
			await get_tree().create_timer(2.0).timeout
		for repeat in 2:
			for level in ([0,1,2] if repeat == 0 else [2,1,0]):
				await trial(scene,level,repeat)
		var out := FileAccess.open(prefix+"frames.csv",FileAccess.WRITE)
		out.store_string("\n".join(readings))
		out.close()
	print("PASS profile benchmark")
	get_tree().quit()

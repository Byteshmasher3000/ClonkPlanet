extends Node

@onready var world = get_parent()
@onready var hero = $"../Player"
@onready var cam = $"../Player/Camera2D"
@onready var n = $"../Nature"
@onready var water = $"../Water"
var readings := PackedStringArray()

func _enter_tree():
	SaveManager.set_process(false)
	Worlds.choose(Worlds.MIXED,4185)
	$"../Terrain".map_seed = Worlds.map_seed
	$"../Terrain".variation = Worlds.variation
	seed(4185)

func _ready():
	# Benchmark scenes explicitly control the frame cap.
	$"../HUD".power_saver.set_process(false)
	$"../HUD".power_saver.restore()
	call_deferred("run")

func place(pos: Vector2):
	hero.position = pos
	hero.velocity = Vector2.ZERO
	hero.invulnerable_timer = 5
	cam.reset_smoothing()
	cam.force_update_scroll()

func sample(label: String, origin: Vector2, duration: float, cap: int):
	Engine.max_fps = cap
	place(origin)
	if label == "Flow":
		for x in range(18800,19300):
			for y in range(80,100):
				water.add_water(x,y)
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec()-start < 650000:
		place(origin)
		await RenderingServer.frame_post_draw
	var last := Time.get_ticks_usec()
	start = last
	var frames := 0
	var worst := 0
	while last-start < duration*1000000:
		var s := (last-start)/1000000.0
		var point := origin
		if label == "Travel":
			var x := 12300+int(900*s)
			point = Vector2(x,n.surface[x]-15)
		if label == "Flow":
			for x in range(19000,19070):
				water.add_water(x,100)
		place(point)
		await RenderingServer.frame_post_draw
		var stamp := Time.get_ticks_usec()
		var dt := stamp-last
		worst = maxi(worst,dt)
		last = stamp
		frames += 1
		readings.append("%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d" % [label,cap,dt,Performance.get_monitor(Performance.TIME_PROCESS)*1e6,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1e6,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),water.active_pixels.size(),water.chunk_textures.size(),world.terrain.sprites.size(),point.x,point.y])
	print("RESULT ",label," cap=",cap," fps=",snappedf(frames*1000000.0/(last-start),0.1)," n=",frames," max_us=",worst," waterTextures=",water.chunk_textures.size())

func run():
	print("DEVICE ",RenderingServer.get_video_adapter_name()," driver=",DisplayServer.get_name()," size=",DisplayServer.window_get_size()," viewport=",get_viewport().get_texture().get_size()," zoom=",cam.zoom," water=",water.water_pixels.size())
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	readings.append("scene,cap,us,process_us,physics_us,calls,active,textures,terrain,x,y")
	var cave := Vector2.ZERO
	for r in world.terrain.depths.rooms:
		if r.k == n.caves.Deep.SPORE and r.p.x > 18000 and r.p.y > 6144:
			cave = Vector2(r.p)-Vector2(0,12)
			break
	assert(cave.y > 6144)
	print("CAVE ",cave)
	var args := OS.get_cmdline_user_args()
	var tag := args[0].get_file() if not args.is_empty() else "fps1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var caps := [60,0] if tag.ends_with("1") else [0,60]
	await get_tree().create_timer(1.0).timeout
	for cap in caps:
		if "--surface" in args:
			cam.zoom = Vector2.ONE*1.5
			await sample("Travel",Vector2(12300,n.surface[12300]-15),4,cap)
			cam.zoom = Vector2.ONE*0.65
			await sample("WideBase",Vector2(100,n.surface[100]-1),6,cap)
			continue
		await sample("Base",Vector2(100,n.surface[100]-1),3,cap)
		await sample("Travel",Vector2(12300,n.surface[12300]-15),4,cap)
		await sample("Cave",cave,3,cap)
		await sample("Coast",Vector2(19150,460),3,cap)
		await sample("Flow",Vector2(19040,190),4,cap)
	if "--surface" not in args:
		cam.zoom = Vector2(0.65,0.65)
		await sample("WideCave",cave,4,0)
		await sample("WideBase",Vector2(100,n.surface[100]-1),4,0)
	var f := FileAccess.open("res://build/"+tag+".csv",FileAccess.WRITE)
	f.store_string("\n".join(readings))
	f.close()
	if "--pictures" in args:
		for zoom in [0.65,1.5]:
			cam.zoom = Vector2.ONE*zoom
			for i in 5:
				place(Vector2(100,n.surface[100]-1) if "--surface" in args else cave)
				await RenderingServer.frame_post_draw
			var picture := get_viewport().get_texture().get_image()
			picture.resize(800,450)
			picture.save_png("res://build/%s-%s.png" % [tag,zoom])
	print("DONE ",tag)
	get_tree().quit()

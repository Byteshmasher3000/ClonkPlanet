extends Node

func _ready():
	call_deferred("run")

func capture(label: String):
	if DisplayServer.get_name() == "headless":
		return
	var camera = $"../Player/Camera2D"
	camera.reset_smoothing()
	camera.force_update_scroll()
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://build")
	DirAccess.make_dir_recursive_absolute(dir)
	assert(get_viewport().get_texture().get_image().save_png(dir+"/atmos_"+label+".png") == OK)

func run():
	var n = $"../Nature"
	var a = n.atmosphere
	var t = n.terrain
	var player = n.player
	var depot = get_tree().get_first_node_in_group("warehouses")
	var camera = player.get_node("Camera2D")
	camera.zoom = Vector2.ONE*2.35
	n.hour = 8.0
	player.position = Vector2(1650,n.surface[1650])
	await capture("valley")
	if DisplayServer.get_name() != "headless":
		assert(not n.sky.hidden_view.has_area())
		assert(n.water.water_material.get_shader_parameter("sky_light").z > 0)
	var center := Vector2i(1540,1520)
	for y in range(-104,16):
		for x in range(-226,227):
			var wall := y < -81 + 11*sin(x*0.058) or y >= 0
			t.set_terrain_material(center.x+x,center.y+y,t.MaterialType.STEIN if wall else t.MaterialType.LUFT)
	player.position = Vector2(center)
	player.velocity = Vector2.ZERO
	depot.stored_wood = 2
	a.toggle_torch(player)
	assert(a.torches.has(center) and depot.stored_wood == 1)
	var data = n.snapshot()
	assert(a.valid(data.torches))
	assert(not a.valid({Vector2i(-1,0):true}))
	a.toggle_torch(player)
	assert(a.torches.is_empty())
	a.toggle_torch(player)
	assert(a.torches == data.torches)
	var rig = preload("res://gameplay/transport.tscn").instantiate()
	rig.mode = rig.Mode.LINING
	rig.position = Vector2(center)+Vector2(144,0)
	get_parent().add_child(rig)
	player.position.x += 50
	player.facing = 1
	n.update_light()
	await capture("mine")
	if DisplayServer.get_name() != "headless":
		assert(n.sky.hidden_view.has_area())
		assert(n.water.water_material.get_shader_parameter("sky_light") == Vector4.ZERO)
	t.set_terrain_material(center.x,center.y,t.MaterialType.LUFT)
	assert(a.torches.is_empty())
	if a.audio.channels.is_empty():
		a.audio.setup_channels(false)
	for kind in 4:
		var sound = a.audio.channels[kind].stream
		assert(sound.data.size() == 2*a.audio.RATE*(4+kind))
		assert(sound.data.count(0) < sound.data.size()/2)
		assert((sound.loop_end > 0) == (kind != a.audio.THUNDER))
		if kind == a.audio.RAIN and "--preview" in OS.get_cmdline_user_args():
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
			sound.save_to_wav("res://build/rain.wav")
	n.weather = 1
	n.clock = 0.0
	player.position = Vector2(1400,300)
	a.audio.mix_weather(n,4.0)
	assert(a.audio.channels[1].volume_linear > 0.15)
	n.clock = 3*n.DAY
	a.audio.mix_weather(n,4.0)
	assert(a.audio.channels[2].volume_linear > 0.15 and a.audio.channels[1].volume_linear < 0.01)
	player.position = Vector2(center)
	a.audio.mix_weather(n,4.0)
	assert(a.audio.channels[2].volume_linear < 0.01)
	if DisplayServer.get_name() != "headless":
		player.position = Vector2(1650,n.surface[1650])
		player.velocity = Vector2.ZERO
		n.hour = 17.5
		await capture("return")
		assert(not n.sky.hidden_view.has_area())
		assert(n.water.water_material.get_shader_parameter("sky_light").z > 0)
	print("PASS atmosphere")
	get_tree().quit()

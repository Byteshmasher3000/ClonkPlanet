extends Node

@onready var hud = $"../HUD"
@onready var saver = hud.power_saver
@onready var hero = $"../Player"

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	SaveManager.set_process(false)
	call_deferred("run")

func measure(expected: String):
	await get_tree().create_timer(0.45).timeout
	var start := Time.get_ticks_usec()
	var frames := 0
	while Time.get_ticks_usec()-start < 1600000:
		await get_tree().process_frame
		frames += 1
	print(expected," state=",saver.state," cap=",Engine.max_fps," fps=",snappedf(frames*1000000.0/(Time.get_ticks_usec()-start),0.1))
	assert(saver.state == expected and Engine.max_fps == saver.settings[expected])

func run():
	saver.path = "res://build/test_power.cfg"
	saver.settings = saver.DEFAULTS.duplicate()
	assert(saver.choose(1,true,true,true,true,true) == "minimized")
	await measure("normal")
	hud.open_menu()
	await measure("pause")
	hud.journal.open(4)
	var col = hud.journal.content
	assert(hud.journal.tabs[4].text == "Grafik & Leistung")
	for level in [0,2,1]:
		col.get_child(0).get_child(level).pressed.emit()
		saver.load_settings()
		assert(saver.settings == saver.preset(level))
		assert($"../Nature".shadow_level == level and $"../Terrain".view_margin == level)
		assert($"../Water".water_material.get_shader_parameter("quality") == level)
		assert($"../Nature".weather_visible == (level != 0))
		await get_tree().process_frame
	assert(col.size.x <= hud.journal.scroll.size.x)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/graphics-menu.png")
	col.get_child(2).get_node("stats").button_pressed = true
	assert(hud.diagnostics.visible)
	col.get_child(2).get_node("stats").button_pressed = false
	col.get_child(1).get_node("water").item_selected.emit(0)
	assert($"../Water".water_quality == 0)
	col.get_child(0).get_child(1).pressed.emit()
	col.get_child(4).pressed.emit()
	var toggle = col.get_child(0)
	var grid = col.get_child(1)
	toggle.button_pressed = false
	assert(not grid.get_child(3).editable and grid.get_child(1).editable)
	await measure("normal")
	toggle.button_pressed = true
	grid.get_child(3).value = 55
	grid.get_child(13).value = 2
	saver.load_settings()
	assert(saver.settings.travel == 55 and saver.settings.delay == 2 and saver.settings.normal == 60)
	hud.journal.close()
	hud.close_save_menu()
	hud.rooms.toggle_pack()
	await measure("inventory")
	hud.rooms.toggle_pack()
	await get_tree().create_timer(3.0).timeout
	await measure("idle")
	var cam = hero.get_node("Camera2D")
	for i in 24:
		hero.position = Vector2(2200+i*16,85)
		cam.reset_smoothing()
		cam.force_update_scroll()
		await get_tree().process_frame
	print("travel state=",saver.state," cap=",Engine.max_fps)
	assert(saver.state == "travel" and Engine.max_fps == 55)
	if DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_MINIMIZED
		await measure("minimized")
		get_window().mode = Window.MODE_WINDOWED
		await get_tree().create_timer(0.4).timeout
		assert(Engine.max_fps == 60)
	hud.open_menu()
	hud.journal.open(4)
	col.get_child(4).pressed.emit()
	col.get_child(2).pressed.emit()
	assert(saver.settings == saver.DEFAULTS)
	hud.journal.close()
	hud.close_save_menu()
	var start := Time.get_ticks_usec()
	var frames := 0
	while Time.get_ticks_usec()-start < 2000000:
		hero.position = Vector2(3100+frames*12,85)
		cam.reset_smoothing()
		cam.force_update_scroll()
		await get_tree().process_frame
		frames += 1
	print("default travel state=",saver.state," fps=",snappedf(frames*1000000.0/(Time.get_ticks_usec()-start),0.1))
	assert(saver.state == "travel" and Engine.max_fps == 60)
	await measure("normal")
	print("PASS power_saver")
	get_tree().quit()

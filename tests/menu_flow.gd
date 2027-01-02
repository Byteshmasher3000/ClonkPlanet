extends Node

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	call_deferred("run")

func run():
	var tree := get_tree()
	reparent(tree.root)
	var menu = tree.current_scene
	Worlds.selected = Worlds.WEST
	assert(menu.subtitle.text == "MISCHWELT")
	assert(menu.modes.item_count == 8)
	menu.modes.select(menu.Modes.CAMPAIGN)
	menu.modes.item_selected.emit(menu.Modes.CAMPAIGN)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
		assert(get_viewport().get_texture().get_image().save_png("res://build/modes.png") == OK)
	menu.seed_input.text = "ungueltig"
	menu.start.pressed.emit()
	assert(not menu.busy)
	menu.seed_input.text = "183762"
	menu.start.pressed.emit()
	assert(Worlds.loading != null)
	if DisplayServer.get_name() != "headless":
		while Worlds.loading.percent < 40:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		assert(get_viewport().get_texture().get_image().save_png("res://build/loading.png") == OK)
	await tree.scene_changed
	await tree.process_frame
	while Worlds.loading:
		await tree.process_frame
	assert(not tree.paused)
	var world = tree.current_scene
	var terrain = world.get_node("Terrain")
	assert(world.rules.mode == world.rules.CAMPAIGN)
	assert(terrain.profile == Worlds.MIXED)
	assert(terrain.map_seed == 183762)
	assert(terrain.landmarks.is_empty())
	var hud = world.get_node("HUD")
	var variation: int = terrain.variation
	SaveManager.slot_directory = "res://build/save_tests/menu_%d_%d/" % [OS.get_process_id(), Time.get_ticks_usec()]
	assert(DirAccess.make_dir_recursive_absolute(SaveManager.slot_directory) == OK)
	assert(SaveManager.save_game(world, 2))
	hud.open_menu()
	assert(tree.paused)
	world.get_node("Player").health = 17
	assert(SaveManager.start_save(world, 2))
	var back = hud.save_menu.find_children("*","Button",true,false).filter(func(b): return b.text == "Hauptmenü")
	assert(back.size() == 1)
	back[0].pressed.emit()
	var confirm = hud.save_menu.find_children("*","ConfirmationDialog",true,false).filter(func(d): return d.visible)
	assert(confirm.size() == 1)
	confirm[0].confirmed.emit()
	assert(SaveManager.is_saving and tree.current_scene == world)
	await tree.scene_changed
	assert(not tree.paused and not tree.current_scene.has_node("Terrain"))
	menu = tree.current_scene
	assert(menu.slots.get_selected_id() == 2)
	var backup := 2 + SaveManager.SLOT_STRIDE
	var index: int = menu.slots.get_item_index(backup)
	assert(index >= 0 and not SaveManager.is_saving)
	menu.rename_button.pressed.emit()
	var dialog = menu.find_children("*","ConfirmationDialog",true,false).front()
	var field = dialog.find_children("*","LineEdit",true,false).front()
	field.text = "Bergdorf"
	dialog.confirmed.emit()
	assert(menu.slots.get_item_text(index).contains("Bergdorf"))
	SaveManager.slot_directory = SaveManager.slot_directory
	assert(SaveManager.slot_title(2).contains("Bergdorf"))
	menu.slots.select(index)
	menu.load_button.pressed.emit()
	assert(Worlds.loading != null)
	await tree.scene_changed
	await tree.process_frame
	assert(Worlds.loading == null)
	terrain = tree.current_scene.get_node("Terrain")
	assert(tree.current_scene.rules.mode == tree.current_scene.rules.CAMPAIGN)
	assert(tree.current_scene.get_node("Player").health != 17)
	assert(terrain.profile == Worlds.MIXED and terrain.variation == variation and terrain.map_seed == 183762 and terrain.landmarks.is_empty())
	assert(DirAccess.remove_absolute(SaveManager.slot_path(2)) == OK)
	assert(DirAccess.remove_absolute(SaveManager.slot_path(backup)) == OK)
	assert(DirAccess.remove_absolute(SaveManager.slot_directory + "names.cfg") == OK)
	assert(DirAccess.remove_absolute(SaveManager.slot_directory) == OK)
	print("PASS menu flow")
	tree.quit()

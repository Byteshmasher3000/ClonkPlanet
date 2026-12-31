extends Node

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	call_deferred("run")

func capture(key: String):
	for i in 5:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/"+key+".png")

func run():
	var world = get_parent()
	var player = $"../Player"
	var camera = $"../Player/Camera2D"
	var hud = $"../HUD"
	var dialog = hud.dialogs
	var terrain = world.terrain
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var atlas := Image.create_empty(7*64,ceili(dialog.Plan.size()/7.0)*64,false,Image.FORMAT_RGBA8)
	atlas.fill(Color("#112432"))
	var seen := {}
	var index := 0
	for id in dialog.Plan.values():
		var icon = dialog.Icons.texture(id)
		assert(icon and icon.get_width() == 48)
		var img: Image = icon.get_image()
		assert(img.get_used_rect().size.x > 14)
		var signature := hash(img.get_data())
		assert(not seen.has(signature),str(id))
		seen[signature] = true
		atlas.blend_rect(img,Rect2i(0,0,48,48),Vector2i(index%7,index/7)*64+Vector2i(8,8))
		index += 1
	atlas.save_png("res://build/plan_icons.png")
	for x in range(75,570):
		for y in range(380,550):
			terrain.set_terrain_material(x,y,terrain.MaterialType.LUFT if y<500 else (terrain.MaterialType.GRAS if y==500 else terrain.MaterialType.ERDE))
	terrain.update_chunks()
	for b in get_tree().get_nodes_in_group("buildings"):
		b.hide()
	for npc in world.population.get_children():
		npc.hide()
	player.position = Vector2(313,500)
	camera.zoom = Vector2.ONE*2.9
	camera.offset = Vector2(-43,-14)
	camera.reset_smoothing()
	camera.force_update_scroll()
	var plants := []
	for model in 3:
		var plant = preload("res://buildings/factory.tscn").instantiate()
		plant.model = model
		plant.position = Vector2(180+model*90,500)
		world.add_child(plant)
		plants.append(plant)
	await capture("production_idle")
	for plant in plants:
		assert(plant.blade.visible == (plant.model == 1))
	var facade_draws := [0]
	plants[1].facade.draw.connect(func(): facade_draws[0] += 1)
	for plant in plants:
		plant.begin_job(0)
		plant.production_timer -= 1.38
		plant.production_powered = true
		plant.queue_redraw()
	get_tree().paused = true
	await capture("production_active")
	var angle: float = plants[1].blade.rotation
	for plant in plants:
		plant.production_timer -= 0.24
		plant.queue_redraw()
	await capture("production_motion")
	if DisplayServer.get_name() != "headless":
		assert(not is_equal_approx(angle, plants[1].blade.rotation))
		assert(facade_draws[0] == 0)
	get_tree().paused = false
	var depot = get_tree().get_first_node_in_group("warehouses")
	depot.stored_wood = 5
	depot.stored_stone = 3
	depot.stored_bricks = 2
	dialog.open_build()
	await capture("build_plans")
	dialog.category.select(1)
	dialog.filter_plans()
	await capture("build_production")
	assert(dialog.list.get_child_count() == dialog.builder.PLANS.size())
	if DisplayServer.get_name() != "headless":
		get_window().size = Vector2i(640,640)
		await capture("build_compact")
		assert(dialog.list.columns == 2)
		for b in dialog.list.get_children():
			assert(b.get_combined_minimum_size().x <= 196)
	print("PASS production_art ",seen.size())
	get_tree().quit()

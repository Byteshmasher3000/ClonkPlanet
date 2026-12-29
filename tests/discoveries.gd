extends Node

func _ready():
	call_deferred("run")

func preview(key: String):
	if DisplayServer.get_name() == "headless":
		return
	var camera = $"../Player/Camera2D"
	camera.zoom = Vector2.ONE*(3 if key == "museum" else 4)
	camera.reset_smoothing()
	camera.force_update_scroll()
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	get_viewport().get_texture().get_image().save_png("res://build/view_"+key+".png")

func run():
	get_parent().research.level = 4
	var caves = $"../Nature".caves
	var terrain = $"../Terrain"
	var player = $"../Player"
	var builder = $"../BuildManager"
	var rooms = $"../HUD".rooms
	assert(not caves.vaults.is_empty())
	var center: Vector2i = caves.vaults.values()[0]
	var chest: Vector2i = center+caves.Treasure.CHEST
	assert(terrain.is_solid(chest.x,chest.y))
	terrain.dig(center+Vector2i(-43,0),1,[terrain.MaterialType.ERDE])
	assert(rooms.pack_caption().contains("Hohler Klang") and terrain.is_solid(chest.x,chest.y))
	terrain.dig(center+Vector2i(-40,0),3,[terrain.MaterialType.ERDE])
	assert(caves.chambers.has(center) and caves.find_kind(chest) >= 4)
	player.position = Vector2(center)+Vector2(-20,23)
	player.velocity = Vector2.ZERO
	await preview("vault")
	player.use_hand()
	assert(caves.collection.has(chest) and caves.collect(chest).is_empty())
	var found := 0
	for i in 300:
		var gem: Vector2i = caves.Treasure.gem_anchor(Vector2i(i%32,12+i/32),terrain.map_seed)
		if gem.x < 0:
			continue
		terrain.set_terrain_material(gem.x,gem.y,terrain.MaterialType.ERDE)
		terrain.dig(gem,1,[terrain.MaterialType.ERDE])
		assert(caves.find_kind(gem) in [1,2,3])
		assert(not caves.collect(gem).is_empty())
		found += 1
		if found == 2:
			break
	assert(found == 2)
	var fossil: Vector2i
	for i in 160:
		fossil = caves.fossil_anchor(Vector2i(i%14,14+i/14))
		if caves.grade(fossil)>0 and fossil != caves.Treasure.gem_anchor(fossil/caves.Treasure.GEM_CELL,terrain.map_seed):
			break
	assert(caves.grade(fossil)>0)
	terrain.set_terrain_material(fossil.x,fossil.y,terrain.MaterialType.ERDE)
	terrain.dig(fossil,1,[terrain.MaterialType.ERDE])
	assert(not caves.collect(fossil).is_empty())
	var depot = get_tree().get_first_node_in_group("warehouses")
	depot.stored_planks = 5
	depot.stored_bricks = 6
	depot.stored_bars = 1
	builder.selected_building = builder.BuildingType.MUSEUM
	for x in range(2200,3000,10):
		var site := Vector2(x,get_parent().find_surface(x))
		player.position = site+Vector2.LEFT*48
		builder.update_preview(site)
		if builder.can_build:
			break
	assert(builder.can_build,builder.status_text)
	builder.place_building()
	var museum = get_tree().get_first_node_in_group("museums")
	player.position = museum.position
	rooms.enter()
	assert(rooms.kind == "museums")
	for i in 3:
		rooms.grid.get_child(i).pressed.emit()
	assert(museum.featured.size() == 3 and rooms.grid.get_child(3).disabled)
	rooms.grid.get_child(1).pressed.emit()
	rooms.grid.get_child(3).pressed.emit()
	var exhibits = museum.featured.duplicate()
	assert(exhibits.has(fossil))
	assert(not caves.clue(player.position).is_empty())
	await preview("gallery")
	rooms.leave()
	rooms.toggle_pack()
	rooms.show_finds()
	assert(rooms.details.visible)
	rooms.toggle_pack()
	player.position.x -= 51
	await preview("museum")
	var state = SaveManager.Snapshot.capture(get_parent())
	assert(SaveManager.Snapshot.restore(get_parent(),state))
	assert(caves.chambers.has(center) and caves.collection.has(chest))
	assert(get_tree().get_first_node_in_group("museums").featured == exhibits)
	assert(caves.collect(chest).is_empty())
	print("PASS discoveries")
	get_tree().quit()

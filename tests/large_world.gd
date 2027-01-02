extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")

func _ready():
	call_deferred("run")

func picture(label: String):
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/large_"+label+".png")

func run():
	var world = get_parent()
	var t = world.terrain
	var hero = $"../Player"
	var camera = hero.get_node("Camera2D")
	var journal = $"../HUD".journal
	await picture("start")
	assert(t.WIDTH == 24000 and t.HEIGHT == 12288)
	assert(not t.sprites.is_empty() and t.sprites.size() < 200)
	# Empty tiles must reappear on edits and disappear after the last pixel is removed.
	var probe := Sprite2D.new()
	var key := Vector2i(0,0)
	t.upload_tile(probe,key)
	assert(not probe.visible)
	t.materials.put(0,0,t.MaterialType.STEIN)
	t.upload_tile(probe,key)
	assert(probe.visible and probe.texture != null)
	t.materials.put(0,0,t.MaterialType.LUFT)
	t.upload_tile(probe,key)
	assert(not probe.visible)
	probe.free()
	var pages = t.materials
	var caves = $"../Nature".caves
	var wildlife = $"../Nature".wildlife
	assert(wildlife.wild_count() <= wildlife.WILD_LIMIT)
	assert(wildlife.all_animals().any(func(a): return a.kind == wildlife.FISH and a.pos.x > 18000))
	for section in 4:
		assert(caves.plants.keys().any(func(p): return p.x/6000 == section and p.y > 6144))
		assert(caves.vaults.values().any(func(p): return p.x/6000 == section and p.y > 6144))
		assert(get_tree().get_nodes_in_group("trees").any(func(tree): return tree.position.x >= section*6000 and tree.position.x < (section+1)*6000))
		if section > 0:
			var coal := false
			for x in range(section*6000,(section+1)*6000,10):
				for y in range(100,185,5):
					if pages.read(x,t.surface_height(x)+y) == t.MaterialType.KOHLE:
						coal = true
			assert(coal)
	for x in range(6100,23999,61):
		for y in range(896,12200,271):
			assert(pages.sample(x,y) == pages.read(x,y))
	var first = pages.snapshot()
	var target := Vector2i(23999,12287)
	var sentinel := Vector2i(12800,11520)
	t.set_terrain_material(target.x,target.y,t.MaterialType.ZIEGEL)
	t.set_terrain_material(sentinel.x,sentinel.y,t.MaterialType.GOLD)
	var resident := int(pages.pages.size())
	for i in 1800:
		pages.read(i%180*128,(50+i/180)*128)
	assert(pages.pages.size() == resident)
	# Exercise eviction separately. Point queries no longer instantiate chunks.
	for i in 1800:
		pages.page(Vector2i(i%180,50+i/180))
	assert(pages.pages.size() <= pages.CACHE)
	for i in 70:
		pages.stream(Rect2i(0,0,8,6))
	assert(pages.pages.size() <= 8*6+32)
	assert(not pages.pages.has(target/128) and not pages.pages.has(sentinel/128))
	assert(t.get_terrain_material(target.x,target.y) == t.MaterialType.ZIEGEL)
	assert(t.get_terrain_material(sentinel.x,sentinel.y) == t.MaterialType.GOLD)
	var fresh = t.Pages.new()
	fresh.reset(t.map_seed,first.blocks)
	assert(fresh.read(target.x,target.y) == t.MaterialType.STEIN)
	assert(t.materials.snapshot().blocks.size() <= first.blocks.size()+2)
	var depot = world.spawn_warehouse(21700)
	world.research.completed.tele = true
	journal.open()
	await picture("overview")
	journal.zoom = 28
	journal.focus = depot.position/journal.EXTENT
	journal.chart.queue_redraw()
	await picture("detail")
	var area: Rect2 = journal.map_rect()
	journal.jump_to_depot(area.position+depot.position/journal.EXTENT*area.size,area)
	assert(not journal.visible and hero.position == depot.position)
	camera.force_update_scroll()
	await picture("east")
	assert(t.sprites.keys().all(func(k): return k.x > 150))
	assert(not t.sprites.is_empty())
	var state = Snapshot.capture(world)
	assert(Snapshot.validate(world,state))
	t.set_terrain_material(target.x,target.y,0)
	assert(Snapshot.restore(world,state))
	assert(t.get_terrain_material(target.x,target.y) == t.MaterialType.ZIEGEL)
	assert(hero.position.x == 21700)
	print("PASS large world · pages ",t.materials.pages.size()," saved ",state.terrain.blocks.size()," bytes ",var_to_bytes(state.terrain).size())
	get_tree().quit()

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
	var pages = t.materials
	var first = pages.snapshot()
	var target := Vector2i(23999,12287)
	var sentinel := Vector2i(12800,11520)
	t.set_terrain_material(target.x,target.y,t.MaterialType.ZIEGEL)
	t.set_terrain_material(sentinel.x,sentinel.y,t.MaterialType.GOLD)
	for i in 1800:
		pages.read(i%180*128,(50+i/180)*128)
	assert(pages.pages.size() <= pages.CACHE)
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

extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")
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
	assert(get_viewport().get_texture().get_image().save_png(dir+"/town_"+label+".png") == OK)

func run():
	get_parent().research.level = 4
	var world = get_parent()
	var builder = $"../BuildManager"
	var player = $"../Player"
	var depot = get_tree().get_first_node_in_group("warehouses")
	var terrain = $"../Terrain"
	var rooms = $"../HUD".rooms
	var n = $"../Nature"
	# Die fünf Testgebäude dürfen keinen generierten Ort überbauen.
	var base := 820
	if world.population.houses.any(func(h): return h.position.x < 1370):
		base = 1570
	for x in range(base-240,base+560):
		for y in range(250,520):
			terrain.set_terrain_material(x,y,terrain.MaterialType.GRAS if y == 250 else terrain.MaterialType.ERDE)
	for tree in get_tree().get_nodes_in_group("trees"):
		if absf(tree.position.x-base-150) < 335:
			tree.queue_free()
	var sites := []
	for i in 5:
		var point := Vector2(base+i*102,250)
		player.position = point
		builder.selected_building = builder.BuildingType.WOHNHAUS+i
		for id in builder.costs():
			assert(depot.change_stock(id,builder.costs()[id]))
		builder.update_preview(point)
		assert(builder.can_build,builder.status_text)
		builder.place_building()
		var site = get_tree().get_nodes_in_group("settlements").back()
		assert(site.model == i and $"../BuildingManager".plan_id(site) == builder.selected_building)
		sites.append(site)
	var home = sites[0]
	var factory = preload("res://buildings/factory.tscn").instantiate()
	factory.position = home.position-Vector2(105,0)
	world.add_child(factory)
	player.position = home.position
	rooms.enter()
	assert(rooms.kind == "settlements")
	var money = world.market.coins
	for i in 4:
		rooms.keys[KEY_U].pressed.emit()
	home.hire()
	assert(home.staff.size() == 4 and world.market.coins == money-24)
	rooms.keys[KEY_1].pressed.emit()
	assert(home.staff[0].job == 1)
	home.staff[0].job = 0
	home.advance(1.0)
	assert(home.stage == 0) # Vier Bewohner, noch kein Brot.
	var before = sites[2].progress
	n.clock = 3*n.DAY
	home.advance(1)
	assert(sites[2].progress == before)
	n.clock = 0.0
	factory.begin_job(0)
	assert(factory.production_duration < 6.0)
	var harvested := false
	for i in 120:
		home.advance(1.0)
		harvested = harvested or home.grain>0
	assert(harvested and home.bread>0 and home.flour>0)
	home.staff[0].food = 15.0
	home.advance(1.0)
	assert(home.staff[0].food > 60)
	n.hour = 23.0
	var rest = home.staff[1].rest
	home.advance(1.0)
	assert(home.staff[1].rest > rest and home.workforce[0] == 0)
	n.hour = 10.0
	home.advance(1.0)
	var other = preload("res://buildings/settlement.tscn").instantiate()
	other.position = Vector2(4800,450)
	world.add_child(other)
	if not world.population.villages.is_empty():
		home.choose_partner()
		assert(home.partner() is Vector2i)
		var zone = home.partner().y
		world.population.relations[zone] = 2
		assert(home.bread_price(home.partner())==8)
		world.population.relations[zone] = 0
		var coins = world.market.coins
		home.trade()
		assert(world.market.coins == coins+5)
		home.cooldown = 0
		home.partner_index = 0
	other.grain = 3
	home.bread = 8
	var grain = home.grain
	home.trade()
	home.trade()
	assert(home.bread == 6 and home.grain == grain+3 and other.bread == 2 and other.grain == 0)
	await capture("home")
	rooms.leave()
	sites[2].progress = 0.93
	sites[2].queue_redraw()
	player.position = sites[2].position - Vector2(48,0)
	player.get_node("Camera2D").zoom = Vector2.ONE*1.52
	await capture("village")
	var state = Snapshot.capture(world)
	assert(Snapshot.restore(world,state))
	assert(get_tree().get_nodes_in_group("homes").size() == 2)
	var restored = get_tree().get_first_node_in_group("homes")
	assert(restored.staff.size() == 4 and restored.cooldown > 0 and restored.bread == 6)
	var bad = Snapshot.capture_fields(restored,"settlement")
	bad.staff[0].job = 55
	assert(not Snapshot.valid_fields(restored,"settlement",bad))
	print("PASS settlement")
	get_tree().quit()

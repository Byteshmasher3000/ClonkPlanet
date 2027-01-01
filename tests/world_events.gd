extends Node

func _enter_tree():
	Worlds.choose(Worlds.MIXED, 1039995669)
	$"../Terrain".map_seed = Worlds.map_seed
	$"../Terrain".variation = Worlds.variation
	seed(Worlds.map_seed)

func _ready():
	call_deferred("run")

func run():
	var n = $"../Nature"
	var e = n.events
	var t = n.terrain
	var water = n.water
	var world = get_parent()
	var g = t.MaterialType
	for i in 4:
		n.clock = n.DAY * i
		assert(n.season() == i)
	n.weather = 1
	assert(n.snowing(1400))
	var lake := Vector2i(1400,150)
	t.set_terrain_material(1400,151,g.STEIN)
	assert(water.add_water(lake.x,lake.y,false))
	n.freeze_edges(15000)
	assert(t.get_terrain_material(1400,150) == g.EIS)
	t.set_terrain_material(1450,151,g.GRAS)
	e.snowfall(1450)
	assert(e.snow.has(Vector2i(1450,150)))
	n.clock += n.DAY
	e.melt()
	assert(water.has_water(1450,150))
	for i in range(1+n.ice.size()/96):
		if water.has_water(1400,150):
			break
		n.phase_changes()
	assert(water.has_water(1400,150))
	var tree = get_tree().get_first_node_in_group("trees")
	var x := roundi(tree.position.x)
	tree.finish_felling()
	assert(e.stumps.has(x))
	tree.free()
	t.set_terrain_material(x,164,g.GRAS)
	n.clock += 160
	e.forest()
	assert(not e.stumps.has(x))
	assert(get_tree().get_nodes_in_group("trees").any(func(a): return a.position.x == x and a.growth < 1))
	var roof := Vector2i(1200,1100)
	# Feste Seitenwände für alle Prüfstellen des Bebens (±90 plus Spannweite).
	for dx in range(-125,126):
		for dy in range(-16,36):
			t.set_terrain_material(roof.x+dx,roof.y+dy,g.ERDE)
	for dx in range(-38,39):
		for dy in range(-10,36):
			t.set_terrain_material(roof.x+dx,roof.y+dy,g.ERDE if dy <= 0 else g.LUFT)
	e.inspect_roof(roof+Vector2i.DOWN*12)
	assert(e.cracks.is_empty())
	for dx in range(-60,61):
		for dy in range(-16,36):
			t.set_terrain_material(roof.x+dx,roof.y+dy,g.ERDE if dy <= 0 else g.LUFT)
	e.inspect_roof(roof+Vector2i.DOWN*12)
	assert(e.cracks.has(roof))
	var rig = preload("res://gameplay/transport.tscn").instantiate()
	rig.mode = rig.Mode.LINING
	rig.position = Vector2(roof) + Vector2.DOWN*32
	world.add_child(rig)
	n.clock += 8
	e.tick()
	assert(e.cracks.is_empty() and t.get_terrain_material(roof.x,roof.y) == g.ERDE)
	rig.free()
	# Nur die vom Erdbeben ausgelösten Prüfungen sollen Risse erzeugen.
	e.survey.clear()
	n.step = 8
	e.begin_event(3,roof+Vector2i.DOWN*30)
	n.clock += 6
	for i in 4:
		e.tick()
	assert(not e.cracks.is_empty())
	var saved = e.snapshot()
	assert(e.valid(saved))
	e.restore({})
	assert(e.hazard == 0 and e.cracks.is_empty())
	e.restore(saved)
	n.clock += 8
	e.tick()
	print("Seed ", t.map_seed, " Bruchstelle ", saved.cracks.keys(), " Schutt ", e.rubble.size())
	assert(e.rubble.size() > 350)
	assert(t.get_terrain_material(saved.cracks.keys()[0].x,roof.y) == g.SAND)
	n.settle_sand()
	assert(e.rubble.has(saved.cracks.keys()[0]+Vector2i.DOWN*6))
	e.inspect_roof(roof+Vector2i.DOWN*12)
	assert(e.cracks.is_empty())
	e.begin_event(1,Vector2i(260,300))
	n.clock += 6
	var before = water.water_pixels.size()
	e.tick()
	assert(water.water_pixels.size() == before+1)
	for i in 200:
		e.tick()
	assert(water.rain.size() == water.MAX_RAIN and water.water_pixels.size() == before+water.MAX_RAIN)
	var finds = world.get_node("HUD").finds
	var player = world.get_node("Player")
	var copper = player.Goods.KUPFER
	for i in 3:
		assert(player.store_item(world.spawn_item(copper,player.position)))
	assert(finds.pending == [copper] and finds.totals[copper] == 3)
	var state = SaveManager.Snapshot.capture(get_parent())
	finds.restore([])
	assert(SaveManager.Snapshot.validate(get_parent(),state))
	assert(state.nature.rain == water.rain)
	water.rain.clear()
	assert(SaveManager.Snapshot.restore(world,state))
	assert(finds.discovered.has(copper) and finds.pending.is_empty())
	assert(player.store_item(world.spawn_item(copper,player.position)))
	assert(finds.pending.is_empty() and finds.totals[copper] == 1)
	assert(water.rain == state.nature.rain)
	var center := Vector2i(900,1600)
	while not n.caves.is_ruin(center):
		center.x += 1
	var chest = center+n.caves.Treasure.CHEST
	t.set_terrain_material(chest.x,chest.y,g.LUFT)
	n.caves.add_find(chest,4)
	var coins = world.market.coins
	assert(n.caves.collect(chest).contains("25"))
	assert(n.caves.collect(chest).is_empty() and world.market.coins == coins+25)
	print("PASS world_events")
	get_tree().quit()

extends Node

func _ready():
	call_deferred("run")

func run():
	get_parent().research.level = 4
	var n = $"../Nature"
	var terrain = $"../Terrain"
	var water = $"../Water"
	assert(n.caves.fossils.is_empty())
	var initial_plants = n.caves.plants.duplicate()
	assert(not initial_plants.is_empty())
	var ceiling = n.flight_height(100)
	assert(water.add_water(107,120))
	assert(n.flight_height(100) == 120)
	assert(water.add_water(107,108))
	assert(n.flight_height(100) == 108)
	water.remove_water(107,108)
	assert(n.flight_height(100) == 120)
	water.remove_water(107,120)
	assert(n.flight_height(100) == ceiling)
	# Einzelne Tropfen schlafen auf ebenem Boden und reagieren auf Druck.
	for x in range(99,102):
		terrain.set_terrain_material(x,121,terrain.MaterialType.STEIN)
	assert(water.add_water(100,120))
	water.simulate_water()
	assert(water.has_water(100,120) and not water.active_pixels.has(Vector2i(100,120)))
	assert(water.add_water(100,119))
	assert(water.active_pixels.has(Vector2i(100,120)))
	assert(water.get_flow_target(Vector2i(100,120)) != Vector2i(100,120))
	water.remove_water(100,119)
	water.remove_water(100,120)
	var point: Vector2i = n.caves.fossil_anchor(Vector2i(3,12))
	terrain.set_terrain_material(point.x,point.y,terrain.MaterialType.ERDE)
	assert(n.caves.fossils.is_empty())
	terrain.dig(point, 1, [terrain.MaterialType.ERDE])
	assert(n.caves.fossils.has(point))
	for site in n.caves.plants:
		assert(initial_plants.has(site))
	var discovery = n.snapshot()
	n.caves.fossils.clear()
	n.caves.rebuild_details()
	n.restore(discovery)
	assert(n.caves.fossils.has(point))
	var name_before: String = n.caves.description(point)
	assert(n.caves.collect(point) == name_before)
	assert(n.caves.collect(point).is_empty())
	var collected = n.snapshot()
	n.restore(collected)
	n.caves.uncover(point)
	assert(n.caves.collection.has(point) and not n.caves.fossils.has(point))
	assert(n.caves.description(point) == name_before)
	print("Fluid cells ",n.fluids.size())
	assert(n.fluids.values().has(n.LAVA) and n.fluids.values().has(n.OIL))
	assert(n.animals.size() in range(12,20) and n.flowers.size()>20)
	for i in 4:
		assert(terrain.biome([100,1400,2600,3600][i])==i)
	assert(terrain.get_terrain_material(2600,terrain.surface_height(2600)+10) == terrain.MaterialType.SAND)
	assert(terrain.get_terrain_material(3600,terrain.surface_height(3600)+10) == terrain.MaterialType.SCHNEE)
	var sand := Vector2i(2500,100)
	terrain.set_terrain_material(sand.x,sand.y,terrain.MaterialType.SAND)
	n.settle_sand()
	assert(not terrain.is_solid(sand.x,sand.y))
	assert(terrain.get_terrain_material(sand.x,sand.y+1) == terrain.MaterialType.SAND)
	var lake := Vector2i(3500,200)
	terrain.set_terrain_material(lake.x,lake.y+1,terrain.MaterialType.STEIN)
	assert(water.add_water(lake.x,lake.y))
	water.active_pixels.erase(lake)
	n.hour = 0.0
	n.update_light()
	for weather in 3:
		n.weather = weather
		n.update_light()
		assert(not n.lamps[0].enabled)
		if weather:
			n.weather_frame = -1
			n.prepare_weather()
			for x in [0,999,1000,2199,2200,3039,3040,4249,4250,5160,23999]:
				assert(n.weather_biomes[x] == terrain.biome(x))
				assert(bool(n.weather_snow[n.weather_biomes[x]]) == n.snowing(x))
	n.weather = 0
	var view: Rect2 = n.get_canvas_transform().affine_inverse() * n.get_viewport_rect()
	n.request_light(view.end+Vector2(200,0),Color.CYAN)
	n.update_light()
	assert(not n.lamps[1].enabled)
	n.request_light(view.end+Vector2(30,0),Color.CYAN)
	n.update_light()
	assert(n.lamps[1].enabled)
	for i in 12:
		n.request_light(view.get_center()+Vector2(i%4-2,i/4-1)*50,Color.CYAN)
	n.update_light()
	assert(n.lamps.size() == 8 and n.lamps.back().enabled)
	n.freeze_edges(n.frost_edges.size())
	assert(terrain.get_terrain_material(lake.x,lake.y) == terrain.MaterialType.EIS and not water.water_pixels.has(lake))
	n.hour = 12.0
	n.update_light()
	assert(not n.lamps[0].enabled and not n.lamps.back().enabled)
	var old_position: Vector2 = n.player.position
	var old_canvas := get_viewport().canvas_transform
	n.player.position = Vector2(500,1517)
	get_viewport().canvas_transform = Transform2D(0.0,n.get_viewport_rect().size/2-n.player.position)
	for x in range(500,553):
		terrain.set_terrain_material(x,1500,terrain.MaterialType.LUFT)
	terrain.set_terrain_material(520,1500,terrain.MaterialType.STEIN)
	n.update_light()
	assert(n.lamps[0].shadow_enabled)
	var wall: float = n.rock_mask.occluder.polygon[0].x
	terrain.set_terrain_material(540,1500,terrain.MaterialType.STEIN)
	assert(not n.shadow_dirty)
	n.clock += 0.1
	n.update_light()
	assert(n.shadow_time < n.clock)
	get_viewport().canvas_transform = Transform2D(0.0,Vector2(-5000,0))
	n.update_light()
	assert(not n.lamps[0].enabled and not n.rock_mask.visible)
	terrain.set_terrain_material(520,1500,terrain.MaterialType.LUFT)
	assert(n.shadow_dirty)
	n.update_light()
	assert(n.shadow_dirty)
	get_viewport().canvas_transform = Transform2D(0.0,n.get_viewport_rect().size/2-n.player.position)
	n.clock += 0.1
	n.update_light()
	assert(n.rock_mask.occluder.polygon[0].x > wall)
	n.player.position = old_position
	get_viewport().canvas_transform = old_canvas
	n.update_light()
	assert(not n.lamps[0].shadow_enabled)
	for i in range(1+n.ice.size()/96):
		n.phase_changes()
		if water.has_water(lake.x,lake.y):
			break
	assert(water.water_pixels.has(lake) and not terrain.is_solid(lake.x,lake.y))
	var hot_spot := Vector2i(3500,120)
	n.fluids[hot_spot] = n.LAVA
	n.register_fluid(hot_spot)
	terrain.set_terrain_material(hot_spot.x,hot_spot.y-2,terrain.MaterialType.SCHNEE)
	n.phase_changes()
	assert(water.has_water(hot_spot.x,hot_spot.y-2))
	n.fluids.erase(hot_spot)
	var tree = get_tree().get_first_node_in_group("trees")
	var root := Vector2i(tree.position) + Vector2i.UP * 5
	n.fluids[root] = n.LAVA
	tree.check_fire(n,water)
	assert(tree.burning)
	n.fluids.erase(root)
	assert(water.add_water(root.x,root.y))
	tree.check_fire(n,water)
	assert(not tree.burning)
	var player = $"../Player"
	var goods = player.Goods
	player.credit_mining(0, {terrain.MaterialType.SAND: 300, terrain.MaterialType.SCHNEE: 300}, player)
	for id in [goods.SAND,goods.SCHNEE]:
		assert(get_tree().get_nodes_in_group("items").any(func(item): return item.item_type == id))
	var bars = get_parent().spawn_item(goods.EISENBARREN,player.position)
	bars.stack_count = 2
	assert(player.store_item(bars))
	assert($"../BuildManager".craft_device(goods.EIMER))
	var source := Vector2i(320,110)
	var destination := Vector2i(370,110)
	for hot in [false,true]:
		var fluid = n.fluids if hot else water.water_pixels
		var before: int = fluid.size()
		for i in 16:
			var cell := source + Vector2i(i,0)
			if hot:
				n.fluids[cell] = n.LAVA
			else:
				assert(water.add_water(cell.x,cell.y))
			if i == 14:
				assert(not player.use_bucket(source) and fluid.size() == before + 15)
		assert(player.use_bucket(source) and fluid.size() == before)
		assert(player.carried_item.item_type == (goods.LAVAEIMER if hot else goods.WASSEREIMER))
		assert(not player.use_bucket(Vector2i(320,terrain.HEIGHT-1)))
		assert(player.use_bucket(destination) and fluid.size() == before + 16)
		assert(player.carried_item.item_type == goods.EIMER)
		destination.x += 50
	n.hour = 23.99
	n.remaining = 0.1
	n._process(1.0)
	assert(n.hour<1 and n.weather==1 and n.daylight==0)
	assert(n.snowing(3600) and not n.snowing(1400))
	var drift_before: float = n.cloud_drift
	n._process(1.5)
	assert(n.cloud_drift > drift_before+1.5)
	assert(n.wind > 0.0)
	var rain_angle: float = tree.weather_angle()
	n.wind = 2.0
	assert(is_equal_approx(tree.weather_angle(),rain_angle*2))
	n.advance_weather(0.5)
	assert(n.weather == 0 and n.remaining >= 140)
	assert(not n.snowing(3600))
	n.advance_weather(0.0)
	n.advance_weather(0.1)
	n.next_bolt = 0.1
	n._process(1.0)
	assert(n.weather==2 and n.flash>0)
	assert(n.snowing(3600))
	var p := Vector2i(250,110)
	n.fluids[p] = n.LAVA
	n.register_fluid(p)
	n.moving.erase(p) # Ruhende Lava reagiert auch auf neu eintreffendes Wasser.
	assert(not water.add_water(p.x,p.y))
	assert(water.add_water(p.x,p.y-1))
	assert(n.moving.has(p))
	n.simulate()
	while not n.pending_fluids.is_empty():
		n.continue_fluids()
	assert(not n.fluids.has(p) and terrain.get_terrain_material(p.x,p.y)==terrain.MaterialType.STEIN)
	var oil := Vector2i(260,110)
	n.fluids[oil] = n.OIL
	n.register_fluid(oil)
	assert(water.add_water(oil.x,oil.y-1))
	n.simulate()
	while not n.pending_fluids.is_empty():
		n.continue_fluids()
	assert(n.fluids[oil+Vector2i.UP] == n.OIL and water.has_water(oil.x,oil.y))
	var depot = get_tree().get_first_node_in_group("warehouses")
	assert(depot.change_stock(goods.SAND, 1))
	assert(depot.change_stock(goods.SCHNEE, 1))
	for i in 16:
		n.fluids[source + Vector2i(i,0)] = n.LAVA
	assert(player.use_bucket(source))
	# Auch bei bereits ruhenden Seen mitten im Durchgang speichern.
	for cell in n.fluids:
		n.moving[cell] = true
	n.simulate(0)
	assert(not n.pending_fluids.is_empty())
	var state = SaveManager.Snapshot.capture(get_parent())
	n.hour = 8.0
	n.fluids.clear()
	assert(SaveManager.Snapshot.restore(get_parent(),state))
	assert(n.pending_fluids.is_empty())
	assert(n.snapshot() == state.nature)
	assert(player.carried_item.item_type == goods.LAVAEIMER)
	depot = get_tree().get_first_node_in_group("warehouses")
	assert(depot.get_stock(goods.SAND) == 1 and depot.get_stock(goods.SCHNEE) == 1)
	state.nature.fluids[p] = n.LAVA
	assert(not SaveManager.Snapshot.validate(get_parent(),state))
	state.erase("nature")
	assert(SaveManager.Snapshot.restore(get_parent(),state))
	assert(n.hour==8 and n.fluids.is_empty())
	n.weather = 2
	n.wind = 2
	await get_tree().process_frame
	await get_tree().process_frame
	print("PASS nature")
	get_tree().quit()

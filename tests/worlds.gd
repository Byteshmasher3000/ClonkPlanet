extends Node

func _ready():
	call_deferred("run")

func run():
	var menu = preload("res://ui/main_menu.tscn").instantiate()
	add_child(menu)
	assert(menu.cards.size() == 6 and not menu.has_node("Terrain"))
	for i in Worlds.NAMES.size():
		menu.cards[i].pressed.emit()
		assert(menu.choice == i)
	menu.free()
	for id in [Worlds.OCEAN,Worlds.KNIGHTS,Worlds.WEST,Worlds.SNOW,Worlds.DESERT,Worlds.MIXED]:
		Worlds.choose(id,647)
		var world = preload("res://world.tscn").instantiate()
		add_child(world)
		world.get_node("WaterGenerator").generate_water_world()
		var t = world.get_node("Terrain")
		var player = world.get_node("Player")
		assert(t.profile == id and not player.collides(player.position))
		if id == Worlds.OCEAN:
			var fauna = world.get_node("Nature").wildlife
			assert(fauna.beasts.any(func(a): return a.kind == fauna.SHARK))
		for x in range(0,t.WIDTH,37):
			assert(t.surface_height(x) == t.calculate_height(x))
		assert(get_tree().get_nodes_in_group("buildings").size() == 2)
		for group in ["warehouses","workshops"]:
			assert(get_tree().get_nodes_in_group(group).size() == 1)
		for group in ["items","carts","transport","devices","wind_turbines","coal_power_plants"]:
			assert(get_tree().get_nodes_in_group(group).is_empty())
		if id != Worlds.KNIGHTS:
			assert(t.materials.count(t.MaterialType.ZIEGEL) == 0)
		if id not in [Worlds.KNIGHTS,Worlds.WEST]:
			assert(t.landmarks.is_empty())
		for tree in get_tree().get_nodes_in_group("trees"):
			assert(tree.is_spruce() == (t.biome(int(tree.position.x)) == 3))
		var banks = world.get_node("WaterGenerator").banks
		assert(banks.size() == (0 if id == Worlds.OCEAN else (2 if id in [Worlds.DESERT,Worlds.WEST] else (9 if id == Worlds.MIXED else 6))))
		for bank in banks:
			var water = world.get_node("Water")
			var x: int = bank.get_center().x
			assert(water.has_water(x, bank.position.y+2))
			for side in [-1,1]:
				var shore := x
				while water.has_water(shore,bank.position.y):
					shore += side
				var y: int = world.find_surface(shore)
				assert(absi(y-bank.position.y) <= 2)
				assert(t.get_terrain_material(shore,y) == t.MaterialType.SAND)
		match id:
			Worlds.OCEAN:
				assert(world.get_node("Water").water_pixels.size() > 100000)
				assert(not player.water_at_height(-10))
			Worlds.KNIGHTS:
				assert(t.materials.count(t.MaterialType.ZIEGEL) > 1000)
			Worlds.WEST:
				assert(t.ore_bounds.size() > 240)
			Worlds.SNOW:
				assert(get_tree().get_nodes_in_group("trees").size() > 5)
				assert(t.biome(10) == 3 and t.materials.count(t.MaterialType.SCHNEE) > 90000)
			Worlds.DESERT:
				assert(t.biome(3100) == 2 and t.materials.count(t.MaterialType.SAND) > 250000)
		var state = SaveManager.Snapshot.capture(world)
		assert(state.profile == id and SaveManager.Snapshot.validate(world,state))
		if id == Worlds.OCEAN:
			Worlds.pending = state
			world.free()
			world = preload("res://world.tscn").instantiate()
			add_child(world)
			world.get_node("WaterGenerator").generate_water_world()
			assert(Worlds.pending.is_empty() and world.get_node("Water").water_pixels.size() == state.water.size())
		await get_tree().process_frame
		print("PASS ",Worlds.NAMES[id])
		world.free()
		await get_tree().process_frame
	get_tree().quit()

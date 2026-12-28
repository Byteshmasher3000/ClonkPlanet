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
		if id != Worlds.KNIGHTS:
			assert(t.materials.count(t.MaterialType.ZIEGEL) == 0)
		if id not in [Worlds.KNIGHTS,Worlds.WEST]:
			assert(t.landmarks.is_empty())
		match id:
			Worlds.OCEAN:
				assert(world.get_node("Water").water_pixels.size() > 100000)
				assert(not player.water_at_height(-10))
			Worlds.KNIGHTS:
				assert(t.materials.count(t.MaterialType.ZIEGEL) > 1000)
			Worlds.WEST:
				assert(t.ore_bounds.size() > 240)
			Worlds.SNOW:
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

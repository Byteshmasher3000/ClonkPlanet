extends Node

func _ready():
	call_deferred("run")

func run():
	var previous := {}
	for value in [0,0,2147483647]:
		Worlds.choose(Worlds.MIXED,value)
		var world = preload("res://world.tscn").instantiate()
		add_child(world)
		world.get_node("WaterGenerator").generate_water_world()
		var state = SaveManager.Snapshot.capture(world)
		assert(state.map_seed == value)
		var generator = world.get_node("WaterGenerator")
		var lakes = generator.lake_centers
		print("Seen ", lakes.size(), " Tauchzugänge ", generator.dives.size(), " Meer ", generator.sea)
		assert(generator.sea.size.x >= 680 and generator.dives.size() == 4)
		for shore in [generator.sea.position.x, generator.sea.end.x]:
			var previous_height: int = world.find_surface(shore-30)
			for x in range(shore-29,shore+31):
				var height: int = world.find_surface(x)
				assert(absi(height-previous_height) <= 2)
				assert(world.terrain.get_terrain_material(x,height) == world.terrain.MaterialType.SAND)
				previous_height = height
		for mouth in generator.dives:
			assert(world.get_node("Water").has_water(mouth.x, mouth.y + 5))
		assert(generator.cave_paths.size() == 30)
		assert(lakes.size() == 10 and state.nature.fluids.size() <= world.get_node("Nature").MAX_FLUIDS)
		for center in lakes:
			for dx in range(-20, 21):
				var cell = center + Vector2i(dx, 2)
				if center.y > 3600:
					assert(state.nature.fluids.get(cell) == world.get_node("Nature").LAVA)
				else:
					assert(world.get_node("Water").has_water(cell.x, cell.y))
		assert(world.terrain.materials.count(world.terrain.MaterialType.ZIEGEL) == 0)
		if previous.is_empty():
			previous = state
		elif value == 0:
			assert(previous.terrain == state.terrain)
			assert(previous.water == state.water)
			assert(previous.nature.fluids == state.nature.fluids)
			assert(previous.objects == state.objects)
		else:
			assert(previous.terrain != state.terrain and previous.water != state.water)
		world.free()
		await get_tree().process_frame
	print("PASS seeds")
	get_tree().quit()

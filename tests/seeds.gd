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
		assert(state.terrain.count(world.terrain.MaterialType.ZIEGEL) == 0)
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

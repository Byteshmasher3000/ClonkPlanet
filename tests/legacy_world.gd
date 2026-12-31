extends Node

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var state = SaveManager.Snapshot.capture(world)
	var t = $"../Terrain"
	for height in [3000,4500]:
		var previous := state.duplicate()
		previous.dimensions = Vector2i(t.WIDTH,height)
		previous.terrain = state.terrain.slice(0,t.WIDTH*height)
		previous.terrain[-1] = t.MaterialType.ZIEGEL
		var original: PackedByteArray = previous.terrain
		assert(SaveManager.Snapshot.expand_legacy(previous))
		assert(previous.dimensions == Vector2i(t.WIDTH,t.HEIGHT))
		assert(previous.legacy_bottom == height)
		assert(previous.terrain.slice(0,original.size()) == original)
		var extension: PackedByteArray = previous.terrain.slice(original.size())
		assert(extension.has(t.MaterialType.LUFT) and extension.has(t.MaterialType.GOLD))
		assert(extension[-1] == t.MaterialType.STEIN)
	state.erase("dimensions")
	var data := PackedByteArray()
	for y in 2000:
		var row: int = y * $"../Terrain".WIDTH
		data.append_array(state.terrain.slice(row,row+4000))
	data[1999*4000+3999] = $"../Terrain".MaterialType.ZIEGEL
	state.terrain = data
	state.water = [Vector2i(99,80)]
	state.active = []
	state.nature.fluids.clear()
	assert(SaveManager.Snapshot.restore(world,state))
	assert(t.get_terrain_material(3999,1999) == t.MaterialType.ZIEGEL)
	assert($"../Water".has_water(99,80))
	assert(t.materials.size() == t.WIDTH*t.HEIGHT)
	assert(t.is_solid(5900,4499) and not t.is_solid(5900,50))
	assert($"../Player/Camera2D".limit_right == t.WIDTH and $"../Player/Camera2D".limit_bottom == t.HEIGHT)
	print("PASS legacy world")
	get_tree().quit()

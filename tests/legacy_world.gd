extends Node

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var state = SaveManager.Snapshot.capture(world)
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
	var t = $"../Terrain"
	assert(t.get_terrain_material(3999,1999) == t.MaterialType.ZIEGEL)
	assert($"../Water".has_water(99,80))
	assert(t.materials.size() == 18000000)
	assert(t.is_solid(5900,2999) and not t.is_solid(5900,50))
	assert($"../Player/Camera2D".limit_right == t.WIDTH and $"../Player/Camera2D".limit_bottom == t.HEIGHT)
	print("PASS legacy world")
	get_tree().quit()

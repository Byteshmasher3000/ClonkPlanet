extends Node

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var state = SaveManager.Snapshot.capture(world)
	var t = $"../Terrain"
	for extent in [Vector2i(6000,3000),Vector2i(6000,4500),Vector2i(6000,6144),Vector2i(4000,2000)]:
		var previous := state.duplicate(true)
		previous.dimensions = extent
		if extent.x == 4000:
			previous.erase("dimensions")
		var original: PackedByteArray = t.materials.flatten(extent)
		original[-1] = t.MaterialType.ZIEGEL
		previous.terrain = original
		previous.water = [Vector2i(99,80)]
		previous.active = []
		previous.nature.banks = previous.nature.banks.filter(func(b): return b.position.x < 6000)
		previous.nature.fluids.clear()
		previous.nature.rain.clear()
		assert(SaveManager.Snapshot.expand_legacy(previous))
		assert(previous.dimensions == Vector2i(24000,12288))
		if extent.y < 6144:
			assert(previous.legacy_bottom == extent.y)
		var reader = t.Pages.new()
		reader.reset(previous.map_seed,previous.terrain.blocks)
		assert(reader.flatten(extent) == original)
		assert(reader.read(23999,12287) == t.MaterialType.STEIN)
		var tunnel: Vector2i = reader.gallery(22000,22)
		assert(reader.read(22000,tunnel.x+1) == t.MaterialType.LUFT)
		assert(reader.read(22000,tunnel.y+1) != t.MaterialType.LUFT)
		if extent.x == 4000:
			previous.population.villages = previous.population.villages.filter(func(v): return v.x < 6000)
			previous.nature.plants.clear()
			previous.nature.vaults.clear()
			for i in previous.objects.size():
				var obj = previous.objects[i]
				if obj.kind == "tree" and obj.values.position.x >= 6000:
					obj.values.position.x = 100
			assert(SaveManager.Snapshot.restore(world,previous))
			assert(get_tree().get_nodes_in_group("trees").any(func(tree): return tree.position.x > 21000))
			assert(world.population.villages.any(func(v): return v.x > 18000))
			assert($"../Nature".caves.plants.keys().any(func(p): return p.x > 18000 and p.y > 6144))
			assert($"../Nature".caves.vaults.values().any(func(p): return p.x > 18000))
			assert(previous.water.any(func(p): return p.x > 18000))
			assert(t.get_terrain_material(3999,1999) == t.MaterialType.ZIEGEL)
			assert($"../Water".has_water(99,80))
			assert(t.is_solid(5900,4499) and not t.is_solid(5900,50))
	assert($"../Player/Camera2D".limit_right == t.WIDTH and $"../Player/Camera2D".limit_bottom == t.HEIGHT)
	print("PASS legacy world")
	get_tree().quit()

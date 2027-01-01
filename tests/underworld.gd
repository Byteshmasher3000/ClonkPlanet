extends Node

const Deep = preload("res://environment/underworld.gd")

func _ready():
	call_deferred("run")

func run():
	var t = $"../Terrain"
	var n = $"../Nature"
	var water = $"../Water"
	var player = $"../Player"
	var counts := {}
	var by_region := {}
	var start: Vector2 = player.position
	for r in t.depths.rooms:
		var p: Vector2i = r.p
		assert(t.depths.nearby(Rect2(Vector2(p)-Vector2.ONE,Vector2(2,2))) == [r])
		counts[r.k] = counts.get(r.k,0)+1
		var key := Vector3i(p.x/6000,p.y/6144,r.k)
		by_region[key] = by_region.get(key,0)+1
		assert(t.depths.at(p.x,p.y-12) == r.k)
		assert(not t.is_solid(p.x,p.y-12))
		match r.k:
			Deep.MAGMA:
				assert(n.fluids.get(p) == n.LAVA)
			Deep.SEA:
				assert(water.has_water(p.x,p.y+80))
			Deep.JUNGLE:
				assert(water.has_water(p.x,p.y+9))
			Deep.ICE:
				assert(t.get_terrain_material(p.x,p.y) == t.MaterialType.EIS)
				assert(water.has_water(p.x,p.y+8))
			Deep.PIT:
				assert(t.is_solid(p.x,p.y) and not t.is_solid(p.x,p.y+50))
			Deep.MINE:
				t.dig(p+Vector2i(95,-13),3,[t.MaterialType.LEHM])
				assert(n.caves.map_until > n.clock)
			Deep.BONE:
				var fossil := p+Vector2i(0,5)
				t.dig(fossil,3,[t.MaterialType.KALKSTEIN])
				assert(n.caves.fossils.has(fossil) and n.caves.grade(fossil) == 2)
			Deep.RUIN:
				player.position = p+Vector2i(-106,0)
				n.caves._physics_process(0.1)
				assert(n.caves.chambers.has(p+Vector2i(116,-23)))
				assert(not t.is_solid(p.x+80,p.y-10))
	player.position = start
	for kind in Deep.NAMES.size():
		assert(counts.get(kind,0) == 24)
		for x in 4:
			for y in 2:
				assert(by_region.get(Vector3i(x,y,kind),0) == 3)
	assert(t.depths.rooms.any(func(r): return r.p.y > 6144 and r.p.x > 6000))
	var state = SaveManager.Snapshot.capture(get_parent())
	assert(SaveManager.Snapshot.validate(get_parent(),state))
	var camera = player.get_node("Camera2D")
	for r in t.depths.rooms.slice(0,36,3):
		player.position = r.p+Vector2i(0,-16)
		camera.reset_smoothing()
		camera.force_update_scroll()
		await get_tree().process_frame
	print("PASS underworld")
	get_tree().quit()

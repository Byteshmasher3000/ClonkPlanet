extends Node

func _ready():
	var water := preload("res://environment/water.gd").new()
	var terrain := preload("res://environment/terrain.gd").new()
	var nature := preload("res://environment/nature.gd").new()
	terrain.materials.resize(terrain.WIDTH*terrain.HEIGHT)
	water.terrain = terrain
	water.nature = nature
	nature.terrain = terrain
	nature.water = water
	# Terrain, Öl und Lava blockieren auch beim schnellen Nachbartest.
	var drop := Vector2i(12,12)
	terrain.materials[13*terrain.WIDTH+12] = terrain.MaterialType.STEIN
	nature.fluids[Vector2i(11,13)] = nature.OIL
	nature.fluids[Vector2i(13,13)] = nature.LAVA
	assert(water.get_flow_target(drop) == drop)
	nature.fluids.erase(Vector2i(11,13))
	assert(water.get_flow_target(drop) == Vector2i(11,13))
	nature.fluids.clear()
	var start := Time.get_ticks_usec()
	for x in range(100,1100):
		for y in range(100,200):
			var added := water.add_water(x,y,false)
			assert(added)
	var fill := Time.get_ticks_usec()-start
	assert(water.active_pixels.is_empty())
	start = Time.get_ticks_usec()
	var blocked := 0
	for i in 200000:
		var p := Vector2i(101+i%998,150)
		if water.get_flow_target(p) == p:
			blocked += 1
	assert(blocked == 200000)
	print("fill_us=",fill," blocked_us=",Time.get_ticks_usec()-start)
	water.wet_changed.connect(nature.water_changed)
	for x in range(100,1100):
		water.activate_water(Vector2i(x,199))
	var worst := 0
	for i in 100:
		start = Time.get_ticks_usec()
		water.simulate_water()
		worst = maxi(worst,Time.get_ticks_usec()-start)
	assert(water.water_pixels.size()==100000)
	print("max_step_us=",worst," active=",water.active_pixels.size())
	# Nach einem großen Durchlauf darf der Puffer keine alten Ziele abarbeiten.
	water.active_pixels.clear()
	for i in 3:
		water.activate_water(Vector2i(200+i,150))
	water.simulate_water()
	assert(water.active_pixels.is_empty())
	# At a chunk boundary, drawing sees only the requested bucket.
	var left := Vector2i(63, 10)
	var right := Vector2i(64, 10)
	for p in [left, right]:
		nature.fluids[p] = nature.LAVA
		nature.register_fluid(p)
	var buckets := nature.visible_fluids(Rect2(0,0,64,64))
	assert(buckets.size() == 1 and buckets[0].has(left) and not buckets[0].has(right))
	nature.moving.clear()
	nature.wake_fluids(left)
	assert(nature.moving.has(right))
	nature.erase_fluid(left)
	nature.erase_fluid(right)
	assert(nature.fluid_cells.is_empty() and nature.moving.is_empty())
	# A free surface cannot flow horizontally without pressure.
	var side := Vector2i(50,50)
	water.add_water(side.x,side.y,false)
	water.activate_incoming(side + Vector2i.RIGHT)
	assert(not water.active_pixels.has(side))
	water.add_water(side.x,side.y-1)
	assert(water.active_pixels.has(side))
	print("PASS water_perf")
	nature.atmosphere.free()
	nature.caves.free()
	nature.sky.free()
	nature.tint.free()
	nature.rock_mask.free()
	nature.free()
	water.free()
	terrain.free()
	get_tree().quit()

extends Node

class TestWorld extends Node:
	var journey := {current=0}
	var reserve_worker

func _ready():
	var world := TestWorld.new()
	var water := preload("res://environment/water.gd").new()
	var terrain := preload("res://environment/terrain.gd").new()
	var nature := preload("res://environment/nature.gd").new()
	terrain.materials.reset(0)
	# Die Testbecken liegen unterhalb der natürlich gefüllten Erdschicht.
	for x in range(1470,1730):
		terrain.materials.column(x,990,1060,terrain.MaterialType.LUFT)
	for x in range(2450,2551):
		terrain.materials.column(x,1190,1220,terrain.MaterialType.LUFT)
	water.terrain = terrain
	water.nature = nature
	world.add_child(nature)
	nature.terrain = terrain
	nature.water = water
	# Entfernte Tropfen schlafen zeitweise, der zweite Spieler weckt sie sofort.
	var far := Vector2i(3200,40)
	assert(water.add_water(far.x,far.y))
	water.simulate_water([Vector2.ZERO])
	assert(water.active_pixels.is_empty() and water.pending(far) and water.has_water(far.x,far.y))
	water.simulate_water([Vector2.ZERO,Vector2(far)])
	assert(water.has_water(far.x,far.y+1))
	for i in 16:
		water.simulate_water([Vector2.ZERO])
	assert(water.pending_positions() == [far+Vector2i.DOWN])
	assert(water.has_water(far.x,far.y+1) and water.active_pixels.is_empty())
	water.simulate_water([Vector2(far)])
	assert(water.has_water(far.x,far.y+2))
	water.update_chunks()
	assert(water.chunk_textures.is_empty())
	var view := Rect2(3180,0,100,100)
	water.stream_view(view)
	assert(water.chunk_textures.has(far/128))
	water.stream_view(Rect2(0,0,100,100))
	assert(water.chunk_textures.is_empty())
	water.stream_view(view)
	assert(water.chunk_textures[far/128].get_image().get_pixel(0,42+water.DEPTH_ROWS).a > 0)
	water.remove_water(far.x,far.y+2)
	# Terrain, Öl und Lava blockieren auch beim schnellen Nachbartest.
	var drop := Vector2i(12,12)
	terrain.materials.put(12,13,terrain.MaterialType.STEIN)
	nature.fluids[Vector2i(11,13)] = nature.OIL
	nature.fluids[Vector2i(13,13)] = nature.LAVA
	assert(water.get_flow_target(drop) == drop)
	nature.fluids.erase(Vector2i(11,13))
	assert(water.get_flow_target(drop) == Vector2i(11,13))
	nature.fluids.clear()
	# Ein dreieckiger Haufen soll ohne Wasserverlust zu einer flachen Schicht werden.
	for x in range(10,51):
		terrain.materials.put(x,80,terrain.MaterialType.STEIN)
	for h in 5:
		for x in range(26+h,35-h):
			water.add_water(x,79-h)
	for step in 100:
		water.simulate_water()
	assert(water.water_pixels.size() == 25)
	for p in water.water_pixels.keys():
		assert(p.y == 79,str(water.water_pixels.keys()))
	assert(water.active_pixels.is_empty())
	for p in water.water_pixels.keys():
		water.remove_water(p.x,p.y)
	# Sonnenwärme entfernt ausschließlich den Regenanteil.
	nature.surface.resize(terrain.WIDTH)
	nature.surface.fill(80)
	assert(water.rainfall(30,3))
	assert(water.add_water(31,79,false))
	for i in 8:
		water.simulate_water()
	assert(water.rain.has(Vector2i(30,79)))
	water.evaporate()
	assert(water.rain.is_empty() and water.water_pixels.size()==1 and water.has_water(31,79))
	water.remove_water(31,79)
	assert(water.rainfall(30,1))
	assert(water.add_water(30,78,false))
	water.evaporate()
	assert(water.rain.is_empty() and water.water_pixels.size()==1)
	water.remove_water(30,79)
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
	# Ohne höheres Reservoir ruht die Oberfläche. Eine Lücke im Schacht
	# muss auch an beiden Rändern der Drucksuche den Ausgleich verhindern.
	var flat := Vector2i(2500,1200)
	for x in range(flat.x-48,flat.x+49):
		for y in range(flat.y,flat.y+13):
			water.add_water(x,y,false)
	start = Time.get_ticks_usec()
	for i in 200:
		assert(water.pressure_source(flat) == flat)
	print("pressure_us=",Time.get_ticks_usec()-start)
	for dx in [-48,48]:
		var source := flat + Vector2i(dx,-2)
		assert(water.add_water(source.x,source.y,false))
		assert(water.pressure_source(flat) == flat)
		assert(water.add_water(source.x,source.y+1,false))
		assert(water.pressure_source(flat) == source)
		water.remove_water(source.x,source.y)
		water.remove_water(source.x,source.y+1)
	# Die Materialmenge muss auch über Chunkgrenzen hinweg erhalten bleiben.
	for kind in [nature.LAVA, nature.OIL]:
		for x in range(1500,1700):
			for y in range(1000,1030):
				var cell := Vector2i(x,y)
				nature.fluids[cell] = kind
				nature.register_fluid(cell)
		start = Time.get_ticks_usec()
		var worst_slice := 0
		var max_slices := 0
		for i in 12:
			nature.step = i+1
			var slices := 0
			var remaining := nature.moving.size()
			while remaining > 0:
				var stamp := Time.get_ticks_usec()
				if slices == 0:
					nature.simulate()
				else:
					nature.continue_fluids()
				worst_slice = maxi(worst_slice,Time.get_ticks_usec()-stamp)
				assert(nature.pending_fluids.size() < remaining)
				remaining = nature.pending_fluids.size()
				slices += 1
				assert(nature.fluids.size() == 6000)
			max_slices = maxi(max_slices,slices)
		print("max_slice_us=",worst_slice," max_slices=",max_slices)
		print("fluid=",kind," steps_us=",Time.get_ticks_usec()-start)
		assert(nature.fluids.size() == 6000)
		var bottom := 1033 if kind == nature.LAVA else 1041
		assert(nature.fluids.get(Vector2i(1600,bottom)) == kind)
		for cell in nature.fluids.keys():
			assert(nature.fluid_cells[Vector2i(cell.x>>6,cell.y>>6)].has(cell))
			assert(not water.water_pixels.has(cell))
			nature.erase_fluid(cell)
		assert(nature.moving.is_empty() and nature.fluid_cells.is_empty())
	# Gleiche Startlage, einmal am Stück und einmal in kleinsten Paketen.
	var reference := {}
	for budget in [1000000, 0]:
		for x in range(2120,2200):
			var point := Vector2i(x,127)
			nature.fluids[point] = nature.LAVA if x % 2 else nature.OIL
			nature.register_fluid(point)
		nature.step = 3
		nature.simulate(budget)
		if budget == 0:
			assert(not nature.pending_fluids.is_empty())
			nature.step = 4
		while not nature.pending_fluids.is_empty():
			nature.continue_fluids(budget)
		assert(nature.fluids.size() == 80)
		if budget == 0:
			assert(nature.fluids == reference)
		else:
			reference = nature.fluids.duplicate()
		for point in nature.fluids.keys():
			assert(point.y == 128)
			nature.erase_fluid(point)
	# Entnommene Zellen dürfen bei Wiederbefüllung nicht im alten Paket fließen.
	for x in range(2200,2280):
		var point := Vector2i(x,200)
		nature.fluids[point] = nature.OIL
		nature.register_fluid(point)
	nature.step = 5
	nature.simulate(0)
	var replaced := Vector2i(2279,200)
	assert(nature.pending_fluids.has(replaced))
	nature.erase_fluid(replaced)
	nature.fluids[replaced] = nature.OIL
	nature.register_fluid(replaced)
	nature.step = 6
	nature.simulate(0)
	while not nature.pending_fluids.is_empty():
		nature.continue_fluids()
	assert(nature.fluids.has(replaced) and nature.fluids.size() == 80)
	nature.step = 7
	nature.simulate()
	assert(nature.fluid_step == 6)
	# Exercise eviction and re-entry with a seam crossing a cold page.
	var blocks = water.WaterPages.new()
	for i in 32:
		blocks.add(Vector2i(i*128,127))
		blocks.add(Vector2i(i*128,128))
	for i in 20:
		blocks.stream(Rect2i(0,0,2,2))
	assert(blocks.packed.size() >= 52 and blocks.keys().size() == 64)
	assert(blocks.packed.has(Vector2i(19,1)))
	assert(blocks.has(Vector2i(19*128,128)))
	blocks.erase(Vector2i(19*128,128))
	assert(blocks.size() == 63 and not blocks.has(Vector2i(19*128,128)))
	# A cold page at the camera edge must still supply the shader overlap.
	water.water_pixels = blocks
	water.stream_view(Rect2(19*128,256,32,32))
	assert(not water.chunk_images.has(Vector2i(19,1)))
	assert(water.add_water(19*128,128,false))
	var key := Vector2i(19,1)
	assert(water.chunk_images[key].get_pixel(0,15).a == 1.0)
	water.remove_water(19*128,127)
	assert(water.chunk_images[key].get_pixel(0,15).a == 0.0)
	water.stream_view(Rect2(0,0,32,32))
	assert(not water.chunk_images.has(key))
	water.stream_view(Rect2(19*128,256,32,32))
	assert(water.chunk_images[key].get_pixel(0,16).a == 1.0)
	assert(water.chunk_images[key].get_pixel(0,15).a == 0.0)
	nature.focus_chunks = [Vector2i.ZERO]
	assert(nature.park_distant(Vector2i(3200,40)))
	assert(not nature.park_distant(Vector2i(100,40)))
	nature.focus_chunks.append(Vector2i(25,0))
	assert(not nature.park_distant(Vector2i(3200,40)))
	print("PASS water_perf")
	nature.atmosphere.free()
	nature.caves.free()
	nature.sky.free()
	nature.tint.free()
	nature.rock_mask.free()
	nature.wildlife.free()
	world.free()
	water.free()
	terrain.free()
	get_tree().quit()

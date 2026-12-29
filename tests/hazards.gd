extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var h = world.hazards
	var t = $"../Terrain"
	var w = $"../Water"
	var p = $"../Player"
	var b = $"../BuildManager"
	var manager = $"../BuildingManager"
	var depot = get_tree().get_first_node_in_group("warehouses")
	world.research.level = 4
	$"../Nature".weather = 0
	$"../Nature".hour = 12
	var sites := []
	for x in range(750,1250):
		for y in range(180,240):
			t.set_terrain_material(x,y,t.MaterialType.ERDE if x < 1110 else t.MaterialType.STEIN)
	for x in [810,898,986]:
		var house = preload("res://buildings/settlement.tscn").instantiate()
		house.position = Vector2(x,180)
		world.add_child(house)
		sites.append(house)
	manager.register_buildings()
	var states = manager.building_states
	for i in 3:
		b.selected_building = b.BuildingType.DYNAMIT+i
		for id in b.costs():
			assert(depot.change_stock(id,b.costs()[id]))
		var point: Vector2 = [Vector2(810,165),Vector2(1110,184),Vector2(986,160)][i]
		p.position = point+Vector2(-65,-10)
		b.update_preview(point)
		assert(b.can_build,b.status_text)
		b.place_building()
	assert(h.charges.size()==2 and states[sites[2]].sprinkler)
	assert(t.hardness_at(Vector2i(1080,180)) < t.hardness_at(Vector2i(1140,180)))
	p.position = Vector2(941,180)
	h._physics_process(4.9)
	assert(h.charges.size()==2)
	h._physics_process(0.11)
	assert(h.charges.size()==1 and states[sites[0]].heat > 0)
	for i in 5:
		h.fire_step()
	assert(states[sites[1]].heat > 0)
	states[sites[2]].heat = 3.0
	h.fire_step()
	assert(states[sites[2]].heat == 0)
	manager.status_timer = 0
	if DisplayServer.get_name() != "headless":
		var camera = p.get_node("Camera2D")
		camera.zoom = Vector2.ONE*2.35
		camera.reset_smoothing()
		camera.force_update_scroll()
		for frame in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
		assert(get_viewport().get_texture().get_image().save_png("res://build/hazards.png") == OK)
	sites[2].staff.append({job=sites[2].FIREFIGHTER,food=90.0,rest=90.0,mood=80.0})
	for i in 14:
		h.fire_step()
	assert(states[sites[0]].heat == 0 and states[sites[1]].heat == 0)
	var key := InputEventKey.new()
	key.keycode = KEY_PERIOD
	key.pressed = true
	get_viewport().push_input(key)
	h._physics_process(0.3)
	assert(h.charges.is_empty())
	assert(not t.is_solid(1084,184) and t.is_solid(1136,184))
	for y in range(80,101):
		w.add_water(1500,y,false)
	for x in range(1501,1511):
		w.add_water(x,100,false)
	for y in range(95,100):
		w.add_water(1510,y,false)
	var surface := Vector2i(1510,95)
	var src = w.pressure_source(surface)
	assert(src != surface)
	var count = w.water_pixels.size()
	var previous = w.active_pixels
	w.active_pixels = {surface:true}
	for x in [1509,1511]:
		t.set_terrain_material(x,96,t.MaterialType.STEIN)
	w.simulate_water()
	previous.merge(w.active_pixels)
	w.active_pixels = previous
	assert(w.has_water(1510,94) and count==w.water_pixels.size())
	h.charges.append({pos=Vector2(900,170),time=2.5})
	var state = Snapshot.capture(world)
	assert(Snapshot.validate(world,state))
	assert(Snapshot.restore(world,state))
	assert(h.charges.size()==1 and h.charges[0].time==2.5)
	assert(manager.building_states[get_tree().get_nodes_in_group("homes").back()].sprinkler)
	print("PASS hazards")
	get_tree().quit()

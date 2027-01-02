extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")
func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var builder = $"../BuildManager"
	var p = $"../Player"
	var depot = get_tree().get_first_node_in_group("warehouses")
	var ground = world.terrain
	world.research.level = 5
	var fleet := []
	var positions := [Vector2(420,180),Vector2(505,180),Vector2(590,180),Vector2(785,180),Vector2(550,115),Vector2(700,115),Vector2(855,180)]
	for x in range(375,901):
		for y in range(180,192):
			ground.set_terrain_material(x,y,ground.MaterialType.STEIN)
	for x in [680,728,776,824]:
		var rail = preload("res://gameplay/transport.tscn").instantiate()
		rail.mode = rail.Mode.TRACK
		rail.position = Vector2(x,185)
		world.add_child(rail)
	builder.selected_building = builder.BuildingType.DAMPFLOK
	p.position = Vector2(680,180)
	builder.update_preview(p.position)
	assert(not builder.can_build and builder.status_text.contains("Gleis"))
	for i in 7:
		p.position = positions[i]
		builder.selected_building = builder.BuildingType.BAGGER+i
		for id in builder.costs():
			assert(depot.change_stock(id,builder.costs()[id]))
		builder.update_preview(p.position)
		assert(builder.can_build,builder.status_text)
		builder.place_building()
		var c = get_tree().get_nodes_in_group("carts").back()
		assert(c.model == i+3)
		fleet.append(c)
		c.grabbed = true
		c.drive(0.05,1,1.0)
		assert(c.fuel < 60,c.MODEL_NAMES[c.model])
		c.fuel = 0.0
		assert(not c.drive(1.0,1,1.0) and c.velocity.x == 0)
		c.cargo[6] = 1
		c.refuel()
		assert(c.fuel == 30 and c.cargo[6] == 0)
		c.grabbed = false
		c.set_physics_process(false)
	var train = fleet[3]
	assert(train.CAPACITY == 900 and train.track_clear(train.position))
	assert(not train.track_clear(train.position + Vector2(110,0)))
	var stack = world.spawn_item(2,fleet[1].position+Vector2(24,-6))
	stack.stack_count = 28
	fleet[1].operate()
	assert(fleet[1].cargo[2] == 24 and stack.stack_count == 4)
	for i in [0,2]:
		var block := Vector2i(fleet[i].position)+Vector2i(29,-8)
		ground.set_terrain_material(block.x,block.y,ground.MaterialType.STEIN)
		fleet[i].operate()
		assert(not ground.is_solid(block.x,block.y))
	for id in world.combat.COST[4]:
		assert(depot.change_stock(id,world.combat.COST[4][id]))
	world.combat.craft(4)
	assert(world.combat.gear[4])
	for x in range(829,882):
		for y in range(139,180):
			$"../Water".add_water(x,y,false)
	var up := InputEventKey.new()
	up.keycode = KEY_UP
	up.physical_keycode = KEY_UP
	up.pressed = true
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	for i in [4,5,6]:
		var machine = fleet[i]
		var start: Vector2 = machine.position
		p.position = start
		machine.grabbed = true
		machine._physics_process(0.05)
		assert(machine.position.y < start.y and machine.fuel < 30)
		machine.grabbed = false
		machine.player_nearby = false
		machine.position = start
	up = up.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	p.position = fleet[6].position
	p.oxygen = 5
	p.update_water_state(1.0)
	assert(p.oxygen == 4.75)
	p.update_water_state(1.0,true)
	assert(p.oxygen > 5)
	p.oxygen = p.MAX_OXYGEN
	p.head_underwater = false
	p.position = Vector2(635,180)
	var camera = p.get_node("Camera2D")
	camera.zoom = Vector2.ONE*1.95
	camera.reset_smoothing()
	camera.force_update_scroll()
	if DisplayServer.get_name() != "headless":
		for frame in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
		assert(get_viewport().get_texture().get_image().save_png("res://build/machines.png") == OK)
	var state = Snapshot.capture(world)
	assert(Snapshot.validate(world,state))
	assert(Snapshot.restore(world,state))
	assert(is_equal_approx(get_tree().get_nodes_in_group("carts").back().fuel,29.95))
	print("PASS machines")
	get_tree().quit()

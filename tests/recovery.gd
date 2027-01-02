extends Node

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var p = world.get_node("Player")
	if "--check-slot-1" in OS.get_cmdline_user_args():
		assert(SaveManager.load_game(world,1))
		print("Slot 1 ",p.spawn_position," -> ",p.position)
		check_walk(p)
		p.respawn()
		check_walk(p)
		print("Slot 1 OK")
		get_tree().quit()
		return
	var depot = get_tree().get_first_node_in_group("warehouses")
	var rooms = world.get_node("HUD").rooms
	p.position = depot.position
	p.spawn_position = p.position
	var stack = world.spawn_item(p.Goods.HOLZ,p.position)
	assert(p.store_item(stack,true))
	rooms.enter()
	assert(p.inside == depot)
	var foot := Vector2i(p.terrain.to_local(p.global_position))
	for x in range(foot.x-8,foot.x+9):
		for y in range(foot.y-10,foot.y):
			p.terrain.set_terrain_material(x,y,p.terrain.MaterialType.ERDE)
	assert(p.collides(p.position))
	rooms.leave()
	assert(p.carried_item == stack and stack.visible)
	assert(p.position == p.spawn_position + Vector2.UP*10)
	check_walk(p)
	p.respawn()
	check_walk(p)
	p.position = p.spawn_position + Vector2.UP*40
	var free: Vector2 = p.position
	p.recover_position()
	assert(p.position == free)
	print("Recovery OK")
	get_tree().quit()

func check_walk(p):
	assert(not p.collides(p.position))
	var start: Vector2 = p.position
	p.touch_keys.append(KEY_D)
	for i in 12:
		p._physics_process(1.0/60)
	p.touch_keys.erase(KEY_D)
	print("Walking ",start," -> ",p.position)
	assert(p.position.x > start.x+5)


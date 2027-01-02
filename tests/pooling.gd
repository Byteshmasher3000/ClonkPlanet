extends Node

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	world.particle_density = 1.0
	var player = $"../Player"
	var water = $"../Water"
	var manager = $"../BuildingManager"
	var p: Vector2 = player.position
	var item = world.spawn_item(1,p)
	item.grounded = true
	item.pickup_timer = 2
	item.charge = 10
	item.stack_count = 3
	item.pick_up(player)
	world.recycle_item(item)
	assert(not item.is_in_group("items") and not item.can_process() and not item.visible)
	assert(item.get_parent() != world)
	var next = world.spawn_item(2,p,Vector2.UP)
	assert(next == item and next.item_type == 2 and next.stack_count == 1)
	assert(next.can_process() and next.visible and next.is_in_group("items"))
	assert(not next.carrier and not next.grounded and next.charge == 0 and next.pickup_timer == 0)
	assert(next.velocity == Vector2.UP)
	for i in 50:
		water.splash(p,100)
	assert(water.splash_pool.slots.size() == 12)
	var drop = water.splash_pool.slots[0]
	drop.finished.emit()
	water.splash(p,300)
	assert(drop.visible and drop.amount == 24)
	manager.create_particles(p,Color.RED,5)
	manager.update_particles(2.0)
	assert(manager.idle_particles.size() == 5)
	manager.create_particles(p,Color.BLUE,5)
	assert(manager.idle_particles.is_empty() and manager.particles[0].color == Color.BLUE)
	print("PASS pooling")
	get_tree().quit()

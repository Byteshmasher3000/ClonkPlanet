extends Node

const Walker = preload("res://environment/walker.gd")

func _ready():
	call_deferred("run")

func preview(key: String):
	if DisplayServer.get_name() == "headless":
		return
	var camera = $"../Player/Camera2D"
	camera.zoom = Vector2.ONE*3.1
	camera.reset_smoothing()
	camera.force_update_scroll()
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	get_viewport().get_texture().get_image().save_png("res://build/view_"+key+".png")

func run():
	var world = get_parent()
	var population = world.population
	var player = $"../Player"
	var rooms = $"../HUD".rooms
	var nature = $"../Nature"
	print("Villages ",population.villages)
	assert(not population.villages.is_empty())
	var trader = population.get_child(2)
	var resident = population.get_child(0)
	assert(trader.role == Walker.MERCHANT and resident.role == Walker.VILLAGER)
	player.position = trader.position+Vector2(-17,0)
	await preview("village")
	player.position = trader.position
	rooms.enter()
	assert(player.inside == trader and player.visible and rooms.kind == "markets")
	var coins = world.market.coins
	rooms.trade_rows[0].buy.pressed.emit()
	assert(world.market.coins < coins and player.count_items(2) == 1)
	var pos = trader.position
	trader.advance(0.1)
	assert(trader.position == pos)
	rooms.leave()
	player.position = resident.position
	rooms.enter()
	assert(rooms.kind == "locals" and not rooms.status.text.is_empty())
	rooms.leave()
	population.encounter()
	var guest = population.get_child(-1)
	assert(guest.role == Walker.GUEST)
	var task = guest.TASKS[guest.code%guest.TASKS.size()]
	var goods = world.spawn_item(task[2],player.position)
	goods.stack_count = task[3]
	player.store_item(goods)
	player.position = guest.position
	rooms.enter()
	assert(player.inside == guest)
	await preview("encounter")
	assert(rooms.recipe_scroll.custom_minimum_size.y >= 40)
	coins = world.market.coins
	rooms.keys[KEY_U].pressed.emit()
	guest.help_guest()
	assert(guest.helped and world.market.coins == coins+task[4])
	rooms.leave()
	var animal = population.get_children().filter(func(a): return a.role >= Walker.HARE)[0]
	assert(not animal.can_stand(-1))
	assert(not animal.can_stand(nature.generator.sea.get_center().x))
	var snapshot = SaveManager.Snapshot.capture(world)
	assert(SaveManager.Snapshot.restore(world,snapshot))
	assert(population.snapshot() == snapshot.population)
	assert(population.get_child(-1).helped)
	var updated = snapshot.population.duplicate(true)
	updated.people[0][3] += 1.0
	population.sync(updated)
	assert(population.snapshot() == updated)
	updated.people.pop_back()
	population.sync(updated)
	assert(population.snapshot() == updated)
	print("PASS population")
	get_tree().quit()

extends Node

func _enter_tree():
	# Terrain wurde bereits instanziiert, erzeugt die Karte aber erst in _ready.
	Worlds.choose(Worlds.MIXED, 1039995669)
	$"../Terrain".map_seed = Worlds.map_seed
	$"../Terrain".variation = Worlds.variation
	seed(Worlds.map_seed)

func _ready():
	call_deferred("run")

func preview(key: String):
	if DisplayServer.get_name() == "headless":
		return
	var camera = $"../Player/Camera2D"
	camera.zoom = Vector2.ONE*3
	camera.reset_smoothing()
	camera.force_update_scroll()
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	get_viewport().get_texture().get_image().save_png("res://build/view_"+key+".png")

func run():
	get_parent().research.level = 4
	var world = get_parent()
	var player = $"../Player"
	var builder = $"../BuildManager"
	var rooms = $"../HUD".rooms
	var market = world.market
	var depot = get_tree().get_first_node_in_group("warehouses")
	depot.stored_planks = 4
	depot.stored_bricks = 2
	depot.stored_stone = 4
	builder.selected_building = builder.BuildingType.HANDEL
	var site := Vector2(2300, world.prepare_ground(2300, 60))
	assert(site.y >= 0, str("Kein Baugrund bei ", site))
	player.position = site + Vector2.LEFT * 48
	builder.update_preview(site)
	assert(builder.can_build, str("Seed ", Worlds.map_seed, " Bauplatz ", site, " ", builder.status_text))
	builder.place_building()
	var post = get_tree().get_first_node_in_group("markets")
	player.position = post.position+Vector2.LEFT*31
	await preview("post")
	player.position = post.position
	rooms.enter()
	assert(rooms.kind == "markets" and market.coins == 40)
	var wood = market.offers[2]
	rooms.trade_rows[0].buy.pressed.emit()
	assert(player.count_items(2) == 1 and market.coins == 40-wood.buy)
	rooms.trade_rows[0].sell.pressed.emit()
	assert(player.count_items(2) == 0 and market.coins == 40-wood.buy+wood.sell)
	var balance: int = market.coins
	market.transact(post,market.day,"buy",5)
	assert(market.coins == balance)
	var job = market.orders[0]
	assert(depot.change_stock(job.id,job.amount-1))
	assert(player.store_item(world.spawn_item(job.id,player.position)))
	rooms.trade_tick = 0
	rooms.refresh_market()
	await preview("market")
	rooms.market_tab.pressed.emit()
	assert(not rooms.trade_rows[0].deliver.disabled)
	await preview("orders")
	rooms.trade_rows[0].deliver.pressed.emit()
	assert(market.coins == balance+job.reward and market.completed == 1)
	assert(depot.get_stock(job.id) == 0 and player.count_items(job.id) == 0)
	assert(depot.change_stock(job.id,job.amount))
	market.transact(post,market.day,"order",0)
	assert(market.coins == balance+job.reward and depot.get_stock(job.id) == job.amount)
	rooms.leave()
	var state = SaveManager.Snapshot.capture(world)
	var prices = market.offers.duplicate(true)
	market.coins = 0
	assert(SaveManager.Snapshot.restore(world,state))
	market.sync(world)
	assert(market.offers == prices and market.orders[0] == job)
	assert(market.completed == 1 and market.coins == balance+job.reward)
	assert($"../HUD".journal.spent == wood.buy and $"../HUD".journal.earned == wood.sell+job.reward)
	post = get_tree().get_first_node_in_group("markets")
	player.position = post.position
	rooms.enter()
	var previous: int = market.day
	$"../Nature".clock += $"../Nature".DAY
	market.transact(post,previous,"buy",0)
	assert(market.coins == balance+job.reward and market.completed == 0)
	assert(market.day == previous+1 and market.offers != prices)
	while player.inventory.has(null):
		assert(player.store_item(world.spawn_item(player.BATTERY,player.position)))
	assert(market.transact(post,market.day,"buy",0) == "Inventar voll")
	assert(market.coins == balance+job.reward)
	rooms.leave()
	state.erase("market")
	assert(SaveManager.Snapshot.restore(world,state))
	assert(market.coins == 40 and market.completed == 0)
	print("PASS trade")
	get_tree().quit()

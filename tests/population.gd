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
	var trader = population.get_children().filter(func(a): return a.role == Walker.MERCHANT)[0]
	var resident = population.get_child(0)
	assert(trader.role == Walker.MERCHANT and resident.role == Walker.VILLAGER)
	assert(population.houses.size() == population.villages.size()*2)
	assert(population.get_children().filter(func(a): return a.role >= Walker.HARE).size() <= 5)
	var market = population.houses[0]
	check_prices(world,market)
	var council = population.houses[1]
	for house in population.houses:
		if house.shop:
			player.position = house.position
			await preview("town_"+str(house.style))
	player.position = market.position
	await preview("village")
	rooms.enter()
	assert(player.inside == market and rooms.interior.visible and not player.visible)
	await preview("hall")
	rooms.switch_market()
	var job = world.market.orders[0]
	var payout = world.market.reward(market,job)
	var initial = world.market.coins
	var depot = get_tree().get_first_node_in_group("warehouses")
	assert(depot.change_stock(job.id,job.amount))
	rooms.trade_rows[0].deliver.pressed.emit()
	assert(world.market.coins == initial+payout)
	assert(population.relations[market.zone] == 1)
	rooms.leave()
	player.position = council.position
	rooms.enter()
	assert(player.inside == council and rooms.kind == "council")
	await preview("council")
	var balance = world.market.coins
	rooms.keys[KEY_I].pressed.emit()
	council.negotiate(1)
	assert(population.relations[market.zone] == 2 and world.market.coins == balance-council.COST)
	rooms.leave()
	player.position = market.position
	rooms.enter()
	var id = market.SPECIALS[market.style][0]
	var quote = world.market.quote(market,id)
	assert(quote.buy < world.market.offers[id].buy and quote.buy >= quote.sell)
	balance = world.market.coins
	assert(rooms.trade_rows[0].id == id)
	rooms.trade_rows[0].buy.pressed.emit()
	assert(world.market.coins == balance-quote.buy)
	rooms.trade("sell",id,world.market.day)
	rooms.leave()
	if population.houses.size() >= 4:
		var second = population.houses[3]
		player.position = second.position
		rooms.enter()
		assert(player.inside == second)
		var gift = second.GIFTS[second.style]
		var material = gift.keys()[0]
		assert(depot.change_stock(material,gift[material]))
		var before = depot.get_stock(material)
		rooms.keys[KEY_U].pressed.emit()
		assert(population.relations[second.zone]==1 and depot.get_stock(material)==before-gift[material])
		rooms.leave()
	player.position = trader.position
	rooms.enter()
	assert(player.inside == trader and player.visible and rooms.kind == "markets")
	var cargo = world.market.assortment(trader)
	assert(cargo.size() == 12 and rooms.trade_rows.size() == cargo.size())
	assert(cargo.has(0) and cargo.has(2) and cargo == world.market.assortment(trader))
	assert(world.market.transact(trader,world.market.day,"buy",1) == "Ware nicht verfügbar")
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
	player.position = Vector2(300,nature.surface[300])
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
	updated.relations[0] = 3
	assert(not population.valid(updated))
	updated.erase("relations")
	updated.people.append([Walker.MERCHANT,1000,1,1000.0,1,0.0,false])
	assert(population.valid(updated))
	population.restore(updated)
	assert(population.relations == [0,0,0,0])
	assert(population.get_children().filter(func(a): return a.role == Walker.MERCHANT).size()==1)
	print("PASS population")
	get_tree().quit()

func check_prices(world,hall):
	var economy = world.market
	var nature = world.get_node("Nature")
	var clock = nature.clock
	economy.sync(world)
	var saved = economy.snapshot()
	var start = economy.region(hall).duplicate(true)
	var routes := 0
	var player = world.get_node("Player")
	var journal = world.get_node("HUD").journal
	var old_journal = journal.snapshot()
	var origin = player.position
	var tested := false
	for shop in world.population.houses:
		if not shop.shop:
			continue
		var local = economy.region(shop)
		assert(local.goods[0] == shop.SPECIALS[shop.style][0])
		for id in economy.BASE:
			var offer = economy.quote(shop,id)
			var standard = economy.offers[id]
			assert(offer.sell < offer.buy and offer.sell <= standard.buy and offer.buy >= standard.sell)
			if id in local.wanted:
				assert(offer.sell >= standard.sell)
			var route = economy.best_route(shop,id,offer.buy)
			if not route.is_empty():
				routes += 1
				if not tested and offer.buy <= economy.coins:
					var balance = economy.coins
					player.position = shop.position
					player.inside = shop
					economy.transact(shop,economy.day,"buy",id)
					assert(economy.coins == balance-offer.buy)
					for destination in world.population.houses:
						if destination.shop and world.population.TOWNS[destination.zone] == route.town:
							player.position = destination.position
							player.inside = destination
							economy.transact(destination,economy.day,"sell",id)
					assert(economy.coins == balance+route.profit)
					player.inside = null
					player.position = origin
					tested = true
	if world.population.villages.size() == 4:
		assert(routes > 0 and tested)
	journal.restore(old_journal)
	nature.clock = nature.DAY
	economy.sync(world)
	assert(economy.region(hall) == start)
	nature.clock = nature.DAY * economy.PERIOD
	economy.sync(world)
	assert(economy.region(hall).goods != start.goods)
	nature.clock = clock
	economy.restore(saved)
	economy.sync(world)
	assert(economy.region(hall) == start)

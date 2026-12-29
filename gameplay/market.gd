extends RefCounted

const Materials = preload("res://gameplay/materials.gd")
const NAMES = preload("res://buildings/warehouse.gd").ITEM_NAMES
const BASE := {2:6,0:4,6:9,7:2,15:3,8:5,3:3,4:7,9:13,21:15,22:18,20:24,1:32,
	10:40,24:44,23:66,5:75,11:54,12:87}
const POOLS := [[2,0,6,3,4,15],[9,21,22,20,1],[10,24,23,5,11,12]]
const CLIENTS := ["Dorfverwaltung","Bergwerksgilde","Hafenmeisterei"]
const START := 40
var coins := START
var day := -1
var completed := 0
var offers := {}
var orders := []

func sync(world):
	var nature = world.get_node("Nature")
	# Die Welt startet um 08:00 Uhr. Tageswechsel immer um Mitternacht.
	var today := floori(nature.clock/nature.DAY + 8.0/24.0)
	if day == today and not offers.is_empty():
		return
	if day != today:
		completed = 0
	day = today
	offers.clear()
	orders.clear()
	var rng := Worlds.generator(world.terrain.map_seed,world.terrain.profile,90+day)
	for id in BASE:
		var price := maxi(1,roundi(BASE[id]*rng.randf_range(0.76,1.24)))
		offers[id] = {sell=price,buy=ceili(price*1.40)}
	for i in POOLS.size():
		var id: int = POOLS[i][rng.randi_range(0,POOLS[i].size()-1)]
		var amount := rng.randi_range(2,4-i)+2*(2-i)
		orders.append({id=id,amount=amount,reward=ceili(offers[id].sell*amount*1.25)})

func snapshot() -> Dictionary:
	return {coins=coins,day=day,completed=completed}

func valid(data) -> bool:
	return data is Dictionary and data.get("coins") is int and data.coins >= 0 and data.get("day") is int and data.day >= -1 and data.get("completed") is int and data.completed in range(8)

func restore(data: Dictionary):
	coins = data.get("coins",START)
	day = data.get("day",-1)
	completed = data.get("completed",0)
	offers.clear()
	orders.clear()

func quote(post, id: int) -> Dictionary:
	var offer = offers[id]
	if not post.is_in_group("town_shops"):
		return offer
	return {sell=offer.sell,buy=maxi(offer.sell,post.price(id,offer.buy))}

func transact(post, quoted_day: int, action: String, key: int) -> String:
	if not is_instance_valid(post) or post.is_queued_for_deletion():
		return "Handelsposten geschlossen"
	var roaming: bool = post.is_in_group("locals") and post.role == post.MERCHANT
	if not roaming and not post.is_in_group("markets") and not post.is_in_group("town_shops"):
		return "Handelsposten geschlossen"
	var world = post.world if roaming else post.get_parent()
	var player = world.get_node("Player")
	if world.market != self or player.inside != post or player.is_dead:
		return "Handelsposten betreten"
	sync(world)
	if day != quoted_day:
		return "Neuer Markttag · Preise prüfen"
	var stock := Materials.new(player,post.global_position)
	if action == "order":
		if key not in range(orders.size()) or completed & (1<<key):
			return "Auftrag nicht verfügbar"
		var job = orders[key]
		if not stock.consume({job.id:job.amount}):
			return "Lieferung unvollständig"
		completed |= 1<<key
		if post.is_in_group("town_shops"):
			world.population.relations[post.zone] = maxi(1,world.population.relations[post.zone])
		coins += job.reward
		world.get_node("HUD").journal.earned += job.reward
		return "Geliefert · +%d Münzen" % job.reward
	if not offers.has(key):
		return "Ware nicht verfügbar"
	var price = quote(post,key)
	if action == "sell":
		if not stock.consume({key:1}):
			return "Kein Bestand"
		coins += price.sell
		world.get_node("HUD").journal.earned += price.sell
		return "%s verkauft · +%d" % [NAMES[key],price.sell]
	if action != "buy" or coins < price.buy:
		return "Zu wenig Münzen"
	if player.slot_for(key) < 0:
		return "Inventar voll"
	var item = world.spawn_item(key,player.position)
	if not player.store_item(item):
		item.queue_free()
		return "Inventar voll"
	coins -= price.buy
	world.get_node("HUD").journal.spent += price.buy
	return "%s gekauft · −%d" % [NAMES[key],price.buy]

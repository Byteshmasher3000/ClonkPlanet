extends RefCounted

const Materials = preload("res://gameplay/materials.gd")
static var NAMES = preload("res://data/goods.gd").NAMES
static var BASE = preload("res://data/goods.gd").PRICES
const POOLS = preload("res://data/goods.gd").POOLS
const CLIENTS := ["Dorfverwaltung","Bergwerksgilde","Hafenmeisterei"]
const START := 40
var coins := START
var day := -1
var completed := 0
var offers := {}
var orders := []
const PERIOD := 3
var regions := {}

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
	regions.clear()
	var rng := Worlds.generator(world.terrain.map_seed,world.terrain.profile,90+day)
	for id in BASE:
		var price := maxi(1,roundi(BASE[id]*rng.randf_range(0.76,1.24)))
		offers[id] = {sell=price,buy=ceili(price*1.40)}
	for i in POOLS.size():
		var id: int = POOLS[i][rng.randi_range(0,POOLS[i].size()-1)]
		var amount := rng.randi_range(2,4-i)+2*(2-i)
		orders.append({id=id,amount=amount,reward=ceili(offers[id].sell*amount*1.25)})

const G = preload("res://data/goods.gd").ItemType
const BASICS := [G.HOLZ,G.STEIN,G.KOHLE,G.ERDE,G.SAND,G.SETZLING,G.BRETT,G.ZIEGEL,G.BROT]

func assortment(post) -> Array:
	if not post.is_in_group("locals") or post.role != post.MERCHANT:
		return offers.keys()
	var result := BASICS.duplicate()
	var terrain = post.world.terrain
	var random := Worlds.generator(terrain.map_seed,terrain.profile,3700+day)
	var pool := POOLS[2].duplicate()
	for i in 3:
		result.append(pool.pop_at(random.randi_range(0,pool.size()-1)))
	return result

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
	regions.clear()

# Ein regionaler Trend gilt drei Tage. Tagespreise und Aufträge bleiben weltweit
# reproduzierbar, unabhängig von der Reihenfolge der besuchten Markthallen.
func region(post) -> Dictionary:
	if regions.has(post.zone):
		return regions[post.zone]
	var terrain = post.town.world.terrain
	var period := floori(float(day)/PERIOD)
	var rng := Worlds.generator(terrain.map_seed,terrain.profile,40000+period*4+post.zone)
	var local_goods: Array = post.exports.duplicate()
	var sought: Array = post.imports.duplicate()
	var other := BASE.keys().filter(func(id): return id not in local_goods and id not in sought)
	var start := posmod(terrain.map_seed+post.zone*5+period,other.size())
	local_goods.append(other[start])
	sought.append(other[(start+3)%other.size()])
	var rates := {}
	for id in BASE:
		var factor := rng.randf_range(0.86,1.14)
		if id in local_goods:
			factor = rng.randf_range(0.76,0.84)
		elif id in sought:
			factor = rng.randf_range(1.30,1.48)
		rates[id] = factor
	regions[post.zone] = {goods=local_goods,wanted=sought,rates=rates}
	return regions[post.zone]

func quote(post, id: int) -> Dictionary:
	var offer = offers[id]
	if not post.is_in_group("town_shops"):
		return offer
	var factor: float = region(post).rates[id]
	# Handelsposten neben einer Stadt dürfen keine Endlosschleife für Münzen bilden.
	var sell := clampi(roundi(offer.sell*factor),1,offer.buy)
	var asking := roundi(offer.buy*factor)
	if id in post.exports:
		# Platz für den vollen Vertragsrabatt lassen, auch bei günstigen Ortswaren.
		asking = maxi(asking,roundi(offer.sell*1.25))
	var buy: int = maxi(offer.sell,post.price(id,asking))
	return {sell=sell,buy=maxi(sell+1,buy)}

func best_route(post, id: int, buy: int) -> Dictionary:
	var best := {}
	for other in post.town.houses:
		if other == post or not other.shop or not other.visible:
			continue
		var profit: int = quote(other,id).sell - buy
		if profit > best.get("profit",0):
			best = {profit=profit,town=other.town.TOWNS[other.zone],direction="←" if other.position.x < post.position.x else "→"}
	return best

func reward(post, job: Dictionary) -> int:
	return maxi(job.reward,ceili(quote(post,job.id).sell*job.amount*1.25))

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
		var payout := reward(post,job)
		coins += payout
		world.get_node("HUD").journal.earned += payout
		return "Geliefert · +%d Münzen" % payout
	if not offers.has(key) or (roaming and key not in assortment(post)):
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

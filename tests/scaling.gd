extends Node

func _enter_tree():
	Worlds.choose(Worlds.MIXED,4185)
	$"../Terrain".map_seed = 4185

func _ready():
	call_deferred("run")

const Goods = preload("res://data/goods.gd")
const Plans = preload("res://data/blueprints.gd")
const Production = preload("res://data/production.gd")

func check_cost(cost: Dictionary):
	for id in cost:
		assert(Goods.DATA.has(id) and cost[id] > 0)

func check_catalogs():
	assert(Goods.ItemType.size() == Goods.DATA.size())
	for id in Goods.ItemType.values():
		assert(Goods.DATA[id].group in Goods.GROUPS and not Goods.NAMES[id].is_empty())
	for id in Goods.CARGO_TYPES:
		assert(Goods.DATA[id].weight > 0 and Goods.CARGO_TYPES.count(id) == 1)
	for id in Goods.TRADE_ORDER:
		assert(Goods.PRICES[id] > 0)
	for id in Plans.BuildingType.values():
		assert(Plans.TIERS[id] in range(1,8))
		check_cost(Plans.PLANS[id][1])
	for id in Plans.DEVICES:
		check_cost(Plans.DEVICES[id])
	assert(Production.MODELS.size() == Production.RECIPES.size())
	for recipes in Production.RECIPES:
		for recipe in recipes:
			check_cost(recipe.inputs)
			assert(Goods.DATA.has(recipe.output) and recipe.amount > 0)
			assert(recipe.seconds > 0 and recipe.tier in range(1,8))

func run():
	check_catalogs()
	var index := preload("res://environment/spatial_index.gd").new()
	var area := Rect2(-1,-1,130,130)
	for p in [Vector2i(-1,-1),Vector2i(128,128),Vector2i(129,129)]:
		index.add(p)
	assert(index.query(area).size() == 2)
	index.erase(Vector2i(-1,-1))
	assert(index.query(area) == [Vector2i(128,128)])
	var player = $"../Player"
	var nature = $"../Nature"
	var terrain = $"../Terrain"
	var original: Vector2 = player.global_position
	var result := 0
	var start := Time.get_ticks_usec()
	for i in 2000:
		player.global_position = terrain.to_global(Vector2((i*73)%5900, (i*37)%4300))
		result += nature.forage.nearest(player).kind
	player.global_position = original
	print("foraging_us=",Time.get_ticks_usec()-start," checksum=",result," plants=",nature.caves.plants.size())
	assert(result == 1684)
	var cart = preload("res://gameplay/cart.gd").new()
	cart.cargo.fill(1)
	start = Time.get_ticks_usec()
	var weight := 0.0
	for i in 20000:
		weight += cart.get_cargo_weight()
	print("cargo_us=",Time.get_ticks_usec()-start," weight=",weight)
	cart.free()
	assert(is_equal_approx(weight,2400000.0))
	print("PASS scaling")
	get_tree().quit()

extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")
const G = preload("res://gameplay/item.gd").ItemType
@onready var world = get_parent()
@onready var terrain = $"../Terrain"
@onready var nature = $"../Nature"
@onready var player = $"../Player"
@onready var builder = $"../BuildManager"
@onready var tech = world.research
var depot

func _ready():
	call_deferred("run")

func place(plan: int, x: int):
	builder.selected_building = plan
	builder.preview_position = Vector2(x,120)
	builder.preview_x = x
	builder.can_build = true
	for item in builder.costs():
		assert(depot.change_stock(item,builder.costs()[item]))
	builder.place_building()

func supply(key: String):
	for item in tech.PROJECTS[key].cost:
		assert(depot.change_stock(item,tech.PROJECTS[key].cost[item]))

func run():
	depot = get_tree().get_first_node_in_group("warehouses")
	depot.level = 3
	tech.level = 4
	var f = nature.forage
	var caves = nature.caves
	assert(f.roots.size() >= 3)
	var bush: Vector2i = f.roots.find_key(G.BEEREN)
	player.position = Vector2(bush)
	player.use_hand()
	assert(player.count_items(G.BEEREN) == 1 and not f.ready_at(bush,nature.clock))
	assert(f.ready_at(bush,nature.clock+90))
	player.select_hand(player.hand if player.carried_item else 0)
	player.health = player.MAX_HEALTH
	player.use_hand()
	assert(player.count_items(G.BEEREN) == 1)
	player.health = 60
	player.use_hand()
	assert(player.health == 68 and player.count_items(G.BEEREN) == 0)
	var giant: Vector2i = f.giants.keys().filter(func(p): return f.open_site(nature,p))[0]
	player.position = Vector2(giant)
	assert(f.nearest(player).point == giant and f.nearest(player).kind == G.LEUCHTPILZ)
	assert(f.gather(player).begins_with("+1"))
	assert(not f.ready_at(giant,nature.clock) and f.ready_at(giant,nature.clock+180))
	var gathered := {G.LEUCHTPILZ:giant}
	for p in caves.plants:
		player.position = Vector2(p)
		var site = f.nearest(player)
		if site.kind not in [G.LEUCHTPILZ,G.LICHTKRISTALL,G.STERNKRISTALL] or gathered.has(site.kind):
			continue
		assert(not f.gather(player).is_empty())
		gathered[site.kind] = p
		assert(f.ready_at(p,nature.clock+190) == (site.kind == G.LEUCHTPILZ))
		if gathered.size() == 3:
			break
	assert(gathered.size() == 3)
	place(builder.BuildingType.KUECHE,1200)
	var kitchen = get_tree().get_nodes_in_group("factories").back()
	assert(kitchen.model == kitchen.KITCHEN)
	for i in kitchen.RECIPES[kitchen.model].size():
		var recipe = kitchen.RECIPES[kitchen.model][i]
		for item in recipe.inputs:
			assert(depot.change_stock(item,recipe.inputs[item]))
		kitchen.start_production(i)
		assert(kitchen.production_active)
		kitchen.finish_production()
		assert(kitchen.stock[i] == recipe.amount)
	assert(kitchen.take(3))
	player.health = 10
	player.use_hand()
	assert(player.health == 60)
	place(builder.BuildingType.WOHNHAUS,1350)
	var home = get_tree().get_nodes_in_group("settlements").back()
	assert(kitchen.take(1))
	home.transfer_food(G.BROT,true)
	assert(home.bread == 1)
	home.transfer_food(G.BROT,false)
	assert(home.bread == 0 and player.count_items(G.BROT) == 1)
	world.rules.mode = world.rules.SURVIVAL
	world.rules.hunger = 30
	player.health = 100
	player.use_food(G.BROT)
	assert(world.rules.hunger == 70 and player.count_items(G.BROT) == 0)
	world.rules.mode = world.rules.FREE
	place(builder.BuildingType.LABOR,1500)
	place(builder.BuildingType.MUSEUM,1700)
	var museum = get_tree().get_nodes_in_group("museums").back()
	supply("relic")
	assert(not tech.enqueue(player,"relic"))
	var center: Vector2i = caves.vaults.values()[0]
	var chest: Vector2i = center+caves.Treasure.CHEST
	terrain.dig(center+Vector2i(-40,0),3,[terrain.MaterialType.ERDE])
	assert(not caves.collect(chest).is_empty())
	museum.toggle_exhibit(chest)
	for key in ["relic","regional","botany","medicine"]:
		if key != "relic":
			supply(key)
		assert(tech.enqueue(player,key))
		tech.work(60,world)
		assert(tech.has(key))
	assert(museum.featured.has(chest) and caves.collection.has(chest))
	player.health = 10
	assert(kitchen.take(3) == false)
	assert(depot.change_stock(G.MEDIZIN,1))
	depot.withdraw_item(G.MEDIZIN)
	player.use_hand()
	assert(player.health == 85)
	for profile in Worlds.NAMES.size():
		tech.configure(profile)
		assert(tech.regional(profile) and tech.PROJECTS.regional.title.begins_with(Worlds.NAMES[profile]))
	tech.configure(Worlds.KNIGHTS)
	player.invulnerable_timer = 0
	player.take_damage(20)
	assert(player.health == 70)
	tech.configure(Worlds.OCEAN)
	player.position = terrain.to_global(Vector2(400,100))
	for x in range(397,404):
		assert($"../Water".add_water(x,79))
	var oxygen = player.oxygen
	player.update_water_state(2.0)
	assert(player.oxygen == oxygen-1)
	tech.configure(Worlds.SNOW)
	nature.clock = 3*nature.DAY
	var field = preload("res://buildings/settlement.tscn").instantiate()
	field.model = field.FIELD
	world.add_child(field)
	field.produce(home,46.0,1.0,1)
	assert(home.grain == 6)
	nature.clock = 0.0
	tech.configure(Worlds.DESERT)
	assert(kitchen.oil_cost({oil=30}) == 20)
	tech.configure(Worlds.WEST)
	var furnace = preload("res://buildings/factory.tscn").instantiate()
	world.add_child(furnace)
	assert(furnace.yield_count({output=G.GOLDBARREN,amount=1}) == 2)
	tech.configure(terrain.profile)
	assert(kitchen.yield_count(kitchen.RECIPES[kitchen.model][1]) == 4)
	assert(Snapshot.restore(world,Snapshot.capture(world)))
	assert(not f.ready_at(gathered[G.STERNKRISTALL],nature.clock+500))
	print("PASS harvest")
	get_tree().quit()

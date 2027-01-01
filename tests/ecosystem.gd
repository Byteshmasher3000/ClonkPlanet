extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")
const G = preload("res://data/goods.gd").ItemType
const Prod = preload("res://data/production.gd")
@onready var world = get_parent()
@onready var builder = $"../BuildManager"
@onready var nature = $"../Nature"
@onready var player = $"../Player"
@onready var fauna = nature.wildlife

func _enter_tree():
	Worlds.choose(Worlds.MIXED,4185)
	$"../Terrain".map_seed = 4185

func _ready():
	call_deferred("run")

func run():
	assert(fauna.make_call(fauna.WOLF,false).data.size() == 23040)
	assert(fauna.make_call(fauna.SHARK,true).data.count(0) < 5600)
	var focus: Array[Vector2] = [Vector2.ZERO]
	var distant := Vector2(2200,40)
	var updates := 0
	for tick in 5:
		fauna.movement_tick = tick
		assert(fauna.movement_due(Vector2.ZERO,Vector2(50,20),focus))
		updates += int(fauna.movement_due(distant,distant,focus))
	assert(updates == 1)
	for pair in [[1400,5],[4200,1]]:
		updates = 0
		for i in 10:
			fauna.movement_tick = i
			updates += int(fauna.movement_due(Vector2.ZERO,Vector2(pair[0],40),focus))
		assert(updates == pair[1])
	focus.append(distant)
	assert(fauna.movement_due(distant,distant,focus))
	fauna.movement_tick = 0
	var counts := {}
	for a in fauna.beasts:
		if a.kind <= fauna.HEN and a.pos.y < 780:
			assert(not world.population.near_village(int(a.pos.x)))
		counts[fauna.NAMES[a.kind]] = counts.get(fauna.NAMES[a.kind],0)+1
	print(counts)
	assert(fauna.wild_count() <= fauna.WILD_LIMIT)
	for k in fauna.NAMES.size():
		if k not in [fauna.SHARK,fauna.HEN]:
			assert(counts.has(fauna.NAMES[k]),fauna.NAMES[k])
	assert(fauna.valid(fauna.snapshot()))
	world.research.level = 4
	var depot = get_tree().get_first_node_in_group("warehouses")
	depot.level = 3
	var first_fish = fauna.beasts.filter(func(a): return a.kind == fauna.FISH).front()
	for model in range(8,15):
		var id: int = Prod.MODELS[model]
		builder.selected_building = id
		assert(builder.get_half_width() == 40)
		builder.preview_position = Vector2(700+110*(model-8),150)
		builder.preview_x = int(builder.preview_position.x)
		builder.can_build = true
		for item in builder.costs():
			assert(depot.change_stock(item,builder.costs()[item]))
		builder.place_building()
		var site = get_tree().get_nodes_in_group("factories").back()
		assert(site.model == model and $"../BuildingManager".plan_id(site) == id)
		for index in Prod.RECIPES[model].size():
			var recipe: Dictionary = Prod.RECIPES[model][index]
			for item in recipe.inputs:
				assert(depot.change_stock(item,recipe.inputs[item]))
			if recipe.output == G.FISCH:
				site.start_production(index)
				assert(not site.production_active)
				site.position = first_fish.pos
			site.start_production(index)
			assert(site.production_active,site.status_text)
			site.finish_production()
			assert(site.stock[index] == recipe.amount)
			if model == site.STABLE:
				site.start_production(index)
				assert(not site.production_active)
	var saved = Snapshot.capture(world)
	assert(Snapshot.validate(world,saved))
	var original = fauna.beasts.duplicate(true)
	fauna.beasts.clear()
	assert(Snapshot.restore(world,saved))
	assert(fauna.beasts == original)
	var broken = fauna.snapshot()
	broken.animals[0].kind = -1
	assert(not fauna.valid(broken))
	var worm = fauna.beasts.filter(func(a): return a.kind == fauna.WORM).front()
	fauna.move(worm)
	assert(not nature.terrain.is_solid(int(worm.pos.x),int(worm.pos.y)))
	var bear = fauna.beasts.filter(func(a): return a.kind == fauna.BEAR).front()
	nature.clock = nature.DAY*3
	assert(fauna.sleeping(bear))
	var found := false
	for p in nature.forage.roots:
		if nature.forage.crop(nature,p) == G.FROSTBLUME:
			found = true
			assert(nature.temperature(p.x)<0)
	assert(found)
	nature.clock = 10.0
	fauna.beasts.clear()
	var point := Vector2(300,120)
	player.position = point
	var a = fauna.spawn(fauna.HARE,point)
	var b = fauna.spawn(fauna.HARE,point)
	a.birth = 0.0
	b.birth = 0.0
	fauna.feed(a,[])
	assert(fauna.beasts.size()==3 and fauna.beasts.back().adult > nature.clock)
	var wolf = fauna.spawn(fauna.WOLF,point)
	nature.daylight = 1.0
	fauna.move(wolf)
	assert(a.hp == 0 and wolf.food == 100.0)
	nature.daylight = 0.0
	var hp = player.health
	player.invulnerable_timer = 0
	fauna.move(wolf)
	assert(player.health < hp)
	fauna.beasts.clear()
	fauna.spawn(fauna.SHEEP,point)
	assert(fauna.interact(false).contains("Wolle"))
	assert(player.count_items(G.WOLLE) == 1)
	assert(fauna.interact(false).contains("noch"))
	assert(fauna.interact(true).contains("Jagd"))
	assert(fauna.beasts.is_empty())
	fauna.restore({animals=original,state=815,meal=0.0})
	player.position = Vector2(30,40)
	var start_size: int = fauna.beasts.size()
	for step in range(1,386):
		nature.clock = step*5.0
		fauna.advance()
		if step%96 == 0:
			print("Season tick ",step," animals ",fauna.beasts.size())
			assert(fauna.valid(fauna.snapshot()))
	assert(fauna.spring == 1 and fauna.beasts.size() > 0 and fauna.beasts.size() <= fauna.LIMIT)
	assert(start_size != fauna.beasts.size() or fauna.beasts != original)
	var crowded = fauna.snapshot()
	crowded.animals.clear()
	for i in 100:
		var animal = original[i%original.size()].duplicate()
		animal.pen = i < 10
		crowded.animals.append(animal)
	fauna.restore(crowded)
	assert(fauna.wild_count() == 60 and fauna.beasts.size() == 70)
	print("PASS ecosystem")
	get_tree().quit()

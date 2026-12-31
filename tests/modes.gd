extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var r = world.rules
	var combat = world.combat
	var p = $"../Player"
	var b = $"../BuildManager"
	assert(r.mode == r.FREE)
	r.start(r.SANDBOX)
	var supply = b.Materials.new(p,p.position)
	assert(world.research.level == 10 and supply.consume({10:8000}) and supply.consume({10:8000}))
	var depot = get_tree().get_first_node_in_group("warehouses")
	depot.withdraw_item(10)
	assert(p.count_items(10) == 1 and depot.ingots == 0)
	assert($"../TerrainBuilder".consume_material(world.terrain.MaterialType.ZIEGEL))
	r.start(r.SURVIVAL)
	assert(not combat.peaceful)
	r.advance(110)
	assert(r.rations == 2)
	r.rations = 0
	r.hunger = 0
	r.advance(1)
	assert(p.health < p.MAX_HEALTH)
	r.start(r.ECONOMY)
	world.market.coins = 499
	r.advance(1)
	assert(not r.winner)
	world.market.coins += 1
	r.advance(1)
	assert(r.winner == 1)
	r.start(r.CAMPAIGN)
	r.advance(1)
	assert(r.mission == 0)
	var home = preload("res://buildings/settlement.tscn").instantiate()
	home.position = Vector2(700,300)
	world.add_child(home)
	r.advance(1)
	assert(r.mission == 1)
	home.hire()
	r.advance(1)
	assert(r.mission == 2)
	home.bread = 2
	r.advance(1)
	r.advance(1)
	assert(r.winner == 1)
	r.start(r.DEFENSE)
	combat.wave = 5
	combat.send_wave()
	assert(combat.wave == 6 and not combat.foes.is_empty())
	r.advance(1)
	assert(not r.winner)
	combat.foes.clear()
	r.advance(1)
	assert(r.winner == 1 and combat.peaceful)
	r.mode = r.RACE
	r.winner = 0
	$"../Coop".ready_peer = true
	for id in [b.BuildingType.WOHNHAUS,b.BuildingType.HOF,b.BuildingType.FELD]:
		assert(r.free_plan(id,1))
		r.built(id,1)
		assert(not r.free_plan(id,1))
	assert(r.winner == 2 and r.scores == [0,7])
	$"../Coop".ready_peer = false
	var state = Snapshot.capture(world)
	assert(Snapshot.validate(world,state))
	r.restore({})
	assert(Snapshot.restore(world,state))
	assert(r.mode == r.RACE and r.winner == 2)
	state.rules.mode = 99
	assert(not Snapshot.validate(world,state))
	print("PASS modes")
	get_tree().quit()

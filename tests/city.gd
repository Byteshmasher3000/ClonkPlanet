extends Node

const Site = preload("res://buildings/settlement.tscn")
const Snapshot = preload("res://persistence/world_snapshot.gd")
func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var rooms = $"../HUD".rooms
	var player = $"../Player"
	var hall = null
	var homes := []
	world.market.coins = 900
	world.research.level = 6
	for i in 16:
		var b = Site.instantiate()
		b.model = b.HALL+i if i<12 else b.BLOCK
		b.position = Vector2(2600+i*100,200)
		world.add_child(b)
		var plan = $"../BuildingManager".plan_id(b)
		assert(plan == $"../BuildManager".BuildingType.RATHAUS+b.model-b.HALL)
		assert($"../BuildManager".unlocked(plan))
		assert(preload("res://ui/plan_icons.gd").texture(plan)!=null)
		if i==0:
			hall = b
		if b.capacity:
			homes.append(b)
			b.bread = 30
	var f = preload("res://buildings/factory.tscn").instantiate()
	f.position = Vector2(3050,200)
	world.add_child(f)
	var house = homes[0]
	var depot = get_tree().get_first_node_in_group("warehouses")
	depot.position = house.position+Vector2(70,0)
	var lab = preload("res://buildings/factory.tscn").instantiate()
	lab.model = lab.LAB
	lab.position = house.position+Vector2(125,0)
	world.add_child(lab)
	house.advance(90.0)
	assert(house.staff.size()==1)
	var person = house.staff[0]
	person.mood = 0.0
	person.food = 0.0
	person.rest = 0.0
	person.health = 0.0
	house.bread = 0
	house.advance(120.0)
	assert(house.staff.is_empty())
	house.bread = 30
	var names := {}
	for h in homes:
		for i in 12:
			h.hire()
			var p = h.staff[i]
			assert(not names.has(p.full_name))
			names[p.full_name] = true
			p.job = names.size()%h.JOBS.size()
		h.advance(1.0)
	$"../PowerManager".total_production = 25.0
	assert(hall.City.census(hall).stage==6)
	player.position = hall.position
	rooms.enter()
	assert(player.inside == hall)
	rooms.refresh(hall)
	assert(hall.office.rows.size()==12 and hall.office.homes.item_count==5)
	for tab in [1,2,0]:
		hall.office.switch_tab(tab)
		rooms.refresh(hall)
		assert(hall.office.overview.visible == (tab>0))
	assert(rooms.card.get_combined_minimum_size().x<=520)
	hall.office.rows[0][1].item_selected.emit(hall.DOCTOR)
	assert(house.staff[0].job==hall.DOCTOR)
	house.staff[1].health = 30.0
	house.advance(1.0)
	assert(house.staff[1].health>31.0)
	assert(depot.worker.task==1)
	house.staff[1].job = hall.SCIENTIST
	house.advance(1.0)
	assert(lab.research_bonus>0.25)
	$"../Nature".hour = 23.0
	house.advance(1.0)
	assert(depot.worker.task==0 and house.workforce[hall.DOCTOR]==0)
	$"../Nature".hour = 10.0
	await get_tree().process_frame
	rooms.leave()
	var state = Snapshot.capture(world)
	assert(Snapshot.validate(world,state))
	assert(Snapshot.restore(world,state))
	assert(get_tree().get_nodes_in_group("homes").size()==5)
	var restored = get_tree().get_first_node_in_group("homes")
	assert(restored.staff[0].skills.has(restored.DOCTOR))
	assert(restored.staff[0].job==restored.DOCTOR and restored.staff[0].xp>0)
	print("PASS city")
	get_tree().quit()

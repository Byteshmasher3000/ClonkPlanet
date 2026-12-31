extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")
const G = preload("res://gameplay/item.gd").ItemType
@onready var world = get_parent()
@onready var builder = $"../BuildManager"
@onready var player = $"../Player"
@onready var tech = world.research
var depot

func _ready():
	call_deferred("run")

func build(plan: int, x: int):
	builder.selected_building = plan
	builder.preview_position = Vector2(x,120)
	builder.preview_x = x
	builder.can_build = true
	for item in builder.costs():
		assert(depot.change_stock(item,builder.costs()[item]))
	builder.place_building()
	var plant = get_tree().get_nodes_in_group("factories").back()
	assert($"../BuildingManager".plan_id(plant) == plan)
	return plant

func supply_project(key: String):
	var cost: Dictionary = tech.PROJECTS[key].cost
	for item in cost:
		assert(depot.change_stock(item,cost[item]))

func run():
	depot = get_tree().get_first_node_in_group("warehouses")
	tech.level = 2
	supply_project("tools")
	assert(not tech.enqueue(player,"tools"))
	var lab = build(builder.BuildingType.LABOR,1200)
	var dialog = $"../HUD".dialogs
	dialog.open_research()
	dialog.tree_button.pressed.emit()
	assert(dialog.graph.visible and not dialog.list.visible)
	assert(dialog.graph.get_child_count() == tech.PROJECTS.size()+tech.NAMES.size())
	assert(dialog.graph.links.size() == dialog.graph.get_child_count()-1)
	dialog.tree_button.pressed.emit()
	dialog.projects_button.pressed.emit()
	assert(dialog.projects_open and dialog.list.get_child_count() == tech.PROJECTS.size())
	dialog.list.get_child(tech.PROJECTS.keys().find("tools")).pressed.emit()
	assert(tech.queue == ["tools"] and depot.get_stock(G.BASISPAKET) == 0)
	assert(not tech.enqueue(player,"tools"))
	dialog.close()
	supply_project("field")
	assert(tech.enqueue(player,"field"))
	lab._process(3.0)
	assert(tech.elapsed == 3)
	var power = $"../PowerManager"
	var wind = get_tree().get_first_node_in_group("wind_turbines")
	power.set_network(wind, 42)
	power.set_network(lab, 42)
	power.set_production(wind, 100.0)
	power.update_power_networks()
	lab._process(5.0)
	assert(tech.elapsed == 13)
	lab._process(4.0)
	assert(tech.has("tools") and tech.queue == ["field"])
	tech.level = 7
	var electronic = build(builder.BuildingType.ELEKTRONIK,1400)
	for plant in [lab,electronic]:
		for i in plant.RECIPES[plant.model].size():
			var recipe = plant.RECIPES[plant.model][i]
			for item in recipe.inputs:
				assert(depot.change_stock(item,recipe.inputs[item]))
			plant.start_production(i)
			assert(plant.production_active)
			plant.finish_production()
			assert(plant.stock[i] == recipe.amount)
	assert(not builder.unlocked(builder.BuildingType.TIEFBOHRER))
	assert(not tech.ready_for("logic"))
	for key in ["wind","line","deep","logic","cells","gear"]:
		supply_project(key)
		assert(tech.enqueue(player,key))
		tech.work(60,world)
	tech.work(60,world)
	assert(tech.completed.size() == 8 and builder.unlocked(builder.BuildingType.TIEFBOHRER))
	assert(electronic.yield_count(electronic.RECIPES[electronic.model][0]) == 2)
	var drill = build(builder.BuildingType.TIEFBOHRER,1800)
	var t = world.terrain
	for x in range(1795,1805):
		for y in range(190,200):
			t.set_terrain_material(x,y,t.MaterialType.LITHIUM)
	player.position = drill.position
	var rooms = $"../HUD".rooms
	rooms.enter()
	assert(player.inside == drill)
	assert(drill.survey[t.MaterialType.LITHIUM] >= 1)
	rooms.keys[rooms.MAKE_KEYS[11]].pressed.emit()
	rooms.leave()
	drill._process(1.0)
	assert(drill.production_active and drill.get_power_demand() == 90)
	drill._process(8.0)
	assert(t.is_solid(1800,190))
	power.set_network(wind,42)
	power.set_network(drill,42)
	power.set_production(wind,100.0)
	power.update_power_networks()
	drill._process(8.0)
	assert(depot.get_stock(G.LITHIUM) == 1 and not t.is_solid(1800,190))
	var battery = preload("res://power/battery.tscn").instantiate()
	world.add_child(battery)
	battery._process(0.1)
	assert(power.get_storage_state(battery).max_discharge == 120)
	var legacy = Snapshot.capture(world)
	legacy.projects.erase("sites")
	for record in legacy.objects:
		match record.kind:
			"warehouse": record.values.industry_stock.resize(62)
			"cart": record.values.cargo.resize(81)
			"factory":
				if record.values.model == drill.DRILL:
					record.values.stock.resize(13)
	assert(Snapshot.restore(world,legacy))
	assert(tech.has("deep") and get_tree().has_group("labs"))
	depot = get_tree().get_first_node_in_group("warehouses")
	assert(depot.get_stock(G.LITHIUM) == 1 and depot.get_stock(G.TITAN) == 0)
	depot.level = 3
	tech.level = 10
	for id in ["solar","storage","miners","laser","sat","forecast","nuclear","fusion","haul","repair","tele","barrier","terra","geo","city","dam","lift","hub","port","climate","uni","core"]:
		player.position = Vector2(700+tech.sites.size()*100,120)
		if id == "city":
			assert(not tech.enqueue(player,id))
			assert($"../Water".add_water(int(player.position.x),108))
		supply_project(id)
		assert(tech.enqueue(player,id))
		assert(not tech.enqueue(player,id))
		tech.work(70,world)
		if tech.PROJECTS[id].has("site"):
			assert(not tech.has(id) and tech.valid(tech.snapshot()))
			tech.work(200,world)
		assert(tech.has(id))
	assert(tech.sites.size() == 8 and tech.in_dome(tech.sites.city))
	battery = get_tree().get_first_node_in_group("batteries")
	battery._process(0.1)
	assert(power.get_storage_state(battery).capacity == 3000)
	lab = get_tree().get_first_node_in_group("labs")
	lab._process(0.1)
	assert(power.producers[lab].output >= 1140)
	assert(depot.change_stock(G.TREIBSTOFF,3))
	assert(world.industry.activate("port").contains("Orbitalmission"))
	assert(depot.get_stock(G.TREIBSTOFF) == 0)
	var weather = $"../Nature".weather
	world.industry.activate("climate")
	assert(weather != $"../Nature".weather)
	assert(world.industry.activate("core").contains("Ankunft"))
	assert(player.position.y > 6000)
	assert(world.industry.activate("core").contains("Ankunft"))
	assert(player.position == tech.sites.core)
	for plant in get_tree().get_nodes_in_group("factories"):
		if plant.model == plant.DRILL:
			assert(plant.next_deposit() >= 0)
	world.industry.queue_redraw()
	var future = Snapshot.capture(world)
	assert(Snapshot.restore(world,future))
	assert(tech.sites.size() == 8 and tech.has("fusion"))
	print("PASS projects")
	get_tree().quit()

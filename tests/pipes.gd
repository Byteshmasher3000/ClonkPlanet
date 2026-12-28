extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")
@onready var power = $"../PowerManager"
@onready var water = $"../Water"
@onready var nature = $"../Nature"
var pump

func _ready():
	call_deferred("run")

func station(kind: int, x: int):
	var node = preload("res://buildings/fluid_station.tscn").instantiate()
	node.position = Vector2(x,120)
	node.kind = kind
	get_parent().add_child(node)
	return node

func tick():
	pump.update_pump()
	power.update_power_networks()
	pump._physics_process(0.101)

func run():
	pump = get_tree().get_first_node_in_group("water_pumps")
	pump.position = Vector2(500,200)
	var wind = get_tree().get_first_node_in_group("wind_turbines")
	power.set_network(wind,42)
	power.set_network(pump,42)
	power.set_production(wind,100)
	var divider = station(3,520)
	var first = station(0,600)
	var second = station(0,680)
	var source := Vector2i(430,100)
	var outlet := Vector2i(470,80)
	var rooms = $"../HUD".rooms
	$"../Player".position = divider.position
	rooms.enter()
	assert(rooms.kind == "fluid_stations")
	rooms.keys[KEY_F2].pressed.emit()
	assert(rooms.hose == 0)
	rooms.stop_hose()
	rooms.leave()
	var player = $"../Player"
	player.position = first.position
	assert(player.store_item(get_parent().spawn_item(player.Goods.WASSEREIMER,player.position),true))
	rooms.enter()
	rooms.keys[KEY_E].pressed.emit()
	assert(first.amount == 16 and player.carried_item.item_type == player.Goods.EIMER)
	rooms.refresh(first)
	rooms.keys[KEY_E].pressed.emit()
	assert(first.amount == 0 and player.carried_item.item_type == player.Goods.WASSEREIMER)
	rooms.leave()
	divider.set_hose_endpoint(true,first.port())
	divider.set_hose_endpoint(false,second.port())
	for i in 12:
		assert(water.add_water(source.x+i,source.y))
	pump.set_hose_endpoint(true,source)
	pump.set_hose_endpoint(false,divider.port())
	pump.toggle_pump()
	tick()
	assert(first.amount == 6 and second.amount == 6)
	divider.toggle(0)
	second.toggle(0)
	assert(water.add_water(source.x,source.y))
	tick()
	assert(water.water_pixels.has(source) and pump.requested_power == 0)
	second.toggle(0)
	second.amount = second.CAPACITY
	tick()
	assert(water.water_pixels.has(source))
	second.amount = 6
	tick()
	assert(first.amount == 6 and second.amount == 7)
	for id in [1,2]:
		pump.set_hose_endpoint(false,divider.port())
		pump.cycle_fluid()
		var tank = station(id,680+id*60)
		for i in 12:
			nature.fluids[source+Vector2i(i,0)] = id
		tick()
		assert(nature.fluids.has(source) and pump.requested_power == 0)
		pump.set_hose_endpoint(false,tank.port())
		tick()
		assert(tank.amount == 12 and not nature.fluids.has(source))
		pump.set_hose_endpoint(false,outlet)
		pump.set_hose_endpoint(true,tank.port())
		tick()
		assert(tank.amount == 0 and nature.fluids.get(outlet) == id)
		outlet.x += 40
		pump.set_hose_endpoint(true,source)
	pump.set_hose_endpoint(false,divider.port())
	var state = Snapshot.capture(get_parent())
	assert(Snapshot.restore(get_parent(),state))
	var nodes = get_tree().get_nodes_in_group("fluid_stations")
	assert(nodes.size() == 5 and nodes[0].tanks(0).size() == 1)
	assert(nodes[1].amount == 6 and nodes[2].amount == 7)
	pump = get_tree().get_first_node_in_group("water_pumps")
	assert(pump.fluid == 2 and pump.outlet_link)
	nodes[0].detach()
	assert(not pump.enabled and pump.requested_power == 0)
	print("PASS pipes")
	get_tree().quit()

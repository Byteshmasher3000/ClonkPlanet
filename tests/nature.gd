extends Node

func _ready():
	call_deferred("run")

func run():
	var n = $"../Nature"
	var terrain = $"../Terrain"
	var water = $"../Water"
	print("Fluid cells ",n.fluids.size())
	assert(n.fluids.values().has(n.LAVA) and n.fluids.values().has(n.OIL))
	assert(n.animals.size()>5 and n.flowers.size()>20)
	for i in 4:
		assert(terrain.biome([100,1400,2600,3600][i])==i)
	n.hour = 23.99
	n.remaining = 0.1
	n._process(1.0)
	assert(n.hour<1 and n.weather==1 and n.daylight==0)
	n.remaining = 0.1
	n.next_bolt = 0.1
	n._process(1.0)
	assert(n.weather==2 and n.flash>0)
	var p := Vector2i(250,110)
	n.fluids[p] = n.LAVA
	assert(not water.add_water(p.x,p.y))
	assert(water.add_water(p.x,p.y-1))
	n.simulate()
	assert(not n.fluids.has(p) and terrain.get_terrain_material(p.x,p.y)==terrain.MaterialType.STEIN)
	var oil := Vector2i(260,110)
	n.fluids[oil] = n.OIL
	assert(water.add_water(oil.x,oil.y-1))
	n.simulate()
	assert(n.fluids[oil+Vector2i.UP] == n.OIL and water.has_water(oil.x,oil.y))
	var state = SaveManager.Snapshot.capture(get_parent())
	n.hour = 8.0
	n.fluids.clear()
	assert(SaveManager.Snapshot.restore(get_parent(),state))
	assert(n.snapshot() == state.nature)
	state.nature.fluids[p] = n.LAVA
	assert(not SaveManager.Snapshot.validate(get_parent(),state))
	state.erase("nature")
	assert(SaveManager.Snapshot.restore(get_parent(),state))
	assert(n.hour==8 and n.fluids.is_empty())
	print("PASS nature")
	get_tree().quit()

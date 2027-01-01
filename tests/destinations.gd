extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")
const D = preload("res://environment/destinations.gd")

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	world.rules.start(world.rules.SANDBOX)
	var dialog = $"../HUD".dialogs
	dialog.open_research()
	dialog.travel_button.pressed.emit()
	assert(dialog.list.get_child_count() == 10)
	dialog.close()
	var state = Snapshot.capture(world)
	state.inventory.fill(-1)
	state.carried = -1
	state.hand = -1
	for id in range(1,11):
		D.generate(state,id,321+id)
		var reader = world.terrain.Pages.new()
		reader.reset(state.map_seed,state.terrain.blocks)
		assert(reader.read(100,450) != 0 and reader.read(100,449) == 0)
		assert(reader.surface(23500) in range(150,769))
		var wet := {}
		assert(Snapshot.water_index(state,wet))
		assert($"../Nature".valid(state.nature,state.terrain,wet),str(state.nature.fluids.size()))
		assert(Snapshot.validate(world,state),D.NAMES[id])
		var route = world.journey
		route.current = id
		var nature = $"../Nature"
		match id:
			D.VOLCANO:
				assert(nature.temperature(450) == 65 and state.nature.fluids.size() > 0)
			D.MARSH:
				assert(not state.water.is_empty())
				nature.forage.seed_surface(nature)
				assert(nature.forage.roots.values().has(70))
			D.ISLANDS:
				assert(state.water.size() > 50000)
			D.MOON,D.BELT:
				assert(route.gravity() < 0.3)
			D.MARS:
				nature.clock = 40
				assert(route.dust())
			D.ALIEN,D.JUNGLE:
				nature.wildlife.seed_world()
				var kind: int = nature.wildlife.BEETLE if id == D.ALIEN else nature.wildlife.BAT
				assert(nature.wildlife.beasts.any(func(a): return a.kind == kind))
		route.current = 0
		print("PASS ",D.NAMES[id])
	get_tree().quit()

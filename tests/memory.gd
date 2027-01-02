extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")
var baseline := {}

func _ready():
	call_deferred("run")

func measure(label: String):
	for i in 3:
		await get_tree().process_frame
	var world = get_parent()
	var pages = world.terrain.materials
	var stage := label.get_slice(" ",0)+str(world.journey.current)
	var used := OS.get_static_memory_usage()
	assert(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0)
	assert(pages.pages.size() <= pages.CACHE)
	if baseline.has(stage):
		assert(get_tree().get_node_count() == baseline[stage].nodes)
		assert(used <= baseline[stage].bytes+4*1024*1024)
	else:
		baseline[stage] = {nodes=get_tree().get_node_count(),bytes=used}
	print(label," static_KiB=",OS.get_static_memory_usage()/1024," nodes=",get_tree().get_node_count()," orphan=",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)," pages=",pages.pages.size()," links=",pages.links.size()," archives=",world.journey.archives.size())

func run():
	var world = get_parent()
	world.research.level = 10
	world.research.completed.port = true
	world.research.sites.port = $"../Player".position
	get_tree().paused = true
	var state = Snapshot.capture(world)
	await measure("home")
	for i in 4:
		assert(Snapshot.restore(world,state))
		await measure("load %d" % i)
	for i in 2:
		for id in [7,0]:
			print(await world.journey.travel(id))
			assert(world.journey.current == id)
			assert(world.journey.archives.size() == 1)
			await measure("trip %d" % id)
	print("PASS memory")
	get_tree().quit()

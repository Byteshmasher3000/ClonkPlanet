extends Node

# Isolate machinery callbacks from rendering, frame pacing and world generation.
func _ready():
	call_deferred("run")

func run():
	var plants := []
	var wheels := []
	var world = get_parent()
	$"../Player".position = Vector2(100,400)
	for i in 120:
		var plant = preload("res://buildings/factory.tscn").instantiate()
		plant.position = Vector2(8000+i*90,450)
		world.add_child(plant)
		if i >= 100:
			plant.auto_job = 0
		elif i >= 80:
			plant.begin_job(0)
			plant.production_timer = 100.0
		plants.append(plant)
	for i in 8:
		var wheel = preload("res://power/hydro.tscn").instantiate()
		wheel.position = Vector2(5300+i*120,80)
		world.add_child(wheel)
		wheels.append(wheel)
	for plant in plants:
		if plant.production_active:
			$"../PowerManager".consumers[plant].powered = true
	var samples := []
	for batch in 6:
		var start := Time.get_ticks_usec()
		for step in 300:
			for plant in plants:
				if plant.is_processing():
					plant._process(1.0/60)
			for wheel in wheels:
				wheel._physics_process(1.0/60)
		if batch > 0:
			samples.append((Time.get_ticks_usec()-start)/300.0)
	samples.sort()
	assert(is_equal_approx(plants[80].production_timer,70.0))
	print("PASS background_perf median_us=",samples[2]," active=",plants.filter(func(p): return p.is_processing()).size()," remaining=",plants[80].production_timer)
	get_tree().quit()

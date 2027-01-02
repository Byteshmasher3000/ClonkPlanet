extends RefCounted

# One reusable result buffer. The immutable particle pattern is shared,
# while the mutable input columns and climate flags are copied per job.
var particles: Array[Vector4] = []
var rain := PackedVector2Array()
var rain_colors := PackedColorArray()
var flakes := PackedVector3Array()
var task := -1

func compute(view: Rect2, time: float, limit: int, count: int, breeze: float,
		cloud_drift: float, offset: int, surface: PackedInt32Array,
		biomes: PackedByteArray, snow_flags: PackedByteArray):
	flakes.clear()
	var right := minf(view.end.x,offset+surface.size())
	var left := maxf(0,view.position.x)
	var used := 0
	rain.resize(count*2)
	rain_colors.resize(count)
	var direction := Vector2(-0.15-0.12*breeze,1)
	# Feste Periode statt Modulo mit der gerade wechselnden Sichtweite.
	# Die Kamera verschiebt den Niederschlag, der Zoom würfelt ihn nicht neu.
	var center := view.get_center()
	var drift_time := time*0.06+cloud_drift*0.09
	for i in count:
		var particle := particles[i]
		var depth := particle.x
		var drift := drift_time*particle.y
		var x := view.position.x + view.size.x*fposmod(particle.z-(drift+center.x)/960.0,1.0)
		if x < left or x >= right:
			continue
		var column := int(x)-offset
		var bottom := mini(limit,surface[column])
		if view.position.y >= bottom:
			continue
		var snow := snow_flags[biomes[column]] != 0
		var speed := lerpf(28,66,depth) if snow else lerpf(185,350,depth)
		var y := view.position.y + view.size.y*fposmod(particle.w+(time*speed-center.y)/540.0,1.0)
		if y >= bottom:
			continue
		if snow:
			flakes.append(Vector3(x+sin(time+i)*6,y,depth))
		else:
			var drop := Vector2(x,y)
			rain[used*2] = drop
			rain[used*2+1] = drop+direction*(4+7*depth)
			rain_colors[used] = Color(0.78,0.9,1,0.23+depth*0.52)
			used += 1
	rain.resize(used*2)
	rain_colors.resize(used)

func finish():
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1

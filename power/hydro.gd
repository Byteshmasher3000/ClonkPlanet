extends Node2D

const MAX_POWER = 80.0
var current_power := 0.0
var angle := 0.0
@onready var power = get_parent().get_node("PowerManager")
@onready var water = get_parent().get_node("Water")


var sampled := Rect2i()
var wet := 0
var dirty := true

func water_changed(p: Vector2i, _filled: bool):
	if not dirty and sampled.has_point(p):
		dirty = true

func _ready():
	water.wet_changed.connect(water_changed)
	add_to_group("buildings")
	add_to_group("hydro")
	add_to_group("power_producers")
	power.register_producer(self, 0.0, 0)


func _exit_tree():
	if is_instance_valid(power):
		power.unregister_object(self)


func _physics_process(delta):
	var base := Vector2i(water.terrain.to_local(global_position).round())
	var corner := base+Vector2i(41,-4)
	if dirty or sampled.position != corner:
		sampled = Rect2i(corner,Vector2i(17,21))
		dirty = false
		wet = 0
		for x in range(41,58,2):
			for y in range(-4,17,2):
				if water.has_water(base.x+x,base.y+y):
					wet += 1
	var old := current_power
	current_power = MAX_POWER * minf(1.0, wet / 24.0)
	if get_parent().research.level >= 6:
		current_power *= 1.5
	if old != current_power:
		power.set_production(self,current_power)
	if current_power > 0:
		angle = fposmod(angle + delta * current_power / 40.0, TAU)
		if get_parent().simulation_tier(position) == 0:
			queue_redraw()


func _draw():
	draw_rect(Rect2(-40,-6,80,6), Color("#737983"))
	draw_rect(Rect2(-32,-37,55,31), Color("#677e87"))
	draw_rect(Rect2(-36,-42,63,7), Color("#354758"))
	draw_rect(Rect2(-23,-26,14,20), Color("#354758"))
	draw_rect(Rect2(-21,-24,10,8), Color("#91e2ef"))
	draw_line(Vector2(0,-16), Vector2(49,0), Color("#39363b"), 5)
	var center := Vector2(49,0)
	for i in 10:
		var v = Vector2.RIGHT.rotated(i * TAU / 10 + angle)
		draw_line(center, center + v * 17, Color("#975432"), 3)
		draw_line(center + v * 13, center + v * 17, Color("#dfab65"), 6)
	draw_arc(center, 12, 0, TAU, 40, Color("#deb07e"), 2)
	draw_circle(center, 4, Color("#434956"))
	draw_circle(Vector2(0,-16), 2, Color.GOLD)

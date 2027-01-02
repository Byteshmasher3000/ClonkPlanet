extends Node2D

const JOBS := ["Pause", "Holzfällen", "Bergbau", "Transport"]
const Ground = preload("res://environment/terrain.gd").MaterialType
const ORES := {Ground.STEIN:0, Ground.GOLD:1, Ground.KOHLE:6, Ground.EISEN:9,
	Ground.SILBER:20, Ground.KUPFER:21, Ground.SCHWEFEL:22,Ground.LEHM:25,Ground.KALKSTEIN:26,Ground.ZINNERZ:27,Ground.QUARZ:28,Ground.BAUXIT:29,Ground.DIAMANT:30,Ground.LITHIUM:47}
const GOODS = preload("res://gameplay/cart.gd").CARGO_TYPES
const ATLAS = preload("res://gameplay/miner.png")
const REACH := 260
@onready var depot = get_parent()
@onready var ground = depot.get_parent().get_node("Terrain")
var shift_task := 0
var shift_until := 0.0
var task: int:
	get: return depot.assignment if depot.bulk_only or depot.assignment or shift_until<=0 else shift_task
var previous_task := 0
var target
var delay := 0.0
var action := ""
var facing := 1
var stride := 0.0
var blocked := {}
var scan_side := 1

func _ready():
	z_index = 3
	hide()

func reset_target():
	target = null
	delay = 0
	action = ""
	blocked.clear()

func available(node) -> bool:
	if not is_instance_valid(node) or node.is_queued_for_deletion():
		return false
	if node.is_in_group("trees"):
		return task == 1 and node.can_chop_at(node.global_position) and not node.burning
	if is_instance_valid(node.carrier) or node.pickup_timer > 0 or not node.grounded:
		return false
	if task == 1:
		return node.item_type == 2
	return task == 3 and depot.accepts(node.item_type) and node.item_type in GOODS

func find_job():
	for group in (["items","trees"] if task == 1 else ["items"]):
		var best := INF
		for node in get_tree().get_nodes_in_group(group):
			if blocked.has(node.get_instance_id()) or not available(node):
				continue
			var offset: Vector2 = node.global_position - depot.global_position
			if absf(offset.x) > REACH or absf(offset.y) > 80:
				continue
			var d := global_position.distance_squared_to(node.global_position)
			if d < best:
				best = d
				target = node
		if target:
			return
	blocked.clear()

# Follow the floor a pixel at a time. Never step through a wall or over a shaft.
func walk(step: int) -> bool:
	var foot := Vector2i(ground.to_local(global_position).floor()) + Vector2i(step,0)
	var y := foot.y
	while y > foot.y - 6 and ground.is_solid(foot.x,y-1):
		y -= 1
	while y < foot.y + 7 and not ground.is_solid(foot.x,y):
		y += 1
	if y > foot.y + 6 or not ground.is_inside(foot.x,y):
		return false
	for h in range(1,21):
		if ground.is_solid(foot.x,y-h):
			return false
	var cell := Vector2i(foot.x,y-1)
	if depot.world.get_node("Nature").fluids.has(cell) or depot.world.get_node("Water").has_water(cell.x,y-12):
		return false
	global_position = ground.to_global(Vector2(foot.x,y))
	stride += 0.18
	facing = step
	return true

func mine_face() -> bool:
	var foot := Vector2i(ground.to_local(global_position).floor())
	for distance in range(1,10):
		var x := foot.x + distance * scan_side
		for h in range(1,21):
			var kind: int = ground.get_terrain_material(x,foot.y-h)
			if kind == Ground.LUFT:
				continue
			if kind not in ORES:
				return false
			# Four columns per swing, ending just above the walking surface.
			var cut := Rect2i(x if scan_side > 0 else x-3, foot.y-20, 4, 20)
			var point := cut.get_center()
			for building in get_tree().get_nodes_in_group("buildings"):
				var offset: Vector2 = ground.to_global(point) - building.global_position
				if absf(offset.x) < 52 and offset.y >= -10 and offset.y < 32:
					return false
			var removed: Dictionary = ground.cut_tunnel(cut,ORES.keys())
			for material in removed:
				var id: int = ORES[material]
				depot.mine_counts[id] = depot.mine_counts.get(id,0) + removed[material]
				if depot.mine_counts[id] >= 100:
					depot.mine_counts[id] -= 100
					depot.world.spawn_item(id,global_position + Vector2.UP*10)
			action = "Abbau"
			delay = 0.65
			facing = scan_side
			return true
	return false

func _physics_process(delta):
	shift_until -= delta
	if previous_task != task:
		reset_target()
		previous_task = task
	visible = task != 0 or depot.cargo >= 0
	if not visible or depot.is_queued_for_deletion() or depot.world.get_node("Coop").joining:
		return
	delay -= delta
	if delay > 0:
		return
	delay = 0.05
	var canvas := get_global_transform_with_canvas()
	if get_viewport_rect().grow(36 * canvas.get_scale().abs().x).has_point(canvas.origin):
		queue_redraw()
	if depot.cargo >= 0:
		action = "Rückweg"
		if absf(position.x) <= 6:
			if not depot.change_stock(depot.cargo,1):
				depot.world.spawn_item(depot.cargo,global_position + Vector2.UP*10)
			depot.cargo = -1
			target = null
			return
		for i in 3:
			if not walk(-signi(roundi(position.x))):
				depot.world.spawn_item(depot.cargo,global_position + Vector2.UP*10)
				depot.cargo = -1
				break
		return
	if task != 2 and is_instance_valid(target) and absf(target.global_position.x - depot.global_position.x) > REACH:
		target = null
	if depot.get_total_stock() >= depot.CAPACITY:
		action = "Lager voll"
		delay = 1.0
		return
	if task == 2:
		if absf(position.x) >= REACH:
			scan_side = -signi(roundi(position.x))
		if mine_face():
			return
		action = "Suche Fels"
		for i in 3:
			if not walk(scan_side):
				scan_side *= -1
				break
		return
	if not available(target):
		target = null
		find_job()
	if not target:
		action = "Suche"
		delay = 1.0
		return
	var diff: Vector2 = target.global_position - global_position
	if absf(diff.x) <= 10 and absf(diff.y) <= 18:
		if target.is_in_group("trees"):
			action = "Fällen"
			target.chop(-1 if position.x > 0 else 1)
			delay = 0.6
		else:
			depot.cargo = target.item_type
			target.stack_count -= 1
			if target.stack_count == 0:
				target.queue_free()
			target = null
		return
	action = "Unterwegs"
	for i in 3:
		if absf(diff.x) < 1 or not walk(1 if diff.x > 0 else -1):
			blocked[target.get_instance_id()] = true
			target = null
			delay = 0.4
			return

func _draw():
	draw_set_transform(Vector2.ZERO,0,Vector2(facing,1)*0.82)
	var step := roundi(sin(stride)*3)
	for side in [-1,1]:
		draw_texture_rect_region(ATLAS,Rect2(-3+side*(3+step),-7,7,7),Rect2(20,0,7,7))
	draw_texture_rect_region(ATLAS,Rect2(-9,-13,18,8),Rect2(0,16,18,8),Color("#70faca"))
	draw_texture_rect_region(ATLAS,Rect2(-9,-26,18,15),Rect2(0,0,18,15))
	draw_rect(Rect2(-8,-25,16,3),Color("#ffc649"))
	if depot.cargo >= 0:
		draw_set_transform(Vector2(9*facing,-9))
		preload("res://gameplay/item.gd").draw_icon(self,depot.cargo)
	elif task in [1,2]:
		draw_line(Vector2(5,-9),Vector2(12,-18),Color("#915632"),3)
		draw_line(Vector2(8,-21),Vector2(16,-15),Color("#bcd8e4"),4)

extends Node2D

const CAPACITY := 2400
const SPLITTER := 3
const NAMES := ["Wasser", "Lava", "Öl"]
const COLORS := [Color("#47baf8"), Color("#ff702d"), Color("#aa8acb")]
const MAX_HOSE_LENGTH := 400.0
const INTAKE_PORT := Vector2(-7,-12)
const OUTLET_PORT := Vector2(7,-12)
const NONE := Vector2i(-1,-1)
var kind := 0
var amount := 0
var valves := 3
var branch_a := NONE
var branch_b := NONE
var message_error := false
@onready var terrain = $"../Terrain"

func terrain_pixel_at(point: Vector2) -> Vector2i:
	return Vector2i(terrain.to_local(point).round())

func port() -> Vector2i:
	return terrain_pixel_at(global_position + Vector2.UP * 12)

static func at(tree: SceneTree, pos: Vector2i, snap := false):
	var closest = null
	var distance := 15.0 if snap else 0.0
	for node in tree.get_nodes_in_group("fluid_stations"):
		if node.is_queued_for_deletion():
			continue
		var d := pos.distance_to(node.port())
		if d <= distance:
			closest = node
			distance = d
	return closest

func bucket_delta(player) -> int:
	if kind not in [0,1] or not (valves & 1) or not player.carried_item:
		return 0
	var held: int = player.carried_item.item_type
	var full: int = player.Goods.WASSEREIMER if kind == 0 else player.Goods.LAVAEIMER
	if held == player.Goods.EIMER and amount >= player.BUCKET_SIZE:
		return -player.BUCKET_SIZE
	if held == full and amount + player.BUCKET_SIZE <= CAPACITY:
		return player.BUCKET_SIZE
	return 0

func use_bucket(player):
	var change := bucket_delta(player)
	if change == 0:
		return
	amount += change
	var full: int = player.Goods.WASSEREIMER if kind == 0 else player.Goods.LAVAEIMER
	player.carried_item.item_type = full if change < 0 else player.Goods.EIMER
	player.carried_item.queue_redraw()
	queue_redraw()

func toggle(index: int):
	valves ^= 1 << index
	queue_redraw()

func endpoint_error(pos: Vector2i, first: bool) -> String:
	var node = at(get_tree(),pos,true)
	if not node or node == self:
		return "Tank oder anderen Verteiler wählen"
	if node.port() == (branch_b if first else branch_a):
		return "Schon verbunden"
	var start := global_position + (INTAKE_PORT if first else OUTLET_PORT)
	if start.distance_to(terrain.to_global(node.port())) > MAX_HOSE_LENGTH:
		return "Rohr zu lang"
	return ""

func set_hose_endpoint(first: bool, pos: Vector2i):
	message_error = not endpoint_error(pos,first).is_empty()
	if message_error:
		return
	var node = at(get_tree(),pos,true)
	if first:
		branch_a = node.port()
	else:
		branch_b = node.port()
	queue_redraw()

func disconnect_pipes():
	branch_a = NONE
	branch_b = NONE
	queue_redraw()

# Nur offene Zweige verfolgen. Ein Tank zählt auch bei Ringleitungen nur einmal.
func tanks(fluid: int) -> Array:
	var found := []
	var pending := [self]
	var visited := {}
	while not pending.is_empty():
		var node = pending.pop_back()
		if visited.has(node):
			continue
		visited[node] = true
		if node.kind == fluid and node.valves & 1:
			found.append(node)
		if node.kind != SPLITTER:
			continue
		for i in 2:
			var pos: Vector2i = node.branch_a if i == 0 else node.branch_b
			if pos != NONE and node.valves & (1 << i):
				var next = at(get_tree(),pos)
				if next:
					pending.append(next)
	return found

func detach():
	var point := port()
	for node in get_tree().get_nodes_in_group("fluid_stations"):
		if node.branch_a == point:
			node.branch_a = NONE
		if node.branch_b == point:
			node.branch_b = NONE
		node.queue_redraw()
	for pump in get_tree().get_nodes_in_group("water_pumps"):
		if (pump.inlet_link and pump.intake_position == point) or (pump.outlet_link and pump.outlet_position == point):
			pump.enabled = false
			pump.stop_pumping("Anschluss entfernt")
			pump.queue_redraw()

func _draw():
	var steel := Color("#597285")
	var dark := Color("#192d3d")
	var green := Color("#7febaf")
	var red := Color("#fa6554")
	if kind == SPLITTER:
		for i in 2:
			var pos := branch_a if i == 0 else branch_b
			var start := INTAKE_PORT if i == 0 else OUTLET_PORT
			if pos != NONE:
				var end := to_local(terrain.to_global(pos))
				draw_line(start,end,dark,5)
				draw_line(start,end,steel,3)
			draw_rect(Rect2(start - Vector2(3,0),Vector2(6,12)),steel)
			draw_circle(start,5,dark)
			draw_circle(start,3,green if valves & (1 << i) else red)
		draw_line(INTAKE_PORT,OUTLET_PORT,Color("#d8e5e9"),2)
	else:
		draw_rect(Rect2(-15,-35,30,35),steel)
		draw_rect(Rect2(-12,-32,24,29),dark)
		var h := 29.0 * amount / CAPACITY
		draw_rect(Rect2(-12,-3-h,24,h),COLORS[kind])
		for y in [-35,-24,-13,-3]:
			draw_rect(Rect2(-16,y,32,2),Color("#aec0cb"))
		draw_rect(Rect2(-8,-38,16,3),COLORS[kind])
		draw_string(ThemeDB.fallback_font,Vector2(-20,-40),"%d%%" % (100.0*amount/CAPACITY),HORIZONTAL_ALIGNMENT_CENTER,40,9)
	draw_circle(Vector2(0,-12),4,dark)
	draw_circle(Vector2(0,-12),2,Color("#ffcc62") if valves & 1 or kind == SPLITTER else red)

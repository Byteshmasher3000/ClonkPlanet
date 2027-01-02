extends Node2D

const MAX_POWER = 150.0
const BURN_DURATION = 30.0
const CAPACITY = 10
const ITEM_COAL = 6
const WIDTH = 80
const HEIGHT = 68

var generator := false

func fuel_item() -> int:
	return preload("res://gameplay/item.gd").ItemType.TREIBSTOFF if generator else ITEM_COAL

var stored_coal := 0
var burn_remaining := 0.0
var current_power := 0.0
var smoke_timer := 0.0
var smoke: Array[Dictionary] = []
var flame_time := 0.0
var power_manager: Node2D

@onready var player = get_parent().get_node("Player")

func _ready():
	add_to_group("buildings")
	add_to_group("coal_power_plants")
	add_to_group("power_producers")
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	power_manager = get_parent().get_node_or_null("PowerManager")
	if is_instance_valid(power_manager):
		power_manager.register_producer(self, 0.0, 0)
	queue_redraw()

func _exit_tree():
	if is_instance_valid(power_manager):
		power_manager.unregister_object(self)

func supply_coal() -> bool:
	if stored_coal >= CAPACITY or not player.consume_items(fuel_item(), 1):
		return false
	stored_coal += 1
	queue_redraw()
	return true


func _physics_process(delta):
	if burn_remaining <= 0 and stored_coal == 0 and current_power == 0 and smoke.is_empty():
		return
	if burn_remaining > 0.0:
		burn_remaining -= delta
	while burn_remaining <= 0.0 and stored_coal > 0:
		stored_coal -= 1
		burn_remaining += 45.0 if generator else BURN_DURATION
	burn_remaining = maxf(0.0, burn_remaining)
	current_power = MAX_POWER if burn_remaining > 0.0 else 0.0
	if generator:
		current_power = 300.0 if burn_remaining > 0 else 0.0
	elif get_parent().research.level >= 6:
		current_power *= 1.5
	if is_instance_valid(power_manager):
		power_manager.set_production(self, current_power)
	if get_parent().simulation_tier(position) > 0:
		smoke.clear()
		if current_power == 0:
			queue_redraw()
		return
	if current_power > 0.0:
		flame_time += delta
		smoke_timer += delta
		while smoke_timer >= 0.18:
			smoke_timer -= 0.18
			smoke.append({"pos": Vector2(28, -70), "life": 2.4, "drift": randf_range(5.0, 14.0)})
	else:
		smoke_timer = 0.0
	for i in range(smoke.size() - 1, -1, -1):
		var p: Dictionary = smoke[i]
		p["life"] -= delta
		if p["life"] <= 0.0:
			smoke.remove_at(i)
			continue
		p["pos"] += Vector2(p["drift"], -22.0) * delta
	queue_redraw()

func _draw():
	# Rauch
	for p in smoke:
		var life: float = p["life"]
		var color := Color("#777B80")
		color.a = clampf(life / 2.4, 0.0, 1.0) * 0.7
		draw_circle(p["pos"], 3.0 + (2.4 - life) * 3.0, color)
	# Schornstein und Ziegelwand
	draw_rect(Rect2(21, -68, 14, 68), Color("#85432E"))
	draw_rect(Rect2(21, -68, 4, 68), Color("#B75E43"))
	for y in range(-65, 0, 7):
		draw_line(Vector2(21, y), Vector2(35, y), Color("#67462F"))
	draw_rect(Rect2(18, -71, 20, 5), Color("#50555B"))
	draw_rect(Rect2(-40, -36, 80, 36), Color("#B75E43"))
	for y in range(-36, 0, 6):
		draw_line(Vector2(-40, y), Vector2(40, y), Color("#85432E"))
		for x in range(-36 + (absi(floori(float(y) / 6.0)) % 2) * 5, 40, 10):
			draw_line(Vector2(x, y), Vector2(x, y + 6), Color("#85432E"))
	draw_colored_polygon(PackedVector2Array([Vector2(-44,-36), Vector2(-30,-49), Vector2(30,-49), Vector2(44,-36)]), Color("#50555B"))
	draw_rect(Rect2(-40,-4,80,4), Color("#777B80"))
	var profile: int = $"../Terrain".profile
	if profile in Worlds.THEMES:
		preload("res://environment/theme_skins.gd").wall(self,profile,40)
	# Feuerkammer
	draw_rect(Rect2(-32,-26,24,22), Color("#303238"))
	draw_rect(Rect2(-29,-23,18,16), Color("#181A1E"))
	if current_power > 0.0:
		var h := 9.0 + sin(flame_time * 12.0) * 3.0
		draw_colored_polygon(PackedVector2Array([Vector2(-28,-8), Vector2(-26,-15), Vector2(-22,-12), Vector2(-20,-8-h), Vector2(-16,-14), Vector2(-12,-8)]), Color("#F09A35"))
		draw_colored_polygon(PackedVector2Array([Vector2(-24,-8), Vector2(-20,-15), Vector2(-16,-8)]), Color("#FFE394"))
	# Generator und Anschluss
	draw_rect(Rect2(-5,-28,25,24), Color("#50555B"))
	draw_circle(Vector2(10,-16), 7, Color("#777B80"))
	draw_circle(Vector2(10,-16), 4, Color("#EAC65B") if current_power > 0.0 else Color("#303238"))
	draw_circle(Vector2(0,-16), 4, Color("#34383E"))
	draw_circle(Vector2(0,-16), 2, Color("#E7C56D"))
	# Dampfkolben und Kurbel am Generator
	var crank := Vector2(10,-16) + Vector2.RIGHT.rotated(flame_time * 5.0) * 5.0
	draw_rect(Rect2(24,-22,11,12), Color("#353944"))
	draw_rect(Rect2(21 + crank.x - 10,-19,10,6), Color("#d99254"))
	draw_line(crank, Vector2(23 + crank.x - 10,-16), Color.SILVER, 2)
	draw_circle(crank, 2, Color("#253042"))
	if generator:
		draw_rect(Rect2(-39,-35,78,33),Color("#213541"))
		draw_rect(Rect2(-37,-34,74,5),Color("#e6a637"))
		for x in range(-33,-9,4):
			draw_rect(Rect2(x,-25,2,18),Color("#708897"))
		draw_circle(Vector2(5,-16),12,Color("#527182"))
		draw_colored_polygon([Vector2(6,-26),Vector2(-2,-14),Vector2(5,-14),Vector2(3,-6),Vector2(13,-19),Vector2(6,-19)],Color("#ffd56b"))
		draw_circle(Vector2(29,-19),3,Color("#65ffc2") if current_power > 0 else Color("#dc7144"))
		for i in stored_coal:
			draw_rect(Rect2(-35+i*7,-4,5,3),Color.ORANGE)
		return
	# Kohlevorrat
	for i in range(stored_coal):
		draw_rect(Rect2(23 + (i % 3) * 5, -6 - floori(float(i)/3.0)*4, 5, 4), Color("#303238"))

extends Node2D

const WIDTH = 64
const HEIGHT = 44
const INTERACTION_REACH = 48.0
const CAPACITY = 30

const ITEM_STONE = 0
const ITEM_GOLD = 1
const ITEM_WOOD = 2
const ITEM_PLANK = 3
const ITEM_BRICK = 4
const ITEM_BAR = 5
const ITEM_COAL = 6
const ITEM_NAMES = ["Stein", "Gold", "Holz", "Brett", "Ziegel", "Goldbarren", "Kohle"]
const ITEM_KEYS = ["Z", "X", "C", "V", "T", "G", "Y"]
const ITEM_COLORS = [Color("#BFC3C9"), Color("#EAC65B"), Color("#D6A579"), Color("#D6A579"), Color("#D68A6B"), Color("#FFE394"), Color("#A0A4AC")]

var stored_stone := 0
var stored_gold := 0
var stored_wood := 0
var stored_planks := 0
var stored_bricks := 0
var stored_bars := 0
var stored_coal := 0
var player_nearby := false

@onready var world = get_parent()
@onready var player = world.get_node("Player")
@onready var terrain = world.get_node("Terrain")

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("buildings")
	add_to_group("warehouses")
	queue_redraw()

func _process(_delta):
	player_nearby = is_active_warehouse()
	queue_redraw()

func is_active_warehouse() -> bool:
	if player.is_dead:
		return false
	var nearest: Node2D = null
	var nearest_distance := INTERACTION_REACH
	for warehouse in get_tree().get_nodes_in_group("warehouses"):
		if warehouse.is_queued_for_deletion():
			continue
		var distance = player.global_position.distance_to(warehouse.global_position)
		if distance <= INTERACTION_REACH and (nearest == null or distance < nearest_distance):
			nearest = warehouse
			nearest_distance = distance
	return nearest == self

func _input(event):
	if not is_active_warehouse():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F: deposit_item()
			KEY_Z: withdraw_item(ITEM_STONE)
			KEY_X: withdraw_item(ITEM_GOLD)
			KEY_C: withdraw_item(ITEM_WOOD)
			KEY_V: withdraw_item(ITEM_PLANK)
			KEY_T: withdraw_item(ITEM_BRICK)
			KEY_G: withdraw_item(ITEM_BAR)
			KEY_Y: withdraw_item(ITEM_COAL)

func get_total_stock() -> int:
	return stored_stone + stored_gold + stored_wood + stored_planks + stored_bricks + stored_bars + stored_coal

func get_stock(type: int) -> int:
	match type:
		ITEM_STONE: return stored_stone
		ITEM_GOLD: return stored_gold
		ITEM_WOOD: return stored_wood
		ITEM_PLANK: return stored_planks
		ITEM_BRICK: return stored_bricks
		ITEM_BAR: return stored_bars
		ITEM_COAL: return stored_coal
	return 0

func change_stock(type: int, amount: int) -> bool:
	if type < 0 or type >= ITEM_NAMES.size():
		return false
	var next_stock := get_stock(type) + amount
	if next_stock < 0 or (amount > 0 and get_total_stock() + amount > CAPACITY):
		return false
	match type:
		ITEM_STONE: stored_stone = next_stock
		ITEM_GOLD: stored_gold = next_stock
		ITEM_WOOD: stored_wood = next_stock
		ITEM_PLANK: stored_planks = next_stock
		ITEM_BRICK: stored_bricks = next_stock
		ITEM_BAR: stored_bars = next_stock
		ITEM_COAL: stored_coal = next_stock
	queue_redraw()
	return true

func deposit_item():
	if not is_instance_valid(player.carried_item):
		return
	var item = player.carried_item
	if not change_stock(item.item_type, 1):
		return
	player.carried_item = null
	item.carrier = null
	item.queue_free()
	queue_redraw()

func withdraw_item(type: int):
	if is_instance_valid(player.carried_item) or get_stock(type) <= 0:
		return
	var spawn_pos = player.global_position + Vector2(player.facing * 12, -14)
	var item = world.spawn_item(type, spawn_pos)
	if not is_instance_valid(item):
		return
	if not change_stock(type, -1):
		item.queue_free()
		return
	item.pick_up(player)
	player.carried_item = item
	queue_redraw()

func _draw():
	# Schatten und Holzwand
	draw_rect(Rect2(-34, -3, 68, 3), Color("#44352A"))
	draw_rect(Rect2(-32, -36, 64, 36), Color("#A57849"))
	for y in range(-36, 0, 5):
		draw_line(Vector2(-32, y), Vector2(32, y), Color("#805333"), 1.0)
	draw_rect(Rect2(-32, -36, 4, 36), Color("#67462F"))
	draw_rect(Rect2(28, -36, 4, 36), Color("#67462F"))
	# Dach
	draw_colored_polygon(PackedVector2Array([Vector2(-38, -34), Vector2(0, -58), Vector2(38, -34)]), Color("#67462F"))
	draw_line(Vector2(-38, -34), Vector2(0, -58), Color("#98663C"), 3.0)
	draw_line(Vector2(0, -58), Vector2(38, -34), Color("#98663C"), 3.0)
	# Tuer und Fenster
	draw_rect(Rect2(-11, -25, 22, 25), Color("#67462F"))
	draw_rect(Rect2(-8, -22, 16, 22), Color("#302820"))
	draw_window(Vector2(-25, -25))
	draw_window(Vector2(15, -25))
	draw_rect(Rect2(-16, -35, 32, 9), Color("#D6A579"))
	draw_string(ThemeDB.fallback_font, Vector2(-12, -28), "LAGER", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#44352A"))
	if player_nearby:
		draw_storage_display()

func draw_window(pos: Vector2):
	draw_rect(Rect2(pos, Vector2(10, 12)), Color("#67462F"))
	draw_rect(Rect2(pos + Vector2(2, 2), Vector2(6, 8)), Color("#7098AA"))
	draw_line(pos + Vector2(5, 2), pos + Vector2(5, 10), Color("#67462F"), 1.0)
	draw_line(pos + Vector2(2, 6), pos + Vector2(8, 6), Color("#67462F"), 1.0)

func draw_storage_display():
	if not preload("res://ui/building_display.gd").place(self, Rect2(-65, -165, 130, 103)):
		return
	var font = ThemeDB.fallback_font
	var panel = Rect2(-65, -165, 130, 103)
	draw_rect(panel, Color("#202830EE"))
	draw_rect(panel, Color("#E7C56D"), false, 1.0)
	draw_string(font, Vector2(-59, -154), "Lager: " + str(get_total_stock()) + "/" + str(CAPACITY), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
	for i in range(ITEM_NAMES.size()):
		var content = ITEM_KEYS[i] + " " + ITEM_NAMES[i] + ": " + str(get_stock(i))
		draw_string(font, Vector2(-59, -143 + i * 11), content, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ITEM_COLORS[i])
	draw_string(font, Vector2(-59, -66), "F: Einlagern", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)

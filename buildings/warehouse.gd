extends Node2D

const WIDTH = 64
const HEIGHT = 44
var level := 1
const CAPACITIES := [100,250,500]
const G = preload("res://data/goods.gd").ItemType
const BULK := [G.ERDE,G.SAND,G.STEIN]
var bulk_only := false
var CAPACITY: int:
	get: return 1000 if bulk_only else CAPACITIES[level-1]

func accepts(type: int) -> bool:
	return not bulk_only or type in BULK

func deposit_bulk(only_type := -1):
	for slot in player.inventory.size():
		var stack = player.inventory[slot]
		if not stack or not accepts(stack.item_type):
			continue
		if only_type == -1 and stack.item_type not in BULK:
			continue
		if only_type >= 0 and stack.item_type != only_type:
			continue
		var amount := mini(stack.stack_count, CAPACITY-get_total_stock())
		if amount <= 0:
			break
		if change_stock(stack.item_type,amount):
			if stack.item_type == player.BATTERY:
				charges[-1] = stack.charge
			for unit in amount:
				player.consume_slot(slot)

var assignment := 0
var cargo := -1
var mine_counts := {}
@onready var worker = preload("res://gameplay/depot_worker.gd").new()

func next_task():
	assignment = (3 if assignment == 0 else 0) if bulk_only else (assignment + 1) % worker.JOBS.size()
	worker.reset_target()

const ITEM_STONE = 0
const ITEM_GOLD = 1
const ITEM_WOOD = 2
const ITEM_PLANK = 3
const ITEM_BRICK = 4
const ITEM_BAR = 5
const ITEM_EARTH = 7
const ITEM_COAL = 6
const ITEM_SAPLING = 8
const ITEM_IRON = 9
static var ITEM_NAMES = preload("res://data/goods.gd").NAMES

var charges: Array[float] = []
var pumps := 0
var sand := 0
var snow := 0
var buckets := 0
var water_buckets := 0
var lava_buckets := 0
var silver := 0
var copper := 0
var sulfur := 0
var silver_bars := 0
var industry_stock: Array[int] = []

func _init():
	industry_stock.resize(ITEM_NAMES.size()-25)

var copper_bars := 0
var stored_stone := 0
var stored_gold := 0
var stored_wood := 0
var stored_planks := 0
var stored_bricks := 0
var stored_bars := 0
var stored_earth := 0
var stored_coal := 0
var ingots := 0
var tools := 0
var parts := 0
var stored_iron := 0
var stored_saplings := 0

@onready var world = get_parent()
@onready var player = world.get_node("Player")
@onready var terrain = world.get_node("Terrain")

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("buildings")
	add_to_group("warehouses")
	add_child(worker)
	queue_redraw()

func get_total_stock() -> int:
	var extra := 0
	for count in industry_stock:
		extra += count
	return extra + silver_bars + copper_bars + silver + copper + sulfur + sand + snow + buckets + water_buckets + lava_buckets + charges.size() + pumps + stored_stone + stored_gold + stored_wood + stored_planks + stored_bricks + stored_bars + stored_coal + stored_earth + ingots + tools + parts + stored_iron + stored_saplings

func get_stock(type: int) -> int:
	if type >= 25 and type < ITEM_NAMES.size():
		return industry_stock[type-25]
	match type:
		ITEM_STONE: return stored_stone
		ITEM_GOLD: return stored_gold
		ITEM_WOOD: return stored_wood
		ITEM_PLANK: return stored_planks
		ITEM_BRICK: return stored_bricks
		ITEM_BAR: return stored_bars
		ITEM_EARTH: return stored_earth
		ITEM_COAL: return stored_coal
		10: return ingots
		11: return tools
		12: return parts
		13: return charges.size()
		14: return pumps
		19: return lava_buckets
		20: return silver
		21: return copper
		22: return sulfur
		23: return silver_bars
		24: return copper_bars
		18: return water_buckets
		17: return buckets
		16: return snow
		15: return sand
		ITEM_IRON: return stored_iron
		ITEM_SAPLING: return stored_saplings
	return 0

func change_stock(type: int, amount: int) -> bool:
	if type < 0 or type >= ITEM_NAMES.size() or (amount > 0 and not accepts(type)):
		return false
	var next_stock := get_stock(type) + amount
	if next_stock < 0 or (amount > 0 and get_total_stock() + amount > CAPACITY):
		return false
	if type >= 25:
		industry_stock[type-25] = next_stock
	match type:
		ITEM_STONE: stored_stone = next_stock
		ITEM_GOLD: stored_gold = next_stock
		ITEM_WOOD: stored_wood = next_stock
		ITEM_PLANK: stored_planks = next_stock
		ITEM_BRICK: stored_bricks = next_stock
		ITEM_BAR: stored_bars = next_stock
		ITEM_EARTH: stored_earth = next_stock
		ITEM_COAL: stored_coal = next_stock
		10: ingots = next_stock
		11: tools = next_stock
		12: parts = next_stock
		13: charges.resize(next_stock)
		14: pumps = next_stock
		19: lava_buckets = next_stock
		20: silver = next_stock
		21: copper = next_stock
		22: sulfur = next_stock
		23: silver_bars = next_stock
		24: copper_bars = next_stock
		18: water_buckets = next_stock
		17: buckets = next_stock
		16: snow = next_stock
		15: sand = next_stock
		ITEM_IRON: stored_iron = next_stock
		ITEM_SAPLING: stored_saplings = next_stock
	if is_node_ready():
		world.stock_revision += 1
	return true

func deposit_item():
	if player.carried_item:
		deposit_type(player.carried_item.item_type)


func deposit_type(type: int):
	var item = player.carried_item
	if not item or item.item_type != type:
		item = null
		for stack in player.inventory:
			if stack and stack.item_type == type:
				item = stack
				break
	if not item or not change_stock(type, 1):
		return
	if type == player.BATTERY:
		charges[-1] = item.charge
	player.consume_slot(player.inventory.find(item))

func withdraw_item(type: int, take_all := false):
	if not accepts(type):
		return
	var unlimited: bool = world.rules.mode == world.rules.SANDBOX
	if type not in range(ITEM_NAMES.size()):
		return
	var spawn_pos = player.global_position + Vector2(player.facing * 12, -14)
	var limit: int = 1 if type == player.BATTERY or type in player.BUCKETS else player.STACK_LIMIT
	while unlimited or get_stock(type) > 0:
		var slot: int = player.slot_for(type)
		if slot < 0:
			return
		var stack = player.inventory[slot]
		var amount: int = limit - (stack.stack_count if stack else 0) if take_all else 1
		if not unlimited:
			amount = mini(amount,get_stock(type))
		var item = world.spawn_item(type, spawn_pos)
		if not is_instance_valid(item):
			return
		item.stack_count = amount
		if type == player.BATTERY:
			item.charge = 1000.0 if unlimited else charges.back()
		if not unlimited and not change_stock(type, -amount):
			item.queue_free()
			return
		if not player.store_item(item, true) or not take_all:
			return

func _draw():
	if bulk_only:
		draw_rect(Rect2(-32,-36,64,36),Color("#353e47"))
		draw_rect(Rect2(-33,-40,66,5),Color("#73909c"))
		draw_rect(Rect2(-33,-41,66,2),Color("#b7cfd2"))
		for i in 3:
			var x := -20 + 20*i
			var tint: Color = [Color("#ac7044"),Color("#e9bf73"),Color("#939da8")][i]
			draw_colored_polygon(PackedVector2Array([Vector2(x-10,-6),Vector2(x-3,-20),Vector2(x+3,-18),Vector2(x+10,-6)]),tint)
			draw_rect(Rect2(x-10,-9,20,7),Color("#80553a"))
			draw_rect(Rect2(x-10,-9,20,2),Color("#c99153"))
		for x in [-30,-10,10,30]:
			draw_rect(Rect2(x-2,-35,4,35),Color("#66808b"))
		draw_rect(Rect2(-24,-34,48,11),Color("#f1cf88"))
		draw_string(ThemeDB.fallback_font,Vector2(-22,-26),"SCHÜTTGUT",HORIZONTAL_ALIGNMENT_CENTER,44,7,Color("#30251c"))
		return
	draw_facade()
	if level >= 2:
		for side in [-1,1]:
			var x: int = side*29
			draw_line(Vector2(x,-35),Vector2(x,-2),Color("#453122"),5)
			draw_line(Vector2(x,-34),Vector2(side*13,-20),Color("#d49c57"),3)
			for y in [-33,-10]:
				draw_rect(Rect2(x-3,y,7,4),Color("#647887"))
				draw_rect(Rect2(x,y+1,2,2),Color("#c1d5ce"))
	if level == 3:
		draw_rect(Rect2(-13,-58,26,21),Color("#493527"))
		draw_rect(Rect2(-10,-56,20,17),Color("#936344"))
		for x in [-8,1]:
			draw_rect(Rect2(x,-54,7,12),Color("#ffd77c"))
			draw_rect(Rect2(x,-49,7,2),Color("#794329"))
		draw_rect(Rect2(-16,-62,32,5),Color("#354b60"))
		draw_rect(Rect2(-16,-62,32,1),Color("#accad2"))
	preload("res://buildings/expansion.gd").badge(self)

func draw_facade():
	if terrain.profile in Worlds.THEMES:
		preload("res://environment/theme_skins.gd").facade(self,terrain.profile,false)
		return
	draw_mesh(preload("res://buildings/wood_facade.gd").get_mesh(false),null)
	draw_string(ThemeDB.fallback_font, Vector2(-12, -28), "LAGER", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#44352A"))

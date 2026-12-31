extends Node2D

const WIDTH = 64
const HEIGHT = 44
var level := 1
const SPACE_PER_LEVEL := 30
var CAPACITY: int:
	get: return SPACE_PER_LEVEL * level

var assignment := 0
var cargo := -1
var mine_counts := {}
@onready var worker = preload("res://gameplay/depot_worker.gd").new()

func next_task():
	assignment = (assignment + 1) % worker.JOBS.size()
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
const ITEM_NAMES = ["Stein", "Gold", "Holz", "Brett", "Ziegel", "Goldbarren", "Kohle", "Erde", "Setzling", "Eisenerz", "Eisenbarren", "Werkzeug", "Bauteil", "Batterie", "Wasserpumpe", "Sand", "Schnee", "Metalleimer", "Wassereimer", "Lavaeimer", "Silber", "Kupfer", "Schwefel", "Silberbarren", "Kupferbarren", "Lehm", "Kalkstein", "Zinnerz", "Quarz", "Bauxit", "Diamant", "Holzkohle", "Zinnbarren", "Bronze", "Stahl", "Kupferdraht", "Glas", "Zement", "Beton", "Aluminium", "Silizium", "Zahnrad", "Stahlrohr", "Treibstoff", "Kunststoff", "Gummi", "Elektromotor", "Lithium", "Lithiumzelle", "Lithiumakku", "Platine", "Steuerchip", "Computer", "Papier", "Basispaket", "Mechanikpaket", "Industriepaket", "Elektropaket", "Technikpaket", "Biopaket", "Beeren", "Getreide", "Heilkraut", "Leuchtpilz", "Mehl", "Brot", "Pilzeintopf", "Medizin", "Lichtkristall", "Sternkristall", "Elixier"]
const ITEM_KEYS = ["Z", "X", "C", "V", "T", "G", "Y", "J", "U", "I", "O", "N", "M", "B", "P"]
const ITEM_COLORS = [Color("#BFC3C9"), Color("#EAC65B"), Color("#D6A579"), Color("#D6A579"), Color("#D68A6B"), Color("#FFE394"), Color("#A0A4AC"), Color("#cd905e"), Color("#afe869"), Color("#d28b6a"), Color("#a5c4db"), Color("#ecad56"), Color("#88a1ad")]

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
	if type < 0 or type >= ITEM_NAMES.size():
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
	queue_redraw()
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

func withdraw_item(type: int):
	var unlimited: bool = world.rules.mode == world.rules.SANDBOX
	if type not in range(ITEM_NAMES.size()) or player.slot_for(type) < 0 or (not unlimited and get_stock(type) <= 0):
		return
	var spawn_pos = player.global_position + Vector2(player.facing * 12, -14)
	var item = world.spawn_item(type, spawn_pos)
	if not is_instance_valid(item):
		return
	if type == player.BATTERY:
		item.charge = 1000.0 if unlimited else charges.back()
	if not unlimited and not change_stock(type, -1):
		item.queue_free()
		return
	player.store_item(item, true)
	queue_redraw()

func _draw():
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

func draw_window(pos: Vector2):
	draw_rect(Rect2(pos, Vector2(10, 12)), Color("#67462F"))
	draw_rect(Rect2(pos + Vector2(2, 2), Vector2(6, 8)), Color("#7098AA"))
	draw_line(pos + Vector2(5, 2), pos + Vector2(5, 10), Color("#67462F"), 1.0)
	draw_line(pos + Vector2(2, 6), pos + Vector2(8, 6), Color("#67462F"), 1.0)

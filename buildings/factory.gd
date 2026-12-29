extends "res://buildings/workshop.gd"

const Goods = preload("res://gameplay/item.gd").ItemType
const SMITHY := 2
const NAMES = ["Schmelzofen", "Sägewerk", "Schmiede"]
const RECIPES = [
	[{label="2 Eisen + 1 Kohle", inputs={9:2, 6:1}, output=10, amount=1, seconds=6.0, demand=45.0},
	 {label="1 Eisenbarren + 1 Kohle", inputs={10:1, 6:1}, output=17, amount=1, seconds=5.0, demand=40.0},
	 {label="2 Kupfer + 1 Kohle", inputs={21:2,6:1}, output=Goods.KUPFERBARREN, amount=1, seconds=5.0, demand=35.0},
	 {label="2 Silber + 1 Kohle", inputs={20:2,6:1}, output=Goods.SILBERBARREN, amount=1, seconds=7.0, demand=45.0},
	 {label="2 Gold + 1 Kohle", inputs={1:2,6:1}, output=Goods.GOLDBARREN, amount=1, seconds=6.0, demand=40.0}],
	[{label="1 Holz", inputs={2:1}, output=3, amount=4, seconds=3.0, demand=25.0},
	 {label="2 Bretter + 1 Bauteil", inputs={3:2, 12:1}, output=14, amount=1, seconds=5.0, demand=40.0}],
	[{label="1 Eisenbarren + 1 Brett", inputs={10:1, 3:1}, output=Goods.WERKZEUG, amount=1, seconds=4.0, demand=35.0},
	 {label="2 Eisenbarren", inputs={10:2}, output=Goods.BAUTEIL, amount=1, seconds=5.0, demand=40.0}]
]
var level := 1
var chain := 0
const CHAINS := ["Aus", "Werkzeug", "Pumpe"]
var model := 0
var job := 0
var auto_job := -1
var retry := 0.0
var stock := [0, 0]


func cycle_chain():
	if world.research.level < 4:
		return
	chain = (chain + 1) % CHAINS.size()
	auto_job = -1
	retry = 0.0
	if not production_active:
		status_text = "Bereit"

# Keep a small buffer of intermediate goods. One sawmill can alternate
# between boards and pump assembly without changing a running job.
func chain_job(supply) -> int:
	if supply.count(11 if chain == 1 else 14) >= 3:
		return -1
	match model:
		0: return 0 if supply.count(10) < 2 else -1
		1:
			if chain == 2 and supply.enough(RECIPES[1][1].inputs):
				return 1
			return 0 if supply.count(3) < 2 else -1
		2:
			if chain == 2 and supply.count(12) >= 1:
				return -1
			return chain - 1
	return -1

func cycle_auto():
	if world.research.level < 4:
		return
	chain = 0
	auto_job = (auto_job + 2) % (RECIPES[model].size() + 1) - 1
	retry = 0.0
	if not production_active:
		status_text = "Bereit"


func _process(delta):
	super(delta * (1.5 if world.research.level >= 5 and power_manager.has_power(self) else 1.0))
	if (auto_job < 0 and chain == 0) or production_active:
		return
	retry -= delta
	if retry > 0:
		return
	retry = 0.15 if world.research.level >= 5 else 0.5
	var supply = preload("res://gameplay/materials.gd").new(player, global_position, false)
	for i in RECIPES[model].size():
		for depot in supply.depots:
			var amount = mini(stock[i], maxi(0, depot.CAPACITY - depot.get_total_stock()))
			if amount > 0 and depot.change_stock(RECIPES[model][i].output, amount):
				stock[i] -= amount
		if stock[i] > 0:
			status_text = "Kein Lagerplatz"
			return
	var next := chain_job(supply) if chain > 0 else auto_job
	if next < 0:
		status_text = "Vorrat erreicht"
	elif supply.consume(RECIPES[model][next].inputs):
		begin_job(next)
	else:
		status_text = "Zutaten im Lager fehlen"


func _ready():
	stock.resize(RECIPES[model].size())
	stock.fill(0)
	super()
	remove_from_group("workshops")
	add_to_group("factories")


func get_power_demand() -> float:
	return RECIPES[model][job].demand if production_active else 0.0


static func recipe_level(model_id: int, index: int) -> int:
	match RECIPES[model_id][index].output:
		Goods.EIMER: return 2
		Goods.BAUTEIL: return 3
		Goods.WASSERPUMPE: return 4
	return 2 if model_id == SMITHY else 1


func start_production(index: int):
	var required := recipe_level(model,index)
	if world.research.level < required:
		status_text = "Forschung [Ende] · Stufe %d" % required
		return
	if production_active:
		return
	var recipe = RECIPES[model][index]
	if not consume_recipe(recipe.inputs):
		status_text = "Material fehlt"
		return
	begin_job(index)


func begin_job(index: int):
	job = index
	production_duration = RECIPES[model][job].seconds / (1.0 + 0.25 * (level - 1))
	var home = preload("res://buildings/settlement.gd").nearest(self)
	if home:
		production_duration /= 1.0 + 0.25 * minf(1.0,home.workforce[home.ENGINEER])
	production_timer = production_duration
	production_active = true
	refresh_power()


func finish_production():
	var recipe = RECIPES[model][job]
	var product = preload("res://buildings/warehouse.gd").ITEM_NAMES[recipe.output]
	stock[job] += recipe.amount
	world.get_node("HUD").journal.record(product,recipe.amount)
	production_active = false
	status_text = product + " fertig"
	if model == SMITHY and auto_job < 0 and chain == 0:
		if not player.is_dead and take(job, player.inside == self):
			status_text = product + " im Inventar"
		else:
			status_text = product + " liegt in der Schmiede"
	refresh_power()


func take(index: int, equip := true) -> bool:
	var id = RECIPES[model][index].output
	if stock[index] <= 0 or player.slot_for(id) < 0:
		return false
	var item = world.spawn_item(id, player.global_position)
	if not player.store_item(item, equip):
		item.queue_free()
		return false
	stock[index] -= 1
	return true


func _draw():
	draw_facade()
	preload("res://buildings/expansion.gd").badge(self)

func draw_facade():
	var accent = [Color("#da754b"), Color("#dfab65"), Color("#80a4b9")][model]
	draw_rect(Rect2(-39,-5,78,5), Color("#737983"))
	draw_rect(Rect2(-33,-39,66,34), Color("#604436"))
	draw_rect(Rect2(15,-55,10,20), Color("#464450"))
	draw_rect(Rect2(-37,-42,74,7), accent)
	draw_rect(Rect2(-36,-36,72,3), Color("#372d30"))
	if world.terrain.profile in Worlds.THEMES:
		preload("res://environment/theme_skins.gd").wall(self,world.terrain.profile,33)
		draw_rect(Rect2(-19,-36,38,3),accent)
	draw_rect(Rect2(9,-27,15,22), Color("#28262b"))
	draw_rect(Rect2(11,-25,11,20), Color("#916143"))
	draw_circle(Vector2(19,-14), 1.5, Color.GOLD)
	var center := Vector2(-13,-19)
	draw_circle(center, 13, Color("#28262b"))
	if model == 1:
		for i in 12:
			var v = Vector2.RIGHT.rotated(i * TAU / 12 + production_timer * 3)
			draw_line(center + v * 7, center + v * 11, Color.SILVER, 3)
		draw_circle(center, 8, Color.LIGHT_GRAY)
		draw_circle(center, 3, Color.DIM_GRAY)
	elif model == 0:
		draw_circle(center, 9, Color.ORANGE_RED if production_powered else accent)
		for x in [-18,-13,-8]:
			draw_line(Vector2(x,-27), Vector2(x,-11), Color("#372d30"), 2)
	else:
		draw_rect(Rect2(-22,-24,18,5), accent)
		draw_rect(Rect2(-16,-19,6,6), accent)
		draw_rect(Rect2(-20,-14,14,3), accent)
	if world.research.level >= 5:
		var arm := Vector2(26,-29)
		var claw := arm + Vector2(-12, 6 + sin(production_timer * 5) * 5)
		draw_line(arm, claw, Color("#f4bc50"), 3)
		draw_circle(arm, 3, Color("#57d8c6"))
		for side in [-1,1]:
			draw_line(claw, claw + Vector2(side*3,4), Color.SILVER, 2)
	draw_circle(Vector2(0,-16), 2, Color.LIME_GREEN if production_powered else Color.GOLD)

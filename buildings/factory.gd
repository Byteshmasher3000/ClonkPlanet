extends "res://buildings/workshop.gd"

const Goods = preload("res://gameplay/item.gd").ItemType
const SMITHY := 2
const REFINERY := 3
const LAB := 4
const ELECTRONICS := 5
const DRILL := 6
const KITCHEN := 7
var researching := false
var survey := {}
const OIL_RANGE := 200.0
const NAMES = ["Schmelzofen", "Sägewerk", "Schmiede", "Raffinerie", "Forschungszentrum", "Elektronikfabrik", "Tiefbohrer", "Küche & Apotheke"]
const RECIPES = [
	[{label="2 Eisen + 1 Kohle", inputs={9:2, 6:1}, output=10, amount=1, seconds=6.0, demand=45.0},
	 {label="1 Eisenbarren + 1 Kohle", inputs={10:1, 6:1}, output=17, amount=1, seconds=5.0, demand=40.0},
	 {label="2 Kupfer + 1 Kohle", inputs={21:2,6:1}, output=Goods.KUPFERBARREN, amount=1, seconds=5.0, demand=35.0},
	 {label="2 Silber + 1 Kohle", inputs={20:2,6:1}, output=Goods.SILBERBARREN, amount=1, seconds=7.0, demand=45.0},
	 {label="2 Gold + 1 Kohle", inputs={1:2,6:1}, output=Goods.GOLDBARREN, amount=1, seconds=6.0, demand=40.0},
	 {label="2 Holz", inputs={2:2}, output=Goods.HOLZKOHLE, amount=2, seconds=3.0, demand=25.0, tier=1},
	 {label="1 Lehm", inputs={25:1}, output=Goods.ZIEGEL, amount=2, seconds=3.0, demand=25.0, tier=1},
	 {label="2 Zinn + 1 Kohle", inputs={6:1,27:2}, output=Goods.ZINNBARREN, amount=1, seconds=4.0, demand=30.0, tier=2},
	 {label="2 Sand + 1 Holzkohle", inputs={15:2,31:1}, output=Goods.GLAS, amount=2, seconds=5.0, demand=35.0, tier=3},
	 {label="2 Kalkstein + 1 Kohle", inputs={6:1,26:2}, output=Goods.ZEMENT, amount=2, seconds=5.0, demand=35.0, tier=3},
	 {label="1 Eisenbarren + 1 Holzkohle", inputs={10:1,31:1}, output=Goods.STAHL, amount=1, seconds=6.0, demand=40.0, tier=4},
	 {label="2 Bauxit + 1 Kohle", inputs={6:1,29:2}, output=Goods.ALUMINIUM, amount=1, seconds=7.0, demand=45.0, tier=5},
	 {label="2 Quarz + 1 Holzkohle", inputs={28:2,31:1}, output=Goods.SILIZIUM, amount=1, seconds=8.0, demand=50.0, tier=6}],
	[{label="1 Holz", inputs={2:1}, output=3, amount=4, seconds=3.0, demand=25.0},
	 {label="2 Bretter + 1 Bauteil", inputs={3:2, 12:1}, output=14, amount=1, seconds=5.0, demand=40.0},
	 {label="1 Holz", inputs={2:1}, output=Goods.PAPIER, amount=4, seconds=3.0, demand=20.0, tier=2}],
	[{label="1 Eisenbarren + 1 Brett", inputs={10:1, 3:1}, output=Goods.WERKZEUG, amount=1, seconds=4.0, demand=35.0},
	 {label="2 Eisenbarren", inputs={10:2}, output=Goods.BAUTEIL, amount=1, seconds=5.0, demand=40.0},
	 {label="1 Kupfer- + 1 Zinnbarren", inputs={24:1,32:1}, output=Goods.BRONZE, amount=2, seconds=4.0, demand=30.0, tier=2},
	 {label="1 Eisenbarren", inputs={10:1}, output=Goods.ZAHNRAD, amount=2, seconds=5.0, demand=35.0, tier=3},
	 {label="1 Zement + 1 Sand + 1 Stein", inputs={0:1,15:1,37:1}, output=Goods.BETON, amount=2, seconds=6.0, demand=40.0, tier=4},
	 {label="1 Kupferbarren", inputs={24:1}, output=Goods.KUPFERDRAHT, amount=4, seconds=7.0, demand=45.0, tier=5},
	 {label="1 Stahl", inputs={34:1}, output=Goods.STAHLROHR, amount=2, seconds=7.0, demand=45.0, tier=5},
	 {label="1 Stahl, 2 Draht, 1 Gummi", inputs={Goods.STAHL:1,Goods.KUPFERDRAHT:2,Goods.GUMMI:1}, output=Goods.ELEKTROMOTOR, amount=1, seconds=8.0, demand=55.0, tier=5}],
	[{label="30 Öl aus Tank", inputs={}, oil=30, output=Goods.TREIBSTOFF, amount=2, seconds=5.0, demand=45.0, tier=5},
	 {label="20 Öl aus Tank", inputs={}, oil=20, output=Goods.KUNSTSTOFF, amount=2, seconds=6.0, demand=50.0, tier=5},
	 {label="1 Kunststoff, 1 Schwefel", inputs={Goods.KUNSTSTOFF:1,Goods.SCHWEFEL:1}, output=Goods.GUMMI, amount=2, seconds=5.0, demand=40.0, tier=5}],
	[{label="1 Papier, 1 Holz, 1 Stein", inputs={53:1,2:1,0:1}, output=Goods.BASISPAKET, amount=2, seconds=4.0, demand=20.0, tier=2},
	 {label="1 Zahnrad, 1 Kupferbarren", inputs={41:1,24:1}, output=Goods.MECHANIKPAKET, amount=2, seconds=5.0, demand=25.0, tier=3},
	 {label="1 Stahl, 1 Glas, 1 Bauteil", inputs={34:1,36:1,12:1}, output=Goods.INDUSTRIEPAKET, amount=2, seconds=6.0, demand=35.0, tier=4},
	 {label="2 Draht, 1 Alu, 1 Gummi", inputs={35:2,39:1,45:1}, output=Goods.ELEKTROPAKET, amount=2, seconds=6.0, demand=40.0, tier=5},
	 {label="1 Platine, 1 Silizium, 1 Gold", inputs={50:1,40:1,1:1}, output=Goods.TECHNIKPAKET, amount=2, seconds=8.0, demand=50.0, tier=6},
	 {label="1 Papier, 1 Setzling, 1 Erde", inputs={53:1,8:1,7:1}, output=Goods.BIOPAKET, amount=2, seconds=4.0, demand=20.0, tier=2}],
	[{label="1 Lithium, 1 Draht", inputs={47:1,35:1}, output=Goods.LITHIUMZELLE, amount=1, seconds=5.0, demand=40.0, tier=6},
	 {label="2 Zellen, 1 Kunststoff", inputs={48:2,44:1}, output=Goods.LITHIUMAKKU, amount=1, seconds=6.0, demand=50.0, tier=6},
	 {label="2 Draht, 1 Silizium, 1 Kunststoff", inputs={35:2,40:1,44:1}, output=Goods.PLATINE, amount=1, seconds=5.0, demand=45.0, tier=6},
	 {label="1 Silizium, 1 Goldbarren", inputs={40:1,5:1}, output=Goods.STEUERCHIP, amount=1, seconds=7.0, demand=55.0, tier=6},
	 {label="1 Platine, 1 Chip, 1 Glas", inputs={50:1,51:1,36:1}, output=Goods.COMPUTER, amount=1, seconds=9.0, demand=60.0, tier=6}],
	[{label="100 Pixel · 90 E", inputs={}, mineral=7, output=Goods.EISEN, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=6, output=Goods.KOHLE, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=12, output=Goods.KUPFER, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=4, output=Goods.GOLD, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=11, output=Goods.SILBER, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=13, output=Goods.SCHWEFEL, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=15, output=Goods.KALKSTEIN, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=16, output=Goods.ZINNERZ, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=17, output=Goods.QUARZ, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=18, output=Goods.BAUXIT, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=19, output=Goods.DIAMANT, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=20, output=Goods.LITHIUM, amount=1, seconds=6.0, demand=90.0, tier=7},
	 {label="100 Pixel · 90 E", inputs={}, mineral=3, output=Goods.STEIN, amount=1, seconds=6.0, demand=90.0, tier=7}],
	[{label="2 Getreide", inputs={Goods.GETREIDE:2}, output=Goods.MEHL, amount=2, seconds=4.0, demand=20.0, tier=2},
	 {label="1 Mehl", inputs={Goods.MEHL:1}, output=Goods.BROT, amount=2, seconds=5.0, demand=25.0, tier=2},
	 {label="1 Pilz, 1 Mehl", inputs={Goods.LEUCHTPILZ:1,Goods.MEHL:1}, output=Goods.PILZEINTOPF, amount=2, seconds=5.0, demand=20.0, tier=2},
	 {label="2 Heilkräuter, 1 Beeren", inputs={Goods.HEILKRAUT:2,Goods.BEEREN:1}, output=Goods.MEDIZIN, amount=1, seconds=6.0, demand=25.0, tier=2},
	 {label="1 Medizin, 1 Pilz, 1 Lichtkristall", inputs={Goods.MEDIZIN:1,Goods.LEUCHTPILZ:1,Goods.LICHTKRISTALL:1}, output=Goods.ELIXIER, amount=2, seconds=8.0, demand=35.0, tier=4}]
]
@onready var facade := Node2D.new()
@onready var blade := Node2D.new()
var was_visible := false
var overview := false
var animation_wait := 0.0
@onready var disc: Texture2D = $"../Nature".sky.cloud_disc
var level := 1:
	set(value):
		level = value
		if facade:
			facade.queue_redraw()
			queue_redraw()
var chain := 0
const CHAINS := ["Aus", "Werkzeug", "Pumpe"]
var model := 0:
	set(value):
		model = value
		# Laden und Koop setzen das Modell auch nach _ready.
		if facade:
			blade.visible = model == 1
			facade.queue_redraw()
			queue_redraw()
var job := 0
var auto_job := -1
var retry := 0.0
var stock := [0, 0]


func oil_tanks() -> Array:
	var tanks := []
	for tank in get_tree().get_nodes_in_group("fluid_stations"):
		if not tank.is_queued_for_deletion() and tank.kind == 2 and tank.valves & 1 and global_position.distance_to(tank.global_position) <= OIL_RANGE:
			tanks.append(tank)
	return tanks

func oil_available() -> int:
	var total := 0
	for tank in oil_tanks():
		total += tank.amount
	return total

# Erst beide Vorräte prüfen, dann genau einmal pro Produktionsstart abbuchen.
func oil_cost(recipe: Dictionary) -> int:
	var amount: int = recipe.get("oil",0)
	return ceili(amount*2.0/3.0) if world.research.regional(Worlds.DESERT) else amount

func recipe_label(recipe: Dictionary) -> String:
	return "%d Öl aus Tank" % oil_cost(recipe) if recipe.has("oil") else recipe.label

func try_job(index: int, supply):
	var recipe: Dictionary = RECIPES[model][index]
	if model == DRILL:
		if not world.research.has("deep"):
			status_text = "Projekt Tiefbohrung fehlt"
			return
		if not supply.depots.any(func(d): return d.get_total_stock() < d.CAPACITY):
			status_text = "Kein Lagerplatz"
			return
	var oil: int = 0 if supply.unlimited else oil_cost(recipe)
	if oil > 0 and oil_available() < oil:
		status_text = "Öl fehlt · Tank öffnen oder befüllen"
		return
	if not supply.consume(recipe.inputs):
		status_text = "Material fehlt" if supply.use_inventory else "Zutaten im Lager fehlen"
		return
	if oil > 0:
		for tank in oil_tanks():
			var used := mini(oil,tank.amount)
			tank.amount -= used
			tank.queue_redraw()
			oil -= used
			if oil == 0:
				break
	begin_job(index)

func cycle_chain():
	if model >= REFINERY:
		return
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

func select_job(index: int):
	if model == DRILL:
		if world.research.has("deep") and not production_active and auto_job < 0:
			auto_job = index
			retry = 0.0
		return
	start_production(index)

func cycle_auto():
	if model == DRILL:
		auto_job = -1
		return
	if world.research.level < 4:
		return
	chain = 0
	auto_job = (auto_job + 2) % (RECIPES[model].size() + 1) - 1
	while auto_job >= 0 and recipe_level(model,auto_job) > world.research.level:
		auto_job = (auto_job + 2) % (RECIPES[model].size() + 1) - 1
	retry = 0.0
	if not production_active:
		status_text = "Bereit"


func powered_speed() -> float:
	return (1.5 if world.research.level >= 7 else 1.0) * (1.2 if world.research.has("line") else 1.0)

func hand_operation() -> bool:
	return model != DRILL and super()

func yield_count(recipe: Dictionary) -> int:
	if model == KITCHEN and recipe.output in [Goods.BROT,Goods.PILZEINTOPF] and world.research.regional(Worlds.MIXED):
		return 2 * recipe.amount
	if model == 0 and recipe.output in [Goods.GOLDBARREN,Goods.SILBERBARREN] and world.research.regional(Worlds.WEST):
		return 2 * recipe.amount
	if (recipe.output == Goods.LITHIUMZELLE and world.research.has("cells")) or (recipe.output == Goods.STEUERCHIP and world.research.has("logic")):
		return 2
	return recipe.amount

# Nur die ausgewählte Ader unter dem Fundament abbauen. Reststücke bleiben erhalten.
func survey_deposits():
	var terrain = world.terrain
	var start := Vector2i(terrain.to_local(global_position).round())
	var ground: PackedByteArray = terrain.materials
	var width: int = terrain.WIDTH
	var left := maxi(0,start.x-32)
	var right := mini(width,start.x+33)
	var counts := PackedInt32Array()
	counts.resize(terrain.MaterialType.size())
	for y in range(maxi(0,start.y+48),terrain.HEIGHT):
		for index in range(y*width+left,y*width+right):
			counts[ground[index]] += 1
	for recipe in RECIPES[DRILL]:
		survey[recipe.mineral] = int(counts[recipe.mineral]/100)

func extract_ore(material: int) -> bool:
	var terrain = world.terrain
	var start := Vector2i(terrain.to_local(global_position).round())
	var cells := PackedInt32Array()
	var ground: PackedByteArray = terrain.materials
	var width: int = terrain.WIDTH
	var left := maxi(0,start.x-32)
	var right := mini(width,start.x+33)
	for y in range(maxi(0,start.y+48),terrain.HEIGHT):
		for index in range(y*width+left,y*width+right):
			if ground[index] == material:
				cells.append(index)
				if cells.size() == 100:
					for cell in cells:
						terrain.set_terrain_material(cell%width,int(cell/width),0)
					survey[material] = maxi(0,survey.get(material,1)-1)
					return true
	survey[material] = 0
	return false

func _process(delta):
	if model == LAB:
		var active: bool = not world.research.queue.is_empty() and not production_active
		if active != researching:
			researching = active
			queue_redraw()
			refresh_power()
		if researching and not world.get_node("Coop").joining:
			world.research.work(delta * (2.0 if power_manager.has_power(self) else 1.0),world)
	super(delta * (powered_speed() if power_manager.has_power(self) else 1.0))
	if (auto_job < 0 and chain == 0) or production_active:
		return
	retry -= delta
	if retry > 0:
		return
	retry = 0.15 if world.research.level >= 7 else 0.5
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
	elif recipe_level(model,next) > world.research.level:
		status_text = "Forschung fehlt"
	else:
		try_job(next,supply)


func refresh_visuals(running: bool, changed: bool):
	# Produktion und Strom laufen auch außerhalb der Kamera weiter.
	var transform_to_screen := get_global_transform_with_canvas()
	var bounds := transform_to_screen * Rect2(-44,-108,114,114)
	var in_view := bounds.intersects(get_viewport_rect())
	if in_view:
		var far := transform_to_screen.x.length() < (0.85 if overview else 0.75)
		if far != overview:
			overview = far
			facade.queue_redraw()
			blade.queue_redraw()
			changed = true
		if blade.visible and production_active:
			blade.rotation = (production_duration-production_timer)*4
		animation_wait -= get_process_delta_time()
		if changed or not was_visible or (running and animation_wait <= 0):
			queue_redraw()
			animation_wait = (1.0/18 if overview else 1.0/30)
	was_visible = in_view

func _ready():
	facade.show_behind_parent = true
	facade.draw.connect(draw_facade)
	add_child(facade)
	blade.position = Vector2(-6,-19)
	blade.show_behind_parent = true
	blade.visible = model == 1
	blade.draw.connect(draw_blade)
	add_child(blade)
	stock.resize(RECIPES[model].size())
	stock.fill(0)
	super()
	remove_from_group("workshops")
	add_to_group("factories")
	if model == LAB:
		add_to_group("labs")


func get_power_demand() -> float:
	return RECIPES[model][job].demand if production_active else (30.0 if researching else 0.0)


static func recipe_level(model_id: int, index: int) -> int:
	if RECIPES[model_id][index].has("tier"):
		return RECIPES[model_id][index].tier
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
	try_job(index,preload("res://gameplay/materials.gd").new(player,global_position))


static func speed(tier: int) -> float:
	return 1.0 + 0.25 * (tier - 1)

func job_duration(index: int, tier: int) -> float:
	var seconds: float = RECIPES[model][index].seconds / speed(tier)
	var home = preload("res://buildings/settlement.gd").nearest(self)
	if home:
		seconds /= 1.0 + 0.25 * minf(1.0,home.workforce[home.ENGINEER])
	return seconds

func begin_job(index: int):
	researching = false
	job = index
	production_duration = job_duration(index,level)
	production_timer = production_duration
	production_active = true
	refresh_power()


func finish_production():
	var recipe = RECIPES[model][job]
	var product = preload("res://buildings/warehouse.gd").ITEM_NAMES[recipe.output]
	if model == DRILL and not extract_ore(recipe.mineral):
		production_active = false
		auto_job = -1
		status_text = product + " · Vorkommen erschöpft"
		refresh_power()
		return
	var count := yield_count(recipe)
	stock[job] += count
	world.get_node("HUD").journal.record(product,count)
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


const INK := Color("#28232b")
const BEAM := Color("#673d2a")
const WOOD := Color("#b16c39")
const CUT := Color("#efb861")
const IRON := Color("#566377")
const EDGE := Color("#c7dce0")

func _draw():
	var working := production_active and (production_powered or hand_operation())
	var t := production_duration-production_timer if production_active else 0.0
	match model:
		0: furnace(t,working)
		1: sawmill(t,working)
		2: forge(t,working)
		KITCHEN:
			box(-23,-24,23,14,INK)
			box(-21,-22,19,10,Color("#bf6238"))
			box(-25,-26,27,3,EDGE)
			if working:
				for i in 3:
					disc_at(Vector2(-20+i*7,-28-fmod(t*10+i*3,9)),2,Color("#efdbb8"))
			box(13,-32,5,19,Color.WHITE)
			box(6,-25,19,5,Color.WHITE)
		LAB:
			for x in [-19,-6,7,20]:
				box(x-3,-26,6,16,EDGE)
				box(x-2,-20+sin(x+t*3)*2,4,8,Color("#42b89d") if x < 0 else Color("#7299ef"))
			if researching:
				box(-26,-34,52,3,Color("#78f2cb"))
		ELECTRONICS:
			for x in [-22,-8,6,20]:
				box(x,-27,8,12,Color("#2b836c"))
				box(x+2,-25,4,5,INK)
				box(x+1,-18,6,1,CUT)
			box(-25+fmod(t*23,48),-32,6,6,Color("#75f4e3"))
		DRILL:
			box(-5,-63,10,57,IRON)
			for i in 6:
				var y := -60.0 + fmod(t*20.0+i*9,54)
				draw_line(Vector2(-6,y),Vector2(6,y+4),CUT,3)
		REFINERY:
			for x in [-22,0,22]:
				box(x-4,-28,8,17,INK)
				var h := 5.0 + 4.0*sin(t*3+x) if working else 2.0
				box(x-2,-13-h,4,h,Color("#ffc354") if working else IRON)
			if working:
				smoke(-22,-71,t,true)
	if level >= 2 and model < LAB:
		draw_machinery(t,working)
	if world.research.level >= 7 and not overview:
		var arm := Vector2(26,-29)
		var claw := arm + Vector2(-10,6+sin(t*5)*5)
		draw_line(arm,claw,Color("#f4bc50"),3)
		disc_at(arm,3,Color("#57d8c6"))
		for side in [-1,1]:
			draw_line(claw,claw+Vector2(side*3,4),Color.SILVER,2)
	disc_at(Vector2(31,-26),2.5,INK)
	disc_at(Vector2(31,-26),1.6,Color("#67efbe") if working else (CUT if production_active else IRON))
	preload("res://buildings/expansion.gd").badge(self)

func draw_machinery(t: float, working: bool):
	if model != 0:
		var hub := Vector2(-20,-40) if model == SMITHY else Vector2(18,-42)
		for i in 6:
			draw_line(hub,hub+Vector2.RIGHT.rotated(t*2+i*TAU/6)*6,BEAM,2)
		disc_at(hub,2,EDGE)
	if level == 3 and model != 1:
		smoke(-9 if model == SMITHY else 26,-66,t,working)

func draw_machine_frame():
	for x in [-34,28]:
		wall_box(x,-35,6,29,IRON)
		wall_box(x,-35,2,29,EDGE)
		for y in [-33,-18,-9]:
			wall_box(x+2,y,2,2,INK)
	var copper := Color("#d38c48")
	if model == 0:
		wall_box(15,-55,6,29,INK)
		wall_box(16,-54,4,27,copper)
		wall_box(3,-55,17,5,copper)
		for y in [-51,-44,-33]:
			wall_box(14,y,8,3,EDGE)
	else:
		var hub := Vector2(-20,-40) if model == SMITHY else Vector2(18,-42)
		facade.draw_circle(hub,8,INK)
		facade.draw_circle(hub,6,copper)
	if level == 3:
		if model == 1:
			wall_box(-16,-59,32,12,BEAM)
			for x in range(-13,15,5):
				wall_box(x,-57,3,7,Color("#91cbd0"))
			wall_box(-19,-62,38,4,IRON)
			wall_box(-19,-62,38,1,EDGE)

func disc_at(p: Vector2, radius: float, color: Color):
	var half_size := Vector2.ONE * radius
	draw_texture_rect(disc,Rect2(p-half_size,half_size*2),false,color)

func box(x: float,y: float,w: float,h: float,c: Color):
	draw_rect(Rect2(x,y,w,h),c)

func wall_box(x: float,y: float,w: float,h: float,c: Color):
	facade.draw_rect(Rect2(x,y,w,h),c)

func draw_facade():
	if model == KITCHEN:
		wall_box(-36,-38,72,37,BEAM)
		wall_box(-31,-34,62,27,WOOD)
		wall_box(-26,-32,30,25,Color("#48323a"))
		wall_box(5,-34,22,22,Color("#34815a"))
		wall_box(-26,-58,10,25,IRON)
		facade.draw_colored_polygon([Vector2(-40,-36),Vector2(-22,-50),Vector2(22,-50),Vector2(40,-36)],Color("#9c402f"))
		wall_box(-39,-38,78,4,CUT)
		wall_box(-38,-6,76,6,IRON)
		return
	if model >= LAB:
		wall_box(-39,-7,78,7,INK)
		wall_box(-37,-6,74,3,IRON)
		if model == DRILL:
			for side in [-1,1]:
				facade.draw_line(Vector2(30*side,-7),Vector2(8*side,-72),INK,8)
				facade.draw_line(Vector2(30*side,-7),Vector2(8*side,-72),CUT,4)
				for i in 3:
					facade.draw_line(Vector2((26-i*6)*side,-13-i*17),Vector2((-20+i*6)*side,-30-i*17),IRON,3)
			wall_box(-14,-74,28,10,INK)
			wall_box(-12,-73,24,4,CUT)
			wall_box(16,-29,19,23,IRON)
		else:
			var accent := Color("#6fe1bf") if model == LAB else Color("#89a5ff")
			if model == LAB:
				facade.draw_circle(Vector2(0,-38),25,IRON)
				facade.draw_circle(Vector2(0,-38),22,Color("#316a84"))
				for x in [-12,0,12]:
					wall_box(x-1,-57,2,18,EDGE)
				wall_box(-21,-51,42,2,EDGE)
			else:
				for x in [-23,-4,15]:
					wall_box(x,-52,14,13,IRON)
					wall_box(x+2,-50,10,3,accent)
			wall_box(-36,-41,72,35,IRON)
			wall_box(-38,-42,76,4,accent)
			wall_box(-29,-35,58,27,INK)
			wall_box(-27,-11,54,2,accent)
		return
	if model == REFINERY:
		wall_box(-39,-6,78,6,INK)
		for x in [-22,0,22]:
			var h := 70 if x == -22 else (53 if x == 0 else 41)
			wall_box(x-10,-h,20,h-6,INK)
			wall_box(x-8,-h+2,16,h-9,IRON)
			wall_box(x-6,-h+3,4,h-11,EDGE)
			for y in range(-h+5,-6,14):
				wall_box(x-10,y,20,3,Color("#e79b38"))
			wall_box(x-5,-h-3,10,4,INK)
		wall_box(-24,-40,49,5,INK)
		wall_box(-24,-39,49,2,CUT)
		wall_box(-37,-6,74,3,IRON)
		draw_upgrades()
		return
	# Bei einer halben Bildschirmgröße verschwinden einzelne Nieten und Fugen.
	if overview:
		wall_box(-39,-6,78,6,IRON)
		wall_box(-34,-38,68,32,WOOD)
		wall_box(-27,-34,54,28,INK)
		if model == 0:
			wall_box(-17,-68,12,30,BEAM)
			wall_box(-19,-70,16,5,IRON)
			wall_box(-29,-51,36,41,Color("#ba5b3b"))
			for y in [-52,-41,-30]:
				wall_box(-30,y,38,4,IRON)
		else:
			if model == SMITHY:
				wall_box(13,-61,12,32,BEAM)
				wall_box(11,-63,16,5,IRON)
			var peak := 55 if model == 1 else 48
			facade.draw_primitive([Vector2(-39,-36),Vector2(0,-peak),Vector2(39,-36)],[Color("#39766b") if model == 1 else Color("#455a78")],[])
			wall_box(-39,-38,78,4,INK)
		draw_upgrades()
		return

	wall_box(-39,-6,78,6,INK)
	for x in range(-38,38,11):
		wall_box(x,-5,10,4,IRON)
		wall_box(x,-5,10,1,EDGE.darkened(0.35))
	if world.terrain.profile in Worlds.THEMES:
		preload("res://environment/theme_skins.gd").wall(facade,world.terrain.profile,33)
	else:
		wall_box(-34,-38,68,32,BEAM)
		for y in range(-36,-6,5):
			wall_box(-33,y,66,4,WOOD.darkened(0.29))
	wall_box(-27,-34,54,28,INK)
	for x in [-33,28]:
		wall_box(x,-38,5,32,BEAM)
		wall_box(x,-36,2,29,WOOD)
		for y in [-31,-12]:
			wall_box(x-1,y,7,3,IRON)
			wall_box(x+2,y,1,1,EDGE)
	match model:
		0: draw_furnace_shell()
		1: draw_sawmill_shell()
		2: draw_forge_shell()
	draw_upgrades()

func draw_upgrades():
	if level >= 2:
		draw_machine_frame()
	if level == 3 and model != 1:
		chimney(-9 if model == SMITHY else 26,-66)

func draw_furnace_shell():
	chimney(-11,-68)
	wall_box(-37,-42,74,7,IRON)
	wall_box(-37,-42,74,2,EDGE)
	for row in 11:
		var w := mini(18,10+row)
		wall_box(-11-w,-53+row*4,2*w,4,INK)
		wall_box(-10-w,-53+row*4,2*w-2,3,Color("#ba5b3b") if row%2 else Color("#a24c33"))
		for dx in range(-w+4+(row%2)*4,w-1,9):
			wall_box(-11+dx,-53+row*4,1,3,BEAM)
	for y in [-52,-41,-30]:
		wall_box(-30,y,38,4,IRON)
		wall_box(-30,y,38,1,EDGE)
		for x in [-27,-17,-7,4]:
			wall_box(x,y+1,2,2,INK)
	facade.draw_circle(Vector2(-11,-18),12,Color("#4e3634"))

func draw_sawmill_shell():
	roof(Color("#39766b"),55)
	for side in [-1,1]:
		facade.draw_line(Vector2(side*29,-20),Vector2(side*13,-35),WOOD,3)

func draw_forge_shell():
	chimney(19,-61)
	roof(Color("#455a78"),48)

func draw_blade():
	var c := Vector2.ZERO
	var teeth := 8 if overview else 14
	for i in teeth:
		var a := i*TAU/teeth
		blade.draw_primitive([Vector2.from_angle(a)*10,Vector2.from_angle(a+0.12)*14,Vector2.from_angle(a+0.42)*10],[EDGE],[])
	blade.draw_circle(c,10.5,IRON)
	blade.draw_circle(c,9,EDGE)
	for i in 4:
		blade.draw_circle(c+Vector2.from_angle(i*PI/2)*6,1.5,IRON)
	blade.draw_circle(c,3,INK)
	blade.draw_circle(c,1.5,CUT)

func roof(color: Color, peak: int):
	facade.draw_colored_polygon([Vector2(-39,-36),Vector2(0,-peak),Vector2(39,-36)],color)
	for y in range(4,peak-36,4):
		var span := 38.0*y/(peak-36)
		wall_box(-span,y-peak,2*span,1,color.darkened(0.3))
	for x in [-39,39]:
		facade.draw_line(Vector2(x,-36),Vector2(0,-peak),INK,4)
		facade.draw_line(Vector2(x,-37),Vector2(0,-peak-1),color.lightened(0.32),2)
	wall_box(-39,-38,78,5,INK)
	wall_box(-39,-38,78,2,color.lightened(0.12))

func chimney(x: int, y: int):
	wall_box(x-6,y,12,-y-33,INK)
	for row in range(y+1,-34,4):
		wall_box(x-5,row,10,3,Color("#945044"))
		wall_box(x-4+posmod(row-y,8),row,1,3,BEAM)
	wall_box(x-8,y-2,16,5,IRON)
	wall_box(x-8,y-2,16,1,EDGE)

func smoke(x: int, y: int, t: float, working: bool):
	if working:
		var count := 3 if overview else 6
		var drift: float = world.get_node("Nature").wind*9+6
		for i in count:
			var u := fposmod(t*0.52+float(i)/count,1.0)
			disc_at(Vector2(x+drift*u+sin(u*9)*2,y-5-u*25),3+u*5,Color(0.75,0.72,0.71,0.45*(1-u)))

func flame(center: Vector2,t: float,working: bool):
	disc_at(center,9,INK)
	if not working:
		draw_line(center+Vector2(-6,4),center+Vector2(6,4),Color("#984531"),3)
		return
	if overview:
		disc_at(center,11,Color(1,0.34,0.035,0.45))
		disc_at(center,6+sin(t*12),CUT)
		return
	for i in 5:
		disc_at(center,18-i*2,Color(1,0.34,0.035,0.085))
	for i in 7:
		var p := center+Vector2(i*2-6,5)
		var tip := p+Vector2(sin(t*12+i)*2,-9-5*sin(t*9+i*2))
		draw_primitive([p+Vector2(-2,0),tip,p+Vector2(2,0)],[Color("#ff681d")],[])
		draw_line(p,p.lerp(tip,0.55),Color("#ffe06d"),2)

func furnace(t: float, working: bool):
	smoke(-11,-68,t,working)
	flame(Vector2(-11,-18),t,working)
	for x in [-17,-11,-5]:
		box(x,-23,1.5,12,INK)
	box(8,-30,18,4,IRON)
	for i in 3:
		box(10+i*5,-25,3,9,Color("#ff9a37") if working else BEAM)
	box(7,-10,21,5,IRON)
	if working:
		draw_line(Vector2(-5,-12),Vector2(13,-9),Color("#ff6a17"),4)
		draw_line(Vector2(-5,-13),Vector2(13,-10),Color("#fff484"),1)
		box(9,-11,17,2,Color("#ffb53b"))
		for i in 4:
			var u := fposmod(t*2+i*0.25,1)
			disc_at(Vector2(12+u*12,-11-4*sin(PI*u)),0.9,CUT)

func sawmill(t: float, working: bool):
	blade.rotation = t*4
	var feed := get_progress()*20 if production_active else 0.0
	box(-37+feed,-17,30,7,WOOD)
	box(-37+feed,-16,30,2,CUT)
	box(-36,-10,72,4,BEAM)
	box(-36,-10,72,1,CUT)
	for p in [Vector2(16,-14),Vector2(27,-14),Vector2(21,-23)]:
		disc_at(p,6,BEAM)
		disc_at(p,4.7,CUT)
		if not overview:
			draw_arc(p,2.7,0,TAU,14,WOOD,1)
		disc_at(p,1,BEAM)
	if working and not overview:
		for i in 9:
			var u := fposmod(t*2.7+i/9.0,1)
			box(-10-u*(10+i),-16-sin(PI*u)*(4+i)+u*8,1.5,1.5,CUT)

func forge(t: float, working: bool):
	smoke(19,-61,t,working)
	flame(Vector2(16,-20),t,working)
	box(5,-13,22,6,IRON)
	box(5,-13,22,2,EDGE)
	box(-19,-11,18,6,BEAM)
	box(-13,-17,7,7,IRON)
	draw_colored_polygon([Vector2(-25,-20),Vector2(1,-20),Vector2(-3,-15),Vector2(-18,-15)],IRON)
	box(-25,-20,26,2,EDGE)
	box(-16,-22,13,2,Color("#ffad36") if working else IRON)
	var phase := fposmod(t*1.6,1)
	var strike := pow(sin(phase*PI),0.65)
	var pivot := Vector2(-25,-22)
	var head := pivot+Vector2(15,-3).rotated(-strike*0.52)
	draw_line(pivot,head,WOOD,3)
	disc_at(pivot,2,EDGE)
	draw_rect(Rect2(head-Vector2(5,3),Vector2(10,6)),IRON)
	draw_rect(Rect2(head-Vector2(5,2),Vector2(10,1)),EDGE)
	if working and not overview and phase < 0.4:
		for i in 8:
			var ray := Vector2.from_angle(PI+0.2+i*0.39)
			var p := Vector2(-11,-22)+ray*phase*(32+i*4)+Vector2.DOWN*phase*phase*52
			draw_line(p,p+ray*2,Color("#ffcf54"),1)

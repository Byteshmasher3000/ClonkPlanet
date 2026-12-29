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


func powered_speed() -> float:
	return 1.5 if world.research.level >= 5 else 1.0

func _process(delta):
	super(delta * (powered_speed() if world.research.level >= 5 and power_manager.has_power(self) else 1.0))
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


static func speed(tier: int) -> float:
	return 1.0 + 0.25 * (tier - 1)

func job_duration(index: int, tier: int) -> float:
	var seconds: float = RECIPES[model][index].seconds / speed(tier)
	var home = preload("res://buildings/settlement.gd").nearest(self)
	if home:
		seconds /= 1.0 + 0.25 * minf(1.0,home.workforce[home.ENGINEER])
	return seconds

func begin_job(index: int):
	job = index
	production_duration = job_duration(index,level)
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


const INK := Color("#28232b")
const BEAM := Color("#673d2a")
const WOOD := Color("#b16c39")
const CUT := Color("#efb861")
const IRON := Color("#566377")
const EDGE := Color("#c7dce0")

func _draw():
	var working := production_active and (production_powered or hand_operation())
	var t := production_duration-production_timer if production_active else 0.0
	# Foundation and the interior behind the open work bays.
	box(-39,-6,78,6,INK)
	for x in range(-38,38,11):
		box(x,-5,10,4,IRON)
		box(x,-5,10,1,EDGE.darkened(0.35))
	if world.terrain.profile in Worlds.THEMES:
		preload("res://environment/theme_skins.gd").wall(self,world.terrain.profile,33)
	else:
		box(-34,-38,68,32,BEAM)
		for y in range(-36,-6,5):
			box(-33,y,66,4,WOOD.darkened(0.29))
	box(-27,-34,54,28,INK)
	for x in [-33,28]:
		box(x,-38,5,32,BEAM)
		box(x,-36,2,29,WOOD)
		for y in [-31,-12]:
			box(x-1,y,7,3,IRON)
			box(x+2,y,1,1,EDGE)
	match model:
		0: furnace(t,working)
		1: sawmill(t,working)
		2: forge(t,working)
	if level >= 2:
		draw_machinery(t,working)
	if world.research.level >= 5:
		var arm := Vector2(26,-29)
		var claw := arm + Vector2(-10,6+sin(t*5)*5)
		draw_line(arm,claw,Color("#f4bc50"),3)
		draw_circle(arm,3,Color("#57d8c6"))
		for side in [-1,1]:
			draw_line(claw,claw+Vector2(side*3,4),Color.SILVER,2)
	draw_circle(Vector2(31,-26),2.5,INK)
	draw_circle(Vector2(31,-26),1.6,Color("#67efbe") if working else (CUT if production_active else IRON))
	preload("res://buildings/expansion.gd").badge(self)

func draw_machinery(t: float, working: bool):
	for x in [-34,28]:
		box(x,-35,6,29,IRON)
		box(x,-35,2,29,EDGE)
		for y in [-33,-18,-9]:
			box(x+2,y,2,2,INK)
	var copper := Color("#d38c48")
	if model == 0:
		box(15,-55,6,29,INK)
		box(16,-54,4,27,copper)
		box(3,-55,17,5,copper)
		for y in [-51,-44,-33]:
			box(14,y,8,3,EDGE)
	else:
		var hub := Vector2(-20,-40) if model == SMITHY else Vector2(18,-42)
		draw_circle(hub,8,INK)
		draw_circle(hub,6,copper)
		for i in 6:
			draw_line(hub,hub+Vector2.RIGHT.rotated(t*2+i*TAU/6)*6,BEAM,2)
		draw_circle(hub,2,EDGE)
	if level == 3:
		if model == 1:
			box(-16,-59,32,12,BEAM)
			for x in range(-13,15,5):
				box(x,-57,3,7,Color("#91cbd0"))
			box(-19,-62,38,4,IRON)
			box(-19,-62,38,1,EDGE)
		else:
			chimney(-9 if model == SMITHY else 26,-66,t,working)

func box(x: float,y: float,w: float,h: float,c: Color):
	draw_rect(Rect2(x,y,w,h),c)

func roof(color: Color, peak: int):
	draw_colored_polygon([Vector2(-39,-36),Vector2(0,-peak),Vector2(39,-36)],color)
	for y in range(4,peak-36,4):
		var span := 38.0*y/(peak-36)
		box(-span,y-peak,2*span,1,color.darkened(0.3))
	for x in [-39,39]:
		draw_line(Vector2(x,-36),Vector2(0,-peak),INK,4)
		draw_line(Vector2(x,-37),Vector2(0,-peak-1),color.lightened(0.32),2)
	box(-39,-38,78,5,INK)
	box(-39,-38,78,2,color.lightened(0.12))

func chimney(x: int, y: int, t: float, working: bool):
	box(x-6,y,12,-y-33,INK)
	for row in range(y+1,-34,4):
		box(x-5,row,10,3,Color("#945044"))
		box(x-4+posmod(row-y,8),row,1,3,BEAM)
	box(x-8,y-2,16,5,IRON)
	box(x-8,y-2,16,1,EDGE)
	if working:
		for i in 6:
			var u := fposmod(t*0.52+i/6.0,1.0)
			var drift: float = world.get_node("Nature").wind*9+6
			draw_circle(Vector2(x+drift*u+sin(u*9)*2,y-5-u*25),3+u*5,Color(0.75,0.72,0.71,0.45*(1-u)))

func flame(center: Vector2,t: float,working: bool):
	draw_circle(center,9,INK)
	if not working:
		draw_line(center+Vector2(-6,4),center+Vector2(6,4),Color("#984531"),3)
		return
	for i in 5:
		draw_circle(center,18-i*2,Color(1,0.34,0.035,0.085))
	for i in 7:
		var p := center+Vector2(i*2-6,5)
		var tip := p+Vector2(sin(t*12+i)*2,-9-5*sin(t*9+i*2))
		draw_colored_polygon([p+Vector2(-2,0),tip,p+Vector2(2,0)],Color("#ff681d"))
		draw_line(p,p.lerp(tip,0.55),Color("#ffe06d"),2)

func furnace(t: float, working: bool):
	chimney(-11,-68,t,working)
	box(-37,-42,74,7,IRON)
	box(-37,-42,74,2,EDGE)
	for row in 11:
		var w := mini(18,10+row)
		box(-11-w,-53+row*4,2*w,4,INK)
		box(-10-w,-53+row*4,2*w-2,3,Color("#ba5b3b") if row%2 else Color("#a24c33"))
		for dx in range(-w+4+(row%2)*4,w-1,9):
			box(-11+dx,-53+row*4,1,3,BEAM)
	for y in [-52,-41,-30]:
		box(-30,y,38,4,IRON)
		box(-30,y,38,1,EDGE)
		for x in [-27,-17,-7,4]:
			box(x,y+1,2,2,INK)
	draw_circle(Vector2(-11,-18),12,Color("#4e3634"))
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
			draw_circle(Vector2(12+u*12,-11-4*sin(PI*u)),0.9,CUT)

func sawmill(t: float, working: bool):
	roof(Color("#39766b"),55)
	for side in [-1,1]:
		draw_line(Vector2(side*29,-20),Vector2(side*13,-35),WOOD,3)
	var c := Vector2(-6,-19)
	for i in 14:
		var a := i*TAU/14+t*4
		draw_colored_polygon([c+Vector2.from_angle(a)*10,c+Vector2.from_angle(a+0.12)*14,c+Vector2.from_angle(a+0.42)*10],EDGE)
	draw_circle(c,10.5,IRON)
	draw_circle(c,9,EDGE)
	for i in 4:
		draw_circle(c+Vector2.from_angle(t*4+i*PI/2)*6,1.5,IRON)
	draw_circle(c,3,INK)
	draw_circle(c,1.5,CUT)
	var feed := get_progress()*20 if production_active else 0.0
	box(-37+feed,-17,30,7,WOOD)
	box(-37+feed,-16,30,2,CUT)
	box(-36,-10,72,4,BEAM)
	box(-36,-10,72,1,CUT)
	for p in [Vector2(16,-14),Vector2(27,-14),Vector2(21,-23)]:
		draw_circle(p,6,BEAM)
		draw_circle(p,4.7,CUT)
		draw_arc(p,2.7,0,TAU,14,WOOD,1)
		draw_circle(p,1,BEAM)
	if working:
		for i in 9:
			var u := fposmod(t*2.7+i/9.0,1)
			box(-10-u*(10+i),-16-sin(PI*u)*(4+i)+u*8,1.5,1.5,CUT)

func forge(t: float, working: bool):
	chimney(19,-61,t,working)
	roof(Color("#455a78"),48)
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
	draw_circle(pivot,2,EDGE)
	draw_rect(Rect2(head-Vector2(5,3),Vector2(10,6)),IRON)
	draw_rect(Rect2(head-Vector2(5,2),Vector2(10,1)),EDGE)
	if working and phase < 0.4:
		for i in 8:
			var ray := Vector2.from_angle(PI+0.2+i*0.39)
			var p := Vector2(-11,-22)+ray*phase*(32+i*4)+Vector2.DOWN*phase*phase*52
			draw_line(p,p+ray*2,Color("#ffcf54"),1)

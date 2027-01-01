extends Node2D

const City = preload("res://buildings/city.gd")
const Office = preload("res://ui/town_hall.gd")
enum { HOME, FARM, FIELD, MILL, BAKERY, HALL, SCHOOL, HOSPITAL, INN, BLOCK, FIRE, POLICE, UNIVERSITY, WATER, SEWAGE, MARKET, PARK }
enum { FARMER, MILLER, BAKER, ENGINEER, FIREFIGHTER, LOGGER, FORESTER, MINER, BUILDER, SMITH, KEEPER, FISHER, COOK, DOCTOR, SCIENTIST, TRADER, SOLDIER, PORTER }
const NAMES := ["Wohnhaus","Bauernhof","Getreidefeld","Getreidemühle","Bäckerei","Rathaus","Schule","Krankenhaus","Gasthaus","Wohnblock","Feuerwehr","Polizeistation","Universität","Wasserwerk","Abwasseranlage","Marktplatz","Freizeitanlagen"]
const JOBS := ["Bauer","Müller","Bäcker","Ingenieur","Feuerwehrmann","Holzfäller","Förster","Bergarbeiter","Bauarbeiter","Schmied","Tierpfleger","Fischer","Koch","Arzt","Wissenschaftler","Händler","Soldat","Transportarbeiter"]
const PEOPLE := ["Ida","Finn","Lina","Mats","Nora","Juri","Ella","Theo"]
const STAGES := ["Lager","Weiler","Dorf","Gemeinde","Kleinstadt","Stadt","Metropole"]
const RANGE := 640.0
const LIMIT := 48
const HIRE := 6
const DURATIONS := [0,0,45,12,16]
var model := HOME
var staff := []
var grain := 0
var flour := 0
var bread := 0
var progress := 0.0
var cooldown := 0.0
var partner_index := 0
var trade_note := ""
var elapsed := 0.0
var activity := "Wartet"
var stage := 0
var office
var services := {}
# Wohngebäude nutzen den gespeicherten Fortschritt für den nächsten Einzug.
var arrival: float:
	get: return progress*90.0
	set(value): progress = value/90.0
var shift := 0
var capacity: int:
	get: return 12 if model == BLOCK else (4 if model == HOME else 0)
var workforce := [0.0,0.0,0.0,0.0,0.0]
var rotating := false
var milestone := "Weiler · Erste Arbeitskraft anwerben"
var workplaces := [[],[],[],[],[]]
var residents: Node2D
var animation_delay := 0.0
var mill_phase := 0.0
@onready var world = get_parent()
@onready var nature = $"../Nature"

func _ready():
	add_to_group("buildings")
	add_to_group("settlements")
	if capacity > 0:
		add_to_group("homes")
		residents = Node2D.new()
		residents.z_index = 2
		add_child(residents)
		residents.draw.connect(draw_residents)
	workforce.resize(JOBS.size())
	workforce.fill(0.0)
	while workplaces.size() < JOBS.size():
		workplaces.append([])
	activity = "Bereit"

func town_name() -> String:
	return ("Block " if model == BLOCK else "Hof ")+str(roundi(position.x))

static func nearest(node):
	var best = null
	var distance := RANGE * RANGE
	for home in node.get_tree().get_nodes_in_group("homes"):
		if home.is_queued_for_deletion():
			continue
		var d: float = home.position.distance_squared_to(node.position)
		if d < distance:
			best = home
			distance = d
	return best

func hire():
	if staff.size() >= capacity or world.market.coins < HIRE:
		return
	world.market.coins -= HIRE
	City.join(self)
	queue_redraw()

func reassign(index: int):
	if index >= 0 and index < staff.size():
		staff[index].job = (staff[index].job+1) % JOBS.size()

func sleeping(person) -> bool:
	return nature.hour >= 22 or nature.hour < 6 or person.rest < 10 or (person.rest < 45 and person.get("recovering",false))

func advance(seconds: float):
	cooldown = maxf(0,cooldown-seconds)
	var sites := [[],[],[],[],[]]
	for site in get_tree().get_nodes_in_group("settlements"):
		if site.model in [FARM,FIELD,MILL,BAKERY] and not site.is_queued_for_deletion() and nearest(site) == self:
			sites[site.model].append(site)
	var farms: int = sites[FARM].size()
	City.tick(self,sites,seconds)
	for site in sites[FARM]:
		site.activity = "%d Felder · %d Landwirte" % [sites[FIELD].size(),staff.filter(func(p): return p.job == FARMER).size()]
	for kind in [FIELD,MILL,BAKERY]:
		var speed: float = workforce[kind-FIELD]
		if kind == FIELD:
			speed = minf(speed,farms) * [1.2,1.35,1.0,0.0][nature.season()]
		for site in sites[kind]:
			site.produce(self,seconds,speed/maxi(1,sites[kind].size()),farms)
			site.queue_redraw()
	queue_redraw()

func produce(home,seconds: float,speed: float,farms: int):
	rotating = false
	if model == FIELD and farms == 0:
		activity = "Bauernhof fehlt"
	elif model == FIELD and nature.season() == 3 and not world.research.regional(Worlds.SNOW):
		activity = "Winterruhe"
	elif speed <= 0:
		activity = JOBS[model-FIELD]+" fehlt, schläft oder hat Hunger"
	elif model == MILL and home.grain < 2:
		activity = "2 Getreide fehlen"
	elif model == BAKERY and home.flour < 1:
		activity = "1 Mehl fehlt"
	elif (model == FIELD and home.grain > LIMIT-6) or (model == MILL and home.flour > LIMIT-2) or (model == BAKERY and home.bread > LIMIT-2):
		activity = "Vorrat voll"
	else:
		rotating = true
		if model == FIELD and world.research.has("field"):
			speed *= 1.3
		progress += seconds*speed/DURATIONS[model]
		if progress >= 1:
			progress = fmod(progress,1.0)
			world.get_node("HUD").journal.record(["Getreide","Mehl","Brot"][model-FIELD],6 if model == FIELD else 2)
			match model:
				FIELD: home.grain += 6
				MILL:
					home.grain -= 2
					home.flour += 2
				BAKERY:
					home.flour -= 1
					home.bread += 2
		activity = "%s · %d %%" % [["Ernte","Mahlen","Backen"][model-FIELD],progress*100]

func partners() -> Array:
	var result := []
	for home in get_tree().get_nodes_in_group("homes"):
		if home != self and not home.is_queued_for_deletion():
			result.append(home)
	for village in world.population.villages:
		result.append(village)
	return result

func choose_partner():
	partner_index = (partner_index+1) % maxi(1,partners().size())
	trade_note = ""

func partner():
	var options := partners()
	return null if options.is_empty() else options[partner_index%options.size()]

func partner_name() -> String:
	var other = partner()
	if other == null:
		return "Kein Partner"
	if other is Vector2i:
		return world.population.TOWNS[other.y%4]
	return other.town_name()

func bread_price(village: Vector2i) -> int:
	return 8 if world.population.relations[village.y] == 2 else 5

func trade():
	var other = partner()
	if cooldown > 0 or other == null or bread < 2:
		return
	if other is Vector2i:
		world.market.coins += bread_price(other)
		trade_note = "+%d Münzen" % bread_price(other)
	else:
		if other.grain < 3 or other.bread > LIMIT-2 or grain > LIMIT-3:
			trade_note = "Getreide oder Platz fehlt"
			return
		other.grain -= 3
		other.bread += 2
		grain += 3
		trade_note = "+3 Getreide"
	bread -= 2
	cooldown = 30.0

func buy_food():
	if world.market.coins >= 6 and bread <= LIMIT-2:
		world.market.coins -= 6
		bread += 2

func redraw_visible(target: Node2D):
	var transform := get_global_transform_with_canvas()
	if get_viewport_rect().grow(160 * transform.get_scale().abs().x).has_point(transform.origin):
		target.queue_redraw()

func _process(delta):
	if world.get_node("Coop").joining:
		return
	if capacity > 0:
		animation_delay -= delta
		if animation_delay <= 0 and not staff.is_empty():
			var tier: int = world.simulation_tier(position)
			if tier == 0:
				redraw_visible(residents)
			animation_delay = [0.12,0.5,1.0][tier]
		elapsed += delta
		while elapsed >= 1.0:
			advance(1.0)
			elapsed -= 1.0
	elif model == MILL and rotating:
		mill_phase = fposmod(mill_phase + delta*1.35,TAU)
		animation_delay -= delta
		if animation_delay <= 0:
			var tier: int = world.simulation_tier(position)
			animation_delay = [0.0,0.1,0.5][tier]
			if tier == 0:
				redraw_visible(self)
	elif model != HOME:
		elapsed += delta
		if elapsed >= 1:
			elapsed = 0
			redraw_visible(self)

static func valid(data) -> bool:
	if data.model not in range(NAMES.size()) or data.staff.size() > (12 if data.model == BLOCK else 4) or (data.model not in [HOME,BLOCK] and not data.staff.is_empty()):
		return false
	if data.grain not in range(LIMIT+1) or data.flour not in range(LIMIT+1) or data.bread not in range(LIMIT+1):
		return false
	if not (data.progress >= 0 and data.progress < 1 and data.cooldown >= 0 and data.cooldown <= 30):
		return false
	for person in data.staff:
		if not person is Dictionary or not person.get("job") is int or person.job not in range(JOBS.size()):
			return false
		if not City.valid(person):
			return false
		for key in ["food","rest","mood"]:
			if not person.get(key) is float or not (person[key] >= 0 and person[key] <= 100):
				return false
	return true

const PANTRY := {61:"grain",64:"flour",65:"bread"}

func transfer_food(kind: int, deposit: bool):
	var player = world.get_node("Player")
	var field: String = PANTRY[kind]
	var count: int = get(field)
	if deposit:
		if count < LIMIT and player.consume_items(kind,1):
			set(field,count+1)
	elif count > 0 and player.slot_for(kind) >= 0:
		var item = world.spawn_item(kind,player.global_position)
		if player.store_item(item):
			set(field,count-1)
		else:
			item.queue_free()

func configure(rooms):
	if model == HALL or model == BLOCK:
		office = Office.new()
		office.setup(self,rooms)
		return
	if model != HOME:
		return
	rooms.option(KEY_U,"Anwerben · 6 Münzen",hire)
	rooms.option(KEY_I,"2 Brot · 6 Münzen",buy_food)
	for i in 4:
		var key: int = KEY_1+i
		rooms.option(key,"Frei",reassign.bind(i))
		var row: Button = rooms.keys[key]
		row.custom_minimum_size = Vector2(214,55)
		row.add_theme_font_size_override("font_size",13)
	rooms.option(KEY_J,"Ziel",choose_partner)
	rooms.option(KEY_O,"Tauschen",trade)
	for i in 3:
		var kind: int = PANTRY.keys()[i]
		rooms.option([KEY_5,KEY_6,KEY_7][i],rooms.ITEMS[kind]+" nehmen",transfer_food.bind(kind,false))
		rooms.option([KEY_8,KEY_9,KEY_0][i],rooms.ITEMS[kind]+" geben",transfer_food.bind(kind,true))

func panel(rooms):
	if model == HALL or model == BLOCK:
		office.refresh(self,rooms)
		return
	if model > BAKERY:
		rooms.title.text = NAMES[model]
		rooms.status.text = City.INFO[model-HALL]
		return
	var home = self if model == HOME else nearest(self)
	rooms.title.text = NAMES[model] + (" · "+home.town_name() if home else "")
	if not home:
		rooms.status.text = "Wohnhaus im Umkreis von 640 px benötigt"
		return
	var stock := "Getreide %d   ·   Mehl %d   ·   Brot %d" % [home.grain,home.flour,home.bread]
	if model != HOME:
		rooms.status.text = activity + "\n" + stock
		return
	var keys: Dictionary = rooms.keys
	rooms.status.text = "%s · %d/4 · %d Münzen   %s\n%s" % [STAGES[stage],staff.size(),world.market.coins,trade_note,stock]
	for i in 3:
		var kind: int = PANTRY.keys()[i]
		var count: int = get(PANTRY[kind])
		keys[[KEY_5,KEY_6,KEY_7][i]].disabled = count <= 0 or rooms.player.slot_for(kind) < 0
		keys[[KEY_8,KEY_9,KEY_0][i]].disabled = count >= LIMIT or rooms.player.count_items(kind) < 1
	keys[KEY_U].disabled = staff.size() >= 4 or world.market.coins < HIRE
	keys[KEY_I].disabled = bread > LIMIT-2 or world.market.coins < 6
	for i in 4:
		var row: Button = keys[KEY_1+i]
		row.disabled = i >= staff.size()
		if row.disabled:
			row.text = "Bett %d · frei" % (i+1)
			continue
		var person = staff[i]
		City.identify(self,person,i)
		var state := " · schläft" if sleeping(person) else (" · Hunger" if person.food <= 0 else "")
		row.text = "%s · %s · %s%s\nSatt %d  Schlaf %d  Laune %d" % [Bindings.caption(KEY_1+i),person.full_name.get_slice(" ",0),JOBS[person.job],state,person.food,person.rest,person.mood]
		row.tooltip_text = "Klicken zum Berufswechsel · Werte von 0 bis 100"
	var other = partner()
	rooms.town_hint.text = milestone
	keys[KEY_J].text = Bindings.caption(KEY_J) + " · " + partner_name()
	keys[KEY_J].disabled = other == null
	keys[KEY_O].text = Bindings.caption(KEY_O) + " · " + ("Warten %d s" % ceili(cooldown) if cooldown > 0 else ("2 Brot → %d Münzen" % bread_price(other) if other is Vector2i else "2 Brot → 3 Getreide"))
	keys[KEY_O].disabled = other == null or cooldown > 0 or bread < 2

func _draw():
	if model >= HALL:
		City.draw_site(self)
		return
	var wood := Color("#683d2b")
	var trim := Color("#f0ba70")
	var colors := [Color("#ba4c38"),Color("#7f4131"),Color("#a3ae50"),Color("#4b8297"),Color("#dc7834")]
	var roof: Color = colors[model]
	if model == FIELD:
		draw_rect(Rect2(-39,-5,78,5),Color("#704730"))
		for i in 26:
			var x := i*3-38
			var h := 4 + progress*19+(i*7)%4
			var straw := Color("#89b84e").lerp(Color("#ffcd54"),progress)
			draw_line(Vector2(x,-4),Vector2(x+2,-h),straw,1.5)
			draw_rect(Rect2(x+1,-h-3,3,5),straw.lightened(0.25))
			draw_line(Vector2(x,-h*0.5),Vector2(x-3,-h*0.7),straw,1.3)
		for x in [-37,34]:
			draw_rect(Rect2(x,-14,3,14),wood)
		draw_rect(Rect2(-36,-9,73,2),trim)
		return
	draw_rect(Rect2(-32,-37,64,37),Color("#e2ba80") if model != FARM else Color("#bc593b"))
	for x in [-32,-12,9,29]:
		draw_rect(Rect2(x,-37,3,37),wood)
	draw_rect(Rect2(-36,-5,72,5),Color("#63606a"))
	draw_rect(Rect2(-8,-23,16,23),wood)
	draw_rect(Rect2(-6,-21,12,21),Color("#985733"))
	draw_circle(Vector2(4,-11),1,trim)
	for x in [-27,14]:
		draw_rect(Rect2(x,-26,13,14),wood)
		draw_rect(Rect2(x+2,-24,9,10),Color("#ffd26b") if nature.daylight < 0.6 or model == BAKERY else Color("#82bdd0"))
		draw_line(Vector2(x+6,-25),Vector2(x+6,-12),wood,1)
		draw_line(Vector2(x,-19),Vector2(x+12,-19),wood,1)
	if model == BAKERY:
		draw_rect(Rect2(15,-60,10,26),Color("#8e4a3b"))
		draw_rect(Rect2(13,-61,14,4),wood)
	draw_colored_polygon([Vector2(-39,-34),Vector2(-11,-55),Vector2(11,-55),Vector2(39,-34)],roof)
	draw_rect(Rect2(-39,-36,78,4),roof.darkened(0.35))
	for i in 3:
		draw_line(Vector2(-31+i*7,-39-i*5),Vector2(31-i*7,-39-i*5),roof.lightened(0.12),1)
	if model == MILL:
		var hub := Vector2(0,-39)
		for i in 4:
			var axis := Vector2.RIGHT.rotated(i*PI/2 + mill_phase)
			draw_line(hub,hub+axis*34,wood,3)
			draw_line(hub+axis*12,hub+axis*33,Color("#fff0c7"),6)
		draw_circle(hub,4,wood)
	elif model == BAKERY:
		draw_rect(Rect2(-13,-31,26,6),wood)
		draw_rect(Rect2(-9,-32,18,5),Color("#ffce60"))
		for x in [-5,0,5]:
			draw_line(Vector2(x,-32),Vector2(x-2,-30),wood,1)
	elif model == FARM:
		draw_line(Vector2(-8,-22),Vector2(7,-2),trim,2)
		draw_line(Vector2(7,-22),Vector2(-8,-2),trim,2)
	elif stage >= 2:
		draw_line(Vector2(0,-54),Vector2(0,-73),wood,2)
		draw_colored_polygon([Vector2(1,-73),Vector2(18,-69),Vector2(1,-64)],Color("#ffd464") if stage == 3 else Color("#5ce5be"))

func draw_residents():
	var palette := [Color("#679545"),Color("#568ca7"),Color("#dc773c"),Color("#594875"),Color("#e54832")]
	var dark := Color("#39272c")
	var skin := Color("#ffca93")
	var time: float = nature.clock
	for i in staff.size():
		var person = staff[i]
		City.identify(self,person,i)
		var x := -24+i%4*16
		if model == BLOCK:
			x = -33+i*6
		if sleeping(person):
			residents.draw_string(ThemeDB.fallback_font,Vector2(x,-54),"z",HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color.WHITE)
			continue
		var point := Vector2(x,0 if model == HOME else -6*(i%2))
		var jobs: Array = workplaces[person.job]
		if not jobs.is_empty() and person.food > 0 and person.health >= 20:
			var site = jobs[i%jobs.size()]
			if is_instance_valid(site) and not site.is_queued_for_deletion():
				point = site.position-position + Vector2(x+roundf(5*sin(time*1.2+i)),0)
		var cloth: Color = palette[person.job] if person.job < palette.size() else Color.from_hsv(person.job*0.137,0.64,0.88)
		cloth = cloth.lightened((person.look%7)*0.042)
		skin = [Color("#ffca93"),Color("#bd8157"),Color("#895034"),Color("#f5b191")][person.look%4]
		var swing := roundf(sin(time*3+i)*2)
		residents.draw_set_transform(point,0,Vector2.ONE*0.77)
		for side in [-1,1]:
			residents.draw_rect(Rect2(side*3-2,-6,5,6),dark)
		residents.draw_rect(Rect2(-5,-15,11,11),cloth)
		residents.draw_rect(Rect2(-5,-9,11,2),dark)
		residents.draw_rect(Rect2(-6,-24,13,10),dark)
		residents.draw_rect(Rect2(-3,-22,10,8),skin)
		residents.draw_rect(Rect2(-6,-23,4+person.look%5,4+person.look%3),Color.from_hsv(0.07,0.65,0.22+person.look%6*0.11))
		residents.draw_rect(Rect2(4,-20,2,2),dark)
		residents.draw_rect(Rect2(-7,-25,16,3),cloth.lightened(0.15))
		residents.draw_rect(Rect2(-4,-28,10,4),Color.WHITE if person.job == BAKER else cloth)
		residents.draw_rect(Rect2(swing-2,-14,5,6),cloth.lightened(0.18))
		residents.draw_rect(Rect2(swing-2,-9,5,3),skin)
		if person.food <= 0:
			residents.draw_string(ThemeDB.fallback_font,Vector2(0,-30),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.ORANGE)
	residents.draw_set_transform(Vector2.ZERO)

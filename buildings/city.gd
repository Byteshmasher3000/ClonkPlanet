extends RefCounted

const INFO := [
	"Verwaltung und Zuzug", "Schulunterricht erhöht den Erfahrungsgewinn um 50 %.",
	"Ärzte behandeln Kranke schneller. Die Station hilft auch ohne Arzt.",
	"Gemeinsame Mahlzeiten sättigen länger.", "Zwölf Betten",
	"Feuerwehrleute löschen mit doppelter Leistung.", "Die Wache verstärkt die Verteidigung.",
	"Beschleunigt Forschung und Berufsausbildung.", "Trinkwasser verbessert die Gesundheit.",
	"Abwasserentsorgung schützt die Gesundheit.", "Händler versorgen Häuser und verkaufen Überschüsse.",
	"Erholung erhöht die Zufriedenheit und schont die Energie."
]
const REQUIRE := ["3 Bewohner und Brot","8 Bewohner und 3 Berufe","15 Bewohner und Strom","25 Bewohner und Industrie","40 Bewohner, Wasser und Abwasser","60 Bewohner, Universität und Technik 6","Höchste Stufe erreicht"]
const LAST := ["Fink","Berg","Kern","Linde","Weber","Stern","Funke","Wolf","Klee","Stein","Brandt","Hahn"]
const G = preload("res://data/goods.gd").ItemType

static func valid(p) -> bool:
	var skills = p.get("skills",{})
	if not skills is Dictionary or skills.size()>18:
		return false
	for job in skills:
		if not job is int or job not in range(18) or not skills[job] is float or not (skills[job]>=0 and skills[job]<=1000000):
			return false
	for key in ["health","xp","unhappy"]:
		if p.has(key) and (not p[key] is float or not is_finite(p[key]) or p[key]<0 or p[key] > (100 if key == "health" else 1000000)):
			return false
	return p.get("full_name","") is String and p.get("full_name","").length() <= 48 and p.get("look",0) is int and p.get("look",0) >= 0 and p.get("talent",0) is int and p.get("talent",0) in range(18) and p.get("recovering",false) is bool

static func identify(h,p,i: int):
	if not p.has("full_name"):
		var code := hash(Vector3i(roundi(h.position.x),roundi(h.position.y),i))
		var used := {}
		for home in h.get_tree().get_nodes_in_group("homes"):
			for other in home.staff:
				used[other.get("full_name","")] = true
		for j in 96:
			var id := (code+j)%96
			p.full_name = h.PEOPLE[id%8]+" "+LAST[id/8]
			if not used.has(p.full_name):
				break
		p.look = code
		p.talent = code%h.JOBS.size()
	p.merge({skills={},health=100.0,xp=0.0,unhappy=0.0,recovering=false,look=0,talent=0})

static func join(h):
	var p := {job=h.staff.size()%4,food=100.0,rest=100.0,mood=80.0}
	identify(h,p,h.staff.size())
	h.staff.append(p)

static func census(h) -> Dictionary:
	var s := {people=0,beds=0,bread=0,mood=0.0,jobs={},services={},stage=0,homes=[]}
	for b in h.get_tree().get_nodes_in_group("settlements"):
		if b.is_queued_for_deletion():
			continue
		s.services[b.model] = b
		if b.capacity == 0:
			continue
		s.homes.append(b)
		s.beds += b.capacity
		s.bread += b.bread
		for p in b.staff:
			s.people += 1
			s.jobs[p.job] = s.jobs.get(p.job,0)+1
			s.mood += p.mood
	s.mood /= maxi(s.people,1)
	var power = h.world.get_node("PowerManager")
	var conditions := [s.bread>0,s.jobs.size()>=3,power.total_production>0 or power.total_delivered>0,
		h.get_tree().get_nodes_in_group("factories").any(func(f): return f.model <= f.DRILL),
		s.services.has(h.WATER) and s.services.has(h.SEWAGE),s.services.has(h.UNIVERSITY) and h.world.research.level>=6]
	for i in 6:
		if s.people < [3,8,15,25,40,60][i] or not conditions[i]:
			break
		s.stage += 1
	s.hint = (h.STAGES[s.stage+1]+" · " if s.stage<6 else "")+REQUIRE[s.stage]
	return s

static func assign(h,sites):
	for k in h.JOBS.size():
		if k != h.FIREFIGHTER:
			h.workplaces[k] = []
	for k in 3:
		h.workplaces[k] = sites[k+h.FIELD]
	for f in h.get_tree().get_nodes_in_group("factories"):
		if f.is_queued_for_deletion() or h.nearest(f) != h:
			continue
		h.workplaces[h.ENGINEER].append(f)
		var role: int = {f.SMITHY:h.SMITH,f.STABLE:h.KEEPER,f.COOP:h.KEEPER,f.FISHERY:h.FISHER,f.KITCHEN:h.COOK,f.LAB:h.SCIENTIST}.get(f.model,-1)
		if role >= 0:
			h.workplaces[role].append(f)
	for d in h.get_tree().get_nodes_in_group("warehouses"):
		if not d.is_queued_for_deletion() and h.nearest(d) == h:
			for role in [h.LOGGER,h.MINER,h.PORTER,h.FORESTER]:
				h.workplaces[role].append(d)
	for role in [h.BUILDER,h.DOCTOR,h.TRADER,h.SOLDIER]:
		var site = {h.BUILDER:h.HALL,h.DOCTOR:h.HOSPITAL,h.TRADER:h.MARKET,h.SOLDIER:h.POLICE}[role]
		h.workplaces[role].append(h.services.get(site,h))

static func tick(h,sites,seconds: float):
	var s := census(h)
	h.services = s.services
	h.stage = s.stage
	h.milestone = s.hint
	assign(h,sites)
	h.workforce.fill(0.0)
	var leaving := []
	var clean := int(h.services.has(h.WATER))+int(h.services.has(h.SEWAGE))
	for i in h.staff.size():
		var p = h.staff[i]
		identify(h,p,i)
		p.recovering = p.rest<10 or (p.recovering and p.rest<45)
		var asleep: bool = h.sleeping(p)
		p.food = maxf(0,p.food-seconds*(0.11 if asleep else 0.32))
		if p.food<=45 and h.bread>0:
			h.bread -= 1
			p.food = minf(100,p.food+(70 if h.services.has(h.INN) else 55))
		p.rest = clampf(p.rest+seconds*(0.7 if asleep else (-0.19 if h.services.has(h.PARK) else -0.24)),0,100)
		var healing := 0.025*clean+(0.15 if h.services.has(h.HOSPITAL) else 0.0)
		p.health = clampf(p.health+seconds*(-0.55 if p.food<=0 else healing+0.03),0,100)
		var comfort := clampf(p.food*0.4+p.rest*0.25+p.health*0.25+clean*3+(10 if h.services.has(h.PARK) else 0),0,100)
		if p.food<=0:
			comfort = minf(comfort,10.0)
		p.mood = move_toward(p.mood,comfort,seconds*0.35)
		p.unhappy = maxf(0,p.unhappy+seconds*(1 if p.mood<25 else -2))
		if p.unhappy>=120:
			leaving.append(i)
			continue
		if asleep or p.food<=0 or p.health<20:
			continue
		var trained: bool = p.talent == p.job
		var speed: float = (0.5+p.mood/200.0)*(1.2 if trained else 1.0)+minf(0.5,p.skills.get(p.job,0.0)/2400.0)
		h.workforce[p.job] += speed
		if not h.workplaces[p.job].is_empty() or p.job == h.FIREFIGHTER:
			var gained := seconds*(1.0+0.5*int(h.services.has(h.SCHOOL))+0.5*int(h.services.has(h.UNIVERSITY)))
			p.xp = minf(1000000,p.xp+gained)
			p.skills[p.job] = minf(1000000,p.skills.get(p.job,0.0)+gained)
	leaving.reverse()
	for i in leaving:
		h.staff.remove_at(i)
	if h.services.has(h.HALL) and h.staff.size()<h.capacity and h.bread>=maxi(2,h.staff.size()) and (s.people==0 or s.mood>=65):
		h.arrival += seconds
		if h.arrival>=89.9999:
			join(h)
			h.arrival = 0.0
	else:
		h.arrival = 0.0
	h.shift += 1
	work(h,s,seconds)

static func work(h,s,seconds):
	var w: Array = h.workforce
	for home in s.homes:
		if h.position.distance_to(home.position)>h.RANGE:
			continue
		if w[h.DOCTOR]>0 and home.staff.size()>0:
			var patient = home.staff[0]
			for p in home.staff:
				if p.get("health",100)<patient.get("health",100):
					patient = p
			patient.health = minf(100,patient.get("health",100)+seconds*w[h.DOCTOR]*(3 if h.services.has(h.HOSPITAL) else 1))
		if w[h.PORTER]>0 and home.bread+2<h.bread and h.shift%5==0:
			h.bread -= 1
			home.bread += 1
	if w[h.SOLDIER]>0:
		for enemy in h.world.combat.foes:
			if enemy.hp>0 and h.position.distance_to(enemy.pos)<220:
				h.world.combat.hit(enemy,ceili(w[h.SOLDIER]*(12 if h.services.has(h.POLICE) else 7)))
				break
	if w[h.BUILDER]>0:
		var states: Dictionary = h.world.get_node("BuildingManager").building_states
		for b in states:
			if is_instance_valid(b) and h.position.distance_to(b.position)<h.RANGE and states[b].health<states[b].max_health:
				states[b].health = minf(states[b].max_health,states[b].health+w[h.BUILDER]*seconds*2)
				break
	if h.shift%15 == 0 and w[h.TRADER]>0:
		if h.bread<2:
			h.buy_food()
		elif h.bread>=8 and h.services.has(h.MARKET):
			h.bread -= 2
			h.world.market.coins += 4
		else:
			h.trade()
	for role in [h.SMITH,h.KEEPER,h.FISHER,h.COOK,h.SCIENTIST]:
		for f in h.workplaces[role]:
			f.staff_time = 1.5
			if role == h.SCIENTIST:
				f.research_bonus = minf(1.0,0.35*w[role])+0.25*int(h.services.has(h.UNIVERSITY))
			else:
				f.staff_job = 0 if w[role]>0 else -1
				if role == h.COOK and w[role]>0:
					for depot in h.workplaces[h.PORTER]:
						if depot.get_stock(G.MEHL)>0 and depot.position.distance_to(f.position)<200:
							f.staff_job = 1
							break
	var tasks := []
	if w[h.LOGGER]>0: tasks.append(1)
	if w[h.MINER]>0: tasks.append(2)
	for d in h.workplaces[h.LOGGER]:
		d.worker.shift_until = 1.5
		d.worker.shift_task = 0 if tasks.is_empty() else tasks[(h.shift/45)%tasks.size()]
		if w[h.FORESTER]>0 and h.shift%30==0:
			plant(h,d)
		if w[h.PORTER]>0 and h.shift%6==0:
			if h.bread<h.LIMIT and d.change_stock(G.BROT,-1):
				h.bread += 1
			for other in h.workplaces[h.PORTER]:
				if other != d and d.get_stock(G.HOLZ)>other.get_stock(G.HOLZ)+2 and other.change_stock(G.HOLZ,1):
					d.change_stock(G.HOLZ,-1)
					break

static func plant(h,d):
	var t = h.world.get_node("Terrain")
	for dx in range(-250,251,32):
		var x := int(d.position.x)+dx
		if x<12 or x>=t.WIDTH-12:
			continue
		var y: int = t.surface_height(x)
		if t.get_terrain_material(x,y) not in [t.MaterialType.ERDE,t.MaterialType.GRAS] or t.is_solid(x,y-1):
			continue
		var point := Vector2(x,y)
		if h.get_tree().get_nodes_in_group("trees").any(func(b): return b.position.distance_to(point)<48):
			continue
		if h.get_tree().get_nodes_in_group("buildings").any(func(b): return b.position.distance_to(point)<60):
			continue
		var tree = h.world.spawn_tree(x,y)
		if tree:
			tree.growth = 0.15
		break

static func draw_site(b):
	var i: int = b.model-b.HALL
	var roof := Color(["#296778","#b75b3d","#e9ddd2","#a44435","#606b87","#bd3431","#305c93","#53549b","#409cb9","#548779","#d08439","#589549"][i])
	var tall: bool = b.model in [b.BLOCK,b.HALL,b.UNIVERSITY]
	var y := -53 if tall else -34
	var ink := Color("#392f39")
	var stone := Color("#e6bc89")
	b.draw_rect(Rect2(-36,y,72,-y),ink)
	b.draw_rect(Rect2(-34,y+2,68,-y-5),stone)
	for row in (3 if tall else 2):
		for x in [-28,-18,12,22]:
			b.draw_rect(Rect2(x,-14-row*15,8,11),ink)
			b.draw_rect(Rect2(x+1,-13-row*15,6,8),Color("#ffe493") if b.nature.hour>18 else Color("#6097a3"))
			b.draw_line(Vector2(x,-9-row*15),Vector2(x+8,-9-row*15),stone)
	b.draw_rect(Rect2(-7,-18,14,18),ink)
	b.draw_rect(Rect2(-5,-16,10,16),Color("#90582f"))
	b.draw_circle(Vector2(3,-8),1,Color.GOLD)
	b.draw_colored_polygon([Vector2(-39,y+2),Vector2(-29,y-11),Vector2(29,y-11),Vector2(39,y+2)],roof)
	b.draw_line(Vector2(-38,y+2),Vector2(38,y+2),ink,2)
	if b.model in [b.HALL,b.UNIVERSITY]:
		for x in [-32,-10,10,32]:
			b.draw_line(Vector2(x,-3),Vector2(x,y),Color("#fff3c9"),3)
		b.draw_colored_polygon([Vector2(-22,y),Vector2(0,y-18),Vector2(22,y)],stone)
		b.draw_line(Vector2(0,y-16),Vector2(0,y-33),ink,2)
		b.draw_rect(Rect2(1,y-33,14,8),roof)
	if b.model in [b.WATER,b.SEWAGE]:
		b.draw_rect(Rect2(-29,y-24,18,18),roof.darkened(0.25))
		b.draw_line(Vector2(-30,y-23),Vector2(-10,y-23),ink,3)
	if b.model in [b.MARKET,b.INN]:
		for j in 9:
			b.draw_rect(Rect2(-36+j*8,-23,8,7),roof if j%2 else Color("#fff1c8"))
	if b.model == b.PARK:
		for x in [-31,31]:
			b.draw_line(Vector2(x,0),Vector2(x,-23),ink,4)
			b.draw_circle(Vector2(x,-24),11,Color("#4b8c4a"))
			b.draw_circle(Vector2(x-3,-29),7,Color("#87b749"))
	b.draw_circle(Vector2(0,y+1),10,ink)
	b.draw_string(ThemeDB.fallback_font,Vector2(-10,y+6),["R","S","+","G","W","F","P","U","≈","A","M","★"][i],HORIZONTAL_ALIGNMENT_CENTER,20,14,Color("#ffdb84"))

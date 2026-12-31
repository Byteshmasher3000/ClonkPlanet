extends Node2D

const LIMIT := 32
const REACH := 100.0
const RADIUS := 62.0
var charges := []
var flashes := []
var jets := []
var timer := 0.0
var animating := false
@onready var world = get_parent()
@onready var terrain = $"../Terrain"
@onready var manager = $"../BuildingManager"
@onready var player = $"../Player"
@onready var nature = $"../Nature"
@onready var water = $"../Water"

func _ready():
	z_index = 6

func valid(data) -> bool:
	if not data is Array or data.size() > LIMIT:
		return false
	for c in data:
		if not c is Dictionary or not c.get("pos") is Vector2 or not c.get("time") is float:
			return false
		if not c.pos.is_finite() or not terrain.is_inside(int(c.pos.x),int(c.pos.y)):
			return false
		if c.time != -1.0 and not (c.time >= 0 and c.time <= 5):
			return false
	return true

func restore(data: Array):
	charges = data.duplicate(true)
	flashes.clear()
	jets.clear()
	timer = 0
	queue_redraw()

func target(point: Vector2):
	var best = null
	var distance := 42.0
	for b in manager.building_states:
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		var d := point.distance_to(b.position-Vector2(0,16))
		if d < distance:
			best = b
			distance = d
	return best

func check_site(kind: int, point: Vector2) -> String:
	if not terrain.is_inside(int(point.x),int(point.y)) or player.position.distance_to(point) > REACH:
		return "Außer Reichweite"
	if kind == 2:
		var b = target(point)
		if not b:
			return "Gebäude auswählen"
		if manager.building_states[b].get("sprinkler",false):
			return "Sprinkler vorhanden"
	elif charges.size() >= LIMIT:
		return "Zu viele Ladungen"
	elif charges.any(func(c): return point.distance_to(c.pos) < 6):
		return "Hier liegt schon eine Ladung"
	return ""

func install(kind: int, point: Vector2, supply, cost: Dictionary) -> bool:
	if not check_site(kind,point).is_empty() or not supply.consume(cost):
		return false
	if kind == 2:
		manager.building_states[target(point)].sprinkler = true
	else:
		charges.append({pos=point,time=5.0 if kind == 0 else -1.0})
		manager.show_status("Dynamit · 5 Sekunden" if kind == 0 else "Punkt · alle Fernladungen zünden")
	queue_redraw()
	return true

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_PERIOD:
		if player.is_dead or player.inventory_open or is_instance_valid(player.inside) or $"../Coop".joining:
			return
		for c in charges:
			if c.time < 0:
				c.time = 0.25

func _physics_process(delta):
	if $"../Coop".joining:
		return
	timer -= delta
	if timer <= 0:
		timer = 0.5
		fire_step()
		queue_redraw()
	if animating:
		queue_redraw()
	if charges.is_empty() and flashes.is_empty():
		return
	for flash in flashes:
		flash.life -= delta
	flashes = flashes.filter(func(f): return f.life > 0)
	for i in range(charges.size()-1,-1,-1):
		var c = charges[i]
		if c.time < 0:
			continue
		c.time -= delta
		if c.time <= 0:
			charges.remove_at(i)
			blast(c.pos)
	queue_redraw()

func blast(point: Vector2):
	flashes.append({pos=point,life=0.36})
	var cell := Vector2i(terrain.to_local(point))
	var ground = terrain.MaterialType
	var removed := {}
	for y in range(cell.y-40,cell.y+41):
		for x in range(cell.x-40,cell.x+41):
			var id: int = terrain.get_terrain_material(x,y)
			if id == ground.LUFT:
				continue
			var radius := minf(40,30.0 / terrain.HARDNESS[id])
			if cell.distance_squared_to(Vector2i(x,y)) <= radius*radius:
				terrain.set_terrain_material(x,y,ground.LUFT)
				if y >= 800:
					terrain.excavated.emit(Vector2i(x,y))
				removed[id] = removed.get(id,0)+1
	if not removed.is_empty():
		player.credit_mining(removed.get(ground.ERDE,0)+removed.get(ground.GRAS,0),removed,player)
	for actor in [player,world.reserve_worker,$"../Coop".guest]:
		if is_instance_valid(actor) and not actor.is_dead:
			var damage := roundi(90 * (1-point.distance_to(actor.position)/RADIUS))
			if damage > 0:
				actor.take_damage(damage)
	for enemy in world.combat.foes:
		var distance := point.distance_to(world.combat.center(enemy))
		if distance < RADIUS:
			world.combat.hit(enemy,ceili(120*(1-distance/RADIUS)))
	for b in manager.building_states:
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		var distance := point.distance_to(b.position)
		if distance < RADIUS:
			var state = manager.building_states[b]
			state.health = maxf(0,state.health-70*(1-distance/RADIUS))
			if distance < 45:
				state.heat = 3.0
	for tree in get_tree().get_nodes_in_group("trees"):
		if point.distance_to(tree.position) < 42 and not tree.is_cut:
			tree.burning = true
	for c in charges:
		if point.distance_to(c.pos) < 36 and (c.time < 0 or c.time > 0.3):
			c.time = 0.3

func fire_step():
	jets.clear()
	animating = false
	var states: Dictionary = manager.building_states
	var burning := []
	var sites := []
	var trees := get_tree().get_nodes_in_group("trees")
	for b in states:
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		sites.append(b)
		var state = states[b]
		var heat: float = state.get("heat",0.0)
		var wet := false
		var base := Vector2i(b.position)
		for x in range(-18,19,3):
			for y in [-1,-6,-12]:
				var p := base+Vector2i(x,y)
				if nature.fluids.get(p) == nature.LAVA:
					heat = maxf(heat,2)
				wet = wet or water.water_pixels.has(p)
		if heat <= 0:
			continue
		if state.get("sprinkler",false) or wet or (nature.weather != 0 and base.y < 770):
			jets.append([b.position-Vector2(0,38),b.position-Vector2(0,12)])
			state.heat = 0.0
			continue
		state.heat = minf(10,heat+0.5)
		state.health = maxf(0,state.health-1.5)
		burning.append(b)
		animating = true
	for home in get_tree().get_nodes_in_group("homes"):
		var crew: Array = home.workplaces[home.FIREFIGHTER]
		crew.clear()
		for person in home.staff:
			if person.job != home.FIREFIGHTER or home.sleeping(person) or person.get("health",100)<20 or person.food <= 0:
				continue
			for b in burning:
				if states[b].heat > 0 and home.position.distance_to(b.position) <= home.RANGE:
					crew.append(b)
					states[b].heat = maxf(0,states[b].heat-(5.0 if home.services.has(home.FIRE) else 2.5))
					jets.append([b.position-Vector2(24,12),b.position-Vector2(0,28)])
					break
	if nature.weather != 0:
		return
	var sources := []
	for b in burning:
		if states[b].heat >= 5:
			sources.append(b.position)
	for tree in trees:
		if tree.burning and not tree.is_cut:
			sources.append(tree.position)
	for origin in sources:
		for b in sites:
			if origin.distance_to(b.position) <= 94 and not states[b].get("sprinkler",false) and states[b].get("heat",0) == 0:
				states[b].heat = 1.0
		for tree in trees:
			if not tree.is_cut and origin.distance_to(tree.position) <= 54:
				tree.burning = true

func _draw():
	for c in charges:
		draw_rect(Rect2(c.pos-Vector2(5,4),Vector2(10,8)),Color("#c13227"))
		draw_line(c.pos-Vector2(0,4),c.pos+Vector2(4,-9),Color.GOLD,2)
		draw_circle(c.pos+Vector2(4,-9),2,Color.CYAN if c.time < 0 else Color.ORANGE_RED)
		draw_string(ThemeDB.fallback_font,c.pos-Vector2(6,12),"•" if c.time < 0 else str(ceili(c.time)),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
	for flash in flashes:
		var t: float = flash.life/0.36
		draw_circle(flash.pos,40*(1-t),Color(1,0.48,0.08,t))
		draw_arc(flash.pos,RADIUS*(1-t),0,TAU,36,Color(1,0.94,0.67,t),2)
	for b in manager.building_states:
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		var state = manager.building_states[b]
		if state.get("sprinkler",false):
			draw_rect(Rect2(b.position-Vector2(5,40),Vector2(10,4)),Color.SKY_BLUE)
		if state.get("heat",0) > 0:
			for x in [-12,0,12]:
				var p: Vector2 = b.position + Vector2(x,-22)
				var phase: float = nature.clock*9+x+b.position.x
				var h := 20+6*sin(phase)
				var lean := 5*cos(phase*0.7)
				for i in 4:
					var f := fposmod(phase*0.08+i*0.25,1.0)
					var smoke := p+Vector2(9*sin(f*4+x),-h-34*f)
					draw_circle(smoke,4+7*f,Color(0.13,0.12,0.15,0.42*(1-f)))
					draw_circle(smoke+Vector2(4,6),1,Color(1,0.73,0.14,1-f))
				draw_circle(p,11,Color(1,0.38,0,0.23))
				for layer in 3:
					var r := 8.0-layer*2
					var tip := p+Vector2(lean,-h*(1.0-layer*0.28))
					var shade: Color = [Color("#ed4317"),Color("#ffaa19"),Color("#fff5a4")][layer]
					draw_circle(p,r,shade)
					draw_colored_polygon(PackedVector2Array([p-Vector2(r,0),p+Vector2(-r*0.8,-r),tip,p+Vector2(r*0.8,-r*0.7),p+Vector2(r,0)]),shade)
	for jet in jets:
		for dx in [-7,0,7]:
			var end: Vector2 = jet[1]+Vector2(dx,0)
			draw_line(jet[0],end,Color.SKY_BLUE,1)
			draw_circle(end,1.6,Color.LIGHT_CYAN)

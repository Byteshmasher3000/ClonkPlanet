extends Node2D

enum { RAIDER, CRAWLER, BAT, GUARDIAN, CAPTAIN }
const NAMES := ["Räuberbande","Höhlenkriecher","Nachtflügel","Basaltwächter","Räuberhauptmann"]
const MAX_HP := [48,65,28,320,190]
const SPEED := [31,23,48,17,39]
const DAMAGE := [13,17,9,28,21]
const PRIZE := [4,6,3,55,34]
const GEAR := ["Schwert","Bogen","Schild","Rüstung","Tauchausrüstung"]
const COST := [{10:1,2:1},{2:3},{3:2,0:1},{10:3,3:1},{10:2,12:1}]
const MAX_FOES := 14
var peaceful := true
var gear := [false,false,false,false,false]
var foes := []
var shots := []
var delay := 25.0
var wave := 0
var cave_visits := 0
var timer := 0.0
var time := 0.0
var attack_time := [0.0,0.0]
var guarding := [false,false]
var aim := [Vector2.RIGHT,Vector2.RIGHT]
var weapon := [0,0]
@onready var world = get_parent()
@onready var terrain = $"../Terrain"
@onready var player = $"../Player"
@onready var nature = $"../Nature"
@onready var manager = $"../BuildingManager"

var damage_slots: Array[Vector4] = []
var damage_cursor := 0

func _ready():
	damage_slots.resize(32)
	z_index = 4
	var ink := CanvasItemMaterial.new()
	ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = ink

func set_peaceful(value: bool):
	peaceful = value
	if value:
		foes.clear()
		shots.clear()
		damage_slots.fill(Vector4.ZERO)
		guarding.fill(false)
		attack_time.fill(0.0)
		delay = 25.0
	queue_redraw()

func craft(index: int):
	if gear[index]:
		return
	var supply = preload("res://gameplay/materials.gd").new(player,player.global_position)
	if supply.consume(COST[index]):
		gear[index] = true

func announce(text: String):
	var hud = $"../HUD"
	hud.notification.text = text
	hud.notification_time = 3.5

func spawn(kind: int, pos: Vector2):
	if peaceful or foes.size() >= MAX_FOES or not terrain.is_inside(int(pos.x),int(pos.y)):
		return
	foes.append({kind=kind,pos=pos,hp=MAX_HP[kind],cool=0.8,flash=0.0,face=1,charge=0.0})

func free_at(p: Vector2, height: int) -> bool:
	var x := floori(p.x)
	var y := floori(p.y)
	if x < 5 or x >= terrain.WIDTH-5 or y < height or y >= terrain.HEIGHT:
		return false
	for h in range(1,height+1):
		if terrain.is_solid(x,y-h):
			return false
	return true

func send_wave():
	var underground: bool = player.position.y > 770 and world.rules.mode != world.rules.DEFENSE
	var night: bool = nature.hour < 6 or nature.hour >= 20
	var kind := RAIDER
	if underground:
		kind = GUARDIAN if cave_visits%5 == 4 else CRAWLER
	elif (wave-cave_visits)%6 == 5:
		kind = CAPTAIN
	elif night and wave%2 == 0:
		kind = BAT
	var count := foes.size()
	var side := 1 if player.position.x < 300 else (-1 if player.position.x > terrain.WIDTH-300 or wave%2 else 1)
	var size := 1 if kind == GUARDIAN else 3
	if world.rules.mode == world.rules.DEFENSE:
		size = 3 + wave
	for i in size:
		for attempt in 16:
			var x := roundi(player.position.x)+side*(190+i*25-attempt*7)
			if x < 10 or x >= terrain.WIDTH-10:
				continue
			var y: int = nature.surface[x]
			if underground:
				y = roundi(player.position.y)-24
				while y < player.position.y+36 and (terrain.is_solid(x,y-1) or not terrain.is_solid(x,y)):
					y += 1
				if y >= player.position.y+36:
					continue
			elif kind == BAT:
				y -= 42
			if not free_at(Vector2(x,y),38 if kind >= GUARDIAN else 22) or nature.water.has_water(x,y-10):
				continue
			spawn(RAIDER if kind == CAPTAIN and foes.size() > count else kind,Vector2(x,y))
			break
	if foes.size() > count:
		wave += 1
		if underground:
			cave_visits += 1
		announce("%s in der Nähe!" % NAMES[kind])
		delay = 85.0 if kind >= GUARDIAN else 54.0
		if world.rules.mode == world.rules.DEFENSE:
			delay = 20.0
	else:
		delay = 8.0

func line_clear(a: Vector2,b: Vector2) -> bool:
	var steps := ceili(a.distance_to(b))
	for i in range(1,steps):
		var p := a.lerp(b,float(i)/steps)
		if terrain.is_solid(floori(p.x),floori(p.y)):
			return false
	return true

func center(enemy) -> Vector2:
	return enemy.pos - Vector2(0,[12,8,6,16,16][enemy.kind])

func hit(enemy,amount: int):
	if enemy.hp <= 0:
		return
	damage_slots[damage_cursor] = Vector4(enemy.pos.x,enemy.pos.y-24,minf(amount,enemy.hp),time+0.65)
	damage_cursor = (damage_cursor+1)%damage_slots.size()
	enemy.hp -= amount
	enemy.flash = 0.14
	if enemy.hp <= 0:
		world.market.coins += PRIZE[enemy.kind]
		if enemy.kind >= GUARDIAN:
			announce("%s besiegt · +%d Münzen" % [NAMES[enemy.kind],PRIZE[enemy.kind]])

func shoot(origin: Vector2,axis: Vector2,damage: int):
	shots.append({pos=origin,velocity=axis.normalized()*340.0,life=0.9,damage=damage})

func move_shots(dt: float):
	for i in range(shots.size()-1,-1,-1):
		var shot = shots[i]
		var start: Vector2 = shot.pos
		shot.velocity.y += 95*dt
		shot.pos += shot.velocity*dt
		shot.life -= dt
		var length := ceili(start.distance_to(shot.pos))
		for j in range(1,length+1):
			var p := start.lerp(shot.pos,float(j)/length)
			if terrain.is_solid(floori(p.x),floori(p.y)):
				shot.life = 0
				break
			for enemy in foes:
				if enemy.hp > 0 and p.distance_squared_to(center(enemy)) <= (225 if enemy.kind >= GUARDIAN else 81):
					hit(enemy,shot.damage)
					shot.life = 0
					break
			if shot.life <= 0:
				break
		if shot.life <= 0:
			shots.remove_at(i)

func controls(actor,index: int,dt: float):
	attack_time[index] = maxf(0,attack_time[index]-dt)
	guarding[index] = false
	if actor.is_dead or is_instance_valid(actor.inside) or actor.inventory_open:
		return
	if index == 0 and world.get_node("BuildManager").build_mode:
		return
	var melee: bool = Bindings.held(KEY_7) if index == 0 else actor.command & 128 != 0
	var ranged: bool = Bindings.held(KEY_8) if index == 0 else actor.command & 256 != 0
	var block: bool = Bindings.held(KEY_9) if index == 0 else actor.command & 512 != 0
	var origin: Vector2 = actor.position+Vector2.UP*12
	var axis: Vector2 = (get_global_mouse_position()-origin if index == 0 else actor.pointer+Vector2.DOWN*12).normalized()
	if axis.is_zero_approx():
		axis = Vector2(actor.facing,0)
	guarding[index] = gear[2] and block
	if guarding[index]:
		aim[index] = axis
		return
	if attack_time[index] > 0:
		return
	if melee or (ranged and gear[1]):
		attack(actor,index,axis,not melee)

func attack(actor,index: int,axis: Vector2,bow: bool):
	var origin: Vector2 = actor.position+Vector2.UP*12
	aim[index] = axis
	actor.facing = 1 if axis.x >= 0 else -1
	weapon[index] = 1 if bow else 0
	attack_time[index] = 0.68 if bow else 0.42
	if bow:
		shoot(origin,axis,27)
		return
	for enemy in foes:
		var offset := center(enemy)-origin
		if offset.length() <= (40 if gear[0] else 22) and offset.dot(axis) >= 0 and line_clear(origin,center(enemy)):
			hit(enemy,31 if gear[0] else 10)

func defend(dt: float,structures: Array):
	for building in structures:
		if building.is_queued_for_deletion() or building.model == building.WALL:
			continue
		var trap: bool = building.model == building.TRAP
		building.cooldown = maxf(0,building.cooldown-dt)
		if building.cooldown > 0:
			continue
		var best = null
		var distance := 16.0 if trap else 215.0
		var origin: Vector2 = building.position-Vector2(0,5 if trap else 46)
		for enemy in foes:
			var d := origin.distance_to(center(enemy))
			if enemy.hp > 0 and d <= distance and line_clear(origin,center(enemy)):
				best = enemy
				distance = d
		if best:
			if trap:
				hit(best,38)
				building.cooldown = 2.0
			else:
				var target := center(best) + Vector2.UP*47.5*pow(distance/340.0,2)
				shoot(origin,target-origin,32)
				building.cooldown = 1.15
		elif not trap:
			building.cooldown = 0.15
		building.queue_redraw()

func hurt(actor,index: int,enemy):
	var amount: int = DAMAGE[enemy.kind]
	if gear[3]:
		amount = ceili(amount*0.65)
	if guarding[index] and aim[index].dot(center(enemy)-(actor.position+Vector2.UP*12)) >= 0:
		amount = ceili(amount*0.2)
	actor.take_damage(amount)

func advance(enemy,dt: float,actors: Array,structures: Array):
	enemy.cool = maxf(0,enemy.cool-dt)
	enemy.flash = maxf(0,enemy.flash-dt)
	var p: Vector2 = enemy.pos
	var flying: bool = enemy.kind == BAT
	if flying and nature.hour >= 6 and nature.hour < 20:
		enemy.hp = 0
		return
	var target = null
	var distance := 850.0
	var index := 0
	for i in actors.size():
		var actor = actors[i]
		if actor.is_dead or is_instance_valid(actor.inside):
			continue
		var d := p.distance_to(actor.position)
		if d < distance:
			distance = d
			target = actor
			index = i
	if enemy.kind == GUARDIAN and enemy.charge > 0:
		enemy.charge = maxf(0,enemy.charge-dt)
		if enemy.charge <= 0:
			for i in actors.size():
				var actor = actors[i]
				if not actor.is_dead and not is_instance_valid(actor.inside) and p.distance_to(actor.position) <= 68 and line_clear(center(enemy),actor.position+Vector2.UP*12):
					hurt(actor,i,enemy)
			enemy.cool = 2.4
		return
	if not target:
		return
	var dest: Vector2 = target.position
	var side := 1 if dest.x >= p.x else -1
	enemy.face = side
	if not flying:
		for building in structures:
			if building.is_queued_for_deletion() or building.model == building.TRAP:
				continue
			var gap: Vector2 = building.position-p
			if absf(gap.y) <= 23 and gap.x*side >= 0 and absf(gap.x) <= building.WIDTHS[building.model]+6:
				if enemy.cool <= 0 and manager.building_states.has(building):
					manager.building_states[building].health -= DAMAGE[enemy.kind]
					enemy.cool = 1.3
				return
	var chest: Vector2 = dest+Vector2.UP*12
	if enemy.kind == GUARDIAN and distance < 50 and enemy.cool <= 0 and line_clear(center(enemy),chest):
		enemy.charge = 1.15
		return
	if center(enemy).distance_to(chest) < (24 if enemy.kind == GUARDIAN else 16) and line_clear(center(enemy),chest):
		if enemy.cool <= 0:
			hurt(target,index,enemy)
			enemy.cool = 1.1
		return
	var stride: float = SPEED[enemy.kind]*dt
	if enemy.kind == CAPTAIN and enemy.hp < MAX_HP[CAPTAIN]/2:
		stride *= 1.5
	if flying:
		var next := p.move_toward(chest+Vector2(0,5+sin(time*5)*4),stride)
		if free_at(next,10):
			enemy.pos = next
		return
	var height := 34 if enemy.kind >= GUARDIAN else (21 if enemy.kind == RAIDER else 12)
	for i in range(ceili(dt*95)):
		if terrain.is_solid(floori(p.x),floori(p.y)):
			break
		p.y += 1
	var next := p + Vector2(side*stride,0)
	for h in 7:
		if free_at(next-Vector2(0,h),height):
			p = next-Vector2(0,h)
			break
	enemy.pos = p

func _physics_process(delta):
	if peaceful or world.get_node("Coop").joining:
		return
	time += delta
	timer += delta
	if timer < 0.033:
		return
	var dt := minf(timer,0.07)
	timer = 0
	var actors := [player]
	var partner = world.get_node_or_null("Partner")
	if partner:
		actors.append(partner)
	for i in actors.size():
		controls(actors[i],i,dt)
	var siege: bool = world.rules.mode == world.rules.DEFENSE
	var waiting: bool = siege and (not foes.is_empty() or wave >= world.rules.WAVES)
	if not waiting:
		delay -= dt
	if not waiting and delay <= 0 and not player.is_dead and (siege or not is_instance_valid(player.inside)):
		send_wave()
	var structures := get_tree().get_nodes_in_group("defenses")
	defend(dt,structures)
	move_shots(dt)
	for enemy in foes:
		if enemy.hp > 0:
			advance(enemy,dt,actors,structures)
	foes = foes.filter(func(e): return e.hp > 0 and e.pos.y < terrain.HEIGHT and (siege or actors.any(func(a): return a.position.distance_to(e.pos)<850)))
	queue_redraw()

func snapshot() -> Dictionary:
	return {peaceful=peaceful,gear=gear.duplicate(),foes=foes.duplicate(true),delay=delay,wave=wave,caves=cave_visits}

func valid(data) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if not data.get("peaceful") is bool or not data.get("gear") is Array or data.gear.size() not in [4,5] or not data.gear.all(func(b): return b is bool):
		return false
	if not data.get("foes") is Array or data.foes.size() > MAX_FOES or (data.peaceful and not data.foes.is_empty()):
		return false
	if not data.get("delay") is float or not is_finite(data.delay):
		return false
	for key in ["wave","caves"]:
		if not data.get(key) is int or data[key] < 0:
			return false
	for e in data.foes:
		if not e is Dictionary or not e.get("kind") is int or e.kind not in range(NAMES.size()):
			return false
		if not e.get("pos") is Vector2 or not e.pos.is_finite() or not terrain.is_inside(int(e.pos.x),int(e.pos.y)):
			return false
		if not e.get("hp") is int or e.hp <= 0 or e.hp > MAX_HP[e.kind] or e.get("face") not in [-1,1]:
			return false
		for key in ["flash","cool","charge"]:
			if not e.get(key) is float or not is_finite(e[key]):
				return false
	return true

func restore(data: Dictionary):
	damage_slots.fill(Vector4.ZERO)
	set_peaceful(true)
	peaceful = data.get("peaceful",true)
	gear = data.get("gear",[false,false,false,false]).duplicate()
	if gear.size() == 4:
		gear.append(false)
	foes = data.get("foes",[]).duplicate(true)
	delay = data.get("delay",25.0)
	wave = data.get("wave",0)
	cave_visits = data.get("caves",0)

func _draw():
	if peaceful:
		return
	for enemy in foes:
		draw_enemy(enemy)
	for slot in damage_slots:
		if slot.w > time:
			var left: float = slot.w-time
			var point := Vector2(slot.x-20,slot.y-24*(0.65-left))
			draw_string(ThemeDB.fallback_font,point,"-%d" % int(slot.z),HORIZONTAL_ALIGNMENT_CENTER,40,11,Color(1,0.78,0.38,minf(1,left*4)))
	for shot in shots:
		var tip: Vector2 = shot.pos
		var axis: Vector2 = shot.velocity.normalized()
		draw_line(tip-axis*12,tip,Color("#efca87"),1.5)
		draw_line(tip-axis*4,tip,Color.WHITE,2.4)
	var actors := [player,world.get_node_or_null("Partner")]
	for i in actors.size():
		var actor = actors[i]
		if not actor or actor.is_dead or not actor.visible:
			continue
		if actor.invulnerable_timer > 0 and int(actor.invulnerable_timer * 12.0) % 2 == 0:
			continue
		var origin: Vector2 = actor.position-Vector2(0,12)
		var steel := Color("#bacde2")
		if gear[3]:
			draw_rect(Rect2(origin+Vector2(-6,0),Vector2(12,6)),Color("#466284"))
			draw_line(origin+Vector2(-5,1),origin+Vector2(5,1),steel,2)
		if guarding[i]:
			draw_set_transform(origin,aim[i].angle())
			draw_rect(Rect2(7,-10,5,20),steel)
			draw_rect(Rect2(9,-7,4,14),Color("#3479bd"))
			draw_circle(Vector2(12,0),2,Color.GOLD)
		elif attack_time[i] > 0.1:
			draw_set_transform(origin,aim[i].angle())
			if weapon[i] == 1:
				draw_arc(Vector2(3,0),11,-1.45,1.45,13,Color("#df9850"),2)
				draw_line(Vector2(4,-11),Vector2(4,11),Color.WHITE,1)
			elif gear[0]:
				var angle: float = 1.1-attack_time[i]*5
				draw_arc(Vector2.ZERO,31,angle-0.65,angle,9,Color(1,1,1,0.65),2)
				draw_set_transform(origin,aim[i].angle()+angle)
				draw_line(Vector2.ZERO,Vector2(12,0),Color("#905432"),3)
				draw_rect(Rect2(9,-5,3,10),Color.GOLD)
				draw_colored_polygon([Vector2(12,-2),Vector2(33,-1),Vector2(37,0),Vector2(33,2),Vector2(12,2)],steel)
			else:
				draw_circle(Vector2(13,0),4,Color("#ffd591"))
		draw_set_transform(Vector2.ZERO)

func draw_enemy(e):
	var boss: bool = e.kind >= GUARDIAN
	var dark := Color("#251d31")
	var eye := Color("#ffe463")
	var body: Color = [Color("#ac3e38"),Color("#589a94"),Color("#874fa6"),Color("#715188"),Color("#c04a36")][e.kind]
	if e.flash > 0:
		body = Color.WHITE
	if boss and e.charge > 0:
		draw_circle(e.pos,68,Color(1,0.22,0.05,0.10))
		draw_arc(e.pos,68,0,TAU,64,Color("#ff8250"),1.4)
		draw_arc(e.pos,68*(1.0-e.charge/1.15),0,TAU,64,Color("#ffd679"),1.0)
	var stride := sin(time*10+e.pos.x*0.08)
	draw_set_transform(e.pos,0,Vector2(e.face,1))
	if e.kind == BAT:
		for side in [-1,1]:
			var wing := Vector2(17*side,-7+sin(time*17)*8)
			draw_colored_polygon([Vector2(0,-9),wing,wing+Vector2(-side*4,6),Vector2(side*8,-3),Vector2(0,-5)],body)
		draw_circle(Vector2(0,-7),5,dark)
		draw_rect(Rect2(0,-9,4,2),eye)
	elif e.kind == CRAWLER:
		for j in 4:
			var x := -10+j*6
			draw_line(Vector2(x,-7),Vector2(x-3+stride*2,0),dark,2)
		draw_circle(Vector2(-4,-9),8,body)
		draw_circle(Vector2(6,-7),6,dark)
		draw_rect(Rect2(5,-9,6,2),eye)
		for j in 3:
			draw_line(Vector2(-9+j*5,-12),Vector2(-10+j*5,-19),body.lightened(0.35),2)
	else:
		var size := 1.48 if boss else 1.0
		draw_set_transform(e.pos,0,Vector2(e.face*size,size))
		for side in [-1,1]:
			draw_rect(Rect2(side*(3+stride)-2,-7,5,7),dark)
			if e.kind == GUARDIAN:
				draw_rect(Rect2(side*9-4,-18,8,13),body.darkened(0.25))
				draw_line(Vector2(side*4,-21),Vector2(side*9,-29),eye,3)
		draw_rect(Rect2(-6,-15,13,11),body)
		draw_rect(Rect2(-7,-24,14,10),body)
		draw_rect(Rect2(-3,-21,11,5),dark)
		draw_rect(Rect2(1,-20,5,2),eye)
		if e.kind == CAPTAIN:
			draw_rect(Rect2(-8,-26,16,4),Color("#f8c451"))
			draw_line(Vector2(-5,-26),Vector2(-10,-31),body,3)
			draw_rect(Rect2(-7,-15,14,4),Color("#c4914c"))
			draw_line(Vector2(5,-9),Vector2(16,-20),Color.WHITE,3)
		elif boss:
			draw_polyline([Vector2(-5,-15),Vector2(-1,-12),Vector2(-3,-8),Vector2(3,-5)],Color("#ffb045"),1.4)
			draw_rect(Rect2(-11,-17,6,3),body.lightened(0.35))
			draw_rect(Rect2(7,-17,6,3),body.lightened(0.35))
		else:
			draw_rect(Rect2(-6,-26,11,3),body.lightened(0.24))
			draw_rect(Rect2(-4,-15,11,2),Color("#d49c51"))
		draw_rect(Rect2(-6,-9,13,2),dark)
		draw_rect(Rect2(0,-9,3,2),eye)
		if not boss:
			draw_line(Vector2(5,-9),Vector2(13,-16),Color("#b9c9de"),2)
			draw_line(Vector2(-6,-20),Vector2(-12,-16),body,3)
	draw_set_transform(Vector2.ZERO)
	var top: Vector2 = e.pos-Vector2(0,51 if boss else 31)
	var width := 44 if boss else 21
	draw_rect(Rect2(top-Vector2(width/2.0,0),Vector2(width,3)),dark)
	draw_rect(Rect2(top-Vector2(width/2.0,0),Vector2(width*float(e.hp)/MAX_HP[e.kind],2)),Color("#ff6857"))
	if boss:
		draw_rect(Rect2(top-Vector2(43,15),Vector2(86,14)),Color("#151525dc"))
		draw_string(ThemeDB.fallback_font,top-Vector2(43,4),NAMES[e.kind],HORIZONTAL_ALIGNMENT_CENTER,86,9,eye)

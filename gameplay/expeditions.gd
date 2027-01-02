extends Node2D

const D = preload("res://environment/destinations.gd")
const Snapshot = preload("res://persistence/world_snapshot.gd")
const Goods = preload("res://data/goods.gd")
const Materials = preload("res://gameplay/materials.gd")
const IMPORTS = [0,18,11,65,46,3,42,49,36,43,67]
const SAMPLES = [0,1,2,25,30,26,28,47,29,20,21]
const LIMIT := 67108864
var current := 0
var archives := {}
var samples := []
var exposure := 0.0
@onready var world = get_parent()
@onready var player = world.get_node("Player")
@onready var nature = world.get_node("Nature")

func snapshot() -> Dictionary:
	return {current=current,archives=archives.duplicate(true),samples=samples.duplicate()}

func valid(data) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if not data.get("current") is int or data.current not in range(D.NAMES.size()) or not data.get("archives") is Dictionary or not data.get("samples") is Array:
		return false
	if data.current != 0 and not data.archives.has(0):
		return false
	for id in data.archives:
		var record = data.archives[id]
		if not id is int or id not in range(D.NAMES.size()) or id == data.current:
			return false
		if not record is Dictionary or not record.get("size") is int or record.size <= 0 or record.size > LIMIT or not record.get("bytes") is PackedByteArray or record.bytes.is_empty():
			return false
		var freight = record.get("freight",[])
		if not freight is Array or freight.size() > 20:
			return false
		for stack in freight:
			if not stack is Dictionary or not stack.get("kind") is int or not Goods.DATA.has(stack.kind) or not stack.get("amount") is int or stack.amount not in range(1,48) or not stack.get("charge") is float or not is_finite(stack.charge):
				return false
	for id in data.samples:
		if not id is int or id == 0 or (id != data.current and not data.archives.has(id)) or data.samples.count(id) != 1:
			return false
	return true

func restore(data: Dictionary):
	current = data.get("current",0)
	archives = data.get("archives",{}).duplicate()
	samples = data.get("samples",[]).duplicate()
	exposure = 0.0
	queue_redraw()

func available() -> bool:
	return current != 0 or world.research.has("port") or world.rules.mode == world.rules.SANDBOX

func price(id: int) -> int:
	return 0 if id == 0 or archives.has(id) or world.rules.mode == world.rules.SANDBOX else 30

func blocked() -> String:
	var coop = world.get_node("Coop")
	if coop.hosting or coop.joining:
		return "Reisen nur im Einzelspiel"
	if not available():
		return "Weltraumbahnhof benötigt"
	if player.is_dead or is_instance_valid(player.inside) or world.get_node("BuildManager").build_mode:
		return "Zuerst Gebäude oder Baumodus verlassen"
	for cart in get_tree().get_nodes_in_group("carts"):
		if cart.riding() or cart.grabbed:
			return "Fahrzeug zuerst verlassen und loslassen"
	return ""

# Inventarobjekte aus dem Archiv lösen. Kabel referenzieren dieselbe Objektliste.
func detach_inventory(state: Dictionary) -> Array:
	var cargo := []
	for index in state.inventory:
		cargo.append(state.objects[index] if index >= 0 else null)
	var remap := {}
	var objects := []
	for i in state.objects.size():
		if i not in state.inventory:
			remap[i] = objects.size()
			objects.append(state.objects[i])
	for i in state.cables.size():
		var edge: Vector2i = state.cables[i]
		state.cables[i] = Vector2i(remap[edge.x],remap[edge.y])
	state.objects = objects
	state.inventory.fill(-1)
	state.carried = -1
	state.hand = -1
	return cargo

func unpack(id: int) -> Dictionary:
	var record: Dictionary = archives[id]
	var raw: PackedByteArray = record.bytes.decompress(record.size,FileAccess.COMPRESSION_ZSTD)
	if raw.size() != record.size:
		return {}
	var state = bytes_to_var(raw)
	if not state is Dictionary or state.has("journey") or not Snapshot.expand_legacy(state,id) or not Snapshot.validate(world,state):
		return {}
	return state

func travel(id: int, screen = null) -> String:
	var reason := blocked()
	if not reason.is_empty():
		return reason
	if id == current or id not in range(D.NAMES.size()):
		return "Ungültiges Ziel"
	var cost := price(id)
	if world.market.coins < cost:
		return "30 Münzen für die neue Route nötig"
	if screen:
		await screen.advance(5,"Siedlung sichern")
	var origin := Snapshot.capture(world)
	if not Snapshot.validate(world,origin):
		return "Abreise abgebrochen · Weltzustand ungültig"
	origin.erase("journey")
	var hand: int = origin.hand
	var cargo := detach_inventory(origin)
	if screen:
		await screen.advance(15,D.NAMES[id]+" vorbereiten")
	var fresh := not archives.has(id)
	var freight: Array = archives.get(id,{}).get("freight",[])
	var target: Dictionary
	if fresh:
		# Generation replaces these fields. Avoid copying millions of water cells.
		target = origin.duplicate()
		for key in ["terrain","water","active","nature","objects","population","cables","charges"]:
			target.erase(key)
		target = target.duplicate(true)
		D.generate(target,id,hash(Vector2i(world.terrain.map_seed,id)) & Worlds.MAX_SEED)
	else:
		target = unpack(id)
		if target.is_empty():
			return "Zielarchiv beschädigt · Abreise abgebrochen"

	# Baustellen bleiben vor Ort. Forschung und Laboraufträge reisen mit.
	var pending := []
	var progress := 0.0
	for key in origin.projects.queue.duplicate():
		if not world.research.PROJECTS[key].has("site"):
			if origin.projects.queue.front() == key and origin.projects.elapsed > 0:
				progress = origin.projects.elapsed
				origin.projects.elapsed = 0.0
			pending.append(key)
			origin.projects.queue.erase(key)
	for key in origin.projects.completed:
		if not world.research.PROJECTS[key].has("site"):
			target.projects.completed[key] = true
	if progress > 0 and target.projects.elapsed > 0:
		target.projects.paused_build = target.projects.elapsed
	if progress > 0:
		target.projects.queue = pending + target.projects.queue
		target.projects.elapsed = progress
	else:
		target.projects.queue.append_array(pending)
	if origin.projects.get("paused_build",0.0) > 0:
		origin.projects.elapsed = origin.projects.paused_build
		origin.projects.paused_build = 0.0
	var raw := var_to_bytes(origin)
	if raw.size() > LIMIT:
		return "Welt zu groß für die Reiseroute"
	var next := snapshot()
	next.current = id
	next.archives.erase(id)
	next.archives[current] = {size=raw.size(),bytes=raw.compress(FileAccess.COMPRESSION_ZSTD)}
	raw = PackedByteArray()
	target.journey = next
	target.research = origin.research
	var unpack_pins: Array = target.journal.get("pins",[])
	target.journal = origin.journal
	target.journal.spent += cost
	if fresh:
		target.journal.pins = []
	else:
		target.journal.pins = unpack_pins
	target.rules = origin.rules
	target.market.coins = origin.market.coins-cost
	target.combat.gear = origin.combat.gear
	var arrival: Vector2 = target.Player.position
	var spawn: Vector2 = target.Player.spawn_position
	target.Player = origin.Player.duplicate(true)
	target.Player.position = arrival
	target.Player.spawn_position = spawn
	target.Player.velocity = Vector2.ZERO
	target.Player.oxygen = player.MAX_OXYGEN
	target.Player.swimming = false
	target.Player.head_underwater = false
	target.Player.drowning_timer = 0.0
	target.BuildManager.build_mode = false
	target.hand = hand
	for i in cargo.size():
		if cargo[i] != null:
			target.inventory[i] = target.objects.size()
			cargo[i].values.position = arrival
			target.objects.append(cargo[i])
	target.carried = target.inventory[hand] if hand >= 0 else -1
	# The compressed archive owns the departure state before the next world loads.
	origin.clear()
	var loaded: bool
	if screen:
		await screen.advance(30,"Ziel prüfen")
		loaded = await Snapshot.restore_trip(world,target,screen)
	else:
		loaded = Snapshot.restore(world,target)
	if not loaded:
		return "Reiseziel konnte nicht geladen werden"
	if fresh:
		world.spawn_warehouse(190)
		if id in [D.JUNGLE,D.ALIEN,D.ISLANDS,D.MARSH]:
			for x in range(300,D.WIDTH-40,32 if id == D.JUNGLE else 112):
				var y: int = nature.surface[x]
				if not nature.water.has_water(x,y-1):
					world.spawn_tree(x,y)
	for stack in freight:
		var item = world.spawn_item(stack.kind,player.spawn_position+Vector2(0,-12))
		item.stack_count = stack.amount
		item.charge = stack.charge
	world.get_node("HUD").minimap.refresh()
	world.industry.queue_redraw()
	return "Ankunft · "+D.NAMES[id]

func ship(id: int) -> String:
	if not archives.has(id) or not blocked().is_empty() or not player.carried_item:
		return "Stapel in die Hand nehmen"
	var stack = player.carried_item
	var freight: Array = archives[id].get("freight",[])
	if freight.size() >= 20:
		return "Frachtraum voll · Ziel besuchen"
	freight.append({kind=stack.item_type,amount=stack.stack_count,charge=stack.charge})
	archives[id].freight = freight
	var message := "%d × %s nach %s verschickt" % [stack.stack_count,Goods.DATA[stack.item_type].name,D.NAMES[id]]
	for i in stack.stack_count:
		player.consume_slot(player.hand)
	return message

func trade(id: int) -> String:
	if id <= 0 or not archives.has(id) or not blocked().is_empty():
		return "Keine Handelsroute"
	var item: int = IMPORTS[id]
	if not Materials.new(player,player.position).consume({item:1}):
		return "Ware fehlt"
	var payout: int = Goods.DATA[item].price*2
	world.market.coins += payout
	world.get_node("HUD").journal.earned += payout
	return "Export nach %s · +%d Münzen" % [D.NAMES[id],payout]

func submit() -> String:
	if current == 0 or current in samples or not blocked().is_empty():
		return "Keine offene Probe"
	if not Materials.new(player,player.position).consume({SAMPLES[current]:1}):
		return "Probe fehlt"
	samples.append(current)
	return "Weltenatlas · %d/10 Proben" % samples.size()

func gravity() -> float:
	return 0.22 if current == D.MOON else (0.14 if current == D.BELT else 1.0)

func vacuum() -> bool:
	return current in [D.MOON,D.BELT] and player.position.distance_to(player.spawn_position) > 85

func dust() -> bool:
	return current == D.MARS and fposmod(nature.clock,55.0) >= 35.0

func mud() -> bool:
	return current == D.MARSH and player.grounded and player.position.y >= 485

func _process(delta):
	if current == 0:
		return
	var danger: bool = current == D.VOLCANO or (current == D.MARSH and player.position.y > 485 and sin(player.position.x*0.018) > 0.25)
	if danger and not player.inside and player.position.distance_to(player.spawn_position) > 85:
		exposure += delta
		if exposure >= 4:
			exposure = 0
			player.take_damage(5)
	else:
		exposure = 0
	if current in [D.MARS,D.MARSH]:
		queue_redraw()

func _draw():
	if current == 0:
		return
	var p: Vector2 = player.spawn_position
	draw_line(p,p+Vector2.UP*40,Color.WHITE,2)
	draw_rect(Rect2(p+Vector2(0,-40),Vector2(25,13)),Color("#42eabb"))
	draw_string(ThemeDB.fallback_font,p+Vector2(-70,-46),D.NAMES[current],HORIZONTAL_ALIGNMENT_CENTER,140,12)
	if current in [D.MOON,D.BELT]:
		draw_arc(p,85,PI,TAU,48,Color("#88ddffff"),2)
	var screen := get_canvas_transform().affine_inverse()*get_viewport_rect()
	if dust():
		draw_rect(screen,Color(0.82,0.42,0.14,0.34))
		for i in 150:
			var start := screen.position+Vector2(fposmod(i*187+nature.clock*420,screen.size.x),fposmod(i*39,screen.size.y))
			draw_line(start,start+Vector2(22,3),Color(1,0.76,0.48,0.6))
	if current == D.MARSH:
		for x in range(0,D.WIDTH,12):
			if sin(x*0.018) > 0.25:
				draw_circle(Vector2(x,485+5*sin(nature.clock+x)),12,Color(0.62,0.87,0.23,0.24))

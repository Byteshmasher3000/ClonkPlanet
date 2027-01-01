extends CanvasLayer

const Snapshot = preload("res://persistence/world_snapshot.gd")
const PORT := 28741
const TOOLS = ["Schaufel","Spitzhacke","Axt"]
var peer: ENetMultiplayerPeer
var hosting := false
var joining := false
var remote := 0
var guest
var guest_builder
var build_cooldown := 0.0
var backup := {}
var replicas := {}
var ground := {}
var wet := {}
var last_fluids := {}
var ready_peer := false
var timer := 0.0
var silence := 0.0
var sequence := 0
var confirmed := 0
var tool := 0
var panel := ColorRect.new()
var address := LineEdit.new()
var status := Label.new()
var start := Button.new()
var join := Button.new()
var stop := Button.new()
var banner := Label.new()
@onready var world = get_parent()
@onready var hud = $"../HUD"
@onready var player = $"../Player"
@onready var terrain = $"../Terrain"
@onready var water = $"../Water"
@onready var nature = $"../Nature"

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	layer = 115
	multiplayer.peer_connected.connect(connected)
	multiplayer.peer_disconnected.connect(disconnected)
	multiplayer.server_disconnected.connect(failed)
	multiplayer.connection_failed.connect(failed)
	terrain.pixel_changed.connect(track_ground)
	water.wet_changed.connect(track_water)
	setup_ui()

func setup_ui():
	add_child(banner)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_constant_override("outline_size",5)
	banner.position = Vector2(12,86)
	banner.hide()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.color = Color("#07121bd9")
	var center := CenterContainer.new()
	panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",hud.surface())
	center.add_child(card)
	var margin := MarginContainer.new()
	card.add_child(margin)
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+side,18)
	var box := VBoxContainer.new()
	margin.add_child(box)
	box.add_theme_constant_override("separation",10)
	var title := Label.new()
	title.text = "LAN-Spiel   /   2 Spieler"
	title.add_theme_font_size_override("font_size",22)
	title.add_theme_color_override("font_color",hud.GOLD)
	box.add_child(title)
	var info := Label.new()
	info.text = "Nur im vertrauten Netzwerk · UDP %d\nBeide bauen mit B. Gast wechselt Pläne per Mausrad.\nDer Host speichert die gemeinsame Welt." % PORT
	box.add_child(info)
	var ips := PackedStringArray()
	for ip in IP.get_local_addresses():
		if not ":" in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			ips.append(ip)
	var local := Label.new()
	local.text = "Eigene IP   " + "  /  ".join(ips)
	local.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	local.custom_minimum_size.x = 390
	box.add_child(local)
	start.text = "Diese Welt freigeben"
	start.pressed.connect(host)
	box.add_child(start)
	address.placeholder_text = "IPv4-Adresse des Hosts"
	address.max_length = 15
	address.custom_minimum_size.y = 36
	box.add_child(address)
	join.text = "Beitreten"
	join.pressed.connect(func(): connect_to(address.text.strip_edges()))
	box.add_child(join)
	stop.text = "Verbindung beenden"
	stop.pressed.connect(func(): finish("Verbindung beendet."))
	box.add_child(stop)
	box.add_child(status)
	var back := Button.new()
	back.text = "Zurück · Esc"
	back.pressed.connect(back_to_game)
	box.add_child(back)
	for b in [start,join,stop,back]:
		hud.style_button(b)
		b.custom_minimum_size.y = 38
	panel.hide()

func open_menu():
	hud.save_menu.hide()
	banner.hide()
	panel.show()
	refresh_menu()

func refresh_menu():
	start.visible = peer == null
	address.visible = peer == null
	join.visible = peer == null
	stop.visible = peer != null
	status.text = "Warte auf Gast …" if hosting and not remote else banner.text

func back_to_game():
	panel.hide()
	banner.visible = peer != null
	if not joining:
		hud.open_menu()

func install(p: ENetMultiplayerPeer):
	peer = p
	multiplayer.multiplayer_peer = peer
	banner.position = Vector2(12,86)
	banner.show()
	panel.hide()
	timer = 0
	silence = 0
	tool = 0

func host(loopback := false):
	if peer:
		return
	var p := ENetMultiplayerPeer.new()
	if loopback:
		p.set_bind_ip("127.0.0.1")
	if p.create_server(PORT,1) != OK:
		status.text = "Port belegt. Host konnte nicht starten."
		return
	hosting = true
	install(p)
	banner.text = "LAN · Warte auf Gast"
	hud.close_save_menu()

func connect_to(ip: String):
	if peer or not ip.is_valid_ip_address() or ":" in ip:
		status.text = "Gültige IPv4-Adresse eingeben."
		return
	var p := ENetMultiplayerPeer.new()
	if p.create_client(ip,PORT) != OK:
		status.text = "Verbindung nicht möglich."
		return
	joining = true
	get_tree().paused = true
	hud.save_menu.hide()
	install(p)
	banner.text = "Verbinde …   ·   Esc zum Abbrechen"

func spawn_partner():
	guest = preload("res://gameplay/player.gd").new()
	guest.name = "Partner"
	guest.partner = true
	guest.modulate = Color("#84eaff")
	guest.spawn_position = player.spawn_position
	world.add_child(guest)
	guest.position = player.position
	guest_builder = preload("res://buildings/build_manager.gd").new()
	guest_builder.name = "GuestBuilder"
	world.add_child(guest_builder)
	guest_builder.player = guest
	guest_builder.side = 1
	guest_builder.set_process(false)
	guest_builder.set_process_input(false)
	guest_builder.selected_building = guest_builder.BuildingType.WOHNHAUS
	guest_builder.visible = joining

func connected(id: int):
	# Während eine große Karte aufgebaut wird, kann der Gast kurz keine Pakete bestätigen.
	if peer and peer.get_peer(id):
		peer.get_peer(id).set_timeout(32,30000,90000)
	if not hosting or remote:
		return
	print("LAN: Gast verbunden")
	remote = id
	spawn_partner()
	ground.clear()
	wet.clear()
	sequence = 0
	confirmed = -1
	silence = 0
	last_fluids = nature.fluids.duplicate()
	banner.text = "LAN · Welt wird übertragen"
	var initial := Snapshot.capture(world)
	begin_world.rpc_id(id,initial)

func disconnected(id: int):
	if hosting and remote == id:
		remove_partner()
		banner.text = "LAN · Warte auf Gast"
		refresh_menu()

func failed():
	if joining:
		finish("Verbindung verloren oder Host nicht erreichbar.")

func remove_partner():
	if is_instance_valid(guest_builder):
		guest_builder.free()
	guest_builder = null
	remote = 0
	ready_peer = false
	if is_instance_valid(guest):
		world.remove_child(guest)
		guest.queue_free()
	guest = null
	ground.clear()
	wet.clear()
	last_fluids.clear()

func finish(message: String):
	var was_joining := joining
	joining = false
	hosting = false
	remove_partner()
	if peer:
		peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		peer = null
	replicas.clear()
	if not backup.is_empty():
		Snapshot.restore(world,backup)
		backup.clear()
		player.show()
		player.get_node("Camera2D").make_current()
		nature.sky.queue_redraw()
		nature.queue_redraw()
		hud.show()
		hud.rooms.show()
	banner.hide()
	banner.text = ""
	if was_joining:
		get_tree().paused = true
	open_menu()
	status.text = message

func track_ground(pos: Vector2i, material: int):
	if hosting and remote:
		ground[pos] = material

func track_water(pos: Vector2i, value: bool):
	if hosting and remote:
		wet[pos] = value

@rpc("authority","call_remote","reliable")
func begin_world(data: Dictionary):
	if not joining or ready_peer:
		return
	print("LAN: Welt empfangen")
	backup = Snapshot.capture(world)
	if not Snapshot.restore(world,data):
		finish("Welt konnte nicht geladen werden.")
		return
	# Dynamische Objekte werden ab dem ersten Bild über ihre Host-ID geführt.
	for node in world.get_children():
		if not Snapshot.kind_of(node).is_empty():
			world.remove_child(node)
			node.queue_free()
	player.inventory.fill(null)
	player.hand = -1
	$"../BuildingManager".building_states.clear()
	$"../CableManager".cables.clear()
	hud.hide()
	hud.rooms.hide()
	spawn_partner()
	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.zoom = Vector2.ONE * Worlds.DEFAULT_ZOOM
	camera.limit_top = 0
	camera.limit_left = 0
	camera.limit_right = terrain.WIDTH
	camera.limit_bottom = terrain.HEIGHT
	camera.process_mode = PROCESS_MODE_ALWAYS
	guest.add_child(camera)
	camera.make_current()
	ready_peer = true
	confirmed = 0
	print("LAN: Welt bereit")
	ack.rpc_id(1,0)

@rpc("any_peer","call_remote","reliable")
func ack(number: int):
	if hosting and remote != 0 and multiplayer.get_remote_sender_id() == remote and number > confirmed and number <= sequence:
		confirmed = number
		ready_peer = true

@rpc("any_peer","call_remote","unreliable_ordered",1)
func control(mask: int, selected: int, offset: Vector2):
	if not hosting or not ready_peer or multiplayer.get_remote_sender_id() != remote:
		return
	if selected < 0 or selected > 2 or mask < 0 or mask > 1023 or not offset.is_finite():
		return
	guest.command = mask
	guest.pointer = offset.limit_length(500)
	guest.selected_slot = selected
	silence = 0

@rpc("any_peer","call_remote","reliable")
func request_build(plan: int, point: Vector2):
	if not hosting or not ready_peer or multiplayer.get_remote_sender_id() != remote:
		return
	if get_tree().paused or build_cooldown > 0 or guest.is_dead or not point.is_finite():
		return
	if not guest_builder.PLANS.has(plan) or guest.global_position.distance_to(point) > guest_builder.BUILD_REACH:
		return
	build_cooldown = 0.12
	guest_builder.selected_building = plan
	guest_builder.update_preview(point)
	if guest_builder.can_build:
		guest_builder.place_building()

func _input(event):
	if joining and ready_peer and not panel.visible and is_instance_valid(guest_builder):
		if event is InputEventKey and event.pressed and not event.echo and Bindings.logical(event) == KEY_B:
			guest_builder.build_mode = not guest_builder.build_mode
			guest_builder.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if guest_builder.build_mode and event is InputEventMouseButton and event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
					guest_builder.cycle_building(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
				MOUSE_BUTTON_LEFT:
					request_build.rpc_id(1,guest_builder.selected_building,guest.get_global_mouse_position())
				MOUSE_BUTTON_RIGHT:
					guest_builder.build_mode = false
					guest_builder.queue_redraw()
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE and (panel.visible or joining):
		get_viewport().set_input_as_handled()
		if panel.visible:
			back_to_game()
		else:
			open_menu()
	elif joining and not panel.visible:
		var key := Bindings.logical(event)
		if key in [KEY_1,KEY_2,KEY_3]:
			tool = key-KEY_1

func _process(delta):
	if not peer:
		return
	build_cooldown = maxf(0,build_cooldown-delta)
	timer += delta
	silence += delta
	if joining:
		if not ready_peer:
			if silence > 60:
				failed()
			return
		if guest_builder.build_mode and not panel.visible:
			guest_builder.update_preview(guest.get_global_mouse_position())
			guest_builder.queue_redraw()
		if timer >= 0.033:
			timer = 0
			var bits := 0
			if not panel.visible and get_window().has_focus():
				for key in [KEY_A,KEY_D,KEY_SPACE,KEY_W,KEY_S]:
					if Bindings.held(key):
						bits |= {KEY_A:1,KEY_D:2,KEY_SPACE:4,KEY_W:8,KEY_S:16}[key]
				for key in [KEY_7,KEY_8,KEY_9]:
					if Bindings.held(key):
						bits |= 128 << (key-KEY_7)
				if not guest_builder.build_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
					bits |= 32
					if Input.is_key_pressed(KEY_SHIFT):
						bits |= 64
			control.rpc_id(1,bits,tool,guest.get_global_mouse_position()-guest.global_position)
	elif ready_peer:
		if silence > 0.4:
			guest.command = 0
		var interval := 0.5 if get_tree().paused else 0.066
		if timer >= interval and sequence-confirmed < 3:
			timer = 0
			send_frame()


func send_frame():
	var state := Snapshot.capture(world,true)
	state.guest = Snapshot.capture_fields(guest,"Player")
	state.host_visible = player.visible
	state.guest_aim = guest.aim
	state.host_aim = player.aim
	state.paused = get_tree().paused
	state.terrain = ground
	state.water = wet
	state.nature = [nature.clock,nature.hour,nature.weather,nature.flash]
	state.torches = nature.atmosphere.torches
	state.picked = nature.forage.picked
	state.fauna = nature.wildlife.all_animals()
	state.combat.shots = world.combat.shots
	state.combat.guard = world.combat.guarding
	state.combat.aim = world.combat.aim
	state.combat.weapon = world.combat.weapon
	state.combat.attack = world.combat.attack_time
	if last_fluids != nature.fluids:
		state.fluids = nature.fluids
		last_fluids = nature.fluids.duplicate()
	sequence += 1
	frame.rpc_id(remote,sequence,var_to_bytes(state).compress(FileAccess.COMPRESSION_DEFLATE))
	ground.clear()
	wet.clear()
	banner.text = "LAN · Gast  %d LP" % guest.health

@rpc("authority","call_remote","reliable")
func frame(number: int, packet: PackedByteArray):
	if not joining or not ready_peer or number != confirmed+1:
		return
	var state = bytes_to_var(packet.decompress_dynamic(8388608,FileAccess.COMPRESSION_DEFLATE))
	if not state is Dictionary:
		finish("Übertragung fehlgeschlagen.")
		return
	for p in state.terrain:
		terrain.set_terrain_material(p.x,p.y,state.terrain[p])
	terrain.update_chunks()
	for p in state.water:
		if state.water[p]:
			water.water_pixels.add(p)
		else:
			water.water_pixels.erase(p)
		water.draw_water_pixel(p,state.water[p])
	water.update_chunks()
	if world.rules.valid(state.get("rules",{})):
		world.rules.restore(state.get("rules",{}))
	if world.hazards.valid(state.get("charges",[])):
		world.hazards.restore(state.get("charges",[]))
	if state.get("research") in range(1,8):
		world.research.level = state.research
		world.research.restore(state.projects)
	if state.has("combat") and world.combat.valid(state.combat):
		world.combat.restore(state.combat)
		world.combat.shots = state.combat.shots
		world.combat.guarding = state.combat.guard
		world.combat.aim = state.combat.aim
		world.combat.weapon = state.combat.weapon
		world.combat.attack_time = state.combat.attack
		world.combat.time = state.nature[0]
	nature.clock = state.nature[0]
	nature.forage.picked = state.picked
	nature.wildlife.reset_cold()
	nature.wildlife.beasts = state.get("fauna",[])
	nature.wildlife.elapsed = nature.wildlife.STEP
	nature.hour = state.nature[1]
	nature.weather = state.nature[2]
	nature.flash = state.nature[3]
	if nature.atmosphere.valid(state.get("torches",{})):
		nature.atmosphere.torches = state.get("torches",{})
		nature.atmosphere.queue_redraw()
	if state.has("population") and world.population.valid(state.population):
		world.population.sync(state.population)
	if state.has("fluids"):
		nature.fluids = state.fluids
	nature.update_light()
	nature.queue_redraw()
	nature.sky.queue_redraw()
	Snapshot.apply_fields(player,"Player",state.Player)
	Snapshot.apply_fields(guest,"Player",state.guest)
	guest.aim = state.guest_aim
	player.aim = state.host_aim
	player.visible = state.host_visible
	sync_objects(state)
	confirmed = number
	ack.rpc_id(1,number)
	banner.position = Vector2(12,10)
	banner.text = "LAN  ·  Gast   %d LP   ·   %s   ·   Esc: Menü\nTeam   Holz %d   Stein %d   Eisen %d   Gold %d" % [guest.health,TOOLS[tool],player.count_items(2),player.count_items(0),player.count_items(9),player.count_items(1)]
	if state.paused:
		banner.text += "\nHost pausiert"
	elif guest.is_dead:
		banner.text += "\nWiederbelebung …"

func sync_objects(state: Dictionary):
	var nodes := []
	var next := {}
	var buildings = $"../BuildingManager"
	var cables = $"../CableManager"
	var power = $"../PowerManager"
	buildings.building_states.clear()
	for record in state.objects:
		var obj = replicas.get(record.id)
		if not obj:
			obj = Snapshot.SCENES[record.kind].instantiate()
			if record.kind in ["settlement","factory"]:
				obj.model = record.values.model
			if record.kind == "transport":
				obj.mode = record.values.mode
			world.add_child(obj)
		Snapshot.apply_fields(obj,record.kind,record.values)
		# Tree visibility belongs to this client's camera, not the host.
		if record.kind == "tree":
			obj.stream_tree(terrain.previous_window)
		else:
			obj.visible = record.shown
		if record.has("damage"):
			buildings.building_states[obj] = record.damage
		if record.has("energy") and power.storages.has(obj):
			power.storages[obj].energy = record.energy
		if record.kind == "item":
			obj.carrier = null
		nodes.append(obj)
		next[record.id] = obj
	for id in replicas:
		if not next.has(id):
			world.remove_child(replicas[id])
			replicas[id].queue_free()
	replicas = next
	player.inventory.fill(null)
	for i in state.inventory.size():
		var index: int = state.inventory[i]
		if index >= 0:
			player.inventory[i] = nodes[index]
			nodes[index].carrier = player
	player.hand = state.hand
	cables.cables.clear()
	for edge in state.cables:
		cables.cables.append({"a":nodes[edge.x],"b":nodes[edge.y]})
	cables.queue_redraw()
	buildings.queue_redraw()


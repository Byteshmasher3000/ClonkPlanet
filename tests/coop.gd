extends Node

@onready var lan = $"../Coop"
@onready var terrain = $"../Terrain"
var host := false
var started := 0
var phase := 0
var next_report := 0
var before := 0
var crate
var original := 0
var gold := 0

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	call_deferred("run")

func run():
	started = Time.get_ticks_msec()
	host = "--host" in OS.get_cmdline_user_args()
	if not host and "--guest" not in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	if host:
		get_parent().rules.mode = get_parent().rules.COOP
		lan.hud.open_menu()
		lan.open_menu()
		assert(lan.panel.visible)
		lan.host(true)
		assert(not get_tree().paused)
		assert(lan.hosting)
		print("HOST READY")
	else:
		original = terrain.get_terrain_material(400,82)
		lan.hud.open_menu()
		lan.open_menu()
		lan.address.text = "127.0.0.1"
		lan.join.pressed.emit()
		assert(lan.joining and get_tree().paused)
		lan.set_process(false)

func _process(_delta):
	if not started:
		return
	if Time.get_ticks_msec() > next_report:
		next_report = Time.get_ticks_msec()+10000
		print("LAN standby ",phase," ",lan.sequence," ",lan.confirmed," ",lan.ready_peer," ",lan.remote," ",lan.status.text)
	if Time.get_ticks_msec()-started > 100000:
		print("TIMEOUT ",phase," ",lan.sequence," ",lan.confirmed," ",lan.status.text)
		get_tree().quit(2)
		return
	if host:
		if phase == 2 and lan.remote == 0:
			assert(not is_instance_valid(lan.guest))
			print("PASS host")
			get_tree().quit()
		if not lan.ready_peer:
			return
		if phase == 0:
			terrain.set_terrain_material(400,82,3)
			$"../Water".add_water(400,81)
			crate = get_tree().get_first_node_in_group("warehouses")
			crate.stored_wood = 7
			crate.stored_planks = 2
			crate.stored_coal = 1
			get_parent().spawn_item(1,Vector2(490,120))
			lan.guest.position = Vector2(700,terrain.surface_height(700)-1)
			lan.guest.position.y = get_parent().find_surface(700)-1
			gold = lan.player.count_items(1)
			get_parent().spawn_item(1,lan.guest.position + Vector2.UP*13)
			before = lan.player.earth_buffer
			phase = 1
		elif phase == 1 and crate.stored_planks == 0 and (lan.player.earth_buffer != before or lan.player.count_items(7)>0):
			assert(lan.guest.position.x > 701)
			assert(lan.player.count_items(1) == gold + 1)
			crate.stored_wood = 9
			get_parent().spawn_warehouse(2100)
			phase = 2
	elif lan.ready_peer and lan.confirmed>=2:
		if phase == 0:
			print("SYNC ",lan.confirmed," terrain ",terrain.get_terrain_material(400,82))
			phase = 1
		assert(terrain.get_terrain_material(400,82)==3)
		var store = get_tree().get_first_node_in_group("warehouses")
		if store.stored_wood == 9:
			assert(get_tree().get_nodes_in_group("warehouses").size() == 2)
			assert(lan.guest.position.x>701)
			assert(lan.player.count_items(1) >= 1)
			assert(lan.guest.get_node("Camera2D").is_current())
			lan.open_menu()
			lan.stop.pressed.emit()
			assert(lan.player.get_node("Camera2D").is_current())
			assert(terrain.get_terrain_material(400,82)==original)
			assert(get_tree().get_nodes_in_group("warehouses").size()==1)
			print("PASS guest")
			get_tree().quit()
		else:
			assert(store.stored_wood == 7)
			assert(get_parent().rules.mode == get_parent().rules.COOP)
			if phase == 1:
				lan.request_build.rpc_id(1,lan.guest_builder.BuildingType.STOLLEN,lan.guest.position+Vector2.UP*60)
				phase = 2
			lan.control.rpc_id(1,34,0,Vector2(18,1))


extends Node

# Testdaten bleiben von den echten Spielständen getrennt.
func _ready():
	call_deferred("run")


func run():
	SaveManager.slot_directory = "res://build/save_tests/%d_%d/" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(SaveManager.slot_directory) != OK:
		get_tree().quit(2)
		return
	# Kleines Archiv im bisherigen Format muss weiterhin lesbar sein.
	var legacy_path := SaveManager.slot_directory+"old.save"
	var old := FileAccess.open(legacy_path,FileAccess.WRITE)
	var sample := {water=[Vector2i(1,2)],active=[],terrain={blocks={}}}
	var raw := var_to_bytes(sample)
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	old.store_32(SaveManager.WORLD_MAGIC)
	old.store_32(2)
	old.store_32(raw.size())
	old.store_buffer(SaveManager.digest(packed))
	old.store_buffer(packed)
	old.close()
	assert(SaveManager.read_slot(legacy_path) == sample)
	var world = get_parent()
	var hud = world.get_node("HUD")
	var event := InputEventKey.new()
	event.keycode = KEY_F1
	event.pressed = true
	world.get_viewport().push_input(event)
	assert(get_tree().paused and hud.slot_picker.item_count == 6)
	var player = world.get_node("Player")
	var power = world.get_node("PowerManager")
	var buildings = world.get_node("BuildingManager")
	var cables = world.get_node("CableManager")
	buildings.register_buildings()
	player.health = 42
	player.oxygen = 9.5
	player.fill_pixels = 213
	player.earth_buffer = 49
	world.spawn_item(7, Vector2(63, 24))
	player.coal_buffer = 38
	player.carried_item = world.spawn_item(6, Vector2(63, 24))
	player.carried_item.carrier = player
	for i in [1, 2]:
		player.inventory[i] = world.spawn_item(i, Vector2(63, 24))
		player.inventory[i].pick_up(player)
	player.inventory[19] = world.spawn_item(7, Vector2.ZERO)
	player.inventory[19].stack_count = 47
	player.inventory[19].pick_up(player)
	player.select_hand(2)
	var tree = get_tree().get_first_node_in_group("trees")
	tree.is_cut = true
	tree._process(120.0)
	assert(tree.is_queued_for_deletion())
	var young_tree = world.spawn_tree(120)
	young_tree.growth = 0.25
	player.inventory[18] = world.spawn_item(player.ITEM_SAPLING, Vector2.ZERO)
	player.inventory[18].pick_up(player)
	var cart = get_tree().get_first_node_in_group("carts")
	cart.cargo[4] = 7
	cart.cargo[7] = 2
	cart.cargo[9] = 3
	player.iron_buffer = 57
	player.silber_buffer = 27
	player.kupfer_buffer = 83
	player.schwefel_buffer = 1
	cart.cargo[cart.CARGO_TYPES.find(player.Goods.KUPFER)] = 2
	player.fall_jump_used = true
	world.spawn_item(player.ITEM_IRON, Vector2(63, 24))
	var warehouse = get_tree().get_first_node_in_group("warehouses")
	warehouse.charges.append(214.5)
	warehouse.pumps = 2
	warehouse.silver = 1
	warehouse.sulfur = 1
	warehouse.stored_earth = 3
	warehouse.stored_iron = 5
	warehouse.stored_wood = 14
	buildings.building_states[warehouse].health = 28.0
	var workshop = get_tree().get_first_node_in_group("workshops")
	workshop.production_active = true
	workshop.production_timer = 0.75
	power.set_demand(workshop, workshop.get_power_demand())
	var pump = get_tree().get_first_node_in_group("water_pumps")
	pump.enabled = true
	pump.irrigating = true
	pump.intake_position += Vector2i(1, 2)
	pump.outlet_position += Vector2i(3, 4)
	var battery = get_tree().get_first_node_in_group("batteries")
	power.storages[battery].energy = 368.0
	var wind = get_tree().get_first_node_in_group("wind_turbines")
	wind.wind_timer = 3.0
	var coal = get_tree().get_first_node_in_group("coal_power_plants")
	coal.burn_remaining = 12.0
	cables.cables.append({"a": wind, "b": battery})
	cables.cables.append({"a": wind, "b": workshop})
	cables.update_networks()
	var water = world.get_node("Water")
	var focus: Array[Vector2] = [Vector2.ZERO]
	var remote_drop := Vector2i(19000,90)
	assert(water.add_water(remote_drop.x,remote_drop.y))
	water.simulate_water(focus)
	assert(water.pending(remote_drop) and not water.active_pixels.has(remote_drop))
	var original = SaveManager.Snapshot.capture(world)
	assert(original.active.has(remote_drop))
	hud.save_button.pressed.emit()
	assert(SaveManager.is_saving and hud.save_button.disabled and hud.load_button.disabled)
	var result_first = await SaveManager.save_finished
	assert(result_first == [1,true],str(result_first))
	assert(not hud.load_button.disabled)
	hud.save_button.pressed.emit()
	assert(hud.confirmation.visible)
	hud.confirmation.hide()
	player.health = 11
	world.spawn_item(3, Vector2.ZERO)
	world.get_node("Terrain").set_terrain_material(0, 0, 1)
	var empty_water: Array[Vector2i] = []
	world.get_node("Water").restore_water_positions(empty_water)
	warehouse.free()
	assert(SaveManager.save_game(world, 2))
	SaveManager.elapsed = 299.0
	SaveManager._process(2.0)
	assert(not SaveManager.is_saving and SaveManager.elapsed == 299.0)
	get_tree().paused = false
	SaveManager._process(2.0)
	get_tree().paused = true
	assert(SaveManager.is_saving)
	await SaveManager.autosaved
	assert(FileAccess.file_exists(SaveManager.slot_path(0)))
	hud.load_button.pressed.emit()
	assert(hud.confirmation.visible)
	hud.confirmation.confirmed.emit()
	hud.confirmation.hide()
	assert(player.health == 42 and player.carried_item.carrier == player)
	assert(player.inventory[18].item_type == player.ITEM_SAPLING)
	assert(player.inventory[19].stack_count == 47 and player.fill_pixels == 213)
	assert(player.hand == 2 and player.inventory[0].item_type == 6)
	assert(not player.inventory[1].visible and player.inventory[2].visible)
	var restored = SaveManager.Snapshot.capture(world)
	for key in original:
		if original[key] != restored[key]:
			print("DIFFERENCE ", key)
			if key == "objects":
				for i in original.objects.size():
					if original.objects[i] != restored.objects[i]:
						print(original.objects[i], restored.objects[i])
		assert(original[key] == restored[key])
	focus[0] = Vector2(remote_drop)
	water.simulate_water(focus)
	assert(water.has_water(remote_drop.x,remote_drop.y+1))
	var young = get_tree().get_nodes_in_group("trees").back()
	assert(young.growth == 0.25)
	young._process(1.0)
	assert(young.growth > 0.25)
	assert(power.producers[cables.cables[0].a].network == power.storages[cables.cables[0].b].network)
	assert(SaveManager.load_game(world, 0))
	assert(player.health == 11 and get_tree().get_nodes_in_group("warehouses").is_empty())
	assert(SaveManager.save_game(world, 2))
	var file = FileAccess.open(SaveManager.slot_path(2), FileAccess.READ_WRITE)
	file.seek_end(-1)
	var byte = file.get_8()
	file.seek_end(-1)
	file.store_8(byte ^ 1)
	file.close()
	assert(not SaveManager.load_game(world, 2) and player.health == 11)
	var stride := SaveManager.SLOT_STRIDE
	assert(SaveManager.load_game(world, 2 + stride))
	assert(player.health == 11)
	assert(SaveManager.save_game(world, 2))
	assert(FileAccess.file_exists(SaveManager.slot_path(2) + ".damaged"))
	assert(not FileAccess.file_exists(SaveManager.slot_path(2 + 2*stride)))
	assert(SaveManager.load_game(world, 1))
	assert(player.health == 42 and get_tree().get_nodes_in_group("warehouses").size() == 1)
	# Änderungen während der Kompression dürfen nicht in den Snapshot gelangen.
	for value in [41, 40, 39, 38]:
		player.health = value
		assert(SaveManager.start_save(world, 1))
		player.health = 12
		assert(not SaveManager.start_save(world, 2) and not SaveManager.load_game(world, 0))
		var result = await SaveManager.save_finished
		assert(result == [1, true])
	for generation in range(4):
		var slot := 1 + generation * stride
		assert(SaveManager.read_slot(SaveManager.slot_path(slot)).Player.health == 38 + generation)
	assert(not FileAccess.file_exists(SaveManager.slot_path(1) + ".bak4"))
	var backup := 1 + stride
	var index: int = hud.slot_picker.get_item_index(backup)
	assert(index >= 0 and not SaveManager.start_save(world, backup))
	hud.slot_picker.select(index)
	hud.select_slot(index)
	assert(hud.save_button.disabled and not hud.load_button.disabled)
	hud.apply_slot_action(false)
	assert(player.health == 39)
	# Ein blockiertes temporäres Ziel darf den letzten Stand nicht verändern.
	var temp := SaveManager.slot_path(1) + ".tmp"
	assert(DirAccess.make_dir_absolute(temp) == OK)
	assert(SaveManager.start_save(world, 1))
	var failed = await SaveManager.save_finished
	assert(failed == [1, false] and not SaveManager.is_saving)
	assert(DirAccess.remove_absolute(temp) == OK)
	assert(SaveManager.read_slot(SaveManager.slot_path(1)).Player.health == 38)
	print("PASS backup rotation, recovery, isolation, failed write")
	event.keycode = KEY_ESCAPE
	world.get_viewport().push_input(event)
	await get_tree().process_frame
	assert(not get_tree().paused)
	await get_tree().physics_frame
	await get_tree().process_frame
	var frames := Engine.get_process_frames()
	var start := Time.get_ticks_usec()
	SaveManager.elapsed = SaveManager.AUTO_INTERVAL
	SaveManager._process(0.0)
	var capture_us := Time.get_ticks_usec() - start
	assert(SaveManager.is_saving)
	var success = await SaveManager.autosaved
	assert(success and Engine.get_process_frames() > frames)
	print("Auto save: main_us=",capture_us," total_us=",Time.get_ticks_usec()-start," frames=",Engine.get_process_frames()-frames)
	assert(SaveManager.read_slot(SaveManager.slot_path(stride)).Player.health == 11)
	print("PASS save_roundtrip")
	get_tree().quit()

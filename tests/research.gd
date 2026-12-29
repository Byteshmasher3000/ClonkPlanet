extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")

func _ready():
	call_deferred("run")

func run():
	var world = get_parent()
	var tech = world.research
	var builder = $"../BuildManager"
	var player = $"../Player"
	var depot = get_tree().get_first_node_in_group("warehouses")
	var dialog = $"../HUD".dialogs
	assert(tech.level == 1 and not tech.advance(player, 2))
	assert(get_tree().get_nodes_in_group("coal_power_plants").is_empty())
	var shop = get_tree().get_first_node_in_group("workshops")
	player.inside = shop
	assert(depot.change_stock(7, 2))
	shop.start_production(shop.Product.ZIEGEL)
	shop._process(2.0)
	assert(shop.hand_operation() and shop.production_timer == 3.0)
	shop._process(6.0)
	assert(not shop.production_active)
	player.inside = null
	dialog.open_build()
	var id = builder.BuildingType.BAND
	assert(dialog.list.get_children().filter(func(row): return row.get_meta("plan") == id).front().disabled)
	dialog.select_plan(id)
	assert(dialog.visible)
	dialog.research_button.pressed.emit()
	assert(dialog.researching)
	dialog.close()
	builder.selected_building = id
	builder.update_preview(player.position)
	assert(not builder.can_build and builder.status_text.contains("Stufe 3"))
	for target in range(2, 6):
		var cost = tech.COSTS[target-1]
		for item in cost:
			assert(depot.change_stock(item, cost[item]))
		var total = depot.get_total_stock()
		assert(not tech.advance(player, target+1) and depot.get_total_stock() == total)
		var key := InputEventKey.new()
		key.keycode = KEY_END
		key.pressed = true
		get_viewport().push_input(key)
		assert(dialog.researching and get_tree().paused)
		if target == 3 and DisplayServer.get_name() != "headless":
			for frame in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
			assert(get_viewport().get_texture().get_image().save_png("res://build/research.png") == OK)
		var button = dialog.list.get_child(target-1)
		assert(not button.disabled)
		button.pressed.emit()
		assert(tech.level == target and not tech.advance(player, target))
		assert(depot.get_total_stock() < total)
		dialog.close()
	$"../HUD".update_hotbar()
	assert($"../HUD".slots[1].get_node("Caption").text == "Bohrer")
	var state = Snapshot.capture(world)
	assert(state.research == 5 and Snapshot.validate(world, state))
	tech.level = 1
	assert(Snapshot.restore(world,state) and tech.level == 5)
	state.research = 6
	assert(not Snapshot.validate(world, state))
	state.erase("research")
	assert(Snapshot.restore(world,state) and tech.level == 4)
	print("PASS research")
	get_tree().quit()

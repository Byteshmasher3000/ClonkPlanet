extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")

func _ready():
	call_deferred("run")

const Factory = preload("res://buildings/factory.gd")
const Workshop = preload("res://buildings/workshop.gd")
const Goods = preload("res://gameplay/item.gd").ItemType

# Von abbaubaren Rohstoffen ausgehend, ohne Handel oder Startvorräte.
func check_progression(b, tech):
	var available := [Goods.HOLZ,Goods.STEIN,Goods.ERDE,Goods.KOHLE,Goods.EISEN,
		Goods.GOLD,Goods.SILBER,Goods.KUPFER,Goods.SCHWEFEL,Goods.SAND,Goods.SCHNEE,Goods.LEHM,Goods.KALKSTEIN,Goods.ZINNERZ,Goods.QUARZ,Goods.BAUXIT,Goods.DIAMANT,Goods.LITHIUM]
	var plans := {}
	var factories := [b.BuildingType.OFEN,b.BuildingType.SAEGEWERK,b.BuildingType.SCHMIEDE,b.BuildingType.RAFFINERIE,b.BuildingType.LABOR,b.BuildingType.ELEKTRONIK]
	for stage in range(1,tech.NAMES.size()+1):
		for material in tech.COSTS[stage-1]:
			assert(material in available, "Forschung %d braucht %d" % [stage,material])
		var previous := -1
		while previous != available.size()+plans.size():
			previous = available.size()+plans.size()
			for plan in b.PLANS:
				if b.required_level(plan) <= stage and b.PLANS[plan][1].keys().all(func(id): return id in available):
					plans[plan] = true
			if b.BuildingType.WERKSTATT in plans:
				for i in Workshop.OUTPUTS.size():
					if Workshop.OUTPUTS[i] not in available and Workshop.INPUTS[i].keys().all(func(id): return id in available):
						available.append(Workshop.OUTPUTS[i])
			for model in factories.size():
				if factories[model] not in plans:
					continue
				for i in Factory.RECIPES[model].size():
					var recipe = Factory.RECIPES[model][i]
					if recipe.has("oil") and (b.BuildingType.OELTANK not in plans or Goods.WASSERPUMPE not in available):
						continue
					if Factory.recipe_level(model,i) <= stage and recipe.output not in available and recipe.inputs.keys().all(func(id): return id in available):
						available.append(recipe.output)
		for plan in b.BuildingType.values():
			assert(plan in b.PLANS)
			if b.required_level(plan) <= stage:
				assert(plan in plans,b.PLANS[plan][0])
		for device in b.DEVICES:
			if b.device_level(device) <= stage:
				for material in b.DEVICES[device]:
					assert(material in available)
	print("PASS progression ",plans.size()," plans, ",b.DEVICES.size()," devices")

func run():
	var world = get_parent()
	var tech = world.research
	var builder = $"../BuildManager"
	check_progression(builder,tech)
	var player = $"../Player"
	var depot = get_tree().get_first_node_in_group("warehouses")
	var dialog = $"../HUD".dialogs
	assert(tech.level == 1 and not tech.advance(player, 2))
	assert(get_tree().get_nodes_in_group("coal_power_plants").is_empty())
	var shop = get_tree().get_first_node_in_group("workshops")
	var rooms = $"../HUD".rooms
	player.position = shop.position
	rooms.enter()
	assert(player.inside == shop and rooms.kind == "workshops")
	assert(depot.change_stock(7, 2))
	for frame in 4:
		await get_tree().process_frame
	assert(rooms.recipe_scroll.get_global_rect().encloses(rooms.keys[KEY_I].get_global_rect()))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
		get_viewport().get_texture().get_image().save_png("res://build/workshop.png")
	var make := InputEventKey.new()
	make.keycode = KEY_I
	make.pressed = true
	get_viewport().push_input(make)
	shop._process(2.0)
	rooms.refresh(shop)
	assert(rooms.activity.visible and absf(rooms.activity.value - shop.get_progress()) < 0.001)
	assert(shop.hand_operation() and shop.production_timer == 3.0)
	shop._process(6.0)
	assert(not shop.production_active)
	rooms.refresh(shop)
	assert(rooms.activity.value == 0.0)
	assert(player.count_items(Goods.ZIEGEL) == 2)
	rooms.leave()
	var wind_plan = builder.BuildingType.WINDRAD
	assert(builder.required_level(wind_plan) == 1)
	assert(depot.change_stock(Goods.HOLZ,5) and depot.change_stock(Goods.STEIN,3))
	builder.selected_building = wind_plan
	builder.preview_x = 575
	builder.can_build = true
	builder.place_building()
	var wind = get_tree().get_first_node_in_group("wind_turbines")
	assert(wind and depot.get_total_stock() == 0)
	assert(wind.level == 1)
	var legacy = Snapshot.capture_fields(wind,"wind_turbine")
	legacy.erase("level")
	assert(Snapshot.valid_fields(wind,"wind_turbine",legacy) and legacy.level == 1)
	var nature = world.get_node("Nature")
	var prior_wind = nature.wind
	nature.wind = 0.0
	wind._physics_process(5.0)
	assert(wind.current_power >= 36 and wind.current_power <= 60)
	var calm = wind.current_power
	nature.wind = 2.0
	wind._physics_process(5.0)
	assert(wind.current_power > calm and wind.current_power <= 100)
	nature.wind = prior_wind
	wind._physics_process(0.1)
	var cables = $"../CableManager"
	player.position = wind.position
	cables.connect_cable(cables.get_connection_position(wind))
	assert(cables.selected_connection == wind)
	player.position = shop.position
	cables.connect_cable(cables.get_connection_position(shop))
	assert(cables.cables.size() == 1 and not cables.selected_connection)
	assert(depot.change_stock(Goods.HOLZ,1))
	shop.start_production(shop.Product.BRETTER)
	assert(shop.production_powered)
	shop._process(3.0)
	assert(player.count_items(Goods.BRETT) == 2)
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
	for target in range(2, 8):
		if target in [3,5]:
			for item in wind.COST[wind.level-1]:
				assert(depot.change_stock(item,wind.COST[wind.level-1][item]))
			var stock_before = depot.get_total_stock()
			preload("res://buildings/expansion.gd").upgrade(wind)
			assert(depot.get_total_stock() == stock_before)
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
		if target in [3,5]:
			player.position = wind.position
			rooms.enter()
			rooms.upgrade.pressed.emit()
			assert(not rooms.confirm_upgrade.disabled)
			var before = wind.current_power
			rooms.confirm_upgrade.pressed.emit()
			assert(wind.level == (2 if target == 3 else 3) and wind.current_power > before)
			assert(cables.cables.size() == 1)
			rooms.leave()
			player.position = shop.position
	$"../HUD".update_hotbar()
	assert($"../HUD".slots[1].get_node("Caption").text == "Bohrer")
	depot.level = 2
	for goods_id in range(Goods.LEHM, Goods.BIOPAKET+1):
		assert(depot.change_stock(goods_id,1) and depot.get_stock(goods_id) == 1)
		assert(world.market.BASE.has(goods_id))
	var legacy_depot = Snapshot.capture_fields(depot,"warehouse")
	legacy_depot.erase("industry_stock")
	assert(Snapshot.valid_fields(depot,"warehouse",legacy_depot) and legacy_depot.industry_stock.size() == 35)
	var state = Snapshot.capture(world)
	assert(state.research == 7 and Snapshot.validate(world, state))
	tech.level = 1
	assert(Snapshot.restore(world,state) and tech.level == 7)
	assert(get_tree().get_first_node_in_group("warehouses").get_stock(Goods.STAHLROHR) == 1)
	assert(get_tree().get_first_node_in_group("wind_turbines").level == 3)
	state.research = 8
	assert(not Snapshot.validate(world, state))
	state.erase("research")
	assert(Snapshot.restore(world,state) and tech.level == 4)
	print("PASS research")
	get_tree().quit()

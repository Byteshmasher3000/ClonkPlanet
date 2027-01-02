extends Node

func _ready():
	call_deferred("run")

func press(code):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	get_viewport().push_input(event)

func run():
	get_parent().research.level = 4
	Bindings.settings_path = "user://test_menus.cfg"
	Bindings.mapping.clear()
	var world = get_parent()
	var hud = world.get_node("HUD")
	hud.open_menu()
	hud.journal.open(3)
	var guide = hud.journal.materials
	assert(guide.visible and guide.list.item_count == guide.ids.size())
	for id in guide.ids:
		assert(guide.SOURCES.has(id) or not guide.recipes[id].is_empty(),str(id))
		guide.display(id)
	guide.search.text = "öl"
	guide.refresh()
	assert(guide.list.item_count == 1 and guide.info.text.contains("Öltank"))
	guide.search.text = "eisenbarren"
	guide.refresh()
	assert(guide.list.item_count == 1 and guide.info.text.contains("Schmelzofen"))
	guide.info.meta_clicked.emit("9")
	assert(guide.info.text.contains("690") and guide.search.text.is_empty())
	press(KEY_ESCAPE)
	assert(hud.save_menu.visible and get_tree().paused)
	hud.close_save_menu()
	var rooms = hud.rooms
	var dialog = hud.dialogs
	var builder = rooms.builder
	press(KEY_B)
	assert(dialog.visible and get_tree().paused)
	assert(dialog.list.get_child_count() == builder.PLANS.size())
	var mast = dialog.list.get_children().filter(func(b): return b.get_meta("plan") == builder.BuildingType.STROMMAST).front()
	assert(mast.icon != null)
	dialog.category.select(2)
	dialog.search.text = "mast"
	dialog.filter_plans()
	assert(mast.visible and dialog.list.get_children().filter(func(b): return b.visible).size() == 1)
	dialog.category.select(3)
	dialog.filter_plans()
	assert(not mast.visible)
	dialog.category.select(2)
	dialog.filter_plans()
	mast.pressed.emit()
	assert(builder.selected_building == builder.BuildingType.STROMMAST)
	press(KEY_ESCAPE)
	press(KEY_B)
	dialog.list.get_children().filter(func(b): return b.get_meta("plan") == builder.BuildingType.WERKSTATT).front().pressed.emit()
	assert(builder.build_mode and builder.selected_building == builder.BuildingType.WERKSTATT and not get_tree().paused)
	press(KEY_ESCAPE)
	assert(not builder.build_mode and not get_tree().paused)
	press(KEY_ESCAPE)
	assert(hud.save_menu.visible and get_tree().paused)
	dialog.open_keys()
	dialog.rows[KEY_B].pressed.emit()
	press(KEY_R)
	Bindings.mapping.clear()
	Bindings.load_keys()
	assert(Bindings.caption(KEY_B) == "R" and Bindings.caption(KEY_R) == "B")
	press(KEY_ESCAPE)
	assert(hud.save_menu.visible)
	hud.close_save_menu()
	press(KEY_R)
	assert(dialog.visible)
	dialog.close()
	assert(Bindings.assign(KEY_B, KEY_B))
	var depot = get_tree().get_first_node_in_group("warehouses")
	hud.player.global_position = depot.global_position
	depot.change_stock(2, 1)
	rooms.enter()
	assert(rooms.kind == "warehouses")
	var before = depot.get_stock(2)
	rooms.room_search.text = "Gold"
	rooms.refresh(depot)
	assert(not rooms.keys[KEY_C].visible)
	rooms.room_search.text = "holz"
	rooms.refresh(depot)
	assert(rooms.keys[KEY_C].visible)
	rooms.room_search.clear()
	rooms.refresh(depot)
	rooms.keys[KEY_C].pressed.emit()
	assert(depot.get_stock(2) == before - 1)
	rooms.deposits[2].pressed.emit()
	assert(depot.get_stock(2) == before)
	rooms.leave()
	var shop = get_tree().get_first_node_in_group("workshops")
	hud.player.global_position = shop.global_position
	rooms.enter()
	rooms.refresh(shop)
	assert(rooms.keys[KEY_U].text.contains("Holz") and rooms.keys[KEY_U].text.contains("OK"))
	assert(rooms.keys[KEY_F6].text.contains("Brett") and rooms.keys[KEY_F6].text.contains("Stein"))
	assert(rooms.ingredient_line("Stein",1,3) == "Stein 1/3 · fehlt 2")
	rooms.keys[KEY_U].pressed.emit()
	assert(shop.production_active)
	print("MENUS OK")
	get_tree().quit()

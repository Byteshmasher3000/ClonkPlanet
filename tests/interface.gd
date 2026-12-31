extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	call_deferred("run")

func capture(label: String):
	for f in 3:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
		assert(get_viewport().get_texture().get_image().save_png("res://build/ui_"+label+".png")==OK)

func mouse(point: Vector2, key: int, pressed: bool):
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = key
	event.pressed = pressed
	get_viewport().push_input(event,true)

func run():
	var world = get_parent()
	var hud = $"../HUD"
	var journal = hud.journal
	var rooms = hud.rooms
	var p = hud.player
	hud.open_menu()
	journal.open(2)
	await capture("guide")
	journal.begin()
	p.position.x += 40
	journal._process(0.1)
	assert(journal.step == 1)
	for id in [2,0,9,10,6,3,7,21,24,11]:
		var item = world.spawn_item(id,p.position)
		item.stack_count = 1+id
		assert(p.store_item(item))
	p.select_hand(0)
	rooms.toggle_pack()
	journal._process(0.1)
	assert(journal.step == 2)
	await capture("pack")
	rooms.bag_search.text = "holz"
	rooms.refresh_pack()
	assert(rooms.cells[0].modulate.a == 1 and rooms.cells[1].modulate.a < 1)
	rooms.bag_search.clear()
	rooms.refresh_pack()
	assert(rooms.cells[1].modulate.a == 1)
	var old = p.inventory[0]
	var from: Vector2 = rooms.cells[0].get_global_rect().get_center()
	var to: Vector2 = rooms.cells[12].get_global_rect().get_center()
	mouse(from,MOUSE_BUTTON_LEFT,true)
	for pos in [from+Vector2(18,0),to]:
		var motion := InputEventMouseMotion.new()
		motion.position = pos
		motion.relative = pos-from
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(motion,true)
		await get_tree().process_frame
	mouse(to,MOUSE_BUTTON_LEFT,false)
	assert(rooms.bag.visible and p.hand == 12 and p.inventory[12] == old)
	rooms.drop_stack(Vector2.ZERO,{source=12,item=old},1)
	assert(p.hand == 1 and p.inventory[12].item_type==0)
	var other = world.spawn_item(2,p.position)
	other.pick_up(p)
	p.inventory[0] = other
	rooms.drop_stack(Vector2.ZERO,{source=1,item=old},0)
	assert(p.hand==0 and p.inventory[0].stack_count==4)
	var held = p.carried_item
	var before: Array = p.inventory.duplicate()
	rooms.sort_button.pressed.emit()
	assert(p.carried_item == held and held.stack_count == 4)
	assert(before.size() == p.inventory.size())
	for item in before:
		assert(p.inventory.count(item) == before.count(item))
	for i in range(1, p.inventory.size()):
		if p.inventory[i]:
			assert(p.inventory[i-1] and rooms.ITEMS[p.inventory[i-1].item_type] <= rooms.ITEMS[p.inventory[i].item_type])
	await capture("sorted")
	assert(hud.occupied_slots == p.inventory.size() - p.inventory.count(null))
	rooms.toggle_pack()
	for index in [1,2,3,4,5,0]:
		var center: Vector2 = hud.slots[index].get_global_rect().get_center()
		mouse(center,MOUSE_BUTTON_LEFT,true)
		mouse(center,MOUSE_BUTTON_LEFT,false)
		assert(p.selected_slot == index and hud.selected_slot == index and p.hand == -1)
	hud.dialogs.open_build()
	journal._process(0.1)
	assert(journal.step == 3)
	await capture("plans")
	hud.dialogs.search.text = "xyz123"
	hud.dialogs.filter_plans()
	assert("Filter" in hud.dialogs.hint.text)
	hud.dialogs.search.text = ""
	hud.dialogs.unlocked.button_pressed = true
	for plan in hud.dialogs.list.get_children():
		assert(plan.visible == (not plan.disabled), str(plan.text," ",plan.visible," ",plan.disabled))
	hud.dialogs.close()
	hud.dialogs.open_research()
	journal._process(0.1)
	hud.dialogs.close()
	assert(journal.step == 4)
	for expected in [false,true]:
		mouse(hud.minimap.get_global_rect().get_center(),MOUSE_BUTTON_RIGHT,true)
		mouse(hud.minimap.get_global_rect().get_center(),MOUSE_BUTTON_RIGHT,false)
		assert(hud.minimap.show_buildings == expected and not journal.visible)
	mouse(hud.minimap.get_global_rect().get_center(),MOUSE_BUTTON_LEFT,true)
	await get_tree().process_frame
	assert(journal.visible)
	await get_tree().process_frame
	var point: Vector2 = journal.chart.get_global_rect().get_center()
	mouse(point,MOUSE_BUTTON_LEFT,true)
	mouse(point,MOUSE_BUTTON_LEFT,false)
	assert(journal.pins.size()==1 and journal.step==5)
	mouse(point,MOUSE_BUTTON_WHEEL_UP,true)
	assert(journal.zoom>1)
	var start: Vector2 = journal.focus
	mouse(point,MOUSE_BUTTON_LEFT,true)
	var pan := InputEventMouseMotion.new()
	pan.position = point+Vector2(0,40)
	pan.relative = Vector2(0,40)
	pan.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(pan,true)
	mouse(pan.position,MOUSE_BUTTON_LEFT,false)
	assert(start != journal.focus and journal.pins.size()==1)
	mouse(pan.position,MOUSE_BUTTON_RIGHT,true)
	assert(journal.pins.is_empty())
	mouse(point,MOUSE_BUTTON_LEFT,true)
	mouse(point,MOUSE_BUTTON_LEFT,false)
	assert(journal.pins.size()==1)
	await capture("map")
	var shop = get_tree().get_first_node_in_group("workshops")
	shop.production_type = shop.Product.BRETTER
	shop.finish_production()
	assert(journal.produced["Brett"] == 2)
	journal.record("Getreide",12)
	journal.record("Eisenbarren",6)
	journal.earned = 78
	journal.spent = 32
	journal.show_page(1)
	await capture("stats")
	journal.close()
	var state = Snapshot.capture(world)
	assert(Snapshot.validate(world,state))
	journal.restore({})
	assert(Snapshot.restore(world,state))
	assert(journal.step==5 and journal.pins.size()==1 and journal.earned==78)
	print("PASS interface")
	get_tree().quit()

extends Node

const Snapshot = preload("res://persistence/world_snapshot.gd")
func _ready():
	call_deferred("run")

func capture(label: String):
	if DisplayServer.get_name() == "headless":
		return
	var camera = $"../Player/Camera2D"
	camera.reset_smoothing()
	camera.force_update_scroll()
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://build")
	DirAccess.make_dir_recursive_absolute(dir)
	assert(get_viewport().get_texture().get_image().save_png(dir+"/combat_"+label+".png") == OK)

func run():
	get_parent().research.level = 4
	var world = get_parent()
	var combat = world.combat
	var p = $"../Player"
	var n = $"../Nature"
	var manager = $"../BuildingManager"
	var builder = $"../BuildManager"
	var hud = $"../HUD"
	var depot = get_tree().get_first_node_in_group("warehouses")
	assert(combat.peaceful)
	# Die Verteidigung zwischen Startwerkstatt und erstem Dorf platzieren.
	# Der frühere Aufbau bei x=1500 konnte zufällig ein Dorf überdecken.
	var base := Vector2(810,245)
	for x in range(int(base.x)-350,int(base.x)+350):
		for y in range(245,510):
			n.terrain.set_terrain_material(x,y,n.Ground.GRAS if y == 245 else n.Ground.ERDE)
	for tree in get_tree().get_nodes_in_group("trees"):
		if absf(tree.position.x-base.x)<330:
			tree.queue_free()
	p.position = base
	p.get_node("Camera2D").zoom = Vector2.ONE*2.15
	hud.open_menu()
	assert(hud.peace_toggle.button_pressed)
	hud.peace_toggle.button_pressed = false
	hud.close_save_menu()
	assert(not combat.peaceful)
	hud.rooms.show_crafting()
	for i in 4:
		for id in combat.COST[i]:
			assert(depot.change_stock(id,combat.COST[i][id]))
		hud.rooms.refresh_crafting()
		hud.rooms.gear_rows[i].pressed.emit()
		assert(combat.gear[i])
	hud.rooms.refresh_crafting()
	await capture("gear")
	hud.rooms.toggle_pack()
	var defenses := []
	for i in 3:
		p.position = base + Vector2([-152,-80,-25][i],0)
		builder.selected_building = builder.BuildingType.WACHTURM+i
		for id in builder.costs():
			assert(depot.change_stock(id,builder.costs()[id]))
		builder.update_preview(p.position)
		assert(builder.can_build,builder.status_text)
		builder.place_building()
		var defense = get_tree().get_nodes_in_group("defenses").back()
		assert(defense.model == i and manager.plan_id(defense) == builder.selected_building)
		defenses.append(defense)
	manager.register_buildings()
	p.position = base
	var wall = defenses[1]
	combat.spawn(0,wall.position-Vector2(12,0))
	var raider = combat.foes[0]
	raider.cool = 0.0
	combat.advance(raider,0.04,[p],defenses)
	assert(manager.building_states[wall].health < 240 and raider.pos.x < wall.position.x)
	combat.defend(0.1,defenses)
	assert(combat.shots.size() == 1)
	for i in 10:
		combat.move_shots(0.04)
	assert(raider.hp < 48)
	combat.foes.clear()
	combat.spawn(0,defenses[2].position)
	combat.defend(0.1,defenses)
	assert(combat.foes[0].hp == 10)
	combat.foes.clear()
	combat.spawn(1,base+Vector2(20,0))
	combat.attack(p,0,Vector2.RIGHT,false)
	assert(combat.foes[0].hp == 34)
	combat.attack(p,0,Vector2.RIGHT,true)
	combat.move_shots(0.06)
	assert(combat.foes[0].hp == 7)
	p.invulnerable_timer = 0.0
	combat.guarding[0] = true
	combat.hurt(p,0,combat.foes[0])
	assert(p.health == 97)
	combat.foes.clear()
	n.hour = 22.0
	combat.send_wave()
	assert(combat.foes.size() == 3 and combat.foes[0].kind == combat.BAT)
	n.hour = 10.0
	combat.advance(combat.foes[0],0.04,[p],defenses)
	assert(combat.foes[0].hp == 0)
	combat.foes.clear()
	combat.send_wave()
	assert(combat.foes.size() == 3 and combat.foes[0].kind == combat.RAIDER)
	combat.spawn(1,base+Vector2(60,0))
	combat.spawn(3,base+Vector2(110,0))
	combat.foes[4].charge = 0.6
	combat.spawn(2,base+Vector2(182,-33))
	p.invulnerable_timer = 0.0
	n.hour = 20.0
	combat.guarding[0] = false
	for i in 3:
		combat.foes[i].pos.x = base.x-216+i*25
	combat.time = 1.5
	combat.set_physics_process(false)
	combat.attack(p,0,Vector2.RIGHT,false)
	combat.queue_redraw()
	await capture("battle")
	var state = Snapshot.capture(world)
	assert(Snapshot.restore(world,state))
	assert(combat.foes.size() == 6 and combat.gear[3] and not combat.peaceful)
	var boss = combat.foes[4]
	p.invulnerable_timer = 0.0
	combat.advance(boss,0.7,[p],[])
	assert(p.health == 97 and boss.charge == 0)
	boss.pos = p.position+Vector2(32,0)
	boss.cool = 0.0
	combat.advance(boss,0.05,[p],[])
	assert(boss.charge > 1 and p.health == 97)
	combat.advance(boss,1.2,[p],[])
	assert(p.health < 97)
	var coins = world.market.coins
	combat.hit(combat.foes[4],350)
	assert(world.market.coins == coins+55)
	combat.foes.clear()
	combat.wave = 5
	combat.send_wave()
	assert(combat.foes.size() == 3 and combat.foes[0].kind == combat.CAPTAIN and combat.foes[1].kind == combat.RAIDER)
	combat.set_peaceful(true)
	combat.spawn(0,base)
	assert(combat.foes.is_empty() and combat.shots.is_empty() and combat.gear[0])
	state.erase("combat")
	assert(Snapshot.restore(world,state))
	assert(combat.peaceful and not combat.gear[0])
	print("PASS combat")
	get_tree().quit()

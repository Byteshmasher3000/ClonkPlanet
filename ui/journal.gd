extends CanvasLayer

const Pages = preload("res://environment/terrain_pages.gd")
const EXTENT := Vector2(Pages.WIDTH,Pages.HEIGHT)
const GOLD := Color("#ffd079")
const MINT := Color("#79e1bf")
const STEPS := ["Gehe mit %s oder %s ein Stück.", "Öffne dein Inventar mit %s.", "Schließe das Inventar und öffne mit %s die Baupläne.", "Schließe den Baukatalog und öffne mit Ende die Forschung.", "Klicke auf die Minikarte und setze eine Markierung.", "Geschafft! Zum Ausblenden klicken."]
var pins := []
var detail := {}
var produced := {}
var earned := 0
var spent := 0
var step := -1
var start_x := 0.0
var page := 0
var zoom := 1.0
var focus := Vector2(0.5,0.5)
var dragging := false
var down := Vector2.ZERO
var moved := false
var return_menu := false
var chart := Control.new()
var content := VBoxContainer.new()
var footer := Label.new()
var reminder := Button.new()
var tabs := []
var materials := preload("res://ui/materials.gd").new()
var scroll := ScrollContainer.new()
@onready var hud = get_parent()
@onready var world = hud.get_parent()

func button(parent, text: String, action: Callable):
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	hud.style_button(b)
	b.custom_minimum_size.y = 36
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	b.pressed.connect(action)
	return b

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	layer = 112
	hide()
	var shade := ColorRect.new()
	shade.color = Color("#07121bee")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",hud.surface())
	shade.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 16
	frame.offset_top = 16
	frame.offset_bottom = -16
	frame.offset_right = -16
	var margin := MarginContainer.new()
	frame.add_child(margin)
	for side in ["top","left","right","bottom"]:
		margin.add_theme_constant_override("margin_"+side,12)
	var col := VBoxContainer.new()
	margin.add_child(col)
	col.add_theme_constant_override("separation",10)
	var nav := HBoxContainer.new()
	col.add_child(nav)
	for name_text in ["Weltkarte","Statistik","Tutorial","Materialien","Grafik & Leistung"]:
		tabs.append(button(nav,name_text,show_page.bind(tabs.size())))
	button(nav,"Zurück · Esc",close)
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart.clip_contents = true
	chart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chart.draw.connect(draw_map)
	chart.gui_input.connect(map_input)
	chart.resized.connect(chart.queue_redraw)
	col.add_child(chart)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",8)
	scroll.add_child(content)
	col.add_child(scroll)
	col.add_child(materials)
	materials.hide()
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_theme_color_override("font_color",GOLD)
	col.add_child(footer)
	hud.add_child(reminder)
	hud.style_button(reminder)
	reminder.hide()
	reminder.focus_mode = Control.FOCUS_NONE
	reminder.add_theme_font_size_override("font_size",13)
	reminder.pressed.connect(func():
		if step == 5:
			step = -1
		else:
			open(2)
	)

func open(index := 0):
	if visible or hud.rooms.active or hud.player.inventory_open or hud.dialogs.visible or world.get_node("Coop").joining:
		return
	return_menu = hud.save_menu.visible
	if get_tree().paused and not return_menu:
		return
	hud.save_menu.hide()
	hud.fingers.clear()
	hud.update_movement()
	get_tree().paused = true
	show()
	show_page(index)

func close():
	hide()
	dragging = false
	if return_menu:
		hud.save_menu.show()
	else:
		get_tree().paused = false

func _input(event):
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

func line(text: String, highlight := false):
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color",GOLD if highlight else Color("#e0eaf0"))
	l.add_theme_font_size_override("font_size",19 if highlight else 15)
	content.add_child(l)

func show_page(index: int):
	page = index
	dragging = false
	for i in tabs.size():
		tabs[i].add_theme_color_override("font_color",GOLD if i == index else Color.WHITE)
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	chart.visible = page == 0
	scroll.visible = page in [1,2,4]
	materials.visible = page == 3
	match page:
		0:
			detail.clear()
			hud.minimap.refresh()
			chart.queue_redraw()
			map_hint()
		1: statistics()
		4: hud.power_saver.build_page(self)
		3:
			materials.open(hud.rooms.builder)
			footer.text = "Zutaten und Produkte anklicken, um ihre Einträge zu öffnen. Mengen ohne Forschungsboni."
		2:
			line("Erste Schritte",true)
			for i in STEPS.size()-1:
				line(("✓  " if step > i else "→  " if step == i else "     ")+instruction(i),step == i)
			if step >= 0 and step < 5:
				button(content,"Aufgabe fortsetzen",play)
				button(content,"Tutorial beenden",stop)
			else:
				button(content,"Neu beginnen" if step == 5 else "Tutorial starten",begin)
				if step==5:
					button(content,"Hinweis ausblenden",stop)
			footer.text = "Das Tutorial prüft deine Aktionen direkt im Spiel."

func statistics():
	var storage := 0
	var capacity := 0
	for depot in get_tree().get_nodes_in_group("warehouses"):
		storage += depot.get_total_stock()
		capacity += depot.CAPACITY
	var staff := 0
	var bread := 0
	for home in get_tree().get_nodes_in_group("homes"):
		staff += home.staff.size()
		bread += home.bread
	line("Wirtschaft   ·   %d Münzen" % world.market.coins,true)
	line("Handelserlöse und Aufträge   +%d     /     Einkäufe   −%d     /     Handelssaldo   %+d" % [earned,spent,earned-spent])
	line("Lager   %d / %d     ·     Beschäftigte   %d     ·     Brot im Vorrat   %d" % [storage,capacity,staff,bread])
	content.add_child(HSeparator.new())
	var plants := get_tree().get_nodes_in_group("factories")+get_tree().get_nodes_in_group("workshops")
	var running := plants.filter(func(p): return p.production_active).size()
	line("Produktion   ·   %d von %d Betrieben aktiv" % [running,plants.size()],true)
	var ids := produced.keys()
	ids.sort_custom(func(a,b): return produced[a]>produced[b])
	if ids.is_empty():
		line("Sobald ein Betrieb Waren fertigstellt, erscheint hier die produzierte Menge.")
	for id in ids:
		var bar := ProgressBar.new()
		bar.max_value = produced[ids[0]]
		bar.value = produced[id]
		bar.show_percentage = false
		bar.custom_minimum_size.y = 9
		hud.style_track(bar)
		var fill := StyleBoxFlat.new()
		fill.bg_color = MINT
		bar.add_theme_stylebox_override("fill",fill)
		line("%s    × %d" % [id,produced[id]])
		content.add_child(bar)
	footer.text = "Gesamtwerte seit Beginn der Aufzeichnung in dieser Welt."

func instruction(i: int) -> String:
	match i:
		0: return STEPS[i] % [Bindings.caption(KEY_A),Bindings.caption(KEY_D)]
		1: return STEPS[i] % Bindings.caption(KEY_TAB)
		2: return STEPS[i] % Bindings.caption(KEY_B)
	return STEPS[i]

func begin():
	step = 0
	start_x = hud.player.position.x
	play()

func play():
	return_menu = false
	close()

func stop():
	step = -1
	play()

func _process(_delta):
	if step < 0 or world.get_node("Coop").joining:
		reminder.hide()
		return
	match step:
		0:
			if absf(hud.player.position.x-start_x) > 24: step = 1
		1:
			if hud.rooms.bag.visible: step = 2
		2:
			if hud.dialogs.visible and not hud.dialogs.editing: step = 3
		3:
			if hud.dialogs.researching: step = 4
	reminder.visible = not get_tree().paused and not hud.rooms.bag.visible and not hud.rooms.active
	var text := ("Tutorial %d/5 · " % (step+1) if step<5 else "")+instruction(step)
	if reminder.text != text:
		reminder.text = text
		reminder.reset_size()
	reminder.position = Vector2((get_viewport().get_visible_rect().size.x-reminder.size.x)/2,126)

func map_rect() -> Rect2:
	var span := EXTENT*minf(chart.size.x/EXTENT.x,chart.size.y/EXTENT.y)*zoom
	var border := (chart.size*0.5/span.max(Vector2.ONE)).min(Vector2.ONE*0.5)
	focus = focus.clamp(border,Vector2.ONE-border)
	return Rect2(chart.size*0.5-focus*span,span)

func map_hint():
	footer.text = "Mausrad · Zoom %.1f×     Ziehen · Verschieben     Klick · Pin setzen     Rechtsklick · Entfernen     %d/32" % [zoom,pins.size()]

	if world.research.has("tele"):
		footer.text += " · Umschalt + Klick auf blaues Lager für Schnellreise"

func jump_to_depot(point: Vector2, area: Rect2):
	var player = hud.player
	var coop = world.get_node("Coop")
	if player.is_dead or player.inside or coop.joining or coop.hosting or world.get_node("BuildManager").build_mode:
		footer.text = "Schnellreise nur zu Fuß im Einzelspiel"
		return
	for cart in get_tree().get_nodes_in_group("carts"):
		if cart.riding() or cart.grabbed:
			footer.text = "Fahrzeug zuerst verlassen und loslassen"
			return
	var best := 15.0
	var depot
	for site in get_tree().get_nodes_in_group("warehouses"):
		var distance := point.distance_to(area.position+site.position/EXTENT*area.size)
		if distance < best and not site.is_queued_for_deletion():
			best = distance
			depot = site
	if not depot:
		footer.text = "Blaues Lager auf der Karte auswählen"
		return
	if player.collides(depot.position):
		footer.text = "Lagerzugang blockiert"
		return
	world.industry.travel(depot.position)
	close()

func map_input(event):
	var area := map_rect()
	if event is InputEventMouseMotion and dragging:
		if event.position.distance_to(down)>4:
			moved = true
		if moved:
			focus -= event.relative/area.size
			chart.queue_redraw()
		return
	if not event is InputEventMouseButton:
		return
	var uv: Vector2 = (event.position-area.position)/area.size
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and event.shift_pressed and world.research.has("tele"):
			jump_to_depot(event.position,area)
			return
		if not event.pressed and not dragging:
			return
		dragging = event.pressed
		if dragging:
			down = event.position
			moved = false
		elif not moved and area.has_point(event.position) and pins.size()<32:
			pins.append(uv*EXTENT)
			if step == 4:
				step = 5
				footer.text = instruction(step)
			hud.minimap.queue_redraw()
	elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		for i in range(pins.size()-1,-1,-1):
			if event.position.distance_to(area.position+pins[i]/EXTENT*area.size)<18:
				pins.remove_at(i)
				hud.minimap.queue_redraw()
				break
	elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var before := zoom
		zoom = clampf(zoom*(1.3 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1/1.3),1,48)
		focus = uv-(uv-focus)*before/zoom
	map_hint()
	chart.queue_redraw()

func map_tile(key: Vector2i) -> ImageTexture:
	var terrain = world.terrain
	var side: int = terrain.CHUNK_SIZE
	var data: PackedByteArray = terrain.materials.page(key)
	var image := Image.create_empty(side/4,side/4,false,Image.FORMAT_RGBA8)
	for y in range(0,side,4):
		for x in range(0,side,4):
			var gx := mini(terrain.WIDTH-1,key.x*side+x)
			var kind := data[y*side+x]
			image.set_pixel(x/4,y/4,terrain.material_base_color(kind,gx,key.y*side+y) if kind else Color("#20364a"))
	return ImageTexture.create_from_image(image)

func draw_map():
	var area := map_rect()
	chart.draw_rect(Rect2(Vector2.ZERO,chart.size),Color("#091925"))
	chart.draw_rect(area,Color("#20364a"))
	var terrain = world.terrain
	var water = world.get_node("Water")
	var visible_area := area.intersection(Rect2(Vector2.ZERO,chart.size))
	var scale := area.size / EXTENT
	chart.draw_texture_rect(hud.minimap.map_texture,area,false)
	# Beim Hineinzoomen nur die sichtbaren Kacheln feiner auflösen.
	var tile: int = terrain.CHUNK_SIZE
	if scale.x*tile >= 36:
		var first := Vector2i(((visible_area.position-area.position)/scale/tile).floor()).max(Vector2i.ZERO)
		var last := Vector2i(((visible_area.end-area.position)/scale/tile).ceil())
		var visible_keys := {}
		for y in range(first.y,last.y):
			for x in range(first.x,last.x):
				var key := Vector2i(x,y)
				if x*tile >= terrain.WIDTH or y*tile >= terrain.HEIGHT:
					continue
				if not detail.has(key):
					detail[key] = map_tile(key)
				visible_keys[key] = detail[key]
				var start := area.position+Vector2(key)*tile*scale
				var bounds := Rect2(start,(area.end-start).min(Vector2.ONE*tile*scale))
				var region := Rect2(Vector2.ZERO,bounds.size/scale)
				chart.draw_texture_rect_region(detail[key],bounds,Rect2(Vector2.ZERO,region.size/4))
				if water.chunk_textures.has(key):
					region.position.y = water.DEPTH_ROWS
					chart.draw_texture_rect_region(water.chunk_textures[key],bounds,region,Color("#42b6ff"))
		detail = visible_keys
	var view := Rect2((visible_area.position-area.position)/scale,visible_area.size/scale)
	for bucket in hud.minimap.nature.visible_fluids(view):
		for point in bucket:
			var pt: Vector2 = area.position+Vector2(point)*scale
			if visible_area.has_point(pt):
				chart.draw_rect(Rect2(pt,scale.max(Vector2.ONE)),Color("#ff6536") if hud.minimap.nature.fluids[point]==hud.minimap.nature.LAVA else Color("#211935"))
	for b in get_tree().get_nodes_in_group("buildings"):
		var loc: Vector2 = area.position+b.position/EXTENT*area.size
		chart.draw_rect(Rect2(loc-Vector2(3,3),Vector2(6,6)),GOLD)
	if world.research.has("tele"):
		for depot in get_tree().get_nodes_in_group("warehouses"):
			chart.draw_circle(area.position+depot.position/EXTENT*area.size,6,Color("#52baff"))
	for i in pins.size():
		var p: Vector2 = area.position+pins[i]/EXTENT*area.size
		chart.draw_circle(p,10,Color("#e85740"))
		chart.draw_string(ThemeDB.fallback_font,p-Vector2(9,-4),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,18,12,Color.WHITE)
	var hero: Vector2 = area.position+hud.player.position/EXTENT*area.size
	chart.draw_circle(hero,6,MINT)
	chart.draw_arc(hero,9,0,TAU,24,Color.WHITE,2)
	chart.draw_rect(Rect2(4,chart.size.y-31,290,27),Color("#091925d0"))
	chart.draw_string(ThemeDB.fallback_font,Vector2(10,chart.size.y-12),"Du · Grün     Gebäude · Gold     Pins · Rot",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)

func record(product: String, amount: int):
	produced[product] = produced.get(product,0)+amount

func snapshot() -> Dictionary:
	return {discoveries=hud.finds.discovered.keys(),pins=pins.duplicate(),produced=produced.duplicate(),earned=earned,spent=spent,step=step,start_x=start_x}

func valid(data) -> bool:
	if not data is Dictionary or data.is_empty():
		return data is Dictionary
	var ids = data.get("discoveries",[])
	if not ids is Array or ids.size() > hud.finds.INFO.size():
		return false
	for id in ids:
		if not id is int or not hud.finds.INFO.has(id):
			return false
	if not data.get("pins") is Array or data.pins.size()>32 or not data.pins.all(func(p): return p is Vector2 and Rect2(Vector2.ZERO,EXTENT).has_point(p)):
		return false
	if not data.get("produced") is Dictionary or data.produced.size()>64:
		return false
	for id in data.produced:
		if not id is String or not data.produced[id] is int or data.produced[id]<0:
			return false
	return data.get("earned") is int and data.earned>=0 and data.get("spent") is int and data.spent>=0 and data.get("step") in range(-1,6) and data.get("start_x") is float and is_finite(data.start_x)

func restore(data: Dictionary):
	hud.finds.restore(data.get("discoveries",[]))
	pins = data.get("pins",[]).duplicate()
	produced = data.get("produced",{}).duplicate()
	earned = data.get("earned",0)
	spent = data.get("spent",0)
	step = data.get("step",-1)
	start_x = data.get("start_x",0.0)
	zoom = 1
	focus = Vector2(0.5,0.5)

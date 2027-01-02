extends CanvasLayer

const Icons = preload("res://ui/plan_icons.gd")
@onready var hud = get_parent()
@onready var builder = hud.get_parent().get_node("BuildManager")
const Plan = preload("res://buildings/build_manager.gd").BuildingType
const CATEGORIES = {
	"Alle": [],
	"Produktion": [Plan.LAGERHAUS, Plan.SCHUETTGUTLAGER, Plan.MUSEUM, Plan.HANDEL, Plan.WERKSTATT, Plan.OFEN, Plan.SAEGEWERK, Plan.SCHMIEDE, Plan.RAFFINERIE, Plan.LABOR, Plan.ELEKTRONIK, Plan.TIEFBOHRER, Plan.KUECHE],
	"Energie": [Plan.WINDRAD, Plan.WASSERKRAFT, Plan.KOHLEKRAFTWERK, Plan.GENERATOR, Plan.STROMMAST],
	"Flüssigkeiten": [Plan.WASSERTANK, Plan.LAVATANK, Plan.OELTANK, Plan.VERTEILER],
	"Verteidigung": [Plan.WACHTURM,Plan.MAUER,Plan.FALLE],
	"Stadt": [Plan.RATHAUS, Plan.SCHULE, Plan.KRANKENHAUS, Plan.GASTHAUS, Plan.WOHNBLOCK, Plan.FEUERWEHR],
	"Infrastruktur": [Plan.POLIZEISTATION, Plan.UNIVERSITAET, Plan.WASSERWERK, Plan.ABWASSERANLAGE, Plan.MARKTPLATZ, Plan.FREIZEITANLAGEN],
	"Siedlung": [Plan.WOHNHAUS,Plan.HOF,Plan.FELD,Plan.MUEHLE,Plan.BACKSTUBE],
	"Tierwelt & Anbau": [Plan.STALL, Plan.HUEHNERSTALL, Plan.FISCHEREI, Plan.IMKEREI, Plan.GERBEREI, Plan.WEBEREI, Plan.GEWAECHSHAUS],
	"Sprengen & Löschen": [Plan.DYNAMIT, Plan.FERNLADUNG, Plan.SPRINKLER],
	"Fahrzeuge": [Plan.BAGGER, Plan.RADLADER, Plan.BOHRER, Plan.DAMPFLOK, Plan.LUFTSCHIFF, Plan.BALLON, Plan.UBOOT, Plan.BOOT, Plan.MOTORLORE],
	"Transport": [Plan.STOLLEN, Plan.SCHIENE, Plan.AUFZUG, Plan.WINDE, Plan.BAND, Plan.SORTIERER, Plan.LADESTATION, Plan.MOTORLORE, Plan.BOOT]
}
var filters := HBoxContainer.new()
var category := OptionButton.new()
var search := LineEdit.new()
var unlocked := CheckBox.new()
var available := CheckBox.new()
var list := GridContainer.new()
var title := Label.new()
var hint := Label.new()
var research_button := Button.new()
var graph := preload("res://ui/research_tree.gd").new()
var tree_button := Button.new()
var travel_button := Button.new()
var traveling := false
var tree_open := false
var projects_button := Button.new()
var projects_open := false
var reset := Button.new()
var back := Button.new()
var researching := false
var editing := false
var pending := 0
var rows := {}

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	layer = 110
	hide()
	get_viewport().size_changed.connect(fit_dialog)
	var shade := ColorRect.new()
	shade.color = Color(0.02,0.04,0.08,0.8)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", hud.surface())
	center.add_child(panel)
	var margin := MarginContainer.new()
	panel.add_child(margin)
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	var column := VBoxContainer.new()
	margin.add_child(column)
	column.add_theme_constant_override("separation", 9)
	title.add_theme_color_override("font_color", hud.GOLD)
	title.add_theme_font_size_override("font_size", 22)
	column.add_child(title)
	column.add_child(hint)
	column.add_child(filters)
	for label in CATEGORIES:
		category.add_item(label)
	category.item_selected.connect(filter_plans)
	filters.add_child(category)
	search.placeholder_text = "Bauplan oder Material"
	search.clear_button_enabled = true
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(filter_plans)
	filters.add_child(search)
	available.text = "Baubar"
	available.toggled.connect(filter_plans)
	filters.add_child(available)
	unlocked.text = "Erforscht"
	unlocked.toggled.connect(filter_plans)
	filters.add_child(unlocked)
	var scroll := ScrollContainer.new()
	column.add_child(scroll)
	scroll.custom_minimum_size = Vector2(692, 318)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(list)
	scroll.add_child(graph)
	graph.hide()
	list.add_theme_constant_override("h_separation", 8)
	list.add_theme_constant_override("v_separation", 7)
	var bar := HBoxContainer.new()
	column.add_child(bar)
	for b in [research_button, projects_button, tree_button, travel_button, reset, back]:
		hud.style_button(b)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 40
		bar.add_child(b)
	research_button.text = "Forschung · [Ende]"
	research_button.pressed.connect(func():
		close()
		open_research()
	)
	travel_button.text = "Reisen"
	travel_button.pressed.connect(draw_routes)
	tree_button.pressed.connect(func():
		tree_open = not tree_open
		projects_open = false
		draw_research()
	)
	projects_button.pressed.connect(func():
		tree_open = false
		projects_open = not projects_open
		draw_research()
	)
	reset.text = "Standard wiederherstellen"
	reset.pressed.connect(apply_key.bind(0))
	back.pressed.connect(close)

func fit_dialog():
	var compact := get_viewport().get_visible_rect().size.x < 750
	list.columns = (1 if editing else 2) if compact else (2 if editing else 3)
	var width := 424 if compact else 718
	unlocked.text = "Stufe" if compact else "Erforscht"
	unlocked.tooltip_text = "Nur bereits erforschte Baupläne anzeigen"
	search.placeholder_text = "Suche" if compact else "Bauplan oder Material"
	list.get_parent().custom_minimum_size = Vector2(width, minf(286 if compact else 318, maxf(110, get_viewport().get_visible_rect().size.y - 210)))
	hint.custom_minimum_size.x = width
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for b in list.get_children():
		b.custom_minimum_size.x = 328 if editing else (196 if compact else 224)

func begin(keys: bool):
	editing = keys
	graph.reset()
	graph.visible = researching and tree_open
	list.visible = not graph.visible
	tree_button.visible = researching
	travel_button.visible = researching and builder.world.journey.available()
	tree_button.text = "Stufen" if tree_open else "Baum"
	list.get_parent().horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if graph.visible else ScrollContainer.SCROLL_MODE_DISABLED
	filters.visible = not keys
	category.select(0)
	search.clear()
	available.set_pressed_no_signal(false)
	unlocked.set_pressed_no_signal(false)
	pending = 0
	rows.clear()
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	research_button.visible = not keys and not builder.world.get_node("Coop").joining
	projects_button.visible = researching
	reset.visible = keys
	fit_dialog()
	back.text = "Zurück · Esc" if keys else "Abbrechen · Esc"
	list.get_parent().scroll_vertical = 0
	show()

func row(action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	hud.style_button(b)
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(action)
	list.add_child(b)
	return b

func open_research():
	if get_tree().paused or hud.player.is_dead or builder.world.get_node("Coop").joining:
		return
	hud.fingers.clear()
	hud.update_movement()
	get_tree().paused = true
	researching = true
	tree_open = false
	projects_open = false
	draw_research()

func route_row(label: String, action: Callable, disabled := false):
	var b := row(action)
	b.custom_minimum_size = Vector2(328,85)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.text = label
	b.disabled = disabled

func draw_routes(message := ""):
	if traveling:
		return
	tree_open = false
	projects_open = true
	begin(true)
	reset.hide()
	travel_button.hide()
	projects_button.text = "Forschung"
	back.text = "Schließen · Esc"
	var route = builder.world.journey
	var names = route.D.NAMES
	var coins: int = builder.world.market.coins
	title.text = "Reisen · %s · %d Münzen" % [names[route.current],coins]
	var reason: String = route.blocked()
	hint.text = message if message else (reason if reason else "Neue Route einmalig 30 Münzen. Inventar und Forschung reisen mit. Andere Welten pausieren.")
	hint.text += "\nWeltenatlas · %d/10 Proben · +%d %% Forschungstempo" % [route.samples.size(),5*route.samples.size()]
	if route.current and route.current not in route.samples:
		route_row("Weltenatlas\n1 × %s einreichen" % hud.rooms.ITEMS[route.SAMPLES[route.current]],submit_sample,not reason.is_empty())
	for id in names.size():
		if id == route.current:
			continue
		var cost: int = route.price(id)
		var action := "Heimreise" if id == 0 else ("Route · 30 Münzen" if cost else "Kostenlos reisen")
		route_row("%s\n%s\n%s" % [names[id],route.D.INFO[id],action],depart.bind(id),not reason.is_empty() or cost > coins)
	for id in route.archives:
		var stack = hud.player.carried_item
		var amount: int = route.archives[id].get("freight",[]).size()
		if stack:
			route_row("Fracht · %s · %d/20\n%d × %s versenden" % [names[id],amount,stack.stack_count,hud.rooms.ITEMS[stack.item_type]],ship_goods.bind(id),amount >= 20 or not reason.is_empty())
		if id != 0:
			var item: int = route.IMPORTS[id]
			route_row("Export · %s\n1 × %s für %d Münzen" % [names[id],hud.rooms.ITEMS[item],route.Goods.DATA[item].price*2],export_goods.bind(id),not reason.is_empty())

func submit_sample():
	draw_routes(builder.world.journey.submit())

func ship_goods(id: int):
	draw_routes(builder.world.journey.ship(id))

func export_goods(id: int):
	draw_routes(builder.world.journey.trade(id))

func depart(id: int):
	if traveling:
		return
	traveling = true
	title.text = "Reise nach "+builder.world.journey.D.NAMES[id]
	hint.text = "Siedlung wird gesichert und Zielwelt vorbereitet …"
	list.hide()
	for b in [back,tree_button,projects_button]:
		b.disabled = true
	Worlds.show_loading()
	Worlds.loading.destination = builder.world.journey.D.NAMES[id]
	await Worlds.loading.advance(1,"Abreise")
	var result: String = await builder.world.journey.travel(id,Worlds.loading)
	Worlds.finish_loading()
	traveling = false
	for b in [back,tree_button,projects_button]:
		b.disabled = false
	close()
	hud.notification.text = result
	hud.notification_time = 5.0

func draw_research():
	var offset: int = list.get_parent().scroll_vertical if graph.visible else 0
	begin(true)
	reset.hide()
	back.text = "Schließen · Esc"
	var tech = builder.world.research
	projects_button.text = "Hauptstufen" if projects_open else "Forschungszweige"
	if projects_open:
		draw_projects(tech)
		return
	title.text = "Forschung   ·   %d / %d   ·   %s" % [tech.level, tech.NAMES.size(), tech.NAMES[tech.level-1]]
	hint.text = "Pakete ab Stufe 2 im Forschungszentrum herstellen. Ein Klick verbraucht die angezeigten Waren."
	var supply = builder.Materials.new(hud.player, hud.player.global_position)
	for i in tech.NAMES.size():
		var b := row(research.bind(i+1))
		b.custom_minimum_size = Vector2(328, 94)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var cost: Dictionary = tech.COSTS[i]
		var labels := PackedStringArray()
		for item in cost:
			labels.append("%s %d/%d" % [hud.rooms.ITEMS[item], supply.count(item), cost[item]])
		b.disabled = i != tech.level or not supply.enough(cost)
		var status := "Erforscht" if i < tech.level else ("Gesperrt" if i > tech.level else ("Material fehlt" if b.disabled else "Erforschen"))
		b.text = "%d · %s — %s\n%s" % [i+1, tech.NAMES[i], status, tech.BENEFITS[i]]
		if i >= tech.level:
			b.text += "\n" + " · ".join(labels)
		b.add_theme_color_override("font_disabled_color", hud.MINT if i < tech.level else (hud.GOLD if i == tech.level else hud.MUTED))

	if tree_open:
		draw_projects(tech)
		graph.populate(tech,list.get_children())
		title.text = "Forschungsbaum · Stufe %d / %d" % [tech.level,tech.NAMES.size()]
		hint.text = "Maus über Karte für Kosten und Wirkung · Klick bezahlt und startet den Auftrag."
		list.get_parent().scroll_vertical = offset

func draw_projects(tech):
	title.text = "Forschungszweige · %d / %d" % [tech.completed.size(),tech.PROJECTS.size()]
	var labs := get_tree().get_nodes_in_group("labs").size()
	hint.text = ("Forschungszentrum bauen · ab Stufe 2" if labs == 0 and not tech.has("sat") else "%d Labore · %s" % [labs, tech.summary()]) + "\nGroßprojekte entstehen am Standort der Figur. Fertige Anlagen anklicken."
	var supply = builder.Materials.new(hud.player,hud.player.global_position)
	for id in tech.PROJECTS:
		var p: Dictionary = tech.PROJECTS[id]
		var b := row(order_project.bind(id))
		b.custom_minimum_size = Vector2(328,118)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var cost := PackedStringArray()
		for item in p.cost:
			cost.append("%s %d/%d" % [hud.rooms.ITEMS[item],supply.count(item),p.cost[item]])
		var action := ("Hier bauen · %d s" if p.has("site") else "Einplanen · %d s") % p.seconds
		b.disabled = true
		if tech.has(id):
			action = "Gebaut" if p.has("site") else "Erforscht"
			if builder.world.industry.ACTIONS.has(id):
				action = builder.world.industry.ACTIONS[id]
				b.disabled = false
			b.add_theme_color_override("font_disabled_color",hud.MINT)
		elif id in tech.queue:
			action = "Auftrag %d" % (tech.queue.find(id)+1)
			b.add_theme_color_override("font_disabled_color",hud.GOLD)
		elif tech.level < p.tier:
			action = "Ab Stufe %d" % p.tier
		elif p.has("parent") and not tech.has(p.parent):
			action = "Zuerst " + tech.PROJECTS[p.parent].title
		elif not tech.site_requirement(hud.player,id).is_empty():
			action = tech.site_requirement(hud.player,id)
		elif not tech.exhibit_requirement(get_tree(),id).is_empty():
			action = tech.exhibit_requirement(get_tree(),id)
		elif (labs == 0 and not tech.has("sat")) or not supply.enough(p.cost):
			action = "Labor fehlt" if labs == 0 and not tech.has("sat") else "Material fehlt"
		else:
			b.disabled = false
		b.text = "%s\n%s\n%s" % [p.title,p.benefit,action]
		if not tech.has(id) and id not in tech.queue:
			b.text += "\n" + " · ".join(cost)

func order_project(id: String):
	if researching and visible and builder.world.research.has(id):
		close()
		hud.notification.text = builder.world.industry.activate(id)
		hud.notification_time = 5.0
	elif researching and visible and builder.world.research.enqueue(hud.player,id):
		draw_research()

func research(target: int):
	if researching and visible:
		builder.world.research.advance(hud.player, target)
		draw_research()

func open_build():
	if get_tree().paused or hud.player.is_dead:
		return
	hud.fingers.clear()
	hud.update_movement()
	get_tree().paused = true
	begin(false)
	title.text = "Baupläne   ·   "+builder.world.research.NAMES[builder.world.research.level-1]
	hint.text = PLAN_HINT
	builder.stock = builder.Materials.new(hud.player, hud.player.global_position).with_carts(hud.player.global_position)
	var plans: Array = builder.PLANS.keys()
	plans.sort_custom(func(a,b):
		var tier_a: int = builder.required_level(a)
		var tier_b: int = builder.required_level(b)
		return tier_a<tier_b if tier_a!=tier_b else a<b
	)
	for id in plans:
		var plan = builder.PLANS[id]
		var b := row(select_plan.bind(id))
		b.custom_minimum_size = Vector2(196 if list.columns == 2 else 224, 96)
		b.set_meta("plan", id)
		b.icon = Icons.texture(id)
		b.accessibility_name = plan[0]
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not builder.unlocked(id)
		b.add_theme_color_override("icon_disabled_color",Color(0.7,0.78,0.85,0.7))
		var recipe: Dictionary = builder.plan_cost(id)
		var details := PackedStringArray([plan[0],"Stufe %d · %s" % [builder.required_level(id),builder.world.research.NAMES[builder.required_level(id)-1]]])
		if id == Plan.TIEFBOHRER:
			details.append("Projekt Bergbau · Tiefbohrung")
		var materials := []
		for item in recipe:
			var have: int = builder.stock.count(item)
			var need: int = recipe[item]
			var label: String = hud.rooms.ITEMS[item]
			var count := "∞" if builder.stock.unlimited else str(have)
			materials.append([label,count+"/"+str(need),have>=need])
			details.append("%s %s/%d" % [label,count,need]+(" · fehlt %d" % (need-have) if have < need else ""))
		if recipe.is_empty():
			details.append("Wettbau · kostenlos")
		b.tooltip_text = "\n".join(details)
		b.accessibility_description = b.tooltip_text
		b.draw.connect(draw_plan.bind(b,id,materials,builder.stock.enough(recipe)))

func draw_plan(b: Button, id: int, materials: Array, enough: bool):
	var font := b.get_theme_font("font")
	var width := b.size.x-14
	var title_size := 15
	var caption: String = builder.PLANS[id][0]
	while title_size > 11 and font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x > width:
		title_size -= 1
	b.draw_string(font,Vector2(8,19),caption,HORIZONTAL_ALIGNMENT_LEFT,width,title_size,hud.MUTED if b.disabled else hud.INK)
	var y := 49-8*(materials.size()-1)
	for part in materials:
		var color: Color = hud.MINT if part[2] else hud.GOLD
		if b.disabled:
			color = color.lerp(hud.MUTED,0.55)
		var size := 12 if b.size.x >= 220 else 11
		var amount_width := font.get_string_size(part[1],HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		b.draw_string(font,Vector2(60,y),part[0],HORIZONTAL_ALIGNMENT_LEFT,b.size.x-72-amount_width,size,hud.MUTED)
		b.draw_string(font,Vector2(60,y),part[1],HORIZONTAL_ALIGNMENT_RIGHT,b.size.x-70,size,color)
		y += 16
	var label := "Baubar" if enough else "Material fehlt"
	if materials.is_empty():
		label = "Wettbau · kostenlos"
	var tint: Color = hud.MINT if enough else hud.GOLD
	if b.disabled:
		var tier: int = builder.required_level(id)
		label = "Stufe %d · %s" % [tier,builder.world.research.NAMES[tier-1]]
		if id == Plan.TIEFBOHRER:
			label = "Projekt Tiefbohrung"
		tint = hud.MUTED
	b.draw_line(Vector2(9,73),Vector2(width+5,73),Color("#38505c"))
	b.draw_circle(Vector2(12,84),3,tint)
	b.draw_string(font,Vector2(21,88),label,HORIZONTAL_ALIGNMENT_LEFT,width-14,12,tint)

const PLAN_HINT := "Bestand / Bedarf   ·   Grün genügt   ·   Gelb fehlt"

func filter_plans(_value = null):
	if editing or not visible:
		return
	var group: Array = CATEGORIES[category.get_item_text(category.selected)]
	var query := search.text.strip_edges().to_lower()
	var count := 0
	for b in list.get_children():
		var id = b.get_meta("plan")
		b.visible = (not unlocked.button_pressed or not b.disabled) and (group.is_empty() or id in group) and (query.is_empty() or query in b.tooltip_text.to_lower()) and (not available.button_pressed or (not b.disabled and builder.stock.enough(builder.plan_cost(id))))
		count += int(b.visible)
	title.text = "Baupläne · %d" % count if count else "Keine passenden Baupläne"
	hint.text = PLAN_HINT if count else "Suchbegriff kürzen oder Filter zurücksetzen."
	list.get_parent().scroll_vertical = 0

func select_plan(id: int):
	if not builder.unlocked(id):
		return
	close()
	builder.selected_building = id
	builder.build_mode = false
	builder.toggle_build_mode()
	builder.update_preview()

func open_keys():
	hud.save_menu.hide()
	begin(true)
	title.text = "Tastenbelegung"
	for action in Bindings.ACTIONS:
		var b := row(listen.bind(action))
		b.custom_minimum_size = Vector2(328, 40)
		rows[action] = b
	refresh()

func refresh():
	pending = 0
	hint.text = "Aktion wählen und Taste drücken. Bereits belegte Tasten werden getauscht."
	for action in rows:
		rows[action].text = Bindings.ACTIONS[action] + "   ·   " + Bindings.caption(action)

func listen(action: int):
	refresh()
	pending = action
	rows[action].text = "Taste drücken …"
	hint.text = "A–Z, 0–9, Pfeile, Tab, Leertaste, Umschalt, Strg, Enter, Rücktaste, F6 · Esc zurück"

func apply_key(code: int):
	if not Bindings.assign(pending if code else 0, code):
		hint.text = "Belegung konnte nicht gespeichert werden."
		return
	refresh()

func close():
	hide()
	if researching:
		researching = false
		get_tree().paused = false
	elif editing:
		hud.save_menu.show()
	else:
		get_tree().paused = false

func _input(event):
	if traveling:
		return
	if not visible and event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_END and not search.has_focus() and (not editing or researching or not visible):
		get_viewport().set_input_as_handled()
		if researching:
			close()
		else:
			if visible:
				close()
			open_research()
		return
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if pending:
			refresh()
		else:
			close()
	elif pending:
		get_viewport().set_input_as_handled()
		if Bindings.allowed(event.keycode):
			apply_key(event.keycode)
		else:
			hint.text = "Taste reserviert. Andere Taste wählen oder Esc drücken."

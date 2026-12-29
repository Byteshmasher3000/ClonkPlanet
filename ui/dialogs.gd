extends CanvasLayer

const ICONS = {
	34:["        ","    yy  "," yy  yy "," wy y  y","yyyyy  b","bbbbb  b","bwwwb   ","bbbbb   "],
	35:["        "," yy     "," ww     ","yyyyy   ","byyyyb b","bbbbbbyy"," w  w   ","        "],
	36:["     w  "," yy  ww "," wy  www","yyyyywww","bbbbbww "," w w w  ","bbbbb   ","        "],
	37:["     bb "," yy  bb "," wy   b ","yyyybbbb","byyyyyyb","bbbbbbbb"," w ww w ","        "],
	38:["        ","  yyyy  ","wwwwwwww"," wwwwww ","   bb   ","  yyyy  ","  bbbb  ","        "],
	39:["  yyyy  "," yywwyy "," yywwyy ","  yyyy  ","   bb   ","   yy   ","   bb   ","        "],
	40:["    bb  ","    b   ","  yyyy  ","byyyyyy ","bywwwwyy","byyyyyy ","  yyyy  ","        "],
	41:["      y ","    ywyy","    b y ","  bb    "," wwwww  "," bybyb  "," bybyb  "," wwwww  "],
	42:["       y","      b ","   b b  ","   bb   "," wwwwww "," bbybbb "," bbybbb "," wwwwww "],
	43:["   bb   ","  bbbb  "," wwwwww ","   yy   "," w ww w ","w  ww  w","  w  w  "," w    w "],
	31:["   yy   ","  yyyy  ","yyyyyyyy"," b ww b ","bbbbbbbb"," b yy b "," by  yb "," b    b "],
	32:["ww ww ww","ww ww ww","bbbbbbbb","www www "," www www","www www "," www www","bbbbbbbb"],
	33:["        ","        "," w  w  w"," w  w  w","ww ww ww","ww ww ww","bbbbbbbb","yyyyyyyy"],
	26:["   yy   ","  yyyy  "," yyyyyy ","yyyyyyyy","bwwbbwwb","bbbbbbbb","bbbyybbb","bbbyybbb"],
	27:["  yyyy  "," yyyyyy ","yybwwbyy","bbbbbbbb","bwwyywwb","bbyyyybb","bbyyyybb","bbyyyybb"],
	28:["   y    ","y yyy  y","yy y  yy"," y y  y "," y y yy "," y y  y ","bbbbbbbb","yyyyyyyy"],
	29:["yw    wy"," wy  yw ","  yyyy  ","   ww   ","  yyyy  "," wy  yw ","ywbwwbwy"," bbbbbbb"],
	30:["     bb ","  yyybb "," yyyyyy ","yyyyyyyy","bbwwwwbb","bwwyywwb","bwwyywwb","bbbbbbbb"],
	25:["  yyyy  "," bbbbb b","wywywywy","wywywywy","b  yy  b","b  yy  b","yyyyyyyy","bbbbbbbb"],
	24:["   yy   ","  yyyy  ","yyyyyyyy","bbbbbbbb"," w ww w "," w ww w "," w ww w ","yyyyyyyy"],
	22:["  yyyy  "," yy  yy ","  yyyy  ","   yy   ","w  yy  w","wwwwwwww","wbbwbbww"," b    b "],
	23:["bbbbbbbb","bwwwwwwb","b  yy  b","b  yy  b","b  ww  b","b yyyy b","bwwwwwwb"," b    b "],
	20:["bbbbbbbb","bbybbbbb","b y   bb","b yy   b","b yy   b","b      b","b      b","b      b"],
	21:[" w    w ","bbbbbbbb"," w    w "," y    y ","bbbbbbbb"," w    w ","bbbbbbbb"," w    w "],
	0:["   yy   ","  yyyy  "," yyyyyy ","bbbbbbbb","bwwbbwwb","bbbbbbbb","bbbyybbb","bbbyybbb"],
	1:["      b ","  yy  b "," yyyy b ","yyyyyyyy","bwwbbwwb","bbbbbbbb","bbyyybbb","bbyyybbb"],
	2:[" w   w  "," b   b  "," b   b  "," b   b  ","bbbbbbbb","bwbyybwb","bbbybbbb","bbyybbbb"],
	5:[" y  b   ","  y b  y","   y yy ","   yyy  "," yy b y ","y   b  y","   b b  ","  bbbbb "],
	6:["   bb   ","   bb   ","  bbbb  "," bbbbbb ","bbbyybbb","bbyyyybb","byyyyyyb","bbbbbbbb"],
	7:["   yy   "," yyyyyy "," yywwyy ","yyywwyyy"," yywwyy "," yyyyyy ","bbbbbbbb","b      b"],
	8:["     yy ","    yyy ","   y  y ","  y     ","wwwwwwww"," wwwwww ","   ww   ","  wwww  "],
	9:["  yyyy  "," y yy y ","y yyyy y","yyywwyyy","y yyyy y"," y yy y ","wwyyyyww","  wwww  "],
	10:["bbbbbbbb","b  yy  b","b  yy  b","b  yy  b","b      b","bwwwwwwb","b      b","b      b"],
	11:["bbbbbbbb","bwwwwwwb","bbbbbbbb","   y    ","   y    ","   y  y ","   yyyy ","        "],
	12:["    y   ","    yy  "," yyyyyy ","    yy  ","wwwwwwww","wbbwbbww","wwwwwwww"," b    b "],
	13:["      b ","yyyyyyyy"," yyyyyy ","  yyyy  ","bbbbbbbb"," bw  wb "," ww  ww ","        "],
	16:["   ww   "," bbbbbb "," bw  wb "," bbbbbb "," bwwwwb "," bwwwwb "," bwwwwb "," bbbbbb "],
	17:["   yy   "," bbbbbb "," by  yb "," bbbbbb "," byyyyb "," byyyyb "," byyyyb "," bbbbbb "],
	18:["   bb   "," bbbbbb "," bw  wb "," bbbbbb "," bbbbbb "," bwbbbb "," bbbbbb "," bbbbbb "],
	19:["        "," y    y ","www  www"," w    w "," bbyybb ","   bb   ","   bb   ","        "],
	15:[" w yy w ","bbbbbbbb","   bb   ","   bb   ","   bb   ","   bb   ","   bb   ","  bbbb  "],
	14:["   b    ","   by   ","   byy  ","   byyy ","   b    ","yyyyyyyy"," yyyyyy ","wwwwwwww"]
}
@onready var hud = get_parent()
@onready var builder = hud.get_parent().get_node("BuildManager")
const Plan = preload("res://buildings/build_manager.gd").BuildingType
const CATEGORIES = {
	"Alle": [],
	"Produktion": [Plan.LAGERHAUS, Plan.MUSEUM, Plan.HANDEL, Plan.WERKSTATT, Plan.OFEN, Plan.SAEGEWERK, Plan.SCHMIEDE],
	"Energie": [Plan.WINDRAD, Plan.WASSERKRAFT, Plan.KOHLEKRAFTWERK, Plan.STROMMAST],
	"Flüssigkeiten": [Plan.WASSERTANK, Plan.LAVATANK, Plan.OELTANK, Plan.VERTEILER],
	"Verteidigung": [Plan.WACHTURM,Plan.MAUER,Plan.FALLE],
	"Siedlung": [Plan.WOHNHAUS,Plan.HOF,Plan.FELD,Plan.MUEHLE,Plan.BACKSTUBE],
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
	list.add_theme_constant_override("h_separation", 8)
	list.add_theme_constant_override("v_separation", 7)
	var bar := HBoxContainer.new()
	column.add_child(bar)
	for b in [research_button, reset, back]:
		hud.style_button(b)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 40
		bar.add_child(b)
	research_button.text = "Forschung · [Ende]"
	research_button.pressed.connect(func():
		close()
		open_research()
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
	draw_research()

func draw_research():
	begin(true)
	reset.hide()
	back.text = "Schließen · Esc"
	var tech = builder.world.research
	title.text = "Forschung   ·   %d / 5   ·   %s" % [tech.level, tech.NAMES[tech.level-1]]
	hint.text = "Nächste Stufe anklicken. Material aus Inventar und Lagern wird sofort verbraucht." if tech.level < 5 else "Alle Technologien erforscht."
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
	hint.text = "Bestand / Bedarf    ·    Grün verfügbar    ·    Gold Material fehlt    ·    Grau Forschung nötig"
	builder.stock = builder.Materials.new(hud.player, hud.player.global_position)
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
		b.icon = icon_for(id)
		b.add_theme_font_size_override("font_size", 13)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = plan[0]
		b.clip_text = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_color_override("font_color",hud.MINT)
		var required: int = builder.required_level(id)
		if required > builder.world.research.level:
			b.disabled = true
			b.text = "Stufe %d · " % required + b.text
			b.add_theme_font_size_override("font_size",12)
			b.add_theme_color_override("font_disabled_color", hud.MUTED)
		var recipe: Dictionary = builder.plan_cost(id)
		if recipe.is_empty():
			b.text += "\nWettbau · kostenlos"
		for item in recipe:
			b.text += "\n%s  %d/%d" % [hud.rooms.ITEMS[item], builder.stock.count(item), plan[1][item]]
		b.tooltip_text = b.text
		if not builder.stock.enough(recipe):
			b.add_theme_color_override("font_color", hud.GOLD)

func filter_plans(_value = null):
	if editing or not visible:
		return
	var group: Array = CATEGORIES[category.get_item_text(category.selected)]
	var query := search.text.strip_edges().to_lower()
	var count := 0
	for b in list.get_children():
		var id = b.get_meta("plan")
		b.visible = (not unlocked.button_pressed or not b.disabled) and (group.is_empty() or id in group) and (query.is_empty() or query in b.text.to_lower()) and (not available.button_pressed or (not b.disabled and builder.stock.enough(builder.plan_cost(id))))
		count += int(b.visible)
	title.text = "Baupläne · %d" % count if count else "Keine passenden Baupläne"
	list.get_parent().scroll_vertical = 0

func icon_for(id: int) -> Texture2D:
	var img := Image.create_empty(8,8,false,Image.FORMAT_RGBA8)
	var palette := {"y":hud.GOLD,"b":Color("#b47e57"),"w":Color("#9ddfea")}
	for y in 8:
		for x in 8:
			var pixel = ICONS.get(id, ICONS[0])[y][x]
			if palette.has(pixel):
				img.set_pixel(x,y,palette[pixel])
	img.resize(32,32,Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

func select_plan(id: int):
	if builder.required_level(id) > builder.world.research.level:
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

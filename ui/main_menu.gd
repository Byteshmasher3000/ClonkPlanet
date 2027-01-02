extends Control

const GOLD := Color("#ffcf72")
const INK := Color("#112735")
const LIGHT := Color("#e8f4f3")
const Modes = preload("res://gameplay/game_modes.gd")
var modes := OptionButton.new()
var slots := OptionButton.new()
var load_button := Button.new()
var exit_button := Button.new()
var start := Button.new()
var title := Label.new()
var subtitle := Label.new()
var detail := Label.new()
var seed_input := LineEdit.new()
var busy := false
var rename_button := Button.new()
const ART = preload("res://ui/loading.png")

func box(color: Color, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(9)
	style.set_border_width_all(2)
	style.border_color = border
	return style

func style_button(b: Button, primary := false):
	add_child(b)
	b.add_theme_font_size_override("font_size",16)
	for state in ["normal","pressed","hover","focus","disabled"]:
		var active: bool = state == "hover" or state == "focus"
		var bg := GOLD if primary else Color("#1a3748")
		if state == "focus":
			bg = Color.TRANSPARENT
		b.add_theme_stylebox_override(state,box(bg, LIGHT if active else Color.TRANSPARENT))
		b.add_theme_color_override("font_" + ("" if state == "normal" else state + "_") + "color",INK if primary else LIGHT)

func _ready():
	get_window().content_scale_size = Vector2i(960,540)
	for label in [title,subtitle,detail]:
		add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color",LIGHT)
	title.text = "ClonkWorld"
	title.add_theme_font_size_override("font_size",72)
	title.add_theme_color_override("font_color",GOLD)
	subtitle.add_theme_font_size_override("font_size",18)
	subtitle.add_theme_constant_override("outline_size",5)
	title.add_theme_constant_override("outline_size",12)
	title.add_theme_color_override("font_outline_color", Color("#29182e"))
	title.add_theme_color_override("font_shadow_color", Color("#8c4025"))
	title.add_theme_constant_override("shadow_offset_y",5)
	subtitle.text = "MISCHWELT"
	detail.add_theme_font_size_override("font_size",16)
	start.text = "Neues Spiel"
	detail.text = Modes.DETAILS[Modes.FREE]
	style_button(modes)
	for i in Modes.NAMES.size():
		modes.add_item(Modes.NAMES[i],i)
		modes.get_popup().set_item_tooltip(i,Modes.DETAILS[i])
	modes.item_selected.connect(func(id):
		detail.text = Modes.DETAILS[id]
		modes.tooltip_text = detail.text
	)
	add_child(seed_input)
	seed_input.placeholder_text = "Seed · leer für Zufall"
	seed_input.tooltip_text = "Zahl von 0 bis 2147483647. Der gleiche Seed erzeugt dieselbe Mischwelt."
	seed_input.clear_button_enabled = true
	seed_input.add_theme_stylebox_override("normal",box(Color("#173345"),Color("#557489")))
	seed_input.add_theme_stylebox_override("focus",box(Color("#173345"),GOLD))
	seed_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_input.text_submitted.connect(func(_value): launch(false))
	style_button(start,true)
	start.pressed.connect(launch.bind(false))
	style_button(slots)
	slots.fit_to_longest_item = false
	slots.clip_text = true
	style_button(rename_button)
	rename_button.text = "Umbenennen"
	rename_button.pressed.connect(func():
		SaveManager.rename_dialog(self, slots.get_selected_id(), refresh_titles)
	)
	style_button(load_button)
	load_button.text = "Laden"
	load_button.pressed.connect(launch.bind(true))
	style_button(exit_button)
	exit_button.text = "Beenden"
	exit_button.pressed.connect(get_tree().quit)
	var latest := -1
	for slot in SaveManager.SLOT_STRIDE * (SaveManager.BACKUPS + 1):
		var path := SaveManager.slot_path(slot)
		if FileAccess.file_exists(path):
			var stamp := FileAccess.get_modified_time(path)
			var local := stamp + int(Time.get_time_zone_from_system().bias) * 60
			var name_text := SaveManager.slot_title(slot)
			var stamp_text := Time.get_datetime_string_from_unix_time(local,true)
			slots.add_item(name_text + "  ·  " + stamp_text,slot)
			slots.set_item_metadata(slots.item_count-1,stamp_text)
			if slot <= SaveManager.SLOT_COUNT and stamp > latest:
				latest = stamp
				slots.select(slots.item_count-1)
	rename_button.disabled = slots.item_count == 0
	if slots.item_count == 0:
		slots.add_item("Noch keine Spielstände")
		slots.disabled = true
		load_button.disabled = true
	resized.connect(arrange)
	arrange()
	if not Worlds.error.is_empty():
		detail.text = Worlds.error
		Worlds.error = ""

func refresh_titles():
	for i in slots.item_count:
		var stamp: String = slots.get_item_metadata(i)
		slots.set_item_text(i, SaveManager.slot_title(slots.get_item_id(i)) + "  ·  " + stamp)

func arrange():
	var width := minf(852,size.x-48)
	var left := (size.x-width)/2
	var top := (size.y-526)/2
	title.position = Vector2(left,top+39)
	title.size.x = width
	subtitle.position = Vector2(left,top+138)
	subtitle.size.x = width
	detail.position = Vector2(left,top+355)
	detail.size.x = width
	modes.position = Vector2(left,top+389)
	modes.size = Vector2(width*0.32,46)
	seed_input.position = Vector2(left+width*0.32+10,top+389)
	seed_input.size = Vector2(width*0.31-20,46)
	start.position = Vector2(left+width*0.63,top+389)
	start.size = Vector2(width*0.37,46)
	slots.position = Vector2(left,top+466)
	slots.size = Vector2(width-412,40)
	rename_button.position = Vector2(left+width-400,top+466)
	rename_button.size = Vector2(132,40)
	load_button.position = Vector2(left+width-256,top+466)
	exit_button.position = Vector2(left+width-122,top+466)
	load_button.size = Vector2(122,40)
	exit_button.size = load_button.size
	queue_redraw()

func launch(saved: bool):
	if busy or (saved and slots.disabled):
		return
	var input := seed_input.text.strip_edges()
	if not saved and not input.is_empty() and (not input.is_valid_int() or input.length() > 10 or input.to_int() < 0 or input.to_int() > Worlds.MAX_SEED):
		detail.text = "Seed von 0 bis 2147483647 eingeben oder das Feld leer lassen."
		seed_input.grab_focus()
		return
	modes.disabled = true
	seed_input.editable = false
	busy = true
	start.text = "Spielstand wird geladen …" if saved else "Welt wird erzeugt …"
	for b in [start,load_button,slots,rename_button,exit_button]:
		b.disabled = true
	Worlds.show_loading()
	await Worlds.loading.advance(1, start.text)
	await get_tree().process_frame
	Worlds.pending = {}
	if not saved:
		Worlds.game_mode = modes.selected
		Worlds.choose(Worlds.MIXED,input.to_int() if not input.is_empty() else -1)
	if saved:
		Worlds.pending = SaveManager.read_slot(SaveManager.slot_path(slots.get_selected_id()))
		if Worlds.pending.is_empty() or not Worlds.valid_profile(Worlds.pending):
			Worlds.error = "Spielstand konnte nicht geladen werden."
			Worlds.return_to_menu()
			return
		Worlds.selected = Worlds.pending.get("profile",0)
		Worlds.map_seed = Worlds.pending.get("map_seed",-1)
		Worlds.variation = Worlds.pending.get("variation",0)
	SaveManager.elapsed = 0
	await Worlds.loading.advance(4, "Landschaft vorbereiten")
	var campaign: Node = load("res://campaign.tscn").instantiate()
	await campaign.get_node("Terrain").prepare(Worlds.loading)
	await Worlds.loading.advance(65, "Spielstand wiederherstellen" if saved else "Stollen anlegen")
	get_tree().change_scene_to_node(campaign)

func _draw():
	var extent := ART.get_size() * maxf(size.x / ART.get_width(), size.y / ART.get_height())
	draw_texture_rect(ART, Rect2((size-extent)/2, extent), false)
	var edge := detail.position.y - 12
	for i in 32:
		draw_rect(Rect2(0,edge-64+i*2,size.x,2),Color(0.05,0.04,0.11,i*0.024))
	draw_rect(Rect2(0,edge,size.x,size.y-edge),Color("#0d0a1cc4"))
	draw_line(slots.position - Vector2(0,15),exit_button.position + Vector2(122,-15),Color("#b8926599"))

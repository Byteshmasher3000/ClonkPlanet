extends Control

const GOLD := Color("#ffcf72")
const INK := Color("#112735")
const LIGHT := Color("#e8f4f3")
const SKIES := ["#6cb9cd","#7399c5","#eeac63","#45b8c2","#e68056","#819ac9"]
const LAND := ["#518757","#cae6f4","#d98b42","#18638a","#a84931","#426c63"]
const Modes = preload("res://gameplay/game_modes.gd")
var modes := OptionButton.new()
var cards: Array[Button] = []
var slots := OptionButton.new()
var load_button := Button.new()
var exit_button := Button.new()
var start := Button.new()
var title := Label.new()
var subtitle := Label.new()
var detail := Label.new()
var seed_input := LineEdit.new()
var themes := Label.new()
var choice := 0
var busy := false
var time := 0.0
var frame_wait := 0.0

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
	title.add_theme_font_size_override("font_size",36)
	title.add_theme_color_override("font_color",GOLD)
	subtitle.text = "NATURWELTEN"
	themes.text = "THEMENWELTEN"
	add_child(themes)
	for heading in [subtitle,themes]:
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.add_theme_color_override("font_color",GOLD)
		heading.add_theme_font_size_override("font_size",13)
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
	seed_input.tooltip_text = "Zahl von 0 bis 2147483647. Gleicher Welttyp und Seed ergeben dieselbe Startkarte."
	seed_input.clear_button_enabled = true
	seed_input.add_theme_stylebox_override("normal",box(Color("#173345"),Color("#557489")))
	seed_input.add_theme_stylebox_override("focus",box(Color("#173345"),GOLD))
	seed_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_input.text_submitted.connect(func(_value): launch(false))
	for i in Worlds.NAMES.size():
		var b := Button.new()
		style_button(b)
		b.toggle_mode = true
		b.clip_contents = true
		b.tooltip_text = Worlds.DETAILS[i]
		b.pressed.connect(select.bind(i))
		b.draw.connect(draw_card.bind(b,i))
		cards.append(b)
	style_button(start,true)
	start.pressed.connect(launch.bind(false))
	style_button(slots)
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
			slots.add_item(name_text + "  ·  " + Time.get_datetime_string_from_unix_time(local,true),slot)
			if slot <= SaveManager.SLOT_COUNT and stamp > latest:
				latest = stamp
				slots.select(slots.item_count-1)
	if slots.item_count == 0:
		slots.add_item("Noch keine Spielstände")
		slots.disabled = true
		load_button.disabled = true
	resized.connect(arrange)
	arrange()
	select(0)
	if not Worlds.error.is_empty():
		detail.text = Worlds.error
		Worlds.error = ""

func arrange():
	var width := minf(852,size.x-48)
	var left := (size.x-width)/2
	var top := (size.y-526)/2
	title.position = Vector2(left,top)
	title.size.x = width
	subtitle.position = Vector2(left,top+46)
	subtitle.size.x = width
	themes.position = Vector2(left,top+200)
	themes.size.x = width
	var w := floorf((width-28)/3)
	for i in cards.size():
		cards[i].position = Vector2(left+(i%3)*(w+14),top+69+floori(i/3.0)*155)
		cards[i].size = Vector2(w,123)
	detail.position = Vector2(left,top+355)
	detail.size.x = width
	modes.position = Vector2(left,top+389)
	modes.size = Vector2(width*0.32,46)
	seed_input.position = Vector2(left+width*0.32+10,top+389)
	seed_input.size = Vector2(width*0.31-20,46)
	start.position = Vector2(left+width*0.63,top+389)
	start.size = Vector2(width*0.37,46)
	slots.position = Vector2(left,top+466)
	slots.size = Vector2(width-268,40)
	load_button.position = Vector2(left+width-256,top+466)
	exit_button.position = Vector2(left+width-122,top+466)
	load_button.size = Vector2(122,40)
	exit_button.size = load_button.size
	queue_redraw()

func select(i: int):
	if busy:
		return
	choice = i
	for j in cards.size():
		cards[j].set_pressed_no_signal(i == j)
		cards[j].queue_redraw()
	detail.text = Worlds.DETAILS[i]
	start.text = Worlds.NAMES[i] + " starten"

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
	for b in cards + [start,load_button,slots,exit_button]:
		b.disabled = true
	Worlds.show_loading()
	await Worlds.loading.advance(1, start.text)
	await get_tree().process_frame
	Worlds.pending = {}
	if not saved:
		Worlds.game_mode = modes.selected
		Worlds.choose(choice,input.to_int() if not input.is_empty() else -1)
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

func _process(delta):
	time += delta
	frame_wait -= delta
	if frame_wait <= 0 and not busy:
		frame_wait = 1.0/24
		queue_redraw()
		cards[choice].queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0c1e2b"))
	for band in 48:
		var tint := Color("#163451").lerp(Color("#357d89"),float(band)/47)
		draw_rect(Rect2(0,band*size.y/48,size.x,size.y/48+1),tint)
	var sun := Vector2(size.x*0.82,42+sin(time*0.3)*5)
	for radius in [51,39,29]:
		draw_circle(sun,radius,Color("#ffe39721"))
	draw_circle(sun,21,Color("#ffe9ad"))
	for i in 9:
		var x := fposmod(time*(5+i%3*3)+i*227,size.x+180)-90
		var y := 18+i%4*17
		for j in 4:
			draw_circle(Vector2(x+j*12,y),[6,11,9,5][j],Color("#a3e4eb24"))
	for layer in 3:
		var ridge := PackedVector2Array([Vector2(0,size.y)])
		for x in range(0,int(size.x)+20,16):
			var phase := x*0.013 + layer*3.1
			var y := size.y*(0.3+layer*0.17) + 77*sin(phase) + 36*cos(phase*2.35)
			ridge.append(Vector2(x,y))
		ridge.append(Vector2(size.x,size.y))
		draw_colored_polygon(ridge,[Color("#22536b"),Color("#173949"),Color("#102737")][layer])
	for i in 46:
		var x := fposmod(i*113,size.x)
		var y := size.y-58+cos(i*13.0)*40
		for j in 3:
			var p := Vector2(x+sin(i+time)*1.5,y+j*17)
			draw_colored_polygon(PackedVector2Array([p-Vector2(0,44),p+Vector2(-20,0),p+Vector2(20,0)]),Color("#0b1c29"))
	draw_rect(Rect2(0,size.y-135,size.x,135),Color("#091b2aca"))
	for i in 4:
		var p := Vector2(fposmod(time*21+i*17,size.x+100)-50,33+sin(i)*10)
		var wing := Vector2(5,3*sin(time*4+i))
		draw_line(p,p+wing,INK,1.5)
		draw_line(p,p+Vector2(-wing.x,wing.y),INK,1.5)
	draw_line(slots.position - Vector2(0,15),exit_button.position + Vector2(122,-15),Color("#345061"))

func draw_card(b: Button, id: int):
	var w := b.size.x
	var sky := Color(SKIES[id])
	var land := Color(LAND[id])
	b.draw_rect(Rect2(5,5,w-10,81),sky)
	b.draw_circle(Vector2(w*0.75,28),14,Color("#ffe6a1"))
	var t := time if id == choice else 0.0
	for i in 3:
		var cloud := Vector2(fposmod(t*7+i*127+id*57,w+54)-27,17+i*8)
		for j in 3:
			b.draw_circle(cloud+Vector2(j*8,0),8 if j==1 else 5,Color("#ffffff6a"))
	for x in range(5,int(w)-5,3):
		var y := 52 + sin(x*0.048+id)*9 + sin(x*0.09)*3
		if id == Worlds.SNOW:
			y = 72-48*absf(sin(x*0.037))
		if id == Worlds.WEST:
			y = 70-35*clampf(4*sin(x*0.061),0,1)
		if id == Worlds.OCEAN:
			y = 39+sin(x*0.1+t*2)*2
		b.draw_rect(Rect2(x,floorf(y),3,86-floorf(y)),land)
		if id == Worlds.SNOW and y < 38:
			b.draw_rect(Rect2(x,floorf(y),3,7),Color.WHITE)
		var ridge := 72+sin(x*0.031+id)*7
		b.draw_rect(Rect2(x,ridge,3,86-ridge),land.darkened(0.25))
	if id in [Worlds.DESERT,Worlds.WEST]:
		for x in [w*0.23,w*0.56]:
			b.draw_rect(Rect2(x,47,5,32),Color("#31534a"))
			b.draw_rect(Rect2(x-8,59,20,4),Color("#31534a"))
			b.draw_rect(Rect2(x-8,52,4,9),Color("#31534a"))
			b.draw_rect(Rect2(x+9,48,4,14),Color("#31534a"))
	elif id == Worlds.OCEAN:
		b.draw_set_transform(Vector2(5*sin(t),2*sin(t*2)))
		b.draw_rect(Rect2(w*0.3,36,39,6),Color("#713f33"))
		b.draw_colored_polygon(PackedVector2Array([Vector2(w*0.3+18,10),Vector2(w*0.3+18,34),Vector2(w*0.3+37,34)]),LIGHT)
		b.draw_set_transform(Vector2.ZERO)
		for i in 6:
			b.draw_circle(Vector2(w*0.6+i*7,67-i*4),2,LIGHT)
	elif id == Worlds.KNIGHTS:
		b.draw_rect(Rect2(w/2-39,46,78,32),INK)
		for x in [w/2-42,w/2+22]:
			b.draw_rect(Rect2(x,29,20,47),INK)
			for j in 3:
				b.draw_rect(Rect2(x+j*8,24,4,6),INK)
			b.draw_rect(Rect2(x+8,37,4,9),GOLD)
	else:
		for x in [w*0.17,w*0.28,w*0.58]:
			for i in 3:
				var half := 8+3*i
				b.draw_colored_polygon(PackedVector2Array([Vector2(x,31+i*10),Vector2(x-half,55+i*10),Vector2(x+half,55+i*10)]),Color("#234856"))
	b.draw_string(ThemeDB.fallback_font,Vector2(0,111),Worlds.NAMES[id],HORIZONTAL_ALIGNMENT_CENTER,w,17,GOLD if id == choice else LIGHT)
	if id == choice:
		b.draw_style_box(box(Color.TRANSPARENT,GOLD),Rect2(Vector2.ZERO,b.size))

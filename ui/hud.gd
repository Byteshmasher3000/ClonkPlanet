extends CanvasLayer

const SURFACE := Color("#10212df5")
const EDGE := Color("#456070")
const GOLD := Color("#ffd079")
const INK := Color("#f1f4ec")
const MUTED := Color("#b4c9cf")
const MINT := Color("#68d6a5")
const CORAL := Color("#ff8077")
const TRACK := Color("#091820")

# Small pixel motifs share the same grid as the terrain artwork.
const BADGES := {
	"heart": ["0110110", "1211111", "1111111", "0111110", "0011100", "0001000"],
	"air": ["0001000", "0011100", "0111110", "1211111", "1211111", "0111110", "0011100"],
	"power": ["0001110", "0011100", "0111000", "1111111", "0001100", "0011000", "0110000"],
	"ore": ["0011100", "0122210", "1221111", "1111111", "0111110", "0011100", "0001000"],
	"bag": ["0011100", "0100010", "1111111", "1222221", "1112111", "1111111", "0111110"]
}


func badge(panel: Panel, label: Label, motif: String, tint: Color) -> void:
	label.position.x = 37
	panel.draw.connect(func():
		var origin := Vector2(12, label.position.y + 5)
		var pattern: Array = BADGES[motif]
		for y in pattern.size():
			for x in pattern[y].length():
				var pixel: String = pattern[y][x]
				if pixel != "0":
					var color := INK if pixel == "2" else tint
					panel.draw_rect(Rect2(origin + Vector2(x, y) * 2.4, Vector2(2.5, 2.5)), color)
	)



var health_label: Label
var health_bar: ProgressBar
var health_fill_style: StyleBoxFlat
var storage_fill_style: StyleBoxFlat

var pack_button := Button.new()
var occupied_slots := -1
var power_saver = preload("res://ui/power_saver.gd").new()
var journal = preload("res://ui/journal.gd").new()
var finds = preload("res://ui/resource_notices.gd").new()
var minimap = preload("res://ui/minimap.gd").new()
var dialogs = preload("res://ui/dialogs.gd").new()
var rooms = preload("res://ui/rooms.gd").new()

var tool_level := 0
var selected_slot := -1
var slots: Array[Panel] = []

@onready var player = $"../Player"
var save_menu := CanvasLayer.new()
var world_info := Label.new()
var save_status := Label.new()
var load_button := Button.new()
var confirmation := ConfirmationDialog.new()
var pending_save := false
var slot_picker := OptionButton.new()
var save_button := Button.new()
var notification := Label.new()
var notification_time := 0.0


var info := Button.new()
var menu := Button.new()
var climate := Label.new()
var coordinates := Label.new()
var movement := {}
var fingers := {}
var touch := DisplayServer.is_touchscreen_available()


var safe_bounds: Rect2
var occupied: Array[Rect2] = []
var layout_frame := -1


var last_health := []
var last_air := []
var last_power := []
var diagnostics := Label.new()
var sample_delay := 0.0

func _ready():
	diagnostics.visible = false
	diagnostics.position = Vector2(12,150)
	diagnostics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	diagnostics.z_index = 20
	diagnostics.add_theme_font_size_override("font_size",14)
	diagnostics.add_theme_stylebox_override("normal",surface())
	add_child(diagnostics)
	add_to_group("game_hud")
	create_health_display()
	create_hotbar()
	style_button(pack_button)
	pack_button.focus_mode = Control.FOCUS_NONE
	pack_button.add_theme_font_size_override("font_size", 13)
	pack_button.pressed.connect(rooms.toggle_pack)
	pack_button.draw.connect(draw_capacity)
	add_child(pack_button)
	add_child(minimap)
	add_child(rooms)
	add_child(dialogs)
	add_child(power_saver)
	add_child(journal)
	add_child(finds)
	create_save_menu()
	update_hotbar()
	update_oxygen_display()
	update_power_display()
	style_button(info)
	style_button(menu)
	add_child(info)
	info.text = "Info"
	info.toggle_mode = true
	info.toggled.connect(func(_open): layout_hud())
	add_child(climate)
	add_child(coordinates)
	coordinates.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coordinates.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coordinates.add_theme_font_size_override("font_size",14)
	coordinates.add_theme_constant_override("outline_size",5)
	coordinates.add_theme_color_override("font_color",Color("#ffebbb"))
	add_child(menu)
	menu.text = "Menü"
	menu.pressed.connect(open_menu)
	var arrows := {KEY_A: "←", KEY_D: "→", KEY_S: "↓", KEY_SPACE: "↑"}
	for key in arrows:
		var button := Button.new()
		style_button(button)
		button.text = arrows[key]
		button.add_theme_font_size_override("font_size", 26)
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		button.toggle_mode = true
		add_child(button)
		movement[key] = button
	get_window().size_changed.connect(resize_display)
	get_window().focus_exited.connect(func():
		fingers.clear()
		update_movement()
	)
	resize_display()


func update_movement() -> void:
	player.touch_keys = fingers.values()
	for key in movement:
		movement[key].set_pressed_no_signal(key in player.touch_keys)


func display_extent(pixels: Vector2i) -> int:
	# Bei 1280 × 720 bleibt der bisherige Maßstab erhalten. Die längere
	# Seite erweitert den Ausschnitt, die kürzere bestimmt die Vergrößerung.
	var short_side := mini(pixels.x, pixels.y)
	var reference := 540.0 if touch else 576.0
	var exponent := 0.25 if touch else 0.5
	return maxi(480, roundi(reference * pow(short_side / 720.0, exponent)))


func resize_display() -> void:
	var window := get_window()
	var extent := display_extent(window.size)
	var base := Vector2i(extent, extent)
	if window.content_scale_size != base:
		window.content_scale_size = base
	layout_hud()


func layout_hud() -> void:
	var area := get_viewport().get_visible_rect()
	if OS.has_feature("mobile"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if safe.has_area():
			area = area.intersection(get_viewport().get_screen_transform().affine_inverse() * safe)
	arrange_controls(area)


func arrange_controls(area: Rect2) -> void:
	var bounds := area.grow(-8)
	safe_bounds = bounds
	finds.position = bounds.position + Vector2(0, 74)
	finds.size = Vector2(bounds.size.x, 0)
	minimap.layout(bounds, touch)
	layout_frame = -1
	var left := bounds.position.x
	var top := bounds.position.y
	var right := bounds.end.x
	var bottom := bounds.end.y
	var compact := touch or bounds.size.x < 800 or bounds.size.y < 460
	var factor := 0.8
	var health := health_label.get_parent() as Panel
	health.scale = Vector2.ONE * factor
	health.position = bounds.position
	$OxygenPanel.scale = health.scale
	$OxygenPanel.position = Vector2(left, top + 62)
	menu.size = Vector2(70, 44 if touch else 34)
	menu.position = Vector2(right - 70 if compact else right - 220, top)
	climate.visible = bounds.size.x >= 850
	climate.position = Vector2(bounds.get_center().x - 135,top + 3)
	climate.size = Vector2(270,24)
	coordinates.size = Vector2(174,24)
	coordinates.position = Vector2(bounds.get_center().x-87,top+maxf(48,climate.size.y+8))
	if bounds.size.x < 650:
		coordinates.position = Vector2(left,top+115)
	info.visible = compact
	info.size = menu.size
	info.position = Vector2(right - 144, top)
	$PowerPanel.visible = not compact or info.button_pressed
	$PowerPanel.scale = health.scale
	$PowerPanel.position = Vector2(right - $PowerPanel.size.x * factor, top + (menu.size.y + 5 if compact else 0))
	var cell := minf(82, floorf(bounds.size.x / 8))
	var narrow := bounds.size.x < 880
	pack_button.size = Vector2(cell * 3 - 4, 48)
	pack_button.position = Vector2(right - pack_button.size.x, bottom - 48)
	rooms.layout(bounds)
	notification.position = Vector2(minimap.position.x + minimap.size.x + 6, bottom - (174 if touch else 86))
	var slot_scale := 0.94 if touch else 0.82
	var width := 62 if touch else 54
	if narrow:
		width = mini(width, floori((bounds.size.x - cell * 3 - 4) / 6))
		slot_scale = minf(slot_scale, (width - 3.0) / 60.0)
	var start := left if narrow else floorf(bounds.get_center().x - (slots.size() * width - 5) / 2.0)
	for i in slots.size():
		slots[i].scale = Vector2.ONE * slot_scale
		slots[i].position = Vector2(start + i * width, bottom - 62 * slot_scale)
	var x := left
	for key in movement:
		if key == KEY_S:
			x = right - 134
		var button: Button = movement[key]
		button.visible = touch
		button.size = Vector2(64, 64)
		button.position = Vector2(x, bottom - 134)
		x += 70


# Reserve visible controls and building labels in viewport coordinates.
func place_display(desired: Rect2) -> Vector2:
	var frame := Engine.get_process_frames()
	if layout_frame != frame:
		layout_frame = frame
		occupied.clear()
		for control in get_children():
			if control is Control and control.visible:
				occupied.append(control.get_global_rect().grow(4))
	var limit := safe_bounds.end - desired.size
	var origin := desired.position.clamp(safe_bounds.position, limit)
	# Combine horizontal and vertical offsets to clear two adjacent panels.
	var xs := {origin.x: true}
	var ys := {origin.y: true}
	for obstacle in occupied:
		xs[clampf(obstacle.end.x, safe_bounds.position.x, limit.x)] = true
		xs[clampf(obstacle.position.x - desired.size.x, safe_bounds.position.x, limit.x)] = true
		ys[clampf(obstacle.end.y, safe_bounds.position.y, limit.y)] = true
		ys[clampf(obstacle.position.y - desired.size.y, safe_bounds.position.y, limit.y)] = true
	var best := origin
	var score := INF
	for x in xs:
		for y in ys:
			var rect := Rect2(Vector2(x, y), desired.size)
			var cost := rect.position.distance_to(origin)
			if cost >= score:
				continue
			for obstacle in occupied:
				cost += rect.intersection(obstacle).get_area() * 10
				if cost >= score:
					break
			if cost < score:
				score = cost
				best = rect.position
	occupied.append(Rect2(best, desired.size).grow(4))
	return best


func select_tool(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not player.is_dead:
			player.select_hand(-1)
			player.selected_slot = index
			update_hotbar()


func add_audio_row(column: VBoxContainer, channel: String, caption: String) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 110
	row.add_child(label)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(115, 36)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = GameAudio.volume(channel)
	row.add_child(slider)
	var percent := Label.new()
	percent.custom_minimum_size.x = 50
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	percent.text = "%d %%" % slider.value
	row.add_child(percent)
	slider.value_changed.connect(func(value: float):
		percent.text = "%d %%" % value
		GameAudio.change(channel, "volume", value)
	)
	var mute := CheckBox.new()
	mute.text = "Stumm"
	mute.button_pressed = GameAudio.muted(channel)
	mute.toggled.connect(func(on: bool): GameAudio.change(channel, "muted", on))
	row.add_child(mute)

var peace_toggle := CheckButton.new()

func sync_combat():
	peace_toggle.set_pressed_no_signal(get_parent().combat.peaceful)
	peace_toggle.text = "Friedlich" if get_parent().combat.peaceful else "Kämpfe aktiv"
	var rules = get_parent().rules
	peace_toggle.disabled = get_parent().get_node("Coop").joining or (rules.mode in [rules.SURVIVAL,rules.DEFENSE] and not rules.winner)

func create_save_menu() -> void:
	save_menu.layer = 100
	save_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	save_menu.hide()
	add_child(save_menu)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.08, 0.72)
	save_menu.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", surface())
	center.add_child(panel)
	var margin := MarginContainer.new()
	panel.add_child(margin)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	margin.add_child(column)
	var title := Label.new()
	title.text = "Pause"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", GOLD)
	var heading := HBoxContainer.new()
	column.add_child(heading)
	heading.add_child(title)
	for i in 5:
		var tab := Button.new()
		style_button(tab)
		tab.text = ["Karte","Statistik","Tutorial","Materialien","Grafik & Leistung"][i]
		tab.pressed.connect(journal.open.bind(i))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(tab)
	column.add_child(world_info)
	world_info.tooltip_text = "Automatische Sicherung alle 5 Spielminuten"
	var row := HBoxContainer.new()
	column.add_child(row)
	slot_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_picker.fit_to_longest_item = false
	slot_picker.clip_text = true
	row.add_child(slot_picker)
	var rename_button := Button.new()
	style_button(rename_button)
	rename_button.text = "Umbenennen"
	row.add_child(rename_button)
	rename_button.pressed.connect(func():
		SaveManager.rename_dialog(save_menu, slot_picker.get_selected_id(), refresh_slots.bind(slot_picker.selected))
	)
	slot_picker.item_selected.connect(select_slot)
	notification.add_theme_constant_override("outline_size", 4)
	add_child(notification)
	SaveManager.autosaved.connect(show_autosave)
	SaveManager.save_finished.connect(on_save_finished)
	save_button.text = "Speichern"
	save_button.pressed.connect(request_save)
	column.add_child(save_button)
	load_button.text = "Laden"
	load_button.pressed.connect(show_save_confirmation.bind(false))
	column.add_child(load_button)
	column.add_child(save_status)
	column.add_child(HSeparator.new())
	add_audio_row(column, GameAudio.MUSIC, "Musik")
	add_audio_row(column, GameAudio.EFFECTS, "Soundeffekte")
	var controls := Button.new()
	controls.text = "Tastenbelegung"
	controls.pressed.connect(dialogs.open_keys)
	var options := HBoxContainer.new()
	column.add_child(options)
	options.add_child(controls)
	options.add_child(peace_toggle)
	peace_toggle.tooltip_text = "Friedlich entfernt alle Gegner. Ausrüstung bleibt erhalten."
	peace_toggle.toggled.connect(func(value):
		get_parent().combat.set_peaceful(value)
		sync_combat()
	)
	var coop := Button.new()
	coop.text = "LAN-Spiel"
	style_button(coop)
	coop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_child(coop)
	coop.pressed.connect(func(): get_parent().get_node("Coop").open_menu())
	var resume := Button.new()
	resume.text = "Weiterspielen (Esc)"
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	resume.shortcut = Shortcut.new()
	resume.shortcut.events = [escape]
	resume.pressed.connect(close_save_menu)
	var navigation := HBoxContainer.new()
	column.add_child(navigation)
	navigation.add_child(resume)
	resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var home := Button.new()
	home.text = "Hauptmenü"
	style_button(home)
	navigation.add_child(home)
	var leave := ConfirmationDialog.new()
	leave.title = "Zum Hauptmenü?"
	leave.dialog_text = "Nicht gespeicherter Fortschritt geht verloren."
	leave.ok_button_text = "Verlassen"
	leave.cancel_button_text = "Abbrechen"
	save_menu.add_child(leave)
	home.pressed.connect(func(): leave.popup_centered())
	leave.confirmed.connect(func():
		if SaveManager.is_saving:
			await SaveManager.save_finished
		if not is_inside_tree():
			return
		var lan = get_parent().get_node("Coop")
		if lan.peer:
			lan.peer.close()
			multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		Worlds.return_to_menu()
	)
	for action in [save_button, load_button, controls, resume, slot_picker]:
		style_button(action)
		action.custom_minimum_size.y = 36
	save_menu.add_child(confirmation)
	confirmation.cancel_button_text = "Abbrechen"
	confirmation.confirmed.connect(func(): apply_slot_action(pending_save))


func open_menu() -> void:
	sync_combat()
	var terrain = get_parent().get_node("Terrain")
	world_info.text = Worlds.NAMES[terrain.profile] + (" · Seed %d" % terrain.map_seed if terrain.map_seed >= 0 else " · Ohne Seed")
	fingers.clear()
	update_movement()
	get_tree().paused = true
	refresh_slots(maxi(0, slot_picker.selected))
	save_menu.show()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if rooms.active:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		diagnostics.visible = not diagnostics.visible
		power_saver.settings.stats = diagnostics.visible
		power_saver.save_settings()
		if journal.visible and journal.page == 4:
			journal.show_page(4)
		sample_delay = 0.0
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if not touch:
			touch = true
			resize_display()
		if event.pressed:
			for key in movement:
				if movement[key].get_rect().has_point(event.position):
					fingers[event.index] = key
		else:
			fingers.erase(event.index)
		update_movement()
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not get_tree().paused and not player.inventory_open and not event.ctrl_pressed and minimap.handle_key(Bindings.logical(event)):
		get_viewport().set_input_as_handled()
		return
	var quick: bool = event.ctrl_pressed and event.keycode in [KEY_F11, KEY_F12]
	if get_tree().paused or (event.keycode not in [KEY_F1, KEY_ESCAPE] and not quick):
		return
	if event.keycode == KEY_ESCAPE and (player.inventory_open or rooms.builder.build_mode):
		return
	get_viewport().set_input_as_handled()
	open_menu()
	if quick:
		if event.keycode == KEY_F11:
			request_save()
		elif not load_button.disabled:
			show_save_confirmation(false)


func refresh_slots(index: int) -> void:
	var selected := slot_picker.get_item_id(index) if index < slot_picker.item_count else 1
	slot_picker.clear()
	var entries: Array[int] = []
	for generation in SaveManager.BACKUPS + 1:
		for i in SaveManager.SLOT_STRIDE:
			# Automatischen Spielstand jeweils hinter den manuellen Plätzen anzeigen.
			entries.append(generation * SaveManager.SLOT_STRIDE + (i + 1) % SaveManager.SLOT_STRIDE)
	for slot in entries:
		var path := SaveManager.slot_path(slot)
		if slot > SaveManager.SLOT_COUNT and not FileAccess.file_exists(path):
			continue
		var title := SaveManager.slot_title(slot)
		var stamp := "Leer"
		if FileAccess.file_exists(path):
			var time := FileAccess.get_modified_time(path) + int(Time.get_time_zone_from_system().bias) * 60
			stamp = Time.get_datetime_string_from_unix_time(time, true)
		slot_picker.add_item(title + "   ·   " + stamp, slot)
	index = maxi(0, slot_picker.get_item_index(selected))
	slot_picker.select(index)
	select_slot(index)


func select_slot(index: int) -> void:
	var slot := slot_picker.get_item_id(index)
	save_button.disabled = SaveManager.is_saving or slot == SaveManager.AUTO_SLOT or slot > SaveManager.SLOT_COUNT
	load_button.disabled = SaveManager.is_saving or get_parent().get_node("Coop").hosting or not FileAccess.file_exists(SaveManager.slot_path(slot))
	save_status.text = "Nur zum Laden" if save_button.disabled else "Spiel pausiert"
	if SaveManager.is_saving:
		save_status.text = "Speichert im Hintergrund …"


func close_save_menu() -> void:
	save_menu.hide()
	get_tree().paused = false


func request_save() -> void:
	if save_button.disabled:
		return
	if not FileAccess.file_exists(SaveManager.slot_path(slot_picker.get_selected_id())):
		apply_slot_action(true)
	else:
		show_save_confirmation(true)


func show_save_confirmation(saving: bool) -> void:
	confirmation.title = "Speichern" if saving else "Laden"
	confirmation.dialog_text = "Spielstand überschreiben?" if saving else "Aktuelle Welt ersetzen?\nUngesicherte Änderungen gehen verloren."
	confirmation.ok_button_text = "Überschreiben" if saving else "Laden"
	pending_save = saving
	confirmation.popup_centered()


func apply_slot_action(saving: bool) -> void:
	var slot := slot_picker.get_selected_id()
	if saving:
		if SaveManager.start_save(get_parent(), slot):
			select_slot(slot_picker.selected)
		else:
			save_status.text = "Speichern fehlgeschlagen."
		return
	var ok := SaveManager.load_game(get_parent(), slot)
	refresh_slots(slot_picker.selected)
	sync_combat()
	save_status.text = "Spiel geladen." if ok else "Spielstand fehlt oder ist beschädigt."


func on_save_finished(slot: int, success: bool) -> void:
	if save_menu.visible:
		refresh_slots(slot_picker.selected)
	if slot == SaveManager.AUTO_SLOT:
		return
	var message := SaveManager.slot_title(slot) + (" gespeichert." if success else " konnte nicht gespeichert werden.")
	if save_menu.visible:
		save_status.text = message
	else:
		notification.text = message
		notification_time = 4.0


func show_autosave(success: bool) -> void:
	notification.text = "Automatisch gespeichert" if success else "Automatisches Speichern fehlgeschlagen"
	notification_time = 4.0


func sample_performance(delta: float):
	sample_delay -= delta
	if sample_delay > 0:
		return
	sample_delay = 0.5
	var water = $"../Water"
	var nature = $"../Nature"
	diagnostics.text = "%d FPS   |   Frame %.1f ms   |   Physik %.1f ms\nWasser aktiv %d / %d\nLava + Öl aktiv %d / %d   |   Blöcke %d" % [
		Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS)*1000,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000,
		water.active_pixels.size(), water.water_pixels.size(), nature.moving.size(),
		nature.fluids.size(), nature.fluid_cells.size()]

func _process(_delta):
	var location := "X %05d   ·   Y %05d" % [floori(player.position.x),floori(player.position.y)]
	if not climate.visible:
		location += "\nTag %d" % $"../Nature".day_number()
	if coordinates.text != location:
		coordinates.text = location
	if diagnostics.visible:
		sample_performance(_delta)
	notification_time = maxf(0.0, notification_time - _delta)
	if notification.visible != (notification_time > 0.0):
		notification.visible = notification_time > 0.0
	update_oxygen_display()
	update_power_display()

	var caption: String = rooms.pack_caption()
	if pack_button.text != caption:
		pack_button.text = caption
	var occupied: int = player.inventory.size() - player.inventory.count(null)
	if occupied_slots != occupied:
		occupied_slots = occupied
		pack_button.tooltip_text = "Inventar · %d von %d Plätzen belegt" % [occupied, player.inventory.size()]
		pack_button.queue_redraw()

	if selected_slot != player.selected_slot or tool_level != get_parent().research.level:
		update_hotbar()

	var health := [player.health, player.MAX_HEALTH, player.is_dead, ceili(player.respawn_timer) if player.is_dead else 0]
	if last_health == health:
		return
	last_health = health
	health_bar.max_value = player.MAX_HEALTH
	health_bar.value = player.health

	health_label.text = (
		"Leben: "
		+ str(player.health)
		+ " / "
		+ str(player.MAX_HEALTH)
	)

	# Farbe der Lebensanzeige
	if player.health > 60:
		health_fill_style.bg_color = MINT

	elif player.health > 25:
		health_fill_style.bg_color = Color("#E3AD40")

	else:
		health_fill_style.bg_color = CORAL

	# Wiederbelebung anzeigen
	if player.is_dead:
		health_label.text = (
			"Respawn: "
			+ str(ceili(player.respawn_timer))
			+ " s"
		)


# Lebensanzeige erstellen
func create_health_display():
	var panel = create_panel(
		Vector2.ZERO,
		Vector2(220, 72)
	)

	health_label = create_label(
		panel,
		"Leben: 100 / 100",
		Vector2(12, 6)
	)

	badge(panel, health_label, "heart", CORAL)
	health_bar = ProgressBar.new()
	health_bar.position = Vector2(12, 39)
	health_bar.size = Vector2(196, 14)
	style_track(health_bar)

	health_bar.max_value = 100
	health_bar.value = 100
	health_bar.show_percentage = false

	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	health_fill_style = StyleBoxFlat.new()
	health_fill_style.bg_color = MINT
	health_fill_style.set_corner_radius_all(6)

	health_bar.add_theme_stylebox_override(
		"fill",
		health_fill_style
	)

	panel.add_child(health_bar)
	health_bar.draw.connect(func():
		for i in range(1, 10):
			health_bar.draw_rect(Rect2(roundf(i * 19.6), 0, 2, 14), SURFACE)
	)




# Werkzeugleiste erstellen




func draw_capacity():
	if occupied_slots < 0 or player.inventory.is_empty():
		return
	var track := Rect2(9, pack_button.size.y - 7, pack_button.size.x - 18, 3)
	pack_button.draw_rect(track, TRACK)
	track.size.x *= float(occupied_slots) / player.inventory.size()
	pack_button.draw_rect(track, GOLD if occupied_slots == player.inventory.size() else MINT)


func create_hotbar():

	var tool_names = [
		"Schaufel",
		"Hacke",
		"Axt",
		"Hammer",
		"Kelle",
		"Kabel"
	]

	for i in range(tool_names.size()):
		var panel = create_panel(Vector2.ZERO, Vector2(60, 62))
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		panel.tooltip_text = ["Erde graben", "Gestein und Erze abbauen", "Bäume fällen", "", "Mauern errichten", "Stromanschlüsse verbinden"][i]
		panel.mouse_entered.connect(func(): panel.self_modulate = Color(1.3,1.3,1.3))
		panel.mouse_exited.connect(func(): panel.self_modulate = Color.WHITE)
		panel.gui_input.connect(select_tool.bind(i))
		if i == 3:
			panel.tooltip_text = "Reparieren: %s · Abriss: %s 1,5 s halten" % [Bindings.caption(KEY_R), Bindings.caption(KEY_X)]
			Bindings.changed.connect(func(): panel.tooltip_text = "Reparieren: %s · Abriss: %s 1,5 s halten" % [Bindings.caption(KEY_R), Bindings.caption(KEY_X)])
		slots.append(panel)

		var number := create_label(panel, Bindings.caption(KEY_1 + i), Vector2(6, 3))
		Bindings.changed.connect(func(): number.text = Bindings.caption(KEY_1 + i))
		number.add_theme_font_size_override("font_size", 12)
		number.add_theme_color_override("font_color", MUTED)
		var caption := create_label(panel, tool_names[i], Vector2(0, 39))
		caption.name = "Caption"
		caption.add_theme_font_size_override("font_size", 13)
		caption.anchor_right = 1.0
		caption.offset_right = 0
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.draw.connect(draw_tool.bind(panel, i))


# Die Werkzeuge teilen sich Griff und Materialfarben.
func draw_tool(panel: Panel, index: int) -> void:
	panel.draw_rect(Rect2(4,3,14,17), TRACK)
	if index == selected_slot:
		var center := panel.size.x / 2
		panel.draw_rect(Rect2(center - 10, 0, 20, 3), GOLD)
		panel.draw_circle(Vector2(center + 2, 22), 17, Color("#ffd07919"), true, -1, true)
	var steel := Color("#efb479") if index < 3 and tool_level == 1 else Color("#bcdbe2")
	var wood := Color("#d99660")
	panel.draw_set_transform(Vector2(panel.size.x / 2 + 2, 22), 0.72)
	if index < 5:
		panel.draw_line(Vector2(0, -9), Vector2(0, 15), wood, 5, true)
		panel.draw_line(Vector2(0, 10), Vector2(0, 15), GOLD, 5, true)
	match index:
		0:
			panel.draw_colored_polygon(PackedVector2Array([Vector2(-8,-5), Vector2(-7,-14),
				Vector2(0,-18), Vector2(7,-14), Vector2(8,-5)]), steel)
			panel.draw_circle(Vector2(0,14), 4, wood, false, 2, true)
		1:
			if tool_level >= 7:
				panel.draw_rect(Rect2(-10,-9,20,13), GOLD)
				panel.draw_rect(Rect2(-6,-6,9,4), SURFACE)
				panel.draw_line(Vector2(10,-2), Vector2(20,-2), steel, 4)
			else:
				panel.draw_polyline(PackedVector2Array([Vector2(-15,-4), Vector2(-9,-9),
					Vector2(0,-11), Vector2(9,-9), Vector2(15,-4)]), steel, 4, true)
		2:
			panel.draw_colored_polygon(PackedVector2Array([Vector2(-5,-14), Vector2(10,-16),
				Vector2(13,-2), Vector2(-5,-7)]), steel)
			panel.draw_line(Vector2(10,-16), Vector2(13,-2), INK, 3, true)
		3:
			panel.draw_rect(Rect2(-12,-15,24,10), steel)
			panel.draw_rect(Rect2(7,-16,6,12), INK)
		4:
			panel.draw_colored_polygon(PackedVector2Array([Vector2(0,-18), Vector2(10,1), Vector2(-10,1)]), steel)
		5:
			for radius in [6, 11]:
				panel.draw_circle(Vector2.ZERO, radius, GOLD, false, 3, true)
			panel.draw_line(Vector2(0,11), Vector2(15,11), GOLD, 3, true)
			panel.draw_rect(Rect2(12,7,5,8), steel)
	panel.draw_set_transform(Vector2.ZERO)


func update_hotbar():
	tool_level = get_parent().research.level
	slots[1].get_node("Caption").text = "Bohrer" if tool_level >= 7 else "Hacke"
	selected_slot = player.selected_slot
	for i in slots.size():
		var active := i == selected_slot
		slots[i].add_theme_stylebox_override("panel", surface(active))
		slots[i].queue_redraw()
		slots[i].get_node("Caption").add_theme_color_override("font_color", GOLD if active else INK)


func surface(active := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#41372a") if active else SURFACE
	style.border_color = GOLD if active else EDGE
	style.set_border_width_all(2 if active else 1)
	style.set_corner_radius_all(7)
	style.corner_radius_bottom_right = 13
	style.border_width_bottom = 3 if active else 2
	style.shadow_color = Color("#030b1255")
	style.shadow_offset = Vector2(0, 2)
	style.shadow_size = 3
	return style


func style_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style := surface(state in ["pressed", "hover_pressed"])
		if state == "hover":
			style.bg_color = Color("#294551")
		style.set_content_margin_all(6)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_pressed_color", GOLD)


func style_track(bar: ProgressBar) -> void:
	var background := StyleBoxFlat.new()
	background.bg_color = TRACK
	background.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", background)


func create_panel(
	pos: Vector2,
	panel_size: Vector2
) -> Panel:

	var panel = Panel.new()

	panel.position = pos
	panel.size = panel_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	panel.add_theme_stylebox_override("panel", surface())

	add_child(panel)

	return panel


# Text erstellen
func create_label(
	parent: Control,
	content: String,
	pos: Vector2
) -> Label:

	var label = Label.new()

	label.text = content
	label.position = pos
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	label.add_theme_font_size_override(
		"font_size",
		17
	)

	label.add_theme_color_override(
		"font_color",
		INK
	)

	parent.add_child(label)

	return label


func update_oxygen_display():
	var diving: bool = get_parent().combat.gear[4]
	var air := [player.is_dead, player.head_underwater, player.oxygen, diving]
	if last_air == air:
		return
	last_air = air

	var panel = get_node_or_null("OxygenPanel")

	if panel == null:

		panel = create_panel(
			Vector2.ZERO,
			Vector2(220, 65)
		)

		panel.name = "OxygenPanel"

		var label = create_label(
			panel,
			"Sauerstoff",
			Vector2(12, 4)
		)

		badge(panel, label, "air", Color("#64caff"))
		label.name = "OxygenLabel"

		var bar = ProgressBar.new()

		bar.name = "OxygenBar"
		bar.position = Vector2(12, 34)
		bar.size = Vector2(196, 14)
		style_track(bar)
		bar.max_value = player.MAX_OXYGEN
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var style = StyleBoxFlat.new()

		style.bg_color = Color("#64caff")
		style.set_corner_radius_all(6)

		bar.add_theme_stylebox_override(
			"fill",
			style
		)

		panel.add_child(bar)

	panel.visible = (
		not player.is_dead
		and (
			player.head_underwater
			or player.oxygen < player.MAX_OXYGEN
		)
	)

	panel.get_node("OxygenBar").value = player.oxygen

	panel.get_node("OxygenLabel").text = (
		"Sauerstoff: "
		+ str(ceili(player.oxygen * (4 if diving else 1)))
		+ " s"
	)


# Stromanzeige mit zusammengefasstem Energiespeicher.
func update_power_display():

	var power = get_parent().get_node_or_null(
		"PowerManager"
	)

	if power == null:
		return

	var values := [roundi(power.total_production), roundi(power.total_consumption),
		roundi(power.available_power), power.total_delivered < power.total_consumption,
		roundi(power.total_consumption - power.total_delivered), power.total_storage_capacity,
		power.total_stored_energy, roundi(power.total_charging_power), roundi(power.total_discharging_power),
		power.total_charging_power > 0.01, power.total_discharging_power > 0.01]
	if last_power == values:
		return
	last_power = values
	var panel = get_node_or_null("PowerPanel")

	if panel == null:

		panel = create_panel(
			Vector2.ZERO,
			Vector2(180, 190)
		)

		panel.name = "PowerPanel"

		var heading = create_label(
			panel,
			"Energie",
			Vector2(12, 4)
		)

		heading.add_theme_color_override(
			"font_color",
			GOLD
		)

		badge(panel, heading, "power", GOLD)
		var production = create_label(
			panel,
			"Erzeugung: 0 E",
			Vector2(12, 32)
		)

		production.name = "Production"
		production.add_theme_font_size_override("font_size", 16)

		var consumption = create_label(
			panel,
			"Bedarf: 0 E",
			Vector2(12, 54)
		)

		consumption.name = "Consumption"
		consumption.add_theme_font_size_override("font_size", 16)

		var balance = create_label(
			panel,
			"Reserve: 0 E",
			Vector2(12, 76)
		)

		balance.name = "Balance"
		balance.add_theme_font_size_override("font_size", 16)

		create_storage_display(panel)

	panel.get_node("Production").text = (
		"Erzeugung: "
		+ str(roundi(power.total_production))
		+ " E"
	)

	panel.get_node("Consumption").text = (
		"Bedarf: "
		+ str(roundi(power.total_consumption))
		+ " E"
	)

	var balance = panel.get_node("Balance")

	# Verbleibende freie Erzeugerleistung, nach dem Laden der Batterien.
	balance.text = (
		"Reserve: "
		+ str(roundi(power.available_power))
		+ " E"
	)

	# Auch Batterieleistung zaehlt als gelieferte Verbraucherleistung.
	if power.total_delivered < power.total_consumption:

		balance.text = (
			"Fehlen: "
			+ str(roundi(
				power.total_consumption
				- power.total_delivered
			))
			+ " E"
		)

		balance.add_theme_color_override(
			"font_color",
			CORAL
		)

	else:

		balance.add_theme_color_override(
			"font_color",
			MINT
		)

	update_storage_display(panel, power)


# Speicheranzeige einmal erstellen, danach nur Werte aktualisieren.
func create_storage_display(panel: Panel):

	var separator = ColorRect.new()
	separator.position = Vector2(12, 103)
	separator.size = Vector2(156, 1)
	separator.color = EDGE
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(separator)

	var storage = create_label(
		panel,
		"Speicher: 0 / 0 E",
		Vector2(12, 109)
	)

	storage.name = "Storage"
	storage.add_theme_font_size_override("font_size", 13)
	storage.size = Vector2(156, 18)
	storage.clip_text = true

	var storage_bar = ProgressBar.new()
	storage_bar.name = "StorageBar"
	storage_bar.position = Vector2(15, 133)
	storage_bar.size = Vector2(110, 10)
	storage_bar.min_value = 0.0
	storage_bar.max_value = 1.0
	storage_bar.step = 0.01
	storage_bar.value = 0.0
	storage_bar.show_percentage = false
	storage_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background_style = StyleBoxFlat.new()
	background_style.bg_color = TRACK
	background_style.set_corner_radius_all(2)
	storage_bar.add_theme_stylebox_override("background", background_style)

	storage_fill_style = StyleBoxFlat.new()
	storage_fill_style.bg_color = MINT
	storage_fill_style.set_corner_radius_all(2)
	storage_bar.add_theme_stylebox_override("fill", storage_fill_style)

	panel.add_child(storage_bar)
	storage_bar.draw.connect(func():
		storage_bar.draw_rect(Rect2(-2,-2,114,14), MUTED, false, 1)
		storage_bar.draw_rect(Rect2(113,2,3,6), MUTED)
		for i in range(1,10):
			storage_bar.draw_rect(Rect2(i*11-1,0,2,10), TRACK)
	)
	var percent = create_label(panel,"–",Vector2(131,128))
	percent.name = "StoragePercent"
	percent.size = Vector2(38,18)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	percent.add_theme_font_size_override("font_size",12)

	var charge = create_label(
		panel,
		"Laden: 0 E/s",
		Vector2(12, 147)
	)

	charge.name = "Charge"
	charge.add_theme_font_size_override("font_size", 14)

	var discharge = create_label(
		panel,
		"Entladen: 0 E/s",
		Vector2(12, 166)
	)

	discharge.name = "Discharge"
	discharge.add_theme_font_size_override("font_size", 14)


# Alle Batterien zusammen anzeigen, auch in getrennten Stromnetzen.
func update_storage_display(panel: Panel, power: Node2D):

	var capacity: float = maxf(0.0, power.total_storage_capacity)
	var stored: float = clampf(power.total_stored_energy, 0.0, capacity)
	var charging: float = maxf(0.0, power.total_charging_power)
	var discharging: float = maxf(0.0, power.total_discharging_power)

	var storage: Label = panel.get_node("Storage")
	var storage_bar: ProgressBar = panel.get_node("StorageBar")
	var charge: Label = panel.get_node("Charge")
	var discharge: Label = panel.get_node("Discharge")

	# Bei null Batterien darf die ProgressBar keinen Maximalwert von null haben.
	storage_bar.max_value = maxf(1.0, capacity)
	storage_bar.value = stored
	var percent: Label = panel.get_node("StoragePercent")
	percent.text = "%d%%" % roundi(100*stored/capacity) if capacity > 0 else "–"

	if capacity <= 0.0:

		if storage.text != "Keine Batterie":
			storage.text = "Keine Batterie"
			storage.add_theme_font_size_override("font_size", 13)

		storage.add_theme_color_override("font_color", MUTED)
		storage_fill_style.bg_color = Color("#777B80")

	else:

		var storage_text := "Speicher: %d / %d E" % [
			roundi(stored),
			roundi(capacity)
		]

		# Nur neu vermessen, wenn sich der angezeigte Zahlenwert aendert.
		if storage.text != storage_text:

			storage.text = storage_text

			var font = storage.get_theme_font("font")
			var font_size := 13

			while font_size > 10:
				if font.get_string_size(storage.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= 156.0:
					break
				font_size -= 1

			storage.add_theme_font_size_override("font_size", font_size)

		storage.add_theme_color_override("font_color", INK)

		var ratio := stored / capacity

		if ratio <= 0.15:
			storage_fill_style.bg_color = CORAL
		elif ratio <= 0.45:
			storage_fill_style.bg_color = GOLD
		else:
			storage_fill_style.bg_color = MINT
	percent.add_theme_color_override("font_color",storage_fill_style.bg_color)

	# Getrennte Anzeigen: in einem Netz kann geladen, waehrenddessen in
	# einem anderen Netz entladen werden.
	charge.text = "Laden: +" + str(roundi(charging)) + " E/s" if charging >= 0.5 else "Laden: 0 E/s"
	charge.add_theme_color_override(
		"font_color",
		MINT if charging > 0.01 else MUTED
	)

	discharge.text = "Entladen: -" + str(roundi(discharging)) + " E/s" if discharging >= 0.5 else "Entladen: 0 E/s"
	discharge.add_theme_color_override(
		"font_color",
		GOLD if discharging > 0.01 else MUTED
	)


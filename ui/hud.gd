extends CanvasLayer

const PIXELS_PER_RESOURCE = 100

var earth_label: Label
var stone_label: Label
var gold_label: Label

var health_label: Label
var health_bar: ProgressBar
var health_fill_style: StyleBoxFlat
var storage_fill_style: StyleBoxFlat

var carried_label: Label

var selected_slot := -1
var slots: Array[Panel] = []

@onready var player = $"../Player"
var save_menu := CanvasLayer.new()
var save_status := Label.new()
var load_button := Button.new()
var confirmation := ConfirmationDialog.new()
var pending_save := false
var slot_picker := OptionButton.new()
var save_button := Button.new()
var notification := Label.new()
var notification_time := 0.0


func _ready():
	create_health_display()
	create_resource_display()
	create_hotbar()
	create_carried_display()
	create_save_menu()
	update_hotbar()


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
	center.add_child(panel)
	var margin := MarginContainer.new()
	panel.add_child(margin)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var title := Label.new()
	title.text = "Spielstände"
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)
	var hint := Label.new()
	hint.text = "Automatische Sicherung alle 5 Spielminuten"
	column.add_child(hint)
	column.add_child(slot_picker)
	slot_picker.item_selected.connect(select_slot)
	notification.position = Vector2(16, 480)
	notification.add_theme_constant_override("outline_size", 4)
	add_child(notification)
	SaveManager.autosaved.connect(show_autosave)
	save_button.text = "Speichern"
	save_button.pressed.connect(request_save)
	column.add_child(save_button)
	load_button.text = "Laden"
	load_button.pressed.connect(show_save_confirmation.bind(false))
	column.add_child(load_button)
	column.add_child(save_status)
	var resume := Button.new()
	resume.text = "Weiterspielen (Esc)"
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	resume.shortcut = Shortcut.new()
	resume.shortcut.events = [escape]
	resume.pressed.connect(close_save_menu)
	column.add_child(resume)
	save_menu.add_child(confirmation)
	confirmation.cancel_button_text = "Abbrechen"
	confirmation.confirmed.connect(func(): apply_slot_action(pending_save))


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var quick: bool = event.ctrl_pressed and event.keycode in [KEY_F11, KEY_F12]
	if get_tree().paused or (event.keycode != KEY_F1 and not quick):
		return
	get_viewport().set_input_as_handled()
	get_tree().paused = true
	refresh_slots(maxi(0, slot_picker.selected))
	save_menu.show()
	if quick:
		if event.keycode == KEY_F11:
			request_save()
		elif not load_button.disabled:
			show_save_confirmation(false)


func refresh_slots(index: int) -> void:
	slot_picker.clear()
	for i in range(SaveManager.SLOT_COUNT + 1):
		var slot := (i + 1) % (SaveManager.SLOT_COUNT + 1)
		var path := SaveManager.slot_path(slot)
		var title := "Automatisch" if slot == 0 else "Spielstand %d" % slot
		var stamp := "Leer"
		if FileAccess.file_exists(path):
			var time := FileAccess.get_modified_time(path) + int(Time.get_time_zone_from_system().bias) * 60
			stamp = Time.get_datetime_string_from_unix_time(time, true)
		slot_picker.add_item(title + "   ·   " + stamp, slot)
	slot_picker.select(index)
	select_slot(index)


func select_slot(index: int) -> void:
	var slot := slot_picker.get_item_id(index)
	save_button.disabled = slot == SaveManager.AUTO_SLOT
	load_button.disabled = not FileAccess.file_exists(SaveManager.slot_path(slot))
	save_status.text = "Nur zum Laden" if save_button.disabled else "Spiel pausiert"


func close_save_menu() -> void:
	save_menu.hide()
	get_tree().paused = false


func request_save() -> void:
	if save_button.disabled:
		return
	if load_button.disabled:
		apply_slot_action(true)
	else:
		show_save_confirmation(true)


func show_save_confirmation(saving: bool) -> void:
	confirmation.title = "Speichern" if saving else "Laden"
	confirmation.dialog_text = "Spielstand überschreiben?" if saving else "Aktuelle Welt ersetzen? Ungesicherte Änderungen gehen verloren."
	confirmation.ok_button_text = "Überschreiben" if saving else "Laden"
	pending_save = saving
	confirmation.popup_centered()


func apply_slot_action(saving: bool) -> void:
	var slot := slot_picker.get_selected_id()
	var ok := SaveManager.save_game(get_parent(), slot) if saving else SaveManager.load_game(get_parent(), slot)
	refresh_slots(slot_picker.selected)
	if saving:
		save_status.text = "Spiel gespeichert." if ok else "Speichern fehlgeschlagen."
	else:
		save_status.text = "Spiel geladen." if ok else "Spielstand fehlt oder ist beschädigt."


func show_autosave(success: bool) -> void:
	notification.text = "Automatisch gespeichert" if success else "Automatisches Speichern fehlgeschlagen"
	notification_time = 4.0


func _process(_delta):
	notification_time = maxf(0.0, notification_time - _delta)
	notification.visible = notification_time > 0.0
	update_oxygen_display()
	update_power_display()
	var earth_amount = floori(
		float(player.collected_earth)
		/ PIXELS_PER_RESOURCE
	)

	earth_label.text = "Erde: " + str(earth_amount)
	stone_label.text = "Stein: physisch"
	gold_label.text = "Gold: physisch"

	update_carried_display()

	if selected_slot != player.selected_slot:
		update_hotbar()

	# Lebensenergie aktualisieren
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
		health_fill_style.bg_color = Color("#4CAF50")

	elif player.health > 25:
		health_fill_style.bg_color = Color("#E3AD40")

	else:
		health_fill_style.bg_color = Color("#D9534F")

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
		Vector2(16, 16),
		Vector2(220, 72)
	)

	health_label = create_label(
		panel,
		"Leben: 100 / 100",
		Vector2(12, 6)
	)

	health_bar = ProgressBar.new()
	health_bar.position = Vector2(12, 36)
	health_bar.size = Vector2(196, 20)

	health_bar.max_value = 100
	health_bar.value = 100
	health_bar.show_percentage = false

	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	health_fill_style = StyleBoxFlat.new()
	health_fill_style.bg_color = Color("#4CAF50")
	health_fill_style.set_corner_radius_all(3)

	health_bar.add_theme_stylebox_override(
		"fill",
		health_fill_style
	)

	panel.add_child(health_bar)


# Rohstoffanzeige erstellen
func create_resource_display():
	var panel = create_panel(
		Vector2(764, 16),
		Vector2(180, 138)
	)

	create_label(
		panel,
		"Rohstoffe",
		Vector2(12, 6)
	)

	earth_label = create_label(
		panel,
		"Erde: 0",
		Vector2(12, 38)
	)

	earth_label.add_theme_color_override(
		"font_color",
		Color("#D6A579")
	)

	stone_label = create_label(
		panel,
		"Stein: physisch",
		Vector2(12, 66)
	)

	stone_label.add_theme_color_override(
		"font_color",
		Color("#BFC3C9")
	)

	gold_label = create_label(
		panel,
		"Gold: physisch",
		Vector2(12, 94)
	)

	gold_label.add_theme_color_override(
		"font_color",
		Color("#EAC65B")
	)


# Werkzeugleiste erstellen




func create_hotbar():

	var slot_size = 58
	var spacing = 6

	var tool_names = [
		"Schauf.",
		"Hacke",
		"Axt",
		"Hammer",
		"Kelle",
		"Kabel"
	]

	var total_width = (
		slot_size * tool_names.size()
		+ spacing * (tool_names.size() - 1)
	)

	var start_x = (960.0 - total_width) / 2.0

	for i in range(tool_names.size()):

		var panel = create_panel(
			Vector2(
				start_x + i * (slot_size + spacing),
				466
			),
			Vector2(slot_size, slot_size)
		)

		slots.append(panel)

		create_label(
			panel,
			str(i + 1),
			Vector2(5, 1)
		)

		var tool_label = create_label(
			panel,
			tool_names[i],
			Vector2(5, 28)
		)

		tool_label.add_theme_font_size_override(
			"font_size",
			13
		)






# Ausgewaehltes Werkzeug hervorheben
func update_hotbar():
	selected_slot = player.selected_slot

	for i in range(slots.size()):
		var style = StyleBoxFlat.new()

		style.bg_color = Color("#202830EE")
		style.set_corner_radius_all(5)
		style.set_border_width_all(2)

		if i == selected_slot:
			style.border_color = Color("#E7C56D")
		else:
			style.border_color = Color("#666B73")

		slots[i].add_theme_stylebox_override(
			"panel",
			style
		)


# Gegenstandsplatz erstellen
func create_carried_display():
	var panel = create_panel(
		Vector2(660, 360),
		Vector2(284, 78)
	)

	var heading = create_label(
		panel,
		"Getragener Gegenstand",
		Vector2(12, 6)
	)

	heading.add_theme_font_size_override(
		"font_size",
		16
	)

	carried_label = create_label(
		panel,
		"Leer",
		Vector2(12, 34)
	)


# Getragenen Gegenstand anzeigen

func update_carried_display():

	if not is_instance_valid(player.carried_item):

		carried_label.text = "Leer"

		carried_label.add_theme_color_override(
			"font_color",
			Color("#AAAAAA")
		)

		return

	var item_names = [
		"Stein",
		"Gold",
		"Holz",
		"Brett",
		"Ziegel",
		"Goldbarren",
		"Kohle"
	]

	var item_colors = [
		Color("#BFC3C9"),
		Color("#EAC65B"),
		Color("#98663C"),
		Color("#D6A579"),
		Color("#D68A6B"),
		Color("#FFE394"),
		Color("#A0A4AC")
	]

	var type = player.carried_item.item_type

	if type >= 0 and type < item_names.size():

		carried_label.text = item_names[type]

		carried_label.add_theme_color_override(
			"font_color",
			item_colors[type]
		)


# Panel erstellen
func create_panel(
	pos: Vector2,
	panel_size: Vector2
) -> Panel:

	var panel = Panel.new()

	panel.position = pos
	panel.size = panel_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style = StyleBoxFlat.new()

	style.bg_color = Color("#202830EE")
	style.border_color = Color("#666B73")
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)

	panel.add_theme_stylebox_override(
		"panel",
		style
	)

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
		20
	)

	label.add_theme_color_override(
		"font_color",
		Color.WHITE
	)

	parent.add_child(label)

	return label


func update_oxygen_display():

	var panel = get_node_or_null("OxygenPanel")

	if panel == null:

		panel = create_panel(
			Vector2(16, 96),
			Vector2(220, 65)
		)

		panel.name = "OxygenPanel"

		var label = create_label(
			panel,
			"Sauerstoff",
			Vector2(12, 4)
		)

		label.name = "OxygenLabel"

		var bar = ProgressBar.new()

		bar.name = "OxygenBar"
		bar.position = Vector2(12, 34)
		bar.size = Vector2(196, 18)
		bar.max_value = player.MAX_OXYGEN
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var style = StyleBoxFlat.new()

		style.bg_color = Color("#4299D9")
		style.set_corner_radius_all(3)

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
		+ str(ceili(player.oxygen))
		+ " s"
	)


# Stromanzeige mit zusammengefasstem Energiespeicher.
func update_power_display():

	var power = get_parent().get_node_or_null(
		"PowerManager"
	)

	if power == null:
		return

	var panel = get_node_or_null("PowerPanel")

	if panel == null:

		# Zwischen Ressourcenanzeige (bis y154) und Gegenstandsplatz (ab y360).
		panel = create_panel(
			Vector2(764, 162),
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
			Color("#E7C56D")
		)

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
			Color("#D9534F")
		)

	else:

		balance.add_theme_color_override(
			"font_color",
			Color("#4CAF50")
		)

	update_storage_display(panel, power)


# Speicheranzeige einmal erstellen, danach nur Werte aktualisieren.
func create_storage_display(panel: Panel):

	var separator = ColorRect.new()
	separator.position = Vector2(12, 103)
	separator.size = Vector2(156, 1)
	separator.color = Color("#666B73")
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
	storage_bar.position = Vector2(12, 132)
	storage_bar.size = Vector2(156, 10)
	storage_bar.min_value = 0.0
	storage_bar.max_value = 1.0
	storage_bar.step = 0.01
	storage_bar.value = 0.0
	storage_bar.show_percentage = false
	storage_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background_style = StyleBoxFlat.new()
	background_style.bg_color = Color("#333333")
	background_style.set_corner_radius_all(2)
	storage_bar.add_theme_stylebox_override("background", background_style)

	storage_fill_style = StyleBoxFlat.new()
	storage_fill_style.bg_color = Color("#4CAF50")
	storage_fill_style.set_corner_radius_all(2)
	storage_bar.add_theme_stylebox_override("fill", storage_fill_style)

	panel.add_child(storage_bar)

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

	if capacity <= 0.0:

		if storage.text != "Keine Batterie":
			storage.text = "Keine Batterie"
			storage.add_theme_font_size_override("font_size", 13)

		storage.add_theme_color_override("font_color", Color("#BFC3C9"))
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

		storage.add_theme_color_override("font_color", Color.WHITE)

		var ratio := stored / capacity

		if ratio <= 0.15:
			storage_fill_style.bg_color = Color("#D9534F")
		elif ratio <= 0.45:
			storage_fill_style.bg_color = Color("#E7C56D")
		else:
			storage_fill_style.bg_color = Color("#4CAF50")

	# Getrennte Anzeigen: in einem Netz kann geladen, waehrenddessen in
	# einem anderen Netz entladen werden.
	charge.text = "Laden: +" + str(roundi(charging)) + " E/s" if charging >= 0.5 else "Laden: 0 E/s"
	charge.add_theme_color_override(
		"font_color",
		Color("#4CAF50") if charging > 0.01 else Color("#BFC3C9")
	)

	discharge.text = "Entladen: -" + str(roundi(discharging)) + " E/s" if discharging >= 0.5 else "Entladen: 0 E/s"
	discharge.add_theme_color_override(
		"font_color",
		Color("#E7C56D") if discharging > 0.01 else Color("#BFC3C9")
	)

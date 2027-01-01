extends Node

const DEFAULTS := {enabled=true,normal=60,travel=60,idle=45,inventory=30,pause=10,minimized=5,delay=10}
const LABELS := {normal="Normales Spielen",travel="Schnelle Kamerafahrt",idle="Stillstand",inventory="Inventar",pause="Pausemenü",minimized="Minimiertes Fenster",delay="Wartezeit bis zum Stillstand"}
var path := "user://leistung.cfg"
var settings := DEFAULTS.duplicate()
var state := "normal"
var idle_time := 0.0
var travel_time := 0.0
var previous_center := Vector2.ZERO
var previous_player := Vector2.ZERO
var previous_zoom := Vector2.ZERO
var original_cap: int
var original_steps: int
@onready var player = get_parent().player

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	original_cap = Engine.max_fps
	original_steps = Engine.max_physics_steps_per_frame
	load_settings()

func _exit_tree():
	restore()

func restore():
	Engine.max_fps = original_cap
	Engine.max_physics_steps_per_frame = original_steps

func load_settings():
	settings = DEFAULTS.duplicate()
	var config := ConfigFile.new()
	if config.load(path) == OK:
		for key in DEFAULTS:
			var value = config.get_value("power",key,DEFAULTS[key])
			if key == "enabled":
				if value is bool:
					settings[key] = value
			elif value is int and value >= (1 if key == "delay" else 5) and value <= 120:
				settings[key] = value

func save_settings() -> bool:
	var config := ConfigFile.new()
	for key in settings:
		config.set_value("power",key,settings[key])
	return config.save(path) == OK

func _input(event):
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton:
		idle_time = 0.0

func _process(delta: float):
	var camera := get_viewport().get_camera_2d()
	var center: Vector2 = camera.get_screen_center_position() if camera else player.global_position
	var zoom: Vector2 = camera.zoom if camera else Vector2.ONE
	var distance := center.distance_to(previous_center)
	var moving: bool = distance > 0.01 or zoom != previous_zoom or player.global_position.distance_squared_to(previous_player) > 0.0001 or player.is_digging
	previous_player = player.global_position
	previous_center = center
	previous_zoom = zoom
	var minimized := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED
	var fast := distance > 300.0*delta
	state = choose(delta,minimized,get_tree().paused,player.inventory_open,moving,fast)
	var limit: int = settings[state]
	if Engine.max_fps != limit:
		Engine.max_fps = limit
	# At 5 FPS the simulation needs twelve 60 Hz ticks per frame.
	var steps := maxi(original_steps,ceili(float(Engine.physics_ticks_per_second)/limit)+1)
	if Engine.max_physics_steps_per_frame != steps:
		Engine.max_physics_steps_per_frame = steps

func choose(delta: float, minimized: bool, paused: bool, inventory: bool, moving: bool, fast: bool) -> String:
	if not settings.enabled or minimized or paused or inventory:
		idle_time = 0.0
		travel_time = 0.0
		if not settings.enabled:
			return "normal"
		if minimized:
			return "minimized"
		return "pause" if paused else "inventory"
	travel_time = 0.3 if fast else maxf(0.0,travel_time-delta)
	idle_time = 0.0 if moving or fast else idle_time+delta
	if travel_time > 0:
		return "travel"
	return "idle" if idle_time >= settings.delay else "normal"

func build_page(journal):
	var toggle := CheckButton.new()
	toggle.text = "Dynamischer Energiesparmodus"
	toggle.button_pressed = settings.enabled
	toggle.add_theme_font_size_override("font_size",19)
	toggle.add_theme_color_override("font_color",journal.GOLD)
	journal.content.add_child(toggle)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",24)
	grid.add_theme_constant_override("v_separation",8)
	journal.content.add_child(grid)
	for key in LABELS:
		var label := Label.new()
		label.text = LABELS[key]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(label)
		var field := SpinBox.new()
		field.min_value = 1 if key == "delay" else 5
		field.max_value = 120
		field.suffix = "s" if key == "delay" else "FPS"
		field.value = settings[key]
		field.custom_minimum_size = Vector2(158,36)
		field.editable = key == "normal" or settings.enabled
		grid.add_child(field)
		if key != "normal":
			toggle.toggled.connect(func(on): field.editable = on)
		field.value_changed.connect(func(value):
			settings[key] = int(value)
			save_and_notify(journal)
		)
	toggle.toggled.connect(func(on):
		settings.enabled = on
		save_and_notify(journal)
	)
	journal.button(journal.content,"Standardwerte wiederherstellen",func():
		settings = DEFAULTS.duplicate()
		journal.show_page(4)
		save_and_notify(journal)
	)
	journal.footer.text = "Ohne Automatik gilt in allen Situationen das Limit für normales Spielen."

func save_and_notify(journal):
	journal.footer.text = "Einstellungen gespeichert." if save_settings() else "Speichern fehlgeschlagen. Die Änderung gilt nur bis zum nächsten Spielstart."

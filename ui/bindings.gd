extends Node

const ACTIONS = {
	KEY_7:"Schlag / Schwert", KEY_8:"Bogen", KEY_9:"Schild",
	KEY_COMMA:"Arbeiter wechseln",
	KEY_0:"Minimap", KEY_PAGEUP:"Vergrößern", KEY_PAGEDOWN:"Verkleinern", KEY_HOME:"Normalansicht",
	KEY_A:"Links", KEY_D:"Rechts", KEY_SPACE:"Springen", KEY_W:"Betreten / Auftauchen",
	KEY_S:"Abtauchen", KEY_UP:"Aufzug hoch", KEY_DOWN:"Aufzug runter",
	KEY_B:"Bauen", KEY_TAB:"Inventar", KEY_G:"Geräte", KEY_R:"Reparieren",
	KEY_E:"Ablegen / Einpacken", KEY_Q:"Werfen", KEY_F:"Fracht / Einlagern / Kohle",
	KEY_1:"Schaufel", KEY_2:"Spitzhacke", KEY_3:"Axt", KEY_4:"Hammer", KEY_5:"Kelle", KEY_6:"Kabel",
	KEY_U:"Produktion 1 / Bandfilter", KEY_I:"Produktion 2", KEY_O:"Produktion 3", KEY_F6:"Lore bauen",
	KEY_J:"Abholen 1 / Band", KEY_N:"Abholen 2", KEY_M:"Abholen 3 / Automatik",
	KEY_L:"Fahrzeug", KEY_P:"Beladen", KEY_Z:"Stein", KEY_X:"Gold / Abriss", KEY_C:"Holz",
	KEY_V:"Brett", KEY_T:"Fackel / Ziegel", KEY_Y:"Kohle", KEY_H:"Medizin nehmen", KEY_K:"Testschaden"
}
var settings_path = "user://steuerung.cfg"
var mapping := {}
signal changed

func _ready():
	load_keys()

func load_keys():
	var config := ConfigFile.new()
	if config.load(settings_path) == OK:
		var saved = config.get_value("keys", "mapping", {})
		if saved is Dictionary:
			var used := []
			for action in ACTIONS:
				var code = saved.get(action, action)
				if not code is int or not allowed(code) or code in used:
					return
				used.append(code)
			mapping = saved

func allowed(code: int) -> bool:
	return code in ACTIONS or code in [KEY_LEFT, KEY_RIGHT, KEY_SHIFT, KEY_CTRL, KEY_ENTER, KEY_BACKSPACE] or (code >= KEY_0 and code <= KEY_9)

func assign(action: int, code: int) -> bool:
	var next := {}
	if action:
		if not ACTIONS.has(action) or not allowed(code):
			return false
		next = mapping.duplicate()
		for other in ACTIONS:
			if mapping.get(other, other) == code:
				next[other] = mapping.get(action, action)
		next[action] = code
	var config := ConfigFile.new()
	config.set_value("keys", "mapping", next)
	if config.save(settings_path) != OK:
		return false
	mapping = next
	changed.emit()
	return true

func logical(event: InputEventKey) -> int:
	var code := event.keycode if event.keycode else event.physical_keycode
	for action in ACTIONS:
		if mapping.get(action, action) == code:
			return action
	return 0 if code in ACTIONS else code

func held(action: int) -> bool:
	var code: int = mapping.get(action, action)
	return Input.is_key_pressed(code)

func caption(action: int) -> String:
	return OS.get_keycode_string(mapping.get(action, action))




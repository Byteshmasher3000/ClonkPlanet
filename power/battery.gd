extends Node2D

const CAPACITY = 1000.0
const MAX_CHARGE_POWER = 60.0
const MAX_DISCHARGE_POWER = 60.0
const WIDTH = 36
const HEIGHT = 32

var power_manager: Node2D

func _ready():
	add_to_group("batteries")
	add_to_group("power_storages")
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	power_manager = get_parent().get_node_or_null("PowerManager")

	if is_instance_valid(power_manager):
		power_manager.register_storage(
			self,
			CAPACITY,
			0.0,
			MAX_CHARGE_POWER,
			MAX_DISCHARGE_POWER
		)

	queue_redraw()


func _exit_tree():
	if is_instance_valid(power_manager):
		power_manager.unregister_object(self)


func _process(_delta):
	queue_redraw()


func _draw():
	var stored := 0.0
	var charging := 0.0
	var discharging := 0.0

	if is_instance_valid(power_manager):
		var state: Dictionary = power_manager.get_storage_state(self)

		if not state.is_empty():
			stored = state["energy"]
			charging = state["charge_power"]
			discharging = state["discharge_power"]

	var ratio := clampf(stored / CAPACITY, 0.0, 1.0)
	var charge_color := Color("#4CAF50")

	if ratio <= 0.15:
		charge_color = Color("#D9534F")
	elif ratio <= 0.45:
		charge_color = Color("#E7C56D")

	# Sockel und Metallgehaeuse
	draw_rect(Rect2(-20, -4, 40, 4), Color("#777B80"))
	draw_rect(Rect2(-18, -32, 36, 28), Color("#50555B"))
	draw_rect(Rect2(-18, -32, 36, 3), Color("#AEB3B8"))
	draw_rect(Rect2(-18, -32, 36, 28), Color("#303238"), false, 1.0)

	# Zwei Anschlusskappen auf dem Gehaeuse
	draw_rect(Rect2(-12, -36, 7, 4), Color("#D9534F"))
	draw_rect(Rect2(5, -36, 7, 4), Color("#34383E"))

	# Ladeanzeige am Gehaeuse
	draw_rect(Rect2(-14, -29, 28, 8), Color("#202830"))
	draw_rect(Rect2(-13, -28, 26 * ratio, 6), charge_color)

	# Gemeinsamer Kabelanschluss auf Hoehe der anderen Gebaeude
	draw_circle(Vector2(0, -16), 5, Color("#34383E"))
	draw_circle(Vector2(0, -16), 3, Color("#E7C56D"))

	# Beschriftung
	draw_string(ThemeDB.fallback_font, Vector2(-14, -6), "AKKU", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#E5E7EB"))

	draw_storage_display(stored, charging, discharging, ratio, charge_color)


func draw_storage_display(
	stored: float,
	charging: float,
	discharging: float,
	ratio: float,
	charge_color: Color
):
	var status := "Bereit"
	var status_color := Color("#BFC3C9")

	if charging > 0.01:
		status = "Laden +" + str(roundi(charging)) + " E/s"
		status_color = Color("#4CAF50")
	elif discharging > 0.01:
		status = "Entladen -" + str(roundi(discharging)) + " E/s"
		status_color = Color("#E7C56D")
	elif ratio >= 0.999:
		status = "Voll"
		status_color = Color("#4CAF50")
	elif ratio <= 0.001:
		status = "Leer"

	if not preload("res://ui/building_display.gd").place(self, Rect2(-58, -89, 116, 44)):
		return
	draw_rect(Rect2(-58, -89, 116, 44), Color("#202830EE"))
	draw_rect(Rect2(-58, -89, 116, 44), Color("#E7C56D"), false, 1.0)

	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(-52, -78), "Batterie", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
	draw_string(font, Vector2(-52, -67), str(roundi(stored)) + " / " + str(roundi(CAPACITY)) + " E", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
	draw_string(font, Vector2(-52, -56), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, status_color)

	draw_rect(Rect2(-52, -52, 104, 4), Color("#333333"))
	draw_rect(Rect2(-52, -52, 104 * ratio, 4), charge_color)

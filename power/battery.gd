extends Node2D

const CAPACITY = 1000.0
const MAX_CHARGE_POWER = 60.0
const MAX_DISCHARGE_POWER = 60.0
const WIDTH = 16
const HEIGHT = 15

var power_manager: Node2D

func _ready():
	add_to_group("devices")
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


var displayed := -1.0

func _process(_delta):
	if is_instance_valid(power_manager) and power_manager.storages.has(self):
		var boost := 2.0 if get_parent().research.has("cells") else 1.0
		if get_parent().research.has("storage"):
			boost *= 3.0
		var data: Dictionary = power_manager.storages[self]
		data.capacity = CAPACITY * (3.0 if get_parent().research.has("storage") else 1.0)
		data.max_charge = MAX_CHARGE_POWER * boost
		data.max_discharge = MAX_DISCHARGE_POWER * boost
		var ratio: float = data.energy/data.capacity
		if ratio != displayed and get_parent().simulation_tier(position) == 0:
			displayed = ratio
			queue_redraw()


func _draw():
	var stored := 0.0

	if is_instance_valid(power_manager):
		var state: Dictionary = power_manager.get_storage_state(self)

		if not state.is_empty():
			stored = state["energy"]

	var ratio := clampf(stored / (CAPACITY * (3.0 if get_parent().research.has("storage") else 1.0)), 0.0, 1.0)
	var charge_color := Color("#4CAF50")

	if ratio <= 0.15:
		charge_color = Color("#D9534F")
	elif ratio <= 0.45:
		charge_color = Color("#E7C56D")

	draw_rect(Rect2(-8,-14,16,14), Color("#263746"))
	draw_rect(Rect2(-7,-13,14,12), Color("#667989"))
	draw_rect(Rect2(-6,-16,4,2), Color("#e75c4d"))
	draw_rect(Rect2(2,-16,4,2), Color("#303238"))
	draw_rect(Rect2(-6,-5,12,3), Color("#172431"))
	draw_rect(Rect2(-6,-5,12*ratio,3), charge_color)
	draw_circle(Vector2(0,-9), 3, Color("#243241"))
	draw_circle(Vector2(0,-9), 1.6, Color("#ffcf66"))

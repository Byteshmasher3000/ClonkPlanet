extends "res://buildings/workshop.gd"

const NAMES = ["Schmelzofen", "Sägewerk", "Schmiede"]
const RECIPES = [
	[{label="2 Erz + 1 Kohle", inputs={9:2, 6:1}, output=10, amount=1, seconds=6.0, demand=45.0}],
	[{label="1 Holz", inputs={2:1}, output=3, amount=4, seconds=3.0, demand=25.0}],
	[{label="1 Eisenbarren + 1 Brett", inputs={10:1, 3:1}, output=11, amount=1, seconds=4.0, demand=35.0},
	 {label="2 Eisenbarren", inputs={10:2}, output=12, amount=1, seconds=5.0, demand=40.0}]
]
var model := 0
var job := 0
var stock := [0, 0]


func _ready():
	super()
	remove_from_group("workshops")
	add_to_group("factories")


func get_power_demand() -> float:
	return RECIPES[model][job].demand if production_active else 0.0


func start_production(index: int):
	if production_active:
		return
	var recipe = RECIPES[model][index]
	for depot in get_tree().get_nodes_in_group("warehouses"):
		if depot.is_queued_for_deletion():
			continue
		var ready := true
		for id in recipe.inputs:
			if depot.get_stock(id) < recipe.inputs[id]:
				ready = false
		if not ready:
			continue
		for id in recipe.inputs:
			depot.change_stock(id, -recipe.inputs[id])
		job = index
		production_duration = recipe.seconds
		production_timer = production_duration
		production_active = true
		refresh_power()
		return
	status_text = "Material fehlt im Lager"


func finish_production():
	stock[job] += RECIPES[model][job].amount
	production_active = false
	status_text = "Ware fertig"
	refresh_power()


func take(index: int):
	var id = RECIPES[model][index].output
	if stock[index] > 0 and player.slot_for(id) >= 0:
		player.store_item(world.spawn_item(id, player.global_position), true)
		stock[index] -= 1


func _draw():
	var accent = [Color("#da754b"), Color("#dfab65"), Color("#80a4b9")][model]
	draw_rect(Rect2(-39,-5,78,5), Color("#737983"))
	draw_rect(Rect2(-33,-39,66,34), Color("#604436"))
	draw_rect(Rect2(15,-55,10,20), Color("#464450"))
	draw_rect(Rect2(-37,-42,74,7), accent)
	draw_rect(Rect2(-36,-36,72,3), Color("#372d30"))
	draw_rect(Rect2(9,-27,15,22), Color("#28262b"))
	draw_rect(Rect2(11,-25,11,20), Color("#916143"))
	draw_circle(Vector2(19,-14), 1.5, Color.GOLD)
	var center := Vector2(-13,-19)
	draw_circle(center, 13, Color("#28262b"))
	if model == 1:
		for i in 12:
			var v = Vector2.RIGHT.rotated(i * TAU / 12 + production_timer * 3)
			draw_line(center + v * 7, center + v * 11, Color.SILVER, 3)
		draw_circle(center, 8, Color.LIGHT_GRAY)
		draw_circle(center, 3, Color.DIM_GRAY)
	elif model == 0:
		draw_circle(center, 9, Color.ORANGE_RED if production_powered else accent)
		for x in [-18,-13,-8]:
			draw_line(Vector2(x,-27), Vector2(x,-11), Color("#372d30"), 2)
	else:
		draw_rect(Rect2(-22,-24,18,5), accent)
		draw_rect(Rect2(-16,-19,6,6), accent)
		draw_rect(Rect2(-20,-14,14,3), accent)
	draw_circle(Vector2(0,-16), 2, Color.LIME_GREEN if production_powered else Color.GOLD)

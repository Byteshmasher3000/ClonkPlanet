extends RefCounted

const COST := [{3: 2, 0: 2}, {3: 4, 10: 2}]
const LABELS := ["2 Bretter + 2 Stein", "4 Bretter + 2 Eisenbarren", "Maximalstufe"]

static func upgrade(building):
	if building.level >= 3:
		return
	var supply = preload("res://gameplay/materials.gd").new(building.player, building.global_position)
	if supply.consume(COST[building.level - 1]):
		building.level += 1
		building.queue_redraw()

static func badge(building):
	for i in building.level:
		building.draw_rect(Rect2(-8 + 6*i,-34,5,5),Color("#372635"))
		building.draw_rect(Rect2(-7 + 6*i,-33,3,3),Color("#ffce54"))

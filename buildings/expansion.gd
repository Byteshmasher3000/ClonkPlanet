extends RefCounted

const COST := [{3: 2, 0: 2}, {3: 4, 10: 2}]

static func cost(building) -> Dictionary:
	return building.COST[building.level-1] if building.is_in_group("wind_turbines") else COST[building.level-1]

static func required(building) -> int:
	return building.RESEARCH[building.level] if building.is_in_group("wind_turbines") else 1

static func upgrade(building):
	if building.level >= 3 or building.world.research.level < required(building):
		return
	var supply = preload("res://gameplay/materials.gd").new(building.player, building.global_position)
	if supply.consume(cost(building)):
		building.level += 1
		if building.is_in_group("wind_turbines"):
			building.update_output()
		building.queue_redraw()

static func badge(building):
	for i in building.level:
		building.draw_rect(Rect2(-8 + 6*i,-34,5,5),Color("#372635"))
		building.draw_rect(Rect2(-7 + 6*i,-33,3,3),Color("#ffce54"))

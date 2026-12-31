extends RefCounted

const NAMES = ["Grundlagen", "Handwerk", "Metallurgie", "Mechanik", "Industrie", "Elektrotechnik", "Hochtechnologie"]
const BENEFITS = [
	"Windrad, Werkstatt, Schmelzofen, Sägewerk und Holzkohle",
	"Schmiede, Metallwerkzeuge, Handel, Zinn und Bronze",
	"Glas, Zement, Zahnräder, Windrad II, Aufzüge und Bänder",
	"Stahl, Beton, Pumpen, Kraftwerke und Fabrikautomatik",
	"Raffinerie, Elektromotor, Alu, Rohre, Draht und Windrad III",
	"Treibstoffgenerator, Silizium, 50 % mehr Strom aus Kohle und Wasser",
	"Bohrer, Roboter (+50 % Fabriktempo mit Strom)"
]
const COSTS = [{}, {2:6,0:6,4:3}, {24:4,33:2,6:4}, {10:6,41:4,3:4},
	{34:6,36:4,38:4}, {35:4,42:3,39:2,46:2}, {40:4,30:2,5:1}]
var level := 1

func advance(player, target: int) -> bool:
	if target != level + 1 or target > NAMES.size() or player.is_dead:
		return false
	var supply := preload("res://gameplay/materials.gd").new(player, player.global_position)
	if not supply.consume(COSTS[target-1]):
		return false
	level = target
	return true

extends RefCounted

const NAMES = ["Grundlagen", "Handwerk", "Mechanik", "Industrie", "Hochtechnologie"]
const BENEFITS = [
	"Holzwerkzeuge, Feuer im Schmelzofen, einfache Gebäude",
	"Schmiede, Metallwerkzeuge (+25 % Tempo), Landwirtschaft",
	"Zahnräder, Aufzüge, Förderbänder, Windrad",
	"Dampfmaschine, Fabrikautomatik, Stromnetz und Pumpen",
	"Bohrmaschine, Produktionsroboter, moderne Kraftwerke"
]
const COSTS = [{}, {2:4, 0:4}, {9:4, 6:2}, {9:6, 6:5, 4:3}, {10:4, 12:2}]
var level := 1

func advance(player, target: int) -> bool:
	if target != level + 1 or target > NAMES.size() or player.is_dead:
		return false
	var supply := preload("res://gameplay/materials.gd").new(player, player.global_position)
	if not supply.consume(COSTS[target-1]):
		return false
	level = target
	return true

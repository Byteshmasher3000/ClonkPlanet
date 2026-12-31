extends RefCounted

const NAMES = ["Grundlagen", "Handwerk", "Metallurgie", "Mechanik", "Industrie", "Elektrotechnik", "Hochtechnologie"]
const BENEFITS = [
	"Windrad, Werkstatt, Schmelzofen, Sägewerk und Holzkohle",
	"Forschungszentrum, Schmiede, Handel, Zinn und Bronze",
	"Glas, Zement, Zahnräder, Windrad II, Aufzüge und Bänder",
	"Stahl, Beton, Pumpen, Kraftwerke und Fabrikautomatik",
	"Raffinerie, Elektromotor, Alu, Rohre, Draht und Windrad III",
	"Elektronikfabrik, Lithiumakkus, Computer und Generator",
	"Bohrer, Roboter und Forschungsprojekt Tiefbohrung"
]
const COSTS = [{}, {2:6,0:6,4:3}, {24:4,33:2,6:4,54:2}, {10:6,41:4,3:4,55:2},
	{34:6,36:4,38:4,56:2}, {35:4,42:3,39:2,46:2,57:2}, {52:1,49:2,30:2,58:1}]
var level := 1

func advance(player, target: int) -> bool:
	if target != level + 1 or target > NAMES.size() or player.is_dead:
		return false
	var supply := preload("res://gameplay/materials.gd").new(player, player.global_position)
	if not supply.consume(COSTS[target-1]):
		return false
	level = target
	return true

# Unabhängige Projekte. Pakete werden bei der Aufnahme in die Warteschlange bezahlt.
const PROJECTS := {
	"tools": {title="Bergbau · Werkzeugschliff", benefit="25 % schneller graben", tier=2, cost={54:2}, seconds=20},
	"field": {title="Landwirtschaft · Fruchtfolge", benefit="Felder arbeiten 30 % schneller", tier=2, cost={59:2}, seconds=25},
	"wind": {title="Energie · Rotorprofile", benefit="20 % mehr Windstrom", tier=3, cost={55:2}, seconds=30},
	"gear": {title="Transport · Spargetriebe", benefit="25 % weniger Verbrauch", tier=4, cost={55:2,56:1}, seconds=40},
	"line": {title="Industrie · Fließfertigung", benefit="20 % mehr Produktionstempo mit Strom", tier=5, cost={56:2,57:1}, seconds=45},
	"cells": {title="Energie · Zelltechnik", benefit="Doppelte Zellenausbeute und Batterieleistung", tier=6, cost={57:2,49:1}, seconds=50, parent="wind"},
	"logic": {title="Industrie · Chipfertigung", benefit="Zwei Steuerchips pro Auftrag", tier=6, cost={58:1,50:1}, seconds=55, parent="line"},
	"deep": {title="Bergbau · Tiefbohrung", benefit="Schaltet den automatischen Tiefbohrer frei", tier=7, cost={58:2,52:1}, seconds=60, parent="tools"}
}
var completed := {}
var queue := []
var elapsed := 0.0

func has(id: String) -> bool:
	return completed.has(id)

func ready_for(id: String) -> bool:
	if not PROJECTS.has(id) or has(id) or id in queue:
		return false
	var p: Dictionary = PROJECTS[id]
	return level >= p.tier and (not p.has("parent") or has(p.parent))

func enqueue(player, id: String) -> bool:
	if player.is_dead or not ready_for(id) or not player.get_tree().has_group("labs"):
		return false
	var supply = preload("res://gameplay/materials.gd").new(player,player.global_position)
	if not supply.consume(PROJECTS[id].cost):
		return false
	queue.append(id)
	return true

func work(seconds: float, world):
	if queue.is_empty():
		return
	elapsed += seconds
	var id: String = queue.front()
	if elapsed >= PROJECTS[id].seconds:
		completed[id] = true
		queue.pop_front()
		elapsed = 0.0
		var hud = world.get_node("HUD")
		hud.notification.text = "Erforscht · " + PROJECTS[id].title
		hud.notification_time = 5.0

func summary() -> String:
	if queue.is_empty():
		return "Keine offenen Projekte"
	var p: Dictionary = PROJECTS[queue.front()]
	return "%s · %d %% · %d weitere" % [p.title, int(100*elapsed/p.seconds), queue.size()-1]

func snapshot() -> Dictionary:
	return {completed=completed.duplicate(),queue=queue.duplicate(),elapsed=elapsed}

func valid(data) -> bool:
	if not data is Dictionary or not data.get("queue") is Array or not data.get("completed") is Dictionary:
		return false
	var seen := {}
	for id in data.queue + data.completed.keys():
		if not PROJECTS.has(id) or seen.has(id):
			return false
		seen[id] = true
	return data.get("elapsed") is float and is_finite(data.elapsed) and data.elapsed >= 0 and data.elapsed <= 60

func restore(data: Dictionary):
	completed = data.completed.duplicate()
	queue = data.queue.duplicate()
	elapsed = data.elapsed

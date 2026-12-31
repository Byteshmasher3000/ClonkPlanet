extends RefCounted

const NAMES = ["Grundlagen", "Handwerk", "Metallurgie", "Mechanik", "Industrie", "Elektrotechnik", "Hochtechnologie"]
const BENEFITS = [
	"Windrad, Werkstatt, Schmelzofen, Sägewerk und Holzkohle",
	"Forschungszentrum, Küche, Schmiede, Handel, Bronze und Tierhaltung",
	"Glas, Zement, Zahnräder, Windrad II, Aufzüge, Bänder, Leder und Stoff",
	"Stahl, Beton, Pumpen, Kraftwerke, Fabrikautomatik und Gewächshaus",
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
const REGIONAL := [
	["Vorratsküche","Doppelte Ausbeute bei Brot und Pilzeintopf"],
	["Wintergärten","Felder liefern auch im Winter Getreide"],
	["Ölrückgewinnung","Ein Drittel weniger Rohöl pro Auftrag"],
	["Druckluft","Halber Sauerstoffverbrauch beim Tauchen"],
	["Erzwäsche","Doppelt so viele Gold- und Silberbarren im Ofen"],
	["Plattenrüstung","25 % weniger Schaden, mindestens 1 Schaden"]
]
var PROJECTS := {
	"botany": {title="Pflanzenkunde", benefit="Nachwachsende Pflanzen reifen doppelt so schnell", tier=2, cost={59:1,62:2}, seconds=20},
	"medicine": {title="Heilkunde", benefit="Medizin heilt 75 statt 50 Leben", tier=3, cost={59:2,63:1}, seconds=30, parent="botany"},
	"relic": {title="Artefaktanalyse", benefit="25 % schneller forschen", tier=3, cost={54:2,68:1}, seconds=35},

	"tools": {title="Bergbau · Werkzeugschliff", benefit="25 % schneller graben", tier=2, cost={54:2}, seconds=20},
	"field": {title="Landwirtschaft · Fruchtfolge", benefit="Felder arbeiten 30 % schneller", tier=2, cost={59:2}, seconds=25},
	"wind": {title="Energie · Rotorprofile", benefit="20 % mehr Windstrom", tier=3, cost={55:2}, seconds=30},
	"gear": {title="Transport · Spargetriebe", benefit="25 % weniger Verbrauch", tier=4, cost={55:2,56:1}, seconds=40},
	"line": {title="Industrie · Fließfertigung", benefit="20 % mehr Produktionstempo mit Strom", tier=5, cost={56:2,57:1}, seconds=45},
	"cells": {title="Energie · Zelltechnik", benefit="Doppelte Zellenausbeute und Batterieleistung", tier=6, cost={57:2,49:1}, seconds=50, parent="wind"},
	"logic": {title="Industrie · Chipfertigung", benefit="Zwei Steuerchips pro Auftrag", tier=6, cost={58:1,50:1}, seconds=55, parent="line"},
	"deep": {title="Bergbau · Tiefbohrung", benefit="Schaltet den automatischen Tiefbohrer frei", tier=7, cost={58:2,52:1}, seconds=60, parent="tools"}
}
var profile := 0

func configure(kind: int):
	profile = kind
	PROJECTS["regional"] = {title=Worlds.NAMES[kind]+" · "+REGIONAL[kind][0], benefit=REGIONAL[kind][1], tier=4, cost={69:1,56:1}, seconds=50, parent="relic"}

func regional(kind: int) -> bool:
	return profile == kind and has("regional")

func exhibit_requirement(tree: SceneTree, id: String) -> String:
	if id not in ["relic","regional"]:
		return ""
	for museum in tree.get_nodes_in_group("museums"):
		if museum.is_queued_for_deletion():
			continue
		for point in museum.featured:
			if id == "relic" or museum.caves.find_kind(point) >= 4:
				return ""
	return "Fund im Museum ausstellen" if id == "relic" else "Kammerrelikt ausstellen"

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
	if not exhibit_requirement(player.get_tree(),id).is_empty():
		return false
	var supply = preload("res://gameplay/materials.gd").new(player,player.global_position)
	if not supply.consume(PROJECTS[id].cost):
		return false
	queue.append(id)
	return true

func work(seconds: float, world):
	if queue.is_empty():
		return
	elapsed += seconds * (1.25 if has("relic") else 1.0)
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

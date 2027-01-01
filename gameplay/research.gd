extends RefCounted

const NAMES = ["Grundlagen", "Handwerk", "Metallurgie", "Mechanik", "Industrie", "Elektrotechnik", "Hochtechnologie", "Robotik", "Zukunftstechnologie", "Raumfahrt"]
const BENEFITS = [
	"Windrad, Werkstatt, Schmelzofen, Sägewerk und Holzkohle",
	"Forschungszentrum, Küche, Schmiede, Handel, Bronze und Tierhaltung",
	"Glas, Zement, Zahnräder, Windrad II, Aufzüge, Bänder, Leder und Stoff",
	"Stahl, Beton, Pumpen, Kraftwerke, Fabrikautomatik und Gewächshaus",
	"Raffinerie, Elektromotor, Alu, Rohre, Draht und Windrad III",
	"Elektronikfabrik, Lithiumakkus, Computer und Generator",
	"Bohrer, Roboter und Forschungsprojekt Tiefbohrung für Spezialerze",
	"Roboter, Solarenergie, Geothermie und Großprojekte",
	"Kernkraft, Teleporter, Energiebarrieren und Wetterkontrolle",
	"Fusion, Satelliten, Terraforming und Weltraumbahnhof"
]
const COSTS = [{}, {2:6,0:6,4:3}, {24:4,33:2,6:4,54:2}, {10:6,41:4,3:4,55:2},
	{34:6,36:4,38:4,56:2}, {35:4,42:3,39:2,46:2,57:2}, {52:1,49:2,30:2,58:1},
	{87:3,88:2,89:2,52:2}, {90:4,92:3,94:2,58:2}, {95:5,96:3,52:3,58:3}]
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
	"solar": {title="Solarenergie", benefit="Labor liefert bis 80 E bei Tag", tier=8, cost={40:5,36:6,35:4}, seconds=48},
	"geo": {title="Geothermie", benefit="Labore ab 750 px Tiefe liefern 130 E", tier=8, cost={42:6,87:3,46:2}, seconds=48},
	"storage": {title="Hochleistungsspeicher", benefit="Dreifache Kapazität und Ladeleistung", tier=8, cost={49:4,89:3,93:5}, seconds=48},
	"laser": {title="Laserschneider", benefit="Bohrer schneidet doppelt so schnell", tier=8, cost={30:2,51:3,90:2}, seconds=48},
	"miners": {title="Autonome Bergbauroboter", benefit="Doppeltes Bohrtempo und automatischer Aderwechsel", tier=8, cost={46:3,52:1,87:3}, seconds=48},
	"haul": {title="Transportroboter", benefit="Fabrikprodukte automatisch einlagern", tier=8, cost={46:3,51:4,88:3}, seconds=48},
	"repair": {title="Reparaturdrohnen", benefit="Reparieren beschädigte Gebäude", tier=8, cost={49:2,51:3,39:5}, seconds=48},
	"forecast": {title="Wetterstationen", benefit="Wetterwechsel im HUD anzeigen", tier=8, cost={50:3,36:3,35:5}, seconds=48},
	"nuclear": {title="Kernkraftwerke", benefit="Labore liefern 240 E Grundlast", tier=9, cost={91:5,93:6,34:8}, seconds=54},
	"fusion": {title="Fusionskraftwerke", benefit="Labore liefern weitere 600 E", tier=10, cost={96:6,95:5,94:4,52:3}, seconds=60, parent="nuclear"},
	"sat": {title="Satellitenkommunikation", benefit="Forschung ohne Labor fortführen", tier=10, cost={52:2,95:4,92:4}, seconds=60},
	"tele": {title="Teleporter", benefit="Zum Startpunkt zurückkehren", tier=9, cost={96:2,51:5,94:2}, seconds=54},
	"barrier": {title="Energiebarrieren", benefit="Eingehenden Schaden halbieren", tier=9, cost={49:4,92:4,90:3}, seconds=54},
	"terra": {title="Terraforming", benefit="Erdplattform vor der Figur errichten", tier=10, cost={95:3,96:3,46:4}, seconds=60},
	"dam": {title="Staudamm", benefit="300 E am ersten Labor, Wasser ablassen", tier=8, cost={38:24,34:12,42:8,46:3}, seconds=160, site=true},
	"lift": {title="Tiefenaufzug", benefit="Pendelverkehr zur Unterwelt", tier=8, cost={34:16,42:10,46:5,87:6}, seconds=160, site=true},
	"city": {title="Unterwasserstadt", benefit="Atemluft im Umkreis von 180 px", tier=9, cost={36:20,38:15,87:8,49:5}, seconds=180, site=true},
	"uni": {title="Forschungsuniversität", benefit="Doppeltes Forschungstempo", tier=8, cost={38:16,36:10,52:4,58:3}, seconds=160, site=true},
	"hub": {title="Robotikzentrum", benefit="Roboter und Drohnen arbeiten schneller", tier=8, cost={34:12,46:8,52:3,89:6}, seconds=160, site=true},
	"port": {title="Weltraumbahnhof", benefit="Erz und Kristalle aus dem Orbit", tier=10, cost={87:20,95:8,52:5,43:12}, seconds=200, parent="sat", site=true},
	"climate": {title="Wetterkontrollstation", benefit="Wechsel zwischen Sonne, Regen und Sturm", tier=9, cost={38:12,92:8,52:4,49:6}, seconds=180, parent="forecast", site=true},
	"core": {title="Weltkernbohrer", benefit="Geheime Kernkammer erschließen", tier=10, cost={90:16,95:10,96:6,46:8}, seconds=200, parent="laser", site=true},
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

	var ordered := {}
	for stage in NAMES.size():
		for id in PROJECTS:
			if PROJECTS[id].tier == stage+1:
				ordered[id] = PROJECTS[id]
	PROJECTS = ordered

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

var sites := {}
var completed := {}

func in_dome(pos: Vector2) -> bool:
	return has("city") and pos.distance_to(sites.city) <= 180
var queue := []
var elapsed := 0.0
var paused_build := 0.0
var original_core := false

func has(id: String) -> bool:
	return completed.has(id)

func ready_for(id: String) -> bool:
	if not PROJECTS.has(id) or has(id) or id in queue:
		return false
	var p: Dictionary = PROJECTS[id]
	return level >= p.tier and (not p.has("parent") or has(p.parent))

func site_requirement(player, id: String) -> String:
	if not PROJECTS[id].has("site"):
		return ""
	if is_instance_valid(player.inside):
		return "Gebäude zuerst verlassen"
	for point in sites.values():
		if player.global_position.distance_to(point) < 72:
			return "72 px Abstand zum Großprojekt nötig"
	var p := Vector2i(player.global_position)
	var world = player.get_parent()
	if not world.terrain.is_inside(p.x,p.y):
		return "Standort außerhalb der Karte"
	if id == "city" and not world.get_node("Water").has_water(p.x,p.y-12):
		return "Unter Wasser bauen"
	return ""

func enqueue(player, id: String) -> bool:
	if player.is_dead or not ready_for(id) or (not has("sat") and not player.get_tree().has_group("labs")):
		return false
	if not site_requirement(player,id).is_empty() or not exhibit_requirement(player.get_tree(),id).is_empty():
		return false
	var supply = preload("res://gameplay/materials.gd").new(player,player.global_position)
	if not supply.consume(PROJECTS[id].cost):
		return false
	if PROJECTS[id].has("site"):
		sites[id] = player.global_position
	queue.append(id)
	return true

func work(seconds: float, world):
	if queue.is_empty():
		return
	elapsed += seconds * (1.0+0.05*world.journey.samples.size()) * (2.0 if has("uni") else 1.0) * (1.25 if has("relic") else 1.0)
	var id: String = queue.front()
	if PROJECTS[id].has("site") and paused_build > 0.0:
		elapsed += paused_build
		paused_build = 0.0
	if elapsed >= PROJECTS[id].seconds:
		completed[id] = true
		if id in ["lift","core"]:
			world.industry.open_chamber(id)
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
	return {original_core=original_core,paused_build=paused_build,sites=sites.duplicate(),completed=completed.duplicate(),queue=queue.duplicate(),elapsed=elapsed}

func valid(data) -> bool:
	if not data is Dictionary or not data.get("queue") is Array or not data.get("completed") is Dictionary:
		return false
	var seen := {}
	for id in data.queue + data.completed.keys():
		if not PROJECTS.has(id) or seen.has(id):
			return false
		seen[id] = true
	var positions = data.get("sites",{})
	if not positions is Dictionary:
		return false
	for id in positions:
		if not seen.has(id) or not PROJECTS[id].has("site") or not positions[id] is Vector2 or not positions[id].is_finite():
			return false
	for id in seen:
		if PROJECTS[id].has("site") and not positions.has(id):
			return false
	var paused = data.get("paused_build",0.0)
	if not paused is float or not is_finite(paused) or paused < 0:
		return false
	if paused > 0:
		var builds: Array = data.queue.filter(func(key): return PROJECTS[key].has("site"))
		if builds.is_empty() or paused > PROJECTS[builds.front()].seconds:
			return false
	var limit: int = 0 if data.queue.is_empty() else PROJECTS[data.queue.front()].seconds
	return data.get("elapsed") is float and is_finite(data.elapsed) and data.elapsed >= 0 and data.elapsed <= limit

func restore(data: Dictionary):
	sites = data.get("sites",{}).duplicate()
	completed = data.completed.duplicate()
	queue = data.queue.duplicate()
	elapsed = data.elapsed
	paused_build = data.get("paused_build",0.0)
	original_core = data.get("original_core",false) == true

extends Node2D

const ACTIONS := {
	"tele":"Heimreise", "terra":"Plattform bauen", "lift":"Aufzug benutzen",
	"core":"Kernkammer besuchen / verlassen", "climate":"Wetter umschalten",
	"port":"Orbitalmission · 3 Treibstoff", "dam":"Schleuse öffnen"
}
const HEIGHTS := {"dam":30,"lift":68,"city":42,"uni":48,"hub":54,"port":86,"climate":60,"core":74}
@onready var world = get_parent()
@onready var tech = world.research
@onready var player = world.get_node("Player")
@onready var nature = world.get_node("Nature")
var timer := 0.0

func lab_power(lab) -> float:
	var watts := 0.0
	if tech.has("solar"):
		watts += 80.0 * nature.daylight
	if tech.has("geo") and lab.position.y >= 750:
		watts += 130
	if tech.has("nuclear"):
		watts += 240
	if tech.has("fusion"):
		watts += 600
	if tech.has("dam") and lab == get_tree().get_first_node_in_group("labs"):
		watts += 300
	return watts

func _process(delta):
	if tech.has("sat") and not get_tree().has_group("labs") and not world.get_node("Coop").joining:
		tech.work(delta,world)
	timer -= delta
	if timer > 0:
		return
	timer = 0.5 if tech.has("hub") else 1.0
	queue_redraw()
	if world.get_node("Coop").joining:
		return
	if tech.has("repair"):
		for state in world.get_node("BuildingManager").building_states.values():
			state.health = minf(state.max_health,state.health+2.0)
	if tech.has("haul"):
		var depots := get_tree().get_nodes_in_group("warehouses")
		for factory in get_tree().get_nodes_in_group("factories"):
			collect(factory,depots)

func collect(factory, depots: Array):
	for i in factory.stock.size():
		if factory.stock[i] <= 0:
			continue
		for depot in depots:
			if not depot.is_queued_for_deletion() and depot.change_stock(factory.RECIPES[factory.model][i].output,1):
				factory.stock[i] -= 1
				return

func landing(id: String) -> Vector2:
	var t = world.terrain
	return Vector2(clampi(int(tech.sites[id].x),62,t.WIDTH-62),(6070 if tech.original_core else t.HEIGHT-74) if id == "core" else 1150)

# Nur beim Abschluss ausheben, damit spätere Einbauten erhalten bleiben.
func open_chamber(id: String):
	var bottom := Vector2i(landing(id))
	var width := 52 if id == "core" else 16
	var t = world.terrain
	for dx in range(-width,width+1):
		for dy in range(-40,1):
			var material := 0 if dy < 0 else int(t.MaterialType.STEIN)
			if id == "core" and absi(dx) > 40 and dy >= -12:
				material = t.MaterialType.DIAMANT
			t.set_terrain_material(bottom.x+dx,bottom.y+dy,material)

func activate(id: String) -> String:
	if not tech.has(id) or player.is_dead or is_instance_valid(player.inside):
		return "Anlage nur im Freien bedienbar"
	for cart in get_tree().get_nodes_in_group("carts"):
		if cart.riding() or cart.grabbed:
			return "Zuerst Fahrzeug verlassen und loslassen"
	var t = world.terrain
	match id:
		"tele":
			return travel(player.spawn_position)
		"lift","core":
			var site: Vector2 = tech.sites[id]
			var bottom := landing(id)
			if player.position.distance_to(bottom) <= 120:
				return travel(site)
			if player.position.distance_to(site) > 90:
				return "Zur Anlage bei %d / %d gehen" % [site.x,site.y]
			return travel(bottom)
		"climate":
			nature.weather = (nature.weather+1)%3
			nature.remaining = 120.0
			return nature.WEATHER[nature.weather]
		"dam":
			var p := Vector2i(tech.sites.dam)
			var water = world.get_node("Water")
			var moved := 0
			for y in range(p.y-40,p.y):
				for x in range(p.x-50,p.x):
					if water.has_water(x,y) and water.add_water(x+51,y):
						water.remove_water(x,y)
						moved += 1
			return "Schleuse · %d Wasserpixel nach rechts geleitet" % moved
		"terra":
			var p := Vector2i(player.position)
			for i in range(8,80):
				for j in 4:
					var x: int = p.x+i*player.facing
					if t.is_inside(x,p.y+j) and not t.is_solid(x,p.y+j):
						t.set_terrain_material(x,p.y+j,t.MaterialType.ERDE)
			return "Erdplattform errichtet"
		"port":
			var supply = preload("res://gameplay/materials.gd").new(player,player.position)
			if not supply.consume({43:3}):
				return "3 Treibstoff erforderlich"
			for i in 4:
				world.spawn_item(95 if i < 3 else 96,tech.sites.port+Vector2(i*7-10,-24))
			return "Orbitalmission · 3 Meteoritenerz und 1 Energiekristall am Weltraumbahnhof"
	return "Keine Aktion"

func travel(destination: Vector2) -> String:
	if player.collides(destination):
		return "Ziel blockiert"
	player.position = destination
	player.velocity = Vector2.ZERO
	player.get_node("Camera2D").reset_smoothing()
	return "Ankunft bei %d / %d" % [destination.x,destination.y]

func _draw():
	for id in tech.sites:
		var pos: Vector2 = tech.sites[id]
		var height: int = HEIGHTS[id]
		var finished: bool = tech.has(id)
		var accent := Color("#73ecd5") if finished else Color("#ffbe55")
		draw_set_transform(pos)
		draw_rect(Rect2(-33,-7,66,7),Color("#334456"))
		if finished and id in ["core","lift"]:
			draw_set_transform(landing(id))
			draw_rect(Rect2(-14,-3,28,3),accent)
			draw_string(ThemeDB.fallback_font,Vector2(-90,-27),"Weltkern" if id == "core" else "Tiefenaufzug",HORIZONTAL_ALIGNMENT_CENTER,180,11,accent)
			draw_set_transform(pos)
		if not finished:
			var progress: float = tech.elapsed/tech.PROJECTS[id].seconds if tech.queue.front() == id else 0.0
			draw_rect(Rect2(-30,-height,60,height),accent,false,2)
			draw_rect(Rect2(-30,-6,60*progress,4),accent)
		else:
			draw_rect(Rect2(-28,-26,56,20),Color("#536879"))
			for x in [-22,-13,9,18]:
				draw_rect(Rect2(x,-21,5,7),accent)
			match id:
				"city":
					draw_arc(Vector2.ZERO,39,PI,TAU,32,accent,3)
				"port":
					draw_colored_polygon(PackedVector2Array([Vector2(-12,-26),Vector2(-8,-68),Vector2(0,-86),Vector2(8,-68),Vector2(12,-26)]),Color.WHITE_SMOKE)
					draw_circle(Vector2(0,-57),5,Color.STEEL_BLUE)
				"climate":
					draw_line(Vector2.ZERO,Vector2(0,-50),accent,3)
					draw_arc(Vector2(0,-58),18,0,PI,24,Color.WHITE,4)
				"lift","core":
					for side in [-1,1]:
						draw_line(Vector2(side*25,-26),Vector2(side*7,-height),accent,4)
					draw_line(Vector2(0,-height),Vector2(0,-25),Color.SILVER,5)
					draw_circle(Vector2(0,-height),7,accent)
				_:
					for x in [-20,0,20]:
						draw_rect(Rect2(x-8,-height,16,height-26),Color("#8396ac"))
						draw_rect(Rect2(x-8,-height,16,4),accent)
		draw_string(ThemeDB.fallback_font,Vector2(-100,-height-12),tech.PROJECTS[id].title,HORIZONTAL_ALIGNMENT_CENTER,200,11,accent)

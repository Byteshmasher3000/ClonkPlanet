extends Node2D

const Materials = preload("res://gameplay/materials.gd")
const GOODS = preload("res://buildings/warehouse.gd").ITEM_NAMES
const TYPES := ["Holzfällerdorf","Bergstadt","Handelsstadt","Bergfestung"]
const SPECIALS := [[2,3],[6,9],[21,24],[0,4]]
const DEMAND := [[9,11],[2,3,4],[1,20,5,23],[6,10,24,11]]
const GIFTS := [{0:3},{2:3},{3:4},{6:2}]
const RANKS := ["Neutral","Befreundet","Handelspartner"]
const COLORS := [Color("#357666"),Color("#994437"),Color("#345687"),Color("#763b60")]
const COST := 20
var town
var zone: int
var style: int
var exports := []
var imports := []
var shop: bool
var accent: Color
var side: int
var height: int

func setup(population, village: Vector2i, market: bool):
	town = population
	zone = village.y
	shop = market
	var seed_id: int = town.world.terrain.map_seed
	style = posmod(zone+hash(seed_id),4)
	exports = SPECIALS[style].duplicate()
	imports = DEMAND[style].duplicate()
	if town.world.terrain.biome(village.x) == 2:
		for id in [15,0]:
			if id not in exports:
				exports.append(id)
		for id in [2,6]:
			if id not in exports and id not in imports:
				imports.append(id)
	var rng := Worlds.generator(seed_id,town.world.terrain.profile,721+zone)
	side = (1 if rng.randi()%2 else -1)*(1 if shop else -1)
	height = (29 if shop else 37)+[0,4,10,7][style]+rng.randi_range(0,4)
	accent = COLORS[style].lightened(0.13 if shop else 0.0)
	position.x = village.x+side*35
	z_index = -1
	add_to_group("town_houses")
	if shop:
		add_to_group("town_shops")
	align_ground()

func align_ground():
	var x := int(position.x)
	visible = town.dry(x)
	if visible:
		position.y = town.nature.surface[x]
		queue_redraw()

func caption() -> String:
	return ("Markthalle" if shop else "Rathaus")+" · "+town.TOWNS[zone]

func goods_text() -> String:
	return GOODS[SPECIALS[style][0]]+" und "+GOODS[SPECIALS[style][1]]

func greeting() -> String:
	var where := "links" if side < 0 else "rechts"
	var advice := ["Ein Auftrag in unserer Markthalle schafft Vertrauen.",
		"Der Rat kann jetzt ein Handelsabkommen schließen.",
		"Mit eurem Abkommen verdienen eure Wohnhäuser mehr am Brothandel."]
	return "Willkommen in %s! Die Markthalle liegt %s. %s" % [town.TOWNS[zone],where,advice[town.relations[zone]]]

func price(id: int, base: int) -> int:
	if id not in exports:
		return base
	var percent: int = [0,10,20][town.relations[zone]]
	return maxi(1,roundi(base*(100-percent)/100.0))

func negotiate(expected: int):
	if shop or town.player.inside != self or town.player.is_dead or town.relations[zone] != expected:
		return
	var market = town.world.market
	if expected == 0:
		if not Materials.new(town.player,position).consume(GIFTS[style]):
			return
	elif expected == 1:
		if market.coins < COST:
			return
		market.coins -= COST
		town.world.get_node("HUD").journal.spent += COST
	else:
		return
	town.relations[zone] += 1

func council(rooms):
	var rank: int = town.relations[zone]
	var market = town.world.market
	var stock := Materials.new(town.player,position)
	var id: int = GIFTS[style].keys()[0]
	var amount: int = GIFTS[style][id]
	var help := ["Spende Material oder erfülle hier einen Handelsauftrag.",
		"10 % auf lokale Produkte. Mit Abkommen sind es 20 %.",
		"20 % auf lokale Produkte und 8 statt 5 Münzen für 2 Brot."][rank] as String
	rooms.status.text = "%s · %s · %d Münzen\n%s\nSpezialitäten: %s" % [TYPES[style],RANKS[rank],market.coins,help,goods_text()]
	var gift = rooms.keys[KEY_U]
	gift.text = "Freundschaft geschlossen" if rank else "%s · %d %s spenden · Vorrat %d" % [Bindings.caption(KEY_U),amount,GOODS[id],stock.count(id)]
	gift.disabled = rank != 0 or stock.count(id)<amount
	var pact = rooms.keys[KEY_I]
	pact.text = "Handelsabkommen aktiv" if rank == 2 else "%s · Handelsabkommen · %d Münzen" % [Bindings.caption(KEY_I),COST]
	pact.disabled = rank != 1 or market.coins<COST

func draw_room(canvas: Control):
	var width := canvas.size.x
	var mid := floorf(width/2)
	var dark := Color("#321f27")
	var wood := Color("#925436")
	var gold := Color("#ffd079")
	canvas.draw_rect(Rect2(0,0,width,86),dark)
	for i in 7:
		canvas.draw_rect(Rect2(0,4+i*10,width,9),wood.darkened(0.35+0.05*(i%2)))
	for x in [9,mid-57,mid+48,width-18]:
		canvas.draw_rect(Rect2(x,0,9,83),dark)
		canvas.draw_rect(Rect2(x+2,0,5,83),wood)
	for side_id in [-1,1]:
		var x: float = mid+side_id*105
		canvas.draw_rect(Rect2(x-30,10,60,48),dark)
		if shop:
			for row in 2:
				for i in 5:
					var pos := Vector2(x-24+i*10,26+row*21)
					canvas.draw_rect(Rect2(pos-Vector2(0,9+i%3*2),Vector2(7,12+i%3*2)),[accent,gold,wood,Color("#88a76a")][(i+row)%4])
					canvas.draw_rect(Rect2(pos.x+1,pos.y-10-i%3*2,5,2),gold)
				canvas.draw_rect(Rect2(x-33,29+row*21,66,4),wood.lightened(0.25))
		else:
			canvas.draw_rect(Rect2(x-23,12,46,36),accent)
			canvas.draw_colored_polygon([Vector2(x-23,48),Vector2(x,65),Vector2(x+23,48)],accent)
			canvas.draw_circle(Vector2(x,32),12,gold)
			canvas.draw_circle(Vector2(x,32),8,accent)
			canvas.draw_rect(Rect2(x-2,19,4,26),gold)
		var lamp := Vector2(mid+side_id*36,26)
		canvas.draw_line(Vector2(lamp.x,0),lamp,dark,3)
		for r in range(24,5,-3):
			canvas.draw_circle(lamp,r,Color(1,0.65,0.16,0.07))
		canvas.draw_rect(Rect2(lamp.x-5,20,10,13),gold)
		canvas.draw_rect(Rect2(lamp.x-7,17,14,4),dark)
		canvas.draw_rect(Rect2(lamp.x-7,32,14,3),dark)
	# Gastgeber hinter dem Tresen
	canvas.draw_rect(Rect2(mid-17,43,34,25),accent)
	canvas.draw_rect(Rect2(mid-13,17,26,27),dark)
	canvas.draw_rect(Rect2(mid-10,23,20,19),Color("#f4b075"))
	for x in [mid-7,mid+4]:
		canvas.draw_rect(Rect2(x,29,3,4),dark)
	canvas.draw_rect(Rect2(mid-17,17,34,5),gold)
	canvas.draw_rect(Rect2(mid-11,9,22,8),accent if shop else gold)
	canvas.draw_circle(Vector2(mid,48),4,gold)
	canvas.draw_rect(Rect2(24,62,width-48,21),wood)
	canvas.draw_rect(Rect2(20,59,width-40,5),Color("#da9553"))
	for x in [mid-64,mid+42]:
		canvas.draw_rect(Rect2(x,50,24,9),gold if shop else Color("#ffdfa6"))
		canvas.draw_rect(Rect2(x+9,50,4,9),accent)
	canvas.draw_rect(Rect2(0,0,width,86),dark,false,4)

func _draw():
	var nature = town.nature
	var snowy: bool = town.world.terrain.biome(int(position.x))==3
	var beam := Color("#57352c")
	var wall: Color = [Color("#dca465"),Color("#bf9677"),Color("#ffe1a0"),Color("#a3a0a1")][style]
	var h := height
	for j in range(-23,24):
		var foot := clampi(nature.surface[int(position.x)+j]-int(position.y),-16,26)
		draw_line(Vector2(j,-h),Vector2(j,foot),wall,1)
		draw_line(Vector2(j,foot-4),Vector2(j,foot),beam,1)
	for row in range(5,h,6):
		draw_line(Vector2(-23,-row),Vector2(23,-row),wall.darkened(0.18),1)
		if style in [1,3]:
			for j in range(-22+(row%12),23,12):
				draw_line(Vector2(j,-row),Vector2(j,6-row),wall.darkened(0.22),1)
	for j in [-22,-7,5,20]:
		draw_rect(Rect2(j,-h,3,h),beam)
	draw_rect(Rect2(-5,-19,10,19),Color("#322333"))
	draw_circle(Vector2(2,-9),1,Color.GOLD)
	for j in [-14,14]:
		for row in range(0,h-19,18):
			draw_rect(Rect2(j-5,-21-row,10,12),beam)
			draw_rect(Rect2(j-4,-20-row,8,9),Color("#ffce68") if nature.daylight<0.7 else Color("#6095a3"))
			draw_line(Vector2(j,-20-row),Vector2(j,-11-row),beam,1)
			draw_line(Vector2(j-5,-15-row),Vector2(j+5,-15-row),beam,1)
		if style == 0 and not shop:
			draw_line(Vector2(j-6,-24),Vector2(j+6,-h),beam,2)
	if style == 3:
		draw_rect(Rect2(-25,-h-4,50,6),wall)
		for j in range(-24,23,10):
			draw_rect(Rect2(j,-h-10,7,8),wall)
	else:
		draw_rect(Rect2(10,-h-16,6,14),beam)
		for j in 4:
			var t := fposmod(nature.clock*0.28+j*0.25,1.0)
			draw_circle(Vector2(13-t*(8+nature.wind*12)+2*sin(t*8),-h-17-t*21),2+t*3,Color(0.82,0.86,0.91,0.45*(1-t)))
		var peak: int = [21,12,16,0][style]
		draw_colored_polygon([Vector2(-28,-h),Vector2(0,-h-peak),Vector2(28,-h)],accent)
		for edge in [-28,28]:
			draw_line(Vector2(edge,-h),Vector2(0,-h-peak),Color("#ecfaff") if snowy else accent.lightened(0.28),3)
	draw_rect(Rect2(-26,-h,52,3),beam)
	if style == 0:
		for i in 3:
			var log_end := Vector2(side*(21+6*(i%2)), -5-6*(i/2))
			draw_circle(log_end,4,beam)
			draw_circle(log_end,3,Color("#efb86a"))
			draw_circle(log_end,1,beam)
	elif style == 1:
		var arch := Vector2(side*17,-7)
		draw_circle(arch,8,beam)
		draw_circle(arch,6,Color("#29202a"))
		draw_rect(Rect2(arch.x-7,-8,14,6),Color("#596173"))
		for j in [-4,4]:
			draw_circle(arch+Vector2(j,6),2,beam)
			draw_circle(arch+Vector2(j,-2),3,Color("#413c41"))
	elif style == 2:
		for i in [-1,1]:
			draw_rect(Rect2(i*21-2,-h,5,16),accent)
			draw_rect(Rect2(i*21-2,-h+12,5,2),Color("#ffcc55"))
	else:
		var tx := side*21
		draw_rect(Rect2(tx-7,-h-16,14,h+16),wall.darkened(0.18))
		draw_rect(Rect2(tx-9,-h-20,18,8),wall)
		for j in [-6,0,6]:
			draw_rect(Rect2(tx+j-2,-h-24,4,5),wall)
		for j in 3:
			draw_rect(Rect2(tx-1,-h-8+j*15,3,8),beam)
	if shop:
		for i in 9:
			var shade := accent if i%2 else Color("#ffde99")
			draw_rect(Rect2(-22+i*5,-27,5,6),shade)
			draw_circle(Vector2(-19.5+i*5,-21),2.5,shade.darkened(0.15))
		if style == 2:
			for i in 3:
				var p := Vector2(side*(12+i*4),-7)
				draw_circle(p,3,[Color("#af4131"),Color("#eeb63b"),Color("#85ab4d")][i])
			draw_rect(Rect2(-24 if side<0 else 9,-6,15,6),beam)
	else:
		draw_line(Vector2(0,-h),Vector2(0,-h-32),beam,2)
		draw_colored_polygon([Vector2(0,-h-32),Vector2(16,-h-27),Vector2(0,-h-22)],accent.lightened(0.32))
		draw_circle(Vector2(0,-h+6),6,beam)
		draw_circle(Vector2(0,-h+6),5,Color("#ffe09a"))
		draw_line(Vector2(0,-h+2),Vector2(0,-h+6),beam,1)
		draw_line(Vector2(0,-h+6),Vector2(3,-h+8),beam,1)

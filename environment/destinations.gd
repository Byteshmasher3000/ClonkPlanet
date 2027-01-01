extends RefCounted

enum { HOME, VOLCANO, JUNGLE, MARSH, CRYSTAL, ISLANDS, SKY, MOON, MARS, BELT, ALIEN }
const NAMES := ["Heimat","Vulkanwelt","Dschungelwelt","Sumpfwelt","Kristallwelt","Inselwelt","Himmelswelt","Mond","Marsähnliche Welt","Asteroidenfeld","Fremder Planet"]
const INFO := ["Zurück zur Siedlung","Hitze, Lava und Edelmetalle","Dichter Wald und wilde Tiere","Schlamm, Gas und seltene Kräuter","Kristallnadeln und Diamanten","Inselketten und Schifffahrt","Schwebende Inseln","Schwache Schwerkraft und knappe Luft","Staubstürme und Mineralien","Erzabbau bei geringer Schwerkraft","Leuchtflora und fremde Tiere"]
const PROFILE := [Worlds.MIXED,Worlds.WEST,Worlds.KNIGHTS,Worlds.MIXED,Worlds.SNOW,Worlds.OCEAN,
	Worlds.MIXED,Worlds.SNOW,Worlds.DESERT,Worlds.WEST,Worlds.MIXED]
const SKY_COLORS := ["#317fc6","#8b302d","#127b72","#536956","#7256b4","#158cbf","#68aeed","#080f27","#af5537","#130e2f","#693da2"]
const M = preload("res://environment/terrain.gd").MaterialType
const RICH := [0,M.GOLD,M.KOHLE,M.LEHM,M.DIAMANT,M.KALKSTEIN,M.QUARZ,M.LITHIUM,M.BAUXIT,M.SILBER,M.KUPFER]
const WIDTH = preload("res://environment/terrain.gd").WIDTH
const HEIGHT = preload("res://environment/terrain.gd").HEIGHT

static func generate(state: Dictionary, id: int, seed_id: int):
	var rng := Worlds.generator(seed_id,id,141)
	state.map_seed = seed_id
	state.profile = PROFILE[id]
	state.variation = rng.randi_range(0,9999)
	state.legacy_bottom = 0
	var ground := PackedByteArray()
	var water := []
	var fluids := {}
	var heights := PackedInt32Array()
	heights.resize(WIDTH)
	var phase := rng.randf_range(0,TAU)
	ground.resize(730*WIDTH)
	var rock := PackedByteArray()
	rock.resize((HEIGHT-730)*WIDTH)
	rock.fill(M.ERDE)
	ground.append_array(rock)
	for x in WIDTH:
		var wave := sin(x*0.018+phase)
		var y := 488+int(24*wave+6*sin(x*0.048))
		var soil := M.GRAS
		var sea := 0
		match id:
			VOLCANO:
				y = 525-int(120*pow(maxf(0,wave),2))
				soil = M.STEIN
			MARSH:
				y = 495+int(wave*9)
				sea = 494
				soil = M.LEHM
			ISLANDS:
				y = 536-int(87*maxf(0,wave))
				sea = 490
			MOON, BELT:
				soil = M.STEIN
			MARS:
				soil = M.LEHM
			ALIEN:
				soil = M.LITHIUM
		if x < 280:
			y = 450
		if id == CRYSTAL and x > 300 and x%170 < 54:
			var spike := 4*(27-absi(x%170-27))
			y -= spike
			soil = M.DIAMANT
		if id in [SKY,BELT]:
			var center := (x%210)-105
			var radius := 88 if id == SKY else 75
			y = 365+int(62*sin(floori(x/210.0)*1.6+phase))
			var depth := int(sqrt(maxi(0,radius*radius-center*center)))
			if id == BELT:
				y -= depth/2
			if x < 230:
				y = 450
				depth = 80
			for py in range(y,y+depth):
				ground[py*WIDTH+x] = soil if py == y else (RICH[id] if py-y > 28 else M.STEIN)
			if depth == 0:
				y = 730
		else:
			for py in range(y,730):
				var top: int = soil if py-y < (110 if soil == M.DIAMANT else 5) else M.ERDE
				ground[py*WIDTH+x] = top
			if sea > 0:
				for py in range(sea,y):
					water.append(Vector2i(x,py))
			if id == VOLCANO and x > 300 and y > 522:
				for py in range(522,y):
					fluids[Vector2i(x,py)] = 1
		heights[x] = y
	for i in 1200:
		var cx := rng.randi_range(20,WIDTH-21)
		var cy := rng.randi_range(760,HEIGHT-32) if i > 260 else heights[cx]+rng.randi_range(24,160)
		var ore: int = RICH[id] if i%3 == 0 else [3,6,7,11,12,16,17,18,19,20][rng.randi_range(0,9)]
		for dx in range(-16,17):
			var radius := roundi(sqrt(256-dx*dx)*0.65)
			for dy in range(-radius,radius+1):
				var index := (cy+dy)*WIDTH+cx+dx
				if ground[index]:
					ground[index] = ore
	state.terrain = ground
	state.water = water
	state.active = []
	state.nature = {fluids=fluids,plants={},vaults={},hour=9.0,weather=0,remaining=150.0,clock=0.0,bolt=5.0,flash=0.0,tick=0.0,step=0}
	state.population = {villages=[],people=[],visit=0,next=99999999.0}
	state.Player.position = Vector2(100,450)
	state.Player.spawn_position = state.Player.position
	state.objects = []
	state.cables = []
	state.charges = []
	state.erase("worker")
	state.combat.foes = []
	state.combat.caves = 0
	state.market = {coins=state.market.coins,day=-1,completed=0}
	state.projects = {sites={},completed={},queue=[],elapsed=0.0}


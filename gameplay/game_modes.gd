extends CanvasLayer

enum { FREE, SANDBOX, SURVIVAL, ECONOMY, CAMPAIGN, DEFENSE, COOP, RACE }
const NAMES := ["Freies Spiel","Sandbox","Überleben","Wirtschaft","Kampagne","Verteidigung","LAN · Kooperation","LAN · Wettbau"]
const DETAILS := [
	"Erkunde die Welt und entwickle deine Siedlung in deinem Tempo.",
	"Alle Technologien und unbegrenztes Material zum Bauen und Herstellen.",
	"Sammle Beeren und koche Mahlzeiten. Hunger, Unwetter und Gegner bedrohen dich.",
	"Verdiene durch Handel und Aufträge insgesamt 500 Münzen im Geldbeutel.",
	"Vier Missionen führen vom ersten Wohnhaus bis zur Industrialisierung.",
	"Überstehe sechs Wellen und besiege den Räuberhauptmann.",
	"Zwei Spieler bauen im lokalen Netz mit gemeinsamem Materialvorrat.",
	"Wer baut zuerst Wohnhaus, Bauernhof und Feld? Gleiche Startpläne für beide."
]
const MISSIONS := ["Baue ein Wohnhaus","Erforsche Handwerk und stelle jemanden ein","Produziere oder kaufe zwei Brote","Erreiche Industrie und besitze 150 Münzen"]
const TARGET := 500
const WAVES := 6
var mode := FREE
var hunger := 100.0
var rations := 3
var mission := 0
var winner := 0
var scores := [0,0]
var clock := 0.0
var label := Label.new()
@onready var world = get_parent()
@onready var player = $"../Player"
@onready var lan = $"../Coop"

func _ready():
	layer = 8
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",14)
	label.add_theme_color_override("font_color",Color("#ffdd8d"))
	label.add_theme_constant_override("outline_size",6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)
	label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	label.offset_left = -290
	label.offset_right = 290
	label.offset_top = 82
	label.hide()

func start(id: int):
	restore({})
	mode = id
	if mode == SANDBOX:
		world.research.level = world.research.NAMES.size()
		for project in world.research.PROJECTS:
			if not world.research.PROJECTS[project].has("site"):
				world.research.completed[project] = true
		world.market.coins = 999999
	elif mode == DEFENSE:
		world.research.level = 2
		world.combat.gear[0] = true
		world.combat.delay = 45.0
	elif mode == RACE:
		world.research.level = 2
	if mode in [SURVIVAL,DEFENSE]:
		world.combat.set_peaceful(false)
	if mode in [COOP,RACE]:
		call_deferred("open_lan")
	refresh()

func open_lan():
	if not lan.peer:
		$"../HUD".open_menu()
		lan.open_menu()

func snapshot() -> Dictionary:
	return {mode=mode,hunger=hunger,rations=rations,mission=mission,winner=winner,scores=scores.duplicate()}

func valid(data) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if not data.get("mode") is int or data.mode not in range(NAMES.size()):
		return false
	if not data.get("hunger") is float or not (data.hunger >= 0 and data.hunger <= 100):
		return false
	if data.get("mission") not in range(5) or data.get("winner") not in [0,1,2] or data.get("rations") not in range(4):
		return false
	return data.get("scores") is Array and data.scores.size() == 2 and data.scores.all(func(n): return n is int and n in range(8))

func restore(data: Dictionary):
	mode = data.get("mode",FREE)
	hunger = data.get("hunger",100.0)
	rations = data.get("rations",3)
	mission = data.get("mission",0)
	winner = data.get("winner",0)
	scores = data.get("scores",[0,0]).duplicate()
	clock = 0
	refresh()

func race_bit(plan: int) -> int:
	var first: int = $"../BuildManager".BuildingType.WOHNHAUS
	return 1 << (plan-first) if plan >= first and plan <= first+2 else 0

func free_plan(plan: int, side: int) -> bool:
	return mode == RACE and not winner and lan.ready_peer and race_bit(plan) != 0 and (scores[side] & race_bit(plan)) == 0

func built(plan: int, side: int):
	if free_plan(plan,side):
		scores[side] |= race_bit(plan)
		if scores[side] == 7:
			winner = side+1
		refresh()

func advance(seconds: float):
	if mode == SANDBOX:
		world.market.coins = 999999
	elif mode == SURVIVAL and not player.is_dead:
		hunger = maxf(0,hunger-seconds*(0.6 if $"../Nature".weather else 0.4))
		if hunger <= 60:
			if rations > 0:
				rations -= 1
				hunger += 40
			else:
				var home = preload("res://buildings/settlement.gd").nearest(player)
				if home and home.bread > 0:
					home.bread -= 1
					hunger += 40
		if hunger <= 0:
			player.take_damage(3)
	elif not winner:
		if mode == ECONOMY and world.market.coins >= TARGET:
			winner = 1
		elif mode == CAMPAIGN:
			var homes := get_tree().get_nodes_in_group("homes").filter(func(h): return not h.is_queued_for_deletion())
			var done := [not homes.is_empty(),world.research.level >= 2 and homes.any(func(h): return h.staff.size()>0),homes.any(func(h): return h.bread>=2),world.research.level>=4 and world.market.coins>=150]
			if mission < done.size() and done[mission]:
				mission += 1
				world.market.coins += 15
				if mission == MISSIONS.size():
					winner = 1
		elif mode == DEFENSE and world.combat.wave >= WAVES and world.combat.foes.is_empty() and not player.is_dead:
			winner = 1
			world.combat.set_peaceful(true)
	refresh()

func _process(delta):
	if mode == FREE or lan.joining:
		return
	clock += delta
	if clock >= 1:
		advance(clock)
		clock = 0

func progress(mask: int) -> String:
	var marks := PackedStringArray()
	for i in 3:
		if mask & (1<<i):
			marks.append(["Haus","Hof","Feld"][i])
	return ", ".join(marks) if marks.size() else "–"

func refresh():
	var text := ""
	match mode:
		SANDBOX: text = "Sandbox · Freies Bauen · Alle Technologien"
		SURVIVAL: text = "Sättigung %d %% · Rationen %d · E zum Essen" % [ceili(hunger),rations]
		ECONOMY: text = "Vermögen · %d / %d Münzen" % [world.market.coins,TARGET]
		CAMPAIGN: text = "Mission %d/4 · %s" % [mission+1,MISSIONS[mission]] if mission < 4 else "Kampagne beendet"
		DEFENSE:
			var fight = world.combat
			text = "Welle %d/%d · Gegner %d" % [fight.wave,WAVES,fight.foes.size()]
			if fight.foes.is_empty() and fight.wave < WAVES:
				text += " · Angriff in %d s" % maxi(0,ceili(fight.delay))
		COOP: text = "LAN-Koop · Gemeinsam bauen mit B"
		RACE: text = "Wettbau · Host %s   |   Gast %s\nZiel · Haus, Hof und Feld" % [progress(scores[0]),progress(scores[1])] if lan.ready_peer else "Wettbau · Warte auf zweiten Spieler"
	if winner:
		text = ("Wettbau gewonnen · " + ("Host" if winner == 1 else "Gast")) if mode == RACE else NAMES[mode]+" · Ziel erreicht! Du kannst weiterspielen."
	label.visible = not text.is_empty()
	if label.text != text:
		label.text = text

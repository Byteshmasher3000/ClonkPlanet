extends VBoxContainer

const G = preload("res://gameplay/item.gd").ItemType
const INFO = {
	G.WOLLE: "In der Weberei werden zwei Wolle zu Stoff.",
	G.STOFF: "Zwei Stoff und ein Leder ergeben Winterkleidung.",
	G.WINTERKLEID: "Im Inventar behalten für 20 % mehr Lauftempo im Winter.",
	G.MILCH: "Trinken oder in der Küche aus zwei Milch einen Käse machen.",
	G.EI: "Für ein Omelett brauchst du zwei Eier und eine Küche.",
	G.HONIG: "Zusammen mit Heilkraut ergibt Honig zwei Medizin.",
	G.FROSTBLUME: "Blüht nur im winterlichen Frost der Schneeberge. Mit Honig zum Elixier verarbeiten.",
	G.FISCH: "In der Fischerei mit einem Holz räuchern.",
	G.RAEUCHERFISCH: "In der Küche mit Brot zu Reiseproviant verarbeiten.",
	G.HAUT: "Die Gerberei macht aus einer Tierhaut zwei Leder.",
	G.LEDER: "Die Weberei verarbeitet Leder und Stoff zu Winterkleidung.",
	G.FLEISCH: "Mit Holz in der Küche zu Wildbraten verarbeiten.",
	G.BEEREN: "In die Hand nehmen und mit E essen. Der Strauch wächst nach.",
	G.GETREIDE: "In der Küche zu Mehl mahlen oder im Wohnhaus einlagern.",
	G.HEILKRAUT: "Zwei Kräuter und Beeren ergeben Medizin in der Küche.",
	G.LEUCHTPILZ: "Nachwachsende Zutat für Pilzeintopf und Elixier.",
	G.LICHTKRISTALL: "Für Artefaktforschung und Elixiere. Kristalle wachsen nicht nach.",
	G.STERNKRISTALL: "Seltene Kristalle mit goldenem Stern für die Welttechnologie.",
	G.LITHIUM: "In der Elektronikfabrik mit Kupferdraht zu Zellen verarbeiten.",
	G.LEHM: "Im Schmelzofen wird daraus die doppelte Menge Ziegel.",
	G.KALKSTEIN: "Mit Kohle zu Zement brennen und in der Schmiede Beton mischen.",
	G.ZINNERZ: "Zinnbarren und Kupferbarren ergeben in der Schmiede Bronze.",
	G.QUARZ: "Ab Stufe 6 mit Holzkohle zu Silizium schmelzen.",
	G.BAUXIT: "Ab Stufe 5 im Schmelzofen zu Aluminium verarbeiten.",
	G.DIAMANT: "Für Hochtechnologie brauchst du zwei Diamanten.",
	G.STEIN: "Baustoff für die ersten Gebäude.",
	G.HOLZ: "Im Sägewerk entstehen daraus Bretter.",
	G.ERDE: "Damit kannst du Lücken im Gelände füllen.",
	G.SAND: "Auf losem Sand findet ein Stollen wenig Halt.",
	G.SCHNEE: "In kalten Regionen liegt er an der Oberfläche.",
	G.KOHLE: "Brennstoff für die Metallverarbeitung.",
	G.EISEN: "In mittlerer Tiefe findest du Eisenerz.",
	G.KUPFER: "In mittlerer Tiefe verlaufen Kupferadern.",
	G.SILBER: "Suche tief unter der Erde nach weiteren Adern.",
	G.SCHWEFEL: "Seine gelben Adern liegen tief im Gestein.",
	G.GOLD: "Ein wertvolles Edelmetall aus der Tiefe.",
	G.ZIEGEL: "Ein Baustoff für feste Mauern."
}
var discovered := {}
var pending: Array[int] = []
var totals := {}
var card := Label.new()
var pickup := Label.new()
var mining := Label.new()
var card_time := 0.0
var pickup_time := 0.0
var mining_time := 0.0

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	for label in [card,pickup,mining]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = SIZE_SHRINK_CENTER
		label.add_theme_font_size_override("font_size",15 if label == card else 14)
		label.add_theme_color_override("font_color",Color("#ffda8c") if label == card else Color("#bcf8df"))
		var style: StyleBoxFlat = get_parent().surface(label == card)
		style.set_content_margin_all(8 if label == card else 5)
		label.add_theme_stylebox_override("normal",style)
		add_child(label)
		label.hide()

func mined(material: String):
	mining.text = "Abbau · " + material
	mining_time = 1.1
	mining.show()

func collected(id: int, amount: int):
	if not INFO.has(id) or amount <= 0:
		return
	if not discovered.has(id):
		discovered[id] = true
		pending.append(id)
	totals[id] = totals.get(id,0) + amount
	var lines := PackedStringArray()
	for key in totals.keys().slice(-3):
		lines.append("+%d %s" % [totals[key],G.find_key(key).capitalize()])
	pickup.text = "   ·   ".join(lines)
	pickup_time = 2.0
	pickup.show()

func _process(delta):
	if get_tree().paused:
		return
	card_time -= delta
	if card_time <= 0 and not pending.is_empty():
		var id: int = pending.pop_front()
		card.text = "%s entdeckt!\n%s" % [G.find_key(id).capitalize(), INFO[id]]
		card_time = 3.5
	card.visible = card_time > 0
	if pickup_time > 0:
		pickup_time -= delta
		if pickup_time <= 0:
			totals.clear()
			pickup.hide()
	mining_time -= delta
	mining.visible = mining_time > 0

func restore(ids: Array):
	discovered.clear()
	for id in ids:
		discovered[id] = true
	totals.clear()
	pending.clear()
	card_time = 0
	mining_time = 0
	pickup_time = 0
	for label in [card,pickup,mining]:
		label.hide()

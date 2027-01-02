extends HBoxContainer

const Goods = preload("res://data/goods.gd")
const G = Goods.ItemType
const Production = preload("res://data/production.gd")
const Workshop = preload("res://buildings/workshop.gd")
const Plans = preload("res://data/blueprints.gd")
const OIL := -100
const SOURCES := {
	OIL: "Suche in geschlossenen Felshöhlen um die Weltkoordinate Y = 1.150 (±80 Pixel). Am Boden liegt dunkles Öl mit violettem Rand.",
	G.HOLZ: "Fälle Bäume an der Oberfläche und sammle das Holz ein.",
	G.SETZLING: "Beim Fällen eines Baums fällt ein Setzling zum Einpflanzen ab.",
	G.ERDE: "Grabe direkt unter der Grasdecke.",
	G.SAND: "Grabe an Sandstränden oder in der Wüste.",
	G.SCHNEE: "Grabe im Schneegebiet an der Oberfläche.",
	G.STEIN: "Suche nach grauen Gesteinsschichten unter der Erde.",
	G.KOHLE: "Suche schwarze Adern etwa 145–465 Pixel unter der Oberfläche.",
	G.EISEN: "Suche in mittlerer Tiefe, etwa 690–1.160 Pixel unter der Oberfläche.",
	G.KUPFER: "Suche in mittlerer Tiefe, etwa 690–1.160 Pixel unter der Oberfläche.",
	G.GOLD: "Suche in tiefen Schichten ab etwa 1.490 Pixeln unter der Oberfläche.",
	G.SILBER: "Suche in tiefen Schichten ab etwa 1.490 Pixeln unter der Oberfläche.",
	G.SCHWEFEL: "Suche in tiefen Schichten ab etwa 1.490 Pixeln unter der Oberfläche.",
	G.LEHM: "Grabe etwa 90–400 Pixel unter der Oberfläche.",
	G.KALKSTEIN: "Grabe etwa 350–1.100 Pixel unter der Oberfläche.",
	G.ZINNERZ: "Grabe etwa 510–1.120 Pixel unter der Oberfläche.",
	G.QUARZ: "Grabe etwa 1.450–2.450 Pixel unter der Oberfläche.",
	G.BAUXIT: "Grabe etwa 820–1.750 Pixel unter der Oberfläche.",
	G.DIAMANT: "Grabe etwa 2.750–3.600 Pixel unter der Oberfläche.",
	G.LITHIUM: "Grabe etwa 1.850–2.950 Pixel unter der Oberfläche.",
	G.BEEREN: "Ernte reife Beerensträucher an der Oberfläche.",
	G.HEILKRAUT: "Sammle ausgewachsene Kräuter an der Oberfläche.",
	G.GETREIDE: "Ernte reife Getreidehalme an der Oberfläche.",
	G.FROSTBLUME: "Suche im Winter bei Minusgraden im Schneebiom nach blühenden Pflanzen.",
	G.LEUCHTPILZ: "Sammle Pilze in Höhlen oder baue große Pilze in Sporenkammern ab.",
	G.LICHTKRISTALL: "Sammle Kristalle in unterirdischen Höhlen.",
	G.STERNKRISTALL: "Selten beim Kristallsammeln in Höhlen. Suche besonders in Energiekammern.",
	G.FLEISCH: "Jage Tiere außerhalb der Siedlung.",
	G.HAUT: "Jage Tiere außerhalb der Siedlung. Hühner geben keine Haut.",
	G.WOLLE: "Für die Produktion brauchst du ein erwachsenes Schaf im Stall.",
	G.MILCH: "Für die Produktion brauchst du eine erwachsene Kuh im Stall.",
	G.EI: "Für die Produktion brauchst du ein erwachsenes Huhn im Hühnerstall.",
	G.WASSEREIMER: "Fülle einen leeren Eimer an einem Gewässer.",
	G.LAVAEIMER: "Fülle einen leeren Eimer an einem Lavavorkommen."
}
var search: LineEdit
var group: OptionButton
var list: ItemList
var info: RichTextLabel
var recipes := {}
var uses := {}
var catalog := Goods.DATA.duplicate()
var ids := Goods.DATA.keys()
var selected := G.HOLZ

func open(builder):
	if not recipes.is_empty():
		return
	search = LineEdit.new()
	group = OptionButton.new()
	list = ItemList.new()
	info = RichTextLabel.new()
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",24)
	var sidebar := VBoxContainer.new()
	sidebar.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(sidebar)
	search.placeholder_text = "Material suchen …"
	search.clear_button_enabled = true
	sidebar.add_child(search)
	group.add_item("Alle Kategorien")
	for category in Goods.GROUPS:
		group.add_item(category)
	group.add_item("Flüssigkeiten")
	catalog[OIL] = {"name":"Öl","group":"Flüssigkeiten"}
	ids.append(OIL)
	sidebar.add_child(group)
	list.size_flags_vertical = SIZE_EXPAND_FILL
	sidebar.add_child(list)
	info.bbcode_enabled = true
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.size_flags_stretch_ratio = 2.0
	info.add_theme_constant_override("line_separation",6)
	add_child(info)
	ids.sort_custom(func(a,b): return catalog[a].name.naturalnocasecmp_to(catalog[b].name) < 0)
	for id in ids:
		recipes[id] = []
		uses[id] = []
	for i in Production.RECIPES.size():
		for r in Production.RECIPES[i]:
			var station := "%s  ·  Forschung %d  ·  %s s  ·  %d E" % [Production.NAMES[i],r.tier,r.seconds,r.demand]
			add_recipe(r.output,r.amount,station,r.inputs,r.label)
	for i in Workshop.OUTPUTS.size():
		add_recipe(Workshop.OUTPUTS[i],Workshop.AMOUNTS[i],"Werkstatt",Workshop.INPUTS[i])
	for id in Plans.DEVICES:
		add_recipe(id,1,"Inventar → Geräte  ·  Forschung %d" % builder.device_level(id),Plans.DEVICES[id])
	search.text_changed.connect(refresh)
	group.item_selected.connect(refresh)
	list.item_selected.connect(func(index): display(list.get_item_metadata(index)))
	info.meta_clicked.connect(follow)
	refresh()

func link(id: int) -> String:
	return "[url=%d][color=#79e1bf]%s[/color][/url]" % [id,Goods.DATA[id].name]

func add_recipe(id: int, amount: int, station: String, inputs: Dictionary, requirement := ""):
	var parts := PackedStringArray()
	for ingredient in inputs:
		parts.append("%d × %s" % [inputs[ingredient],link(ingredient)])
		if ingredient != id and id not in uses[ingredient]:
			uses[ingredient].append(id)
	if not parts.is_empty():
		requirement = "  +  ".join(parts)
	recipes[id].append("[b]%s[/b]\n%s  →  %d × %s" % [station,requirement,amount,Goods.DATA[id].name])

func refresh(_value = null):
	list.clear()
	var query := search.text.strip_edges().to_lower()
	var index := 0
	for id in ids:
		var item: Dictionary = catalog[id]
		if group.selected > 0 and item.group != group.get_item_text(group.selected):
			continue
		if not query.is_empty() and not item.name.to_lower().contains(query):
			continue
		var row := list.add_item(item.name)
		list.set_item_metadata(row,id)
		if id == selected:
			index = row
	if list.item_count == 0:
		info.text = "Kein Treffer. Ändere den Suchbegriff oder die Kategorie."
		return
	list.select(index)
	list.ensure_current_is_visible()
	display(list.get_item_metadata(index))

func follow(meta):
	selected = int(meta)
	search.text = ""
	group.select(0)
	refresh()

func display(id: int):
	selected = id
	if id == OIL:
		info.text = """[color=#ffd079][font_size=26]Öl[/font_size][/color]   ·   Flüssigkeiten

[color=#ffd079]Fundort[/color]
%s

[color=#ffd079]Öltank füllen[/color]
1. Stelle eine Pumpe nahe der Quelle auf und versorge sie mit Strom.
2. Wähle im Pumpenmenü mit „Flüssigkeit“ Öl aus.
3. Setze den Einlass (F2) ins Öl und den Auslass (F3) an den Anschluss eines offenen Öltanks.
4. Starte die Pumpe mit F10 im Fördermodus. Sie benötigt 40 E.

[color=#ffd079]Verarbeitung[/color]
Stelle den offenen Tank höchstens 200 Pixel von der Raffinerie entfernt auf. Ab Stufe 5 verarbeitet sie das Öl zu Treibstoff oder Kunststoff. Öl lässt sich nur pumpen, nicht im Eimer transportieren.""" % SOURCES[id]
		info.scroll_to_line(0)
		return
	var item: Dictionary = Goods.DATA[id]
	var sections := PackedStringArray(["[color=#ffd079][font_size=26]%s[/font_size][/color]   ·   %s" % [item.name,item.group]])
	if SOURCES.has(id):
		sections.append("[color=#ffd079]Fundort und Gewinnung[/color]\n"+SOURCES[id])
	if not recipes[id].is_empty():
		sections.append("[color=#ffd079]Herstellung[/color]\n"+"\n\n".join(recipes[id]))
	var products := PackedStringArray()
	for product in uses[id]:
		products.append(link(product))
	if not products.is_empty():
		sections.append("[color=#ffd079]Weiterverarbeitung[/color]\n"+"   ·   ".join(products))
	var buildings := PackedStringArray()
	for plan in Plans.PLANS.values():
		if plan[1].has(id):
			buildings.append(plan[0])
	if not buildings.is_empty():
		sections.append("[color=#ffd079]Bauprojekte[/color]\n"+"   ·   ".join(buildings))
	info.text = "\n\n".join(sections)
	info.scroll_to_line(0)

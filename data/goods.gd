extends RefCounted

# IDs und Frachtplätze bleiben stabil. Neue Einträge am Ende ergänzen.
enum ItemType {
	STEIN,
	GOLD,
	HOLZ,
	BRETT,
	ZIEGEL,
	GOLDBARREN,
	KOHLE,
	ERDE,
	SETZLING,
	EISEN, EISENBARREN, WERKZEUG, BAUTEIL, BATTERIE, WASSERPUMPE,
	SAND, SCHNEE, EIMER, WASSEREIMER, LAVAEIMER, SILBER, KUPFER, SCHWEFEL, SILBERBARREN, KUPFERBARREN,
	LEHM, KALKSTEIN, ZINNERZ, QUARZ, BAUXIT, DIAMANT, HOLZKOHLE, ZINNBARREN, BRONZE, STAHL, KUPFERDRAHT, GLAS, ZEMENT, BETON, ALUMINIUM, SILIZIUM, ZAHNRAD, STAHLROHR, TREIBSTOFF, KUNSTSTOFF, GUMMI, ELEKTROMOTOR,
	LITHIUM, LITHIUMZELLE, LITHIUMAKKU, PLATINE, STEUERCHIP, COMPUTER, PAPIER, BASISPAKET, MECHANIKPAKET, INDUSTRIEPAKET, ELEKTROPAKET, TECHNIKPAKET, BIOPAKET,
	BEEREN, GETREIDE, HEILKRAUT, LEUCHTPILZ, MEHL, BROT, PILZEINTOPF, MEDIZIN, LICHTKRISTALL, STERNKRISTALL, ELIXIER,
	WOLLE, STOFF, WINTERKLEID, MILCH, KAESE, EI, OMELETT, HONIG, FISCH, RAEUCHERFISCH, PROVIANT, HAUT, LEDER, FLEISCH, BRATEN, FROSTBLUME,
	TITAN, NICKEL, KOBALT, WOLFRAM, URAN, SELTENE_ERDEN, GRAPHIT, PLATIN, METEORITENERZ, ENERGIEKRISTALL
}

const GROUPS := ["Baustoffe","Erze","Metalle","Technik","Forschung","Natur","Nahrung","Ausrüstung"]
# Preis 0 kennzeichnet nicht handelbare Waren.
const DATA := {
	ItemType.STEIN: {name="Stein", group="Baustoffe", price=4, weight=3.0, color=Color("#777B80")},
	ItemType.GOLD: {name="Gold", group="Erze", price=32, weight=5.0, color=Color("#DCB74A")},
	ItemType.HOLZ: {name="Holz", group="Baustoffe", price=6, weight=1.0, color=Color("#98663C")},
	ItemType.BRETT: {name="Brett", group="Baustoffe", price=3, weight=0.5, color=Color("#D6A579")},
	ItemType.ZIEGEL: {name="Ziegel", group="Baustoffe", price=7, weight=2.0, color=Color("#B75E43")},
	ItemType.GOLDBARREN: {name="Goldbarren", group="Metalle", price=75, weight=6.0, color=Color("#FFE394")},
	ItemType.KOHLE: {name="Kohle", group="Erze", price=9, weight=1.5, color=Color("#303238")},
	ItemType.ERDE: {name="Erde", group="Baustoffe", price=2, weight=1.0, color=Color("#b17a50")},
	ItemType.SETZLING: {name="Setzling", group="Natur", price=5, weight=0.5, color=Color("#afe869")},
	ItemType.EISEN: {name="Eisenerz", group="Erze", price=13, weight=4.0, color=Color("#d28b6a")},
	ItemType.EISENBARREN: {name="Eisenbarren", group="Metalle", price=40, weight=3.0, color=Color("#a5c4db")},
	ItemType.WERKZEUG: {name="Werkzeug", group="Ausrüstung", price=54, weight=2.0, color=Color("#ecad56")},
	ItemType.BAUTEIL: {name="Bauteil", group="Technik", price=87, weight=2.0, color=Color("#88a1ad")},
	ItemType.BATTERIE: {name="Batterie", group="Ausrüstung", price=0, weight=0.0, color=Color("#bfc3c9")},
	ItemType.WASSERPUMPE: {name="Wasserpumpe", group="Ausrüstung", price=0, weight=0.0, color=Color("#bfc3c9")},
	ItemType.SAND: {name="Sand", group="Baustoffe", price=3, weight=1.0, color=Color("#f3cc78")},
	ItemType.SCHNEE: {name="Schnee", group="Baustoffe", price=0, weight=0.0, color=Color("#bfc3c9")},
	ItemType.EIMER: {name="Metalleimer", group="Ausrüstung", price=0, weight=0.0, color=Color("#bfc3c9")},
	ItemType.WASSEREIMER: {name="Wassereimer", group="Ausrüstung", price=0, weight=0.0, color=Color("#bfc3c9")},
	ItemType.LAVAEIMER: {name="Lavaeimer", group="Ausrüstung", price=0, weight=0.0, color=Color("#bfc3c9")},
	ItemType.SILBER: {name="Silber", group="Erze", price=24, weight=4.0, color=Color("#d3eaff")},
	ItemType.KUPFER: {name="Kupfer", group="Erze", price=15, weight=3.5, color=Color("#ef8747")},
	ItemType.SCHWEFEL: {name="Schwefel", group="Erze", price=18, weight=1.5, color=Color("#ddec46")},
	ItemType.SILBERBARREN: {name="Silberbarren", group="Metalle", price=66, weight=5.0, color=Color("#f0fbff")},
	ItemType.KUPFERBARREN: {name="Kupferbarren", group="Metalle", price=44, weight=4.5, color=Color("#cf673d")},
	ItemType.LEHM: {name="Lehm", group="Baustoffe", price=3, weight=1.5, color=Color("#b95f42")},
	ItemType.KALKSTEIN: {name="Kalkstein", group="Baustoffe", price=5, weight=2.5, color=Color("#e7d6a5")},
	ItemType.ZINNERZ: {name="Zinnerz", group="Erze", price=12, weight=3.5, color=Color("#78a19f")},
	ItemType.QUARZ: {name="Quarz", group="Erze", price=17, weight=2.0, color=Color("#d997ed")},
	ItemType.BAUXIT: {name="Bauxit", group="Erze", price=14, weight=3.0, color=Color("#a33c27")},
	ItemType.DIAMANT: {name="Diamant", group="Erze", price=145, weight=1.0, color=Color("#36ebfa")},
	ItemType.HOLZKOHLE: {name="Holzkohle", group="Technik", price=8, weight=0.8, color=Color("#49424b")},
	ItemType.ZINNBARREN: {name="Zinnbarren", group="Metalle", price=35, weight=3.0, color=Color("#abc8c8")},
	ItemType.BRONZE: {name="Bronze", group="Metalle", price=44, weight=3.5, color=Color("#da963b")},
	ItemType.STAHL: {name="Stahl", group="Metalle", price=74, weight=4.0, color=Color("#7094ac")},
	ItemType.KUPFERDRAHT: {name="Kupferdraht", group="Metalle", price=14, weight=0.5, color=Color("#ee7940")},
	ItemType.GLAS: {name="Glas", group="Baustoffe", price=12, weight=1.5, color=Color("#87e1ec")},
	ItemType.ZEMENT: {name="Zement", group="Baustoffe", price=17, weight=2.0, color=Color("#cab681")},
	ItemType.BETON: {name="Beton", group="Baustoffe", price=25, weight=4.0, color=Color("#999288")},
	ItemType.ALUMINIUM: {name="Aluminium", group="Metalle", price=48, weight=1.5, color=Color("#dce7f1")},
	ItemType.SILIZIUM: {name="Silizium", group="Technik", price=54, weight=1.0, color=Color("#6965b8")},
	ItemType.ZAHNRAD: {name="Zahnrad", group="Technik", price=30, weight=1.5, color=Color("#eec477")},
	ItemType.STAHLROHR: {name="Stahlrohr", group="Metalle", price=44, weight=2.5, color=Color("#87a1b2")},
	ItemType.TREIBSTOFF: {name="Treibstoff", group="Technik", price=24, weight=1.0, color=Color("#faab36")},
	ItemType.KUNSTSTOFF: {name="Kunststoff", group="Technik", price=18, weight=0.5, color=Color("#56d7bd")},
	ItemType.GUMMI: {name="Gummi", group="Technik", price=26, weight=0.8, color=Color("#6a7080")},
	ItemType.ELEKTROMOTOR: {name="Elektromotor", group="Technik", price=152, weight=4.0, color=Color("#56b9dc")},
	ItemType.LITHIUM: {name="Lithium", group="Erze", price=42, weight=1.5, color=Color("#d0a6ff")},
	ItemType.LITHIUMZELLE: {name="Lithiumzelle", group="Technik", price=62, weight=0.5, color=Color("#9dd4e4")},
	ItemType.LITHIUMAKKU: {name="Lithiumakku", group="Technik", price=148, weight=2.0, color=Color("#69de9d")},
	ItemType.PLATINE: {name="Platine", group="Technik", price=122, weight=0.5, color=Color("#32966c")},
	ItemType.STEUERCHIP: {name="Steuerchip", group="Technik", price=205, weight=0.2, color=Color("#8882ab")},
	ItemType.COMPUTER: {name="Computer", group="Technik", price=490, weight=2.0, color=Color("#58cadd")},
	ItemType.PAPIER: {name="Papier", group="Forschung", price=3, weight=0.1, color=Color("#f4e7ca")},
	ItemType.BASISPAKET: {name="Basispaket", group="Forschung", price=9, weight=0.5, color=Color("#86df60")},
	ItemType.MECHANIKPAKET: {name="Mechanikpaket", group="Forschung", price=38, weight=0.5, color=Color("#f4ab4e")},
	ItemType.INDUSTRIEPAKET: {name="Industriepaket", group="Forschung", price=92, weight=0.5, color=Color("#f06956")},
	ItemType.ELEKTROPAKET: {name="Elektropaket", group="Forschung", price=102, weight=0.5, color=Color("#52bbff")},
	ItemType.TECHNIKPAKET: {name="Technikpaket", group="Forschung", price=330, weight=0.5, color=Color("#c981ff")},
	ItemType.BIOPAKET: {name="Biopaket", group="Forschung", price=17, weight=0.5, color=Color("#f9db63")},
	ItemType.BEEREN: {name="Beeren", group="Nahrung", price=3, weight=0.2, color=Color("#e74e66")},
	ItemType.GETREIDE: {name="Getreide", group="Natur", price=4, weight=0.5, color=Color("#f9c054")},
	ItemType.HEILKRAUT: {name="Heilkraut", group="Natur", price=7, weight=0.1, color=Color("#79de85")},
	ItemType.LEUCHTPILZ: {name="Leuchtpilz", group="Natur", price=10, weight=0.2, color=Color("#61def3")},
	ItemType.MEHL: {name="Mehl", group="Nahrung", price=5, weight=0.5, color=Color("#f4e7ca")},
	ItemType.BROT: {name="Brot", group="Nahrung", price=7, weight=0.5, color=Color("#e8a250")},
	ItemType.PILZEINTOPF: {name="Pilzeintopf", group="Nahrung", price=16, weight=0.8, color=Color("#f5ab4f")},
	ItemType.MEDIZIN: {name="Medizin", group="Nahrung", price=24, weight=0.3, color=Color("#f86372")},
	ItemType.LICHTKRISTALL: {name="Lichtkristall", group="Erze", price=64, weight=1.0, color=Color("#66f5da")},
	ItemType.STERNKRISTALL: {name="Sternkristall", group="Erze", price=140, weight=1.0, color=Color("#e6a2ff")},
	ItemType.ELIXIER: {name="Elixier", group="Nahrung", price=96, weight=0.5, color=Color("#a793ff")},
	ItemType.WOLLE: {name="Wolle", group="Natur", price=9, weight=0.5, color=Color("#f1ead2")},
	ItemType.STOFF: {name="Stoff", group="Natur", price=21, weight=0.5, color=Color("#82cad8")},
	ItemType.WINTERKLEID: {name="Winterkleidung", group="Ausrüstung", price=76, weight=0.5, color=Color("#6489bc")},
	ItemType.MILCH: {name="Milch", group="Nahrung", price=10, weight=0.5, color=Color("#fff9da")},
	ItemType.KAESE: {name="Käse", group="Nahrung", price=26, weight=0.5, color=Color("#ffc74f")},
	ItemType.EI: {name="Ei", group="Nahrung", price=6, weight=0.5, color=Color("#ffd8a4")},
	ItemType.OMELETT: {name="Omelett", group="Nahrung", price=18, weight=0.5, color=Color("#ffa337")},
	ItemType.HONIG: {name="Honig", group="Nahrung", price=16, weight=0.5, color=Color("#f5b032")},
	ItemType.FISCH: {name="Fisch", group="Nahrung", price=12, weight=0.5, color=Color("#69bdd1")},
	ItemType.RAEUCHERFISCH: {name="Räucherfisch", group="Nahrung", price=24, weight=0.5, color=Color("#b56946")},
	ItemType.PROVIANT: {name="Reiseproviant", group="Nahrung", price=49, weight=0.5, color=Color("#9eb76b")},
	ItemType.HAUT: {name="Tierhaut", group="Natur", price=17, weight=0.5, color=Color("#b88159")},
	ItemType.LEDER: {name="Leder", group="Natur", price=34, weight=0.5, color=Color("#8e4d32")},
	ItemType.FLEISCH: {name="Wildfleisch", group="Nahrung", price=12, weight=0.5, color=Color("#e88672")},
	ItemType.BRATEN: {name="Wildbraten", group="Nahrung", price=25, weight=0.5, color=Color("#b35737")},
	ItemType.FROSTBLUME: {name="Frostblume", group="Natur", price=38, weight=0.5, color=Color("#9cecff")},
	ItemType.TITAN: {name="Titan", group="Erze", price=46, weight=1.0, color=Color("#9edbeb")},
	ItemType.NICKEL: {name="Nickel", group="Erze", price=32, weight=1.0, color=Color("#a8c199")},
	ItemType.KOBALT: {name="Kobalt", group="Erze", price=40, weight=1.0, color=Color("#4172ed")},
	ItemType.WOLFRAM: {name="Wolfram", group="Erze", price=58, weight=1.0, color=Color("#8991ac")},
	ItemType.URAN: {name="Uran", group="Erze", price=98, weight=1.0, color=Color("#b7f03e")},
	ItemType.SELTENE_ERDEN: {name="Seltene Erden", group="Erze", price=72, weight=1.0, color=Color("#ff9ec9")},
	ItemType.GRAPHIT: {name="Graphit", group="Erze", price=25, weight=1.0, color=Color("#697078")},
	ItemType.PLATIN: {name="Platin", group="Erze", price=120, weight=1.0, color=Color("#e4e4ff")},
	ItemType.METEORITENERZ: {name="Meteoritenerz", group="Erze", price=195, weight=1.0, color=Color("#f38452")},
	ItemType.ENERGIEKRISTALL: {name="Energiekristall", group="Erze", price=235, weight=1.0, color=Color("#52ffec")},
}
const CARGO_TYPES := [0,1,2,3,4,5,6,7,8,9,10,11,12,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,15,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91,92,93,94,95,96]
const POOLS := [[2,0,6,3,4,15,25,26,31,60,61,62,64,65,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86],[9,21,22,20,1,27,28,29,30,47],[10,24,23,5,11,12,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,48,49,50,51,52,53,54,55,56,57,58,59,63,66,67,68,69,70]]
# Die Reihenfolge erhält die Tagespreise bei identischem Welt-Seed.
const TRADE_ORDER := [2,0,6,7,15,8,3,4,9,21,22,20,1,10,24,23,5,11,12,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91,92,93,94,95,96]

static func names(ids: Array) -> Array:
	var result := []
	for id in ids:
		result.append(DATA[id].name)
	return result

static func prices() -> Dictionary:
	var result := {}
	for id in TRADE_ORDER:
		result[id] = DATA[id].price
	return result

static func cargo_weights() -> PackedFloat64Array:
	var result := PackedFloat64Array()
	for id in CARGO_TYPES:
		result.append(DATA[id].weight)
	return result

static var NAMES := names(ItemType.values())
static var CARGO_NAMES := names(CARGO_TYPES)
static var WEIGHTS := cargo_weights()
static var PRICES := prices()

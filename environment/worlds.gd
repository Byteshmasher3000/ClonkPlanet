extends Node

enum { MIXED, SNOW, DESERT, OCEAN, WEST, KNIGHTS }
const NAMES = ["Mischwelt", "Schneewelt", "Wüstenwelt", "Unterwasserwelt", "Wild Wild West", "Ritterwelt"]
const DETAILS = [
	"Vier Biome mit Burg, Goldmine und tiefer Bucht",
	"Eisige Bergseen unter weißen Gipfeln",
	"Hohe Dünen und seltene Oasen",
	"Inseln, tiefe Buchten und ein Startboot",
	"Rote Tafelberge und Goldminen",
	"Bewaldete Hügel und alte Burgen"
]
const DEFAULT_ZOOM := 1.5
const SEA_LEVEL := 490
const MINES := [855,1810,2710,3590,4390,5390]
const KEEPS := [920,1750,2550,3390,4420,5480]
const MIXED_KEEP := 2060
const MIXED_MINE := 2240
var selected := MIXED
var variation := 0
var pending := {}
var error := ""

func valid_profile(state: Dictionary) -> bool:
	var id = state.get("profile",MIXED)
	var offset = state.get("variation",0)
	return id is int and id in range(NAMES.size()) and offset is int and offset in range(10000)

func return_to_menu():
	pending = {}
	selected = MIXED
	variation = 0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://ui/main_menu.tscn")

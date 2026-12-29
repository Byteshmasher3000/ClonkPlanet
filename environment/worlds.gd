extends Node

enum { MIXED, SNOW, DESERT, OCEAN, WEST, KNIGHTS }
const NAMES = ["Mischwelt", "Schneewelt", "Wüstenwelt", "Unterwasserwelt", "Wild Wild West", "Ritterwelt"]
const DETAILS = [
	"Wiesen, Mischwald, Dünen und Schneeberge",
	"Eisige Bergseen unter weißen Gipfeln",
	"Hohe Dünen und seltene Oasen",
	"Inseln, tiefe Buchten und offenes Meer",
	"Rote Tafelberge und Kohleminen",
	"Bewaldete Hügel und alte Burgen"
]
const DEFAULT_ZOOM := 1.5
const SEA_LEVEL := 490
const MINES := [855,1810,2710,3590,4390,5390]
const KEEPS := [920,1750,2550,3390,4420,5480]
const THEMES := [OCEAN, WEST, KNIGHTS]
const MAX_SEED := 2147483647
var map_seed := -1
var game_mode := 0
var selected := MIXED
var variation := 0
var pending := {}
var error := ""
var loading

func show_loading():
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	loading = preload("res://ui/loading.gd").new()
	layer.add_child(loading)

func finish_loading():
	if not loading:
		return
	var screen = loading
	loading = null
	await screen.advance(100, "Glück auf!")
	await screen.create_tween().tween_property(screen,"modulate:a",0.0,0.45).finished
	screen.get_parent().queue_free()

func choose(profile: int, value := -1):
	selected = profile
	map_seed = value if value >= 0 else (randi() & MAX_SEED)
	variation = generator(map_seed,profile,4).randi_range(0,9999)

func generator(value: int, profile: int, stream: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(value,profile,stream))
	return rng

func valid_profile(state: Dictionary) -> bool:
	var id = state.get("profile",MIXED)
	var offset = state.get("variation",0)
	var value = state.get("map_seed",-1)
	return id is int and id in range(NAMES.size()) and offset is int and offset >= 0 and offset < 10000 and value is int and value >= -1 and value <= MAX_SEED

func return_to_menu():
	if loading:
		loading.get_parent().queue_free()
		loading = null
	game_mode = 0
	pending = {}
	selected = MIXED
	map_seed = -1
	variation = 0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://ui/main_menu.tscn")

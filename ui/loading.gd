extends Control

const ART = preload("res://ui/loading.png")
const TIPS = [
	"Kohle findest du schon dicht unter der Oberfläche.",
	"Suche in mittlerer Tiefe nach Kupfer und Eisen.",
	"Gold, Silber und Schwefel liegen besonders tief.",
	"Beim Graben in der Tiefe kannst du Fossilien freilegen.",
	"Mit Schienen und einer Lore transportierst du Erz durch lange Stollen."
]

var destination := ""
var stage := ""
var percent := 0
var tip := 0

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	process_mode = PROCESS_MODE_ALWAYS
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(func():
		tip = (tip + 1) % TIPS.size()
		queue_redraw()
	)
	timer.start(5.0)

func advance(value: int, title: String):
	percent = value
	stage = title
	queue_redraw()
	await get_tree().process_frame

func _input(event):
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()

func _draw():
	var cover := maxf(size.x / ART.get_width(), size.y / ART.get_height())
	var extent := ART.get_size() * cover
	draw_texture_rect(ART, Rect2((size - extent) / 2, extent), false)
	var width := minf(560, size.x - 56)
	var left := (size.x - width) / 2
	var y := size.y - 66
	for i in 12:
		draw_rect(Rect2(0, y - 96 + i * 6, size.x, 6), Color(0.04,0.03,0.09,i * 0.065))
	draw_rect(Rect2(0, y - 24, size.x, 90), Color(0.04,0.03,0.09,0.78))
	var font := ThemeDB.fallback_font
	var gold := Color("#ffd180")
	var heading: String = Worlds.NAMES[Worlds.selected] if Worlds.map_seed >= 0 else "ClonkPlanet"
	if Worlds.map_seed >= 0:
		heading += "   ·   Seed %d" % Worlds.map_seed
	if not destination.is_empty():
		heading = destination
	draw_string(font, Vector2(left,y-38), heading, HORIZONTAL_ALIGNMENT_CENTER,width,16,gold)
	draw_string(font, Vector2(left,y-10), stage, HORIZONTAL_ALIGNMENT_LEFT,width-60,18)
	draw_string(font, Vector2(left,y-10), "%d %%" % percent, HORIZONTAL_ALIGNMENT_RIGHT,width,16,gold)
	draw_rect(Rect2(left,y,width,10),gold,false,1)
	draw_rect(Rect2(left+2,y+2,(width-4)*percent/100.0,6),Color("#64e3cd"))
	draw_multiline_string(font,Vector2(left,y+34),TIPS[tip],HORIZONTAL_ALIGNMENT_CENTER,width,14,2,Color("#dce7fa"))

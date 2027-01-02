extends "res://environment/nature.gd"

var draw_us := 0
var splash_us := 0
var process_us := 0
var meadow_us := 0
var detail_us := 0

func draw_meadow(view: Rect2):
	var start := Time.get_ticks_usec()
	super(view)
	meadow_us += Time.get_ticks_usec()-start

func draw_surface_details(view: Rect2):
	var start := Time.get_ticks_usec()
	super(view)
	detail_us += Time.get_ticks_usec()-start

func _draw():
	var start := Time.get_ticks_usec()
	super()
	draw_us += Time.get_ticks_usec()-start

func draw_splashes(view: Rect2):
	var start := Time.get_ticks_usec()
	super(view)
	splash_us += Time.get_ticks_usec()-start

func _process(delta):
	var start := Time.get_ticks_usec()
	super(delta)
	process_us += Time.get_ticks_usec()-start

extends "res://tests/profile_benchmark.gd"

class TimedSky extends "res://environment/sky.gd":
	var sky_us := 0
	var rain_us := 0
	var trees_us := 0
	var horizon_us := 0
	func draw_treeline(screen: Rect2, haze: Color, limit: int):
		var start := Time.get_ticks_usec()
		super(screen,haze,limit)
		trees_us += Time.get_ticks_usec()-start
	func draw_horizon(screen: Rect2,haze: Color,sun: float,storm: float):
		var start := Time.get_ticks_usec()
		super(screen,haze,sun,storm)
		horizon_us += Time.get_ticks_usec()-start
	func _draw():
		var start := Time.get_ticks_usec()
		super()
		sky_us += Time.get_ticks_usec()-start
	func draw_precipitation(view: Rect2, t: float, limit: int):
		var start := Time.get_ticks_usec()
		super(view,t,limit)
		rain_us += Time.get_ticks_usec()-start

func _enter_tree():
	super()
	var nature = $"../Nature"
	nature.sky.free()
	nature.sky = TimedSky.new()

func run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	saver.set_process(false)
	Engine.max_fps = 0
	cam.zoom = Vector2.ONE*0.65
	saver.settings = saver.preset(2)
	saver.apply_graphics()
	n.weather = 2
	n.remaining = 300
	n.wind = 2
	n.next_bolt = 100
	for visible_weather in [false,true,true,false]:
		n.weather_visible = visible_weather
		for i in 60:
			drive("Storm",0)
			await RenderingServer.frame_post_draw
		n.sky.sky_us = 0
		n.sky.rain_us = 0
		n.sky.trees_us = 0
		n.sky.horizon_us = 0
		n.meadow_us = 0
		n.detail_us = 0
		n.draw_us = 0
		n.splash_us = 0
		n.process_us = 0
		var calls := 0
		var start := Time.get_ticks_usec()
		for i in 240:
			drive("Storm",0)
			await RenderingServer.frame_post_draw
			calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		print("WEATHER ",visible_weather," us/frame ",(Time.get_ticks_usec()-start)/240," sky ",n.sky.sky_us/240," rain ",n.sky.rain_us/240," nature ",n.draw_us/240," splashes ",n.splash_us/240," process ",n.process_us/240," draws ",calls/240)
		print("DETAIL trees ",n.sky.trees_us/240," horizon ",n.sky.horizon_us/240," meadow ",n.meadow_us/240," flowers ",n.detail_us/240)
	get_tree().quit()

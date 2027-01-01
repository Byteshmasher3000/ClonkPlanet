extends "res://tests/fps_large.gd"

func run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	readings.append("scene,cap,us,process_us,physics_us,calls,active,textures,terrain,x,y")
	var tag := OS.get_cmdline_user_args()[0].get_file()
	for spec in [["Coast",460,0],["Storm",460,2],["Tunnel",895,2],["Cave",7950,2]]:
		n.weather = spec[2]
		n.wind = float(n.weather)
		n.next_bolt = 100
		n.remaining = 100
		n.hour = 12.0
		var point := Vector2(18529 if spec[0]=="Cave" else 19150,spec[1])
		await sample(spec[0],point,4.0,0)
		if "--pictures" in OS.get_cmdline_user_args():
			var picture := get_viewport().get_texture().get_image()
			picture.resize(640,360)
			picture.save_png("res://build/%s-%s.png" % [tag,spec[0]])
	var file := FileAccess.open("res://build/"+tag+".csv",FileAccess.WRITE)
	file.store_string("\n".join(readings))
	file.close()
	get_tree().quit()

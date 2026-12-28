extends Node
func _ready():
	call_deferred("run")
func run():
	var n = $"../Nature"
	var player = $"../Player"
	var camera = player.get_node("Camera2D")
	camera.zoom = Vector2.ONE*2.35
	var forest = 1960
	for tree in get_tree().get_nodes_in_group("trees"):
		if tree.position.x>1820 and not tree.is_spruce() and tree.shape%3 == 0:
			forest = int(tree.position.x)
			n.clock = 20-tree.shape%17
			break
	var lake = n.generator.banks[0].get_center().x
	for site in [["forest",forest,8.0,0],["evening",lake,17.8,0],["thunder",forest,14.0,2],["snow",3700,10.0,1]]:
		var x = site[1]
		player.position = Vector2(x,n.flight_height(x)-3)
		n.hour = site[2]
		n.weather = site[3]
		n.wind = site[3]
		n.flash = 0
		player.velocity = Vector2.ZERO
		camera.reset_smoothing()
		camera.force_update_scroll()
		for i in 4:
			await get_tree().process_frame
		if site[0]=="thunder": n.flash=0.15
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/view_"+site[0]+".png")
	get_tree().quit()

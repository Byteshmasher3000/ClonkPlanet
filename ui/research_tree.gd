extends Control

const STEP := Vector2(225,82)
const CARD := Vector2(201,70)
var links := []

func reset():
	links.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	queue_redraw()

func place(button: Button, column: int, line: int, caption: String):
	button.reparent(self,false)
	button.tooltip_text = button.text
	button.text = caption
	button.custom_minimum_size = CARD
	button.size = CARD
	button.position = Vector2(column,line) * STEP + Vector2(4,4)
	button.add_theme_font_size_override("font_size",13)

func populate(tech, buttons: Array):
	var projects := {}
	var index: int = tech.NAMES.size()
	for id in tech.PROJECTS:
		projects[id] = buttons[index]
		index += 1
	var line := 0
	var previous: Button
	for i in tech.NAMES.size():
		var stage: Button = buttons[i]
		var status := stage.text.get_slice("
",0).get_slice(" — ",1)
		place(stage,0,line,"%d · %s
%s" % [i+1,tech.NAMES[i],status])
		if previous:
			links.append([previous,stage,true])
		previous = stage
		var first := line
		for id in projects:
			var project: Dictionary = tech.PROJECTS[id]
			if project.tier != i+1 or project.has("parent"):
				continue
			line = branch(tech,projects,id,stage,1,line)
		line = maxi(line,first+1)
	custom_minimum_size = Vector2(STEP.x*3-12,line*STEP.y)
	queue_redraw()

func branch(tech, projects: Dictionary, id: String, source: Button, column: int, line: int) -> int:
	var button: Button = projects[id]
	var project: Dictionary = tech.PROJECTS[id]
	var status := button.text.get_slice("
",2)
	place(button,column,line,"%s
Stufe %d · %s" % [project.title,project.tier,status])
	links.append([source,button,false])
	var next := line
	for child in projects:
		if tech.PROJECTS[child].get("parent","") == id:
			next = branch(tech,projects,child,button,column+1,next)
	return maxi(next,line+1)

func _draw():
	for edge in links:
		var a: Vector2 = edge[0].position + CARD/2
		var b: Vector2 = edge[1].position + CARD/2
		var tint := Color("#89cfb4")
		if edge[2]:
			draw_line(a,b,tint,3)
		else:
			var x := (a.x+b.x)/2
			draw_polyline(PackedVector2Array([a,Vector2(x,a.y),Vector2(x,b.y),b]),tint,2)
			draw_circle(Vector2(x,b.y),3,tint)

extends RefCounted

# Ortsfeste Einträge in lokalen Weltkoordinaten.
const SIZE := 128.0
var cells := {}

func cell(p: Vector2) -> Vector2i:
	return Vector2i((p / SIZE).floor())

func add(p: Vector2i):
	var key := cell(p)
	if not cells.has(key):
		cells[key] = {}
	cells[key][p] = true

func erase(p: Vector2i):
	var key := cell(p)
	if cells.has(key):
		cells[key].erase(p)
		if cells[key].is_empty():
			cells.erase(key)

func query(area: Rect2) -> Array:
	var result := []
	var a := cell(area.position)
	var b := cell(area.end)
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			var key := Vector2i(x,y)
			if cells.has(key):
				for p in cells[key]:
					if area.has_point(p):
						result.append(p)
	return result

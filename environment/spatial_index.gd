extends RefCounted

# Ortsfeste Einträge in lokalen Weltkoordinaten.
const SIZE := 128.0
var cells := {}

func cell(p: Vector2) -> Vector2i:
	return Vector2i((p / SIZE).floor())

func add(p: Vector2i):
	var key := cell(p)
	if not cells.has(key):
		cells[key] = PackedInt32Array()
	var offset := ((p.y&127)<<7)|(p.x&127)
	if not cells[key].has(offset):
		cells[key].append(offset)

func erase(p: Vector2i):
	var key := cell(p)
	if cells.has(key):
		var index: int = cells[key].find(((p.y&127)<<7)|(p.x&127))
		if index >= 0:
			cells[key].remove_at(index)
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
				for offset in cells[key]:
					var p := key*128+Vector2i(offset&127,offset>>7)
					if area.has_point(p):
						result.append(p)
	return result

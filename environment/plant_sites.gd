extends RefCounted

# Packed entries and a packed lookup index. Keep insertion order for seeded animal placement.
# Low 32 bits hold the position, high 32 bits the crop ID (0 for cave flora).
var entries := PackedInt64Array()
var rows := PackedInt64Array()

# Ordered position/row pairs permit binary lookup without a dictionary per plant.
func locate(p: Vector2i) -> int:
	var code := ((p.y<<16)|p.x)<<32
	var row := rows.bsearch(code)
	if row < rows.size() and rows[row]>>32 == code>>32:
		return row
	return -1

func add(p: Vector2i, kind := 0):
	var code := (p.y<<16)|p.x
	var row := rows.bsearch(code<<32)
	if row < rows.size() and rows[row]>>32 == code:
		return
	rows.insert(row,(code<<32)|entries.size())
	entries.append((kind<<32)|code)

func clear():
	entries.clear()
	rows.clear()

func has(p: Vector2i) -> bool:
	return locate(p) >= 0

func kind_at(p: Vector2i) -> int:
	var row := locate(p)
	return -1 if row < 0 else entries[rows[row]&0xffffffff]>>32

func erase(p: Vector2i) -> bool:
	var row := locate(p)
	if row < 0:
		return false
	entries[rows[row]&0xffffffff] = -1
	rows.remove_at(row)
	return true

func size() -> int:
	return rows.size()

func point(i: int) -> Vector2i:
	return Vector2i(entries[i]&65535,(entries[i]>>16)&65535)

func keys() -> Array:
	var result := []
	for p in self:
		result.append(p)
	return result

func values() -> Array:
	var result := []
	for p in self:
		result.append(kind_at(p))
	return result

func find_key(kind: int):
	for p in self:
		if kind_at(p) == kind:
			return p
	return null

func duplicate() -> Dictionary:
	var result := {}
	for p in self:
		result[p] = true
	return result

func _iter_init(state: Array) -> bool:
	state[0] = -1
	return _iter_next(state)

func _iter_next(state: Array) -> bool:
	state[0] += 1
	while state[0] < entries.size() and entries[state[0]] == -1:
		state[0] += 1
	return state[0] < entries.size()

func _iter_get(i):
	return point(i)

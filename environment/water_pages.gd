extends RefCounted

# A single nonzero byte per occupied RGBA texel, so a page can be blitted
# directly, including the shader's overlap with the page above.
const SIDE := 128
const BYTES := SIDE*SIDE*4
const CODEC := FileAccess.COMPRESSION_ZSTD
var pages := {}
var packed := {}
var counts := {}
var total := 0
var keep := Rect2i()
var remote := {}

func size() -> int:
	return total

func is_empty() -> bool:
	return total == 0

func page(key: Vector2i) -> PackedByteArray:
	if not pages.has(key):
		if packed.has(key):
			pages[key] = packed[key].decompress(BYTES,CODEC)
			packed.erase(key)
		else:
			var data := PackedByteArray()
			data.resize(BYTES)
			pages[key] = data
			counts[key] = 0
		if not keep.has_point(key):
			remote[key] = true
	return pages[key]

func has(p: Vector2i) -> bool:
	var key := Vector2i(p.x>>7,p.y>>7)
	if not counts.has(key):
		return false
	return page(key)[((p.y&127)*128+(p.x&127))*4+3] != 0

func add(p: Vector2i):
	var key := Vector2i(p.x>>7,p.y>>7)
	var data := page(key)
	var i := ((p.y&127)*128+(p.x&127))*4+3
	if data[i] == 0:
		data[i] = 255
		counts[key] += 1
		total += 1

func erase(p: Vector2i):
	var key := Vector2i(p.x>>7,p.y>>7)
	if not counts.has(key):
		return
	var data := page(key)
	var i := ((p.y&127)*128+(p.x&127))*4+3
	if data[i] == 0:
		return
	data[i] = 0
	total -= 1
	counts[key] -= 1
	if counts[key] == 0:
		counts.erase(key)
		pages.erase(key)
		remote.erase(key)

func stream(window: Rect2i):
	if keep != window:
		keep = window
		remote.clear()
		for key in pages:
			if not keep.has_point(key):
				remote[key] = true
	# Allow a few background consumers (e.g. pumps) to retain their pages.
	if remote.size() <= 8:
		return
	var budget := 4
	for key in remote.keys():
		packed[key] = pages[key].compress(CODEC)
		pages.erase(key)
		remote.erase(key)
		budget -= 1
		if budget == 0:
			break

func image(key: Vector2i) -> Image:
	return Image.create_from_data(SIDE,SIDE,false,Image.FORMAT_RGBA8,page(key))

func positions(key: Vector2i) -> Array:
	var result := []
	var data: PackedByteArray = pages[key] if pages.has(key) else packed[key].decompress(BYTES,CODEC)
	var i := data.find(255)
	while i >= 0:
		result.append(key*SIDE+Vector2i((i>>2)&127,i>>9))
		i = data.find(255,i+1)
	return result

func keys() -> Array:
	var result := []
	for key in counts:
		result.append_array(positions(key))
	return result

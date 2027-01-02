extends Node

const SAVE_VERSION: int = 1
const SAVE_DIRECTORY: String = "user://saves/"
const TERRAIN_TEST_PATH: String = SAVE_DIRECTORY + "terrain_test.save"
const TERRAIN_MAGIC: int = 0x43575452
const WATER_TEST_PATH: String = SAVE_DIRECTORY + "water_test.save"
const WATER_MAGIC: int = 0x43575754

const WORLD_TEST_PATH: String = SAVE_DIRECTORY + "world_test.save"
const WORLD_MAGIC: int = 0x43575744

var is_saving: bool = false
var is_loading: bool = false
var validated_terrain := PackedByteArray()
var validated_water: Array[Vector2i] = []


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if create_save_directory():
		names.load(slot_directory + "names.cfg")
		print("SaveManager bereit.")
		print("Speicherordner: ", ProjectSettings.globalize_path(SAVE_DIRECTORY))


func create_save_directory() -> bool:
	var error = DirAccess.make_dir_recursive_absolute(SAVE_DIRECTORY)
	if error != OK:
		push_error("Speicherordner konnte nicht erstellt werden.")
		return false
	return true


const Snapshot = preload("res://persistence/world_snapshot.gd")
const SLOT_COUNT = 5
const AUTO_SLOT = 0
const AUTO_INTERVAL = 300.0
const BACKUPS = 3
const SLOT_STRIDE = SLOT_COUNT + 1
const FORMAT_VERSION = 3
const SECTION_POINTS := 32768
const REGION_PAGES := 8
const MAX_BYTES = 134217728 # Aktive Welt samt komprimierten Reisezielen
var elapsed := 0.0
var slot_directory := SAVE_DIRECTORY:
	set(value):
		slot_directory = value
		names.clear()
		names.load(slot_directory + "names.cfg")
signal autosaved(success: bool)
signal save_finished(slot: int, success: bool)
var writer: Thread
var writing_slot := -1


func _process(delta: float) -> void:
	if writer != null and not writer.is_alive():
		finish_save()
	if get_tree().paused:
		return
	var world = get_tree().current_scene
	if world == null or not world.has_node("Terrain") or not world.has_node("Player"):
		return
	elapsed += delta
	if elapsed >= AUTO_INTERVAL and not is_saving and not is_loading:
		elapsed = 0.0
		if not start_save(world, AUTO_SLOT):
			autosaved.emit(false)


func _exit_tree() -> void:
	if writer != null:
		writer.wait_to_finish()
		writer = null


func start_save(world, slot: int) -> bool:
	if is_saving or is_loading or slot < 0 or slot > SLOT_COUNT:
		return false
	is_saving = true
	var state := Snapshot.capture(world)
	if not Snapshot.validate(world, state, true):
		is_saving = false
		return false
	# Der Thread erhält ausschließlich den abgetrennten Zustand und den Zielpfad.
	writer = Thread.new()
	if writer.start(write_slot.bind(slot_path(slot), state)) != OK:
		writer = null
		is_saving = false
		return false
	writing_slot = slot
	return true


func finish_save() -> void:
	var slot := writing_slot
	var ok: bool = writer.wait_to_finish() == true
	writer = null
	writing_slot = -1
	is_saving = false
	save_finished.emit(slot, ok)
	if slot == AUTO_SLOT:
		autosaved.emit(ok)


func slot_path(slot: int) -> String:
	var base := slot % SLOT_STRIDE
	var path := slot_directory + ("auto.save" if base == AUTO_SLOT else "slot_%d.save" % base)
	return path if slot == base else path + ".bak%d" % (slot / SLOT_STRIDE)


var names := ConfigFile.new()

func rename_dialog(parent: Node, slot: int, refresh: Callable):
	var base := slot % SLOT_STRIDE
	var dialog := ConfirmationDialog.new()
	dialog.process_mode = PROCESS_MODE_ALWAYS
	dialog.title = "Speicherplatz umbenennen"
	dialog.ok_button_text = "Übernehmen"
	dialog.cancel_button_text = "Abbrechen"
	dialog.dialog_hide_on_ok = false
	var field := LineEdit.new()
	field.max_length = 22
	field.placeholder_text = "Leer für Standardnamen"
	field.text = names.get_value("slots",str(base),"")
	field.custom_minimum_size.x = 320
	dialog.add_child(field)
	parent.add_child(dialog)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free()
	)
	dialog.confirmed.connect(func():
		var old := str(names.get_value("slots",str(base),""))
		names.set_value("slots",str(base),field.text.strip_edges())
		if names.save(slot_directory + "names.cfg") != OK:
			names.set_value("slots",str(base),old)
			dialog.title = "Fehler beim Speichern"
			return
		refresh.call()
		dialog.hide()
	)
	field.text_submitted.connect(func(_value): dialog.confirmed.emit())
	dialog.popup_centered()
	field.grab_focus()
	field.select_all()

func slot_title(slot: int) -> String:
	var base := slot % SLOT_STRIDE
	var title := "Automatisch" if base == AUTO_SLOT else "Spielstand %d" % base
	var custom := str(names.get_value("slots",str(base),""))
	if not custom.is_empty():
		title = ("Auto · " if base == AUTO_SLOT else "%d · " % base) + custom
	return title if slot == base else title + " · Backup %d" % (slot / SLOT_STRIDE)


static func digest(data: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data)
	return context.finish()


func save_game(world, slot: int) -> bool:
	if is_saving or is_loading or slot < 0 or slot > SLOT_COUNT or not create_save_directory():
		return false
	is_saving = true
	var state := Snapshot.capture(world)
	var success := Snapshot.validate(world, state, true) and write_slot(slot_path(slot), state)
	is_saving = false
	return success


static func write_slot(path: String, state: Dictionary) -> bool:
	const Ground = preload("res://environment/terrain.gd")
	if not Ground.Pages.valid(state.get("terrain"),Ground.MaterialType.size()) or not Snapshot.water_index(state, preload("res://environment/water_pages.gd").new()):
		return false
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		return false
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_32(WORLD_MAGIC)
	file.store_32(FORMAT_VERSION)
	var ok := write_sections(file,state)
	file.flush()
	ok = ok and file.get_error() == OK and file.get_position() == file.get_length() and file.get_length() <= MAX_BYTES
	file.close()
	var dir := DirAccess.open(path.get_base_dir())
	if ok and dir != null and backup_previous(dir, path):
		if dir.rename(temp.get_file(), path.get_file()) == OK:
			return true
	DirAccess.remove_absolute(temp)
	return false


static func backup_previous(dir: DirAccess, path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var base := path.get_file()
	var staged := base + ".bak.tmp"
	var staged_path := path + ".bak.tmp"
	if DirAccess.copy_absolute(path, staged_path) != OK:
		dir.remove(staged)
		return false
	# Beschädigte Hauptdateien separat erhalten, ohne gute Backups zu verdrängen.
	if read_slot(staged_path).is_empty():
		if not read_slot(path).is_empty():
			dir.remove(staged)
			return false
		return dir.rename(staged, base + ".damaged") == OK
	for generation in range(BACKUPS, 0, -1):
		var src := staged if generation == 1 else base + ".bak%d" % (generation-1)
		if dir.file_exists(src) and dir.rename(src, base + ".bak%d" % generation) != OK:
			dir.remove(staged)
			return false
	return true


# Jede Region enthält höchstens 8x8 Terrainseiten. Die Wasserreihenfolge
# bleibt erhalten, damit nach dem Laden dieselben Pixel zuerst fließen.
static func write_sections(file: FileAccess,state: Dictionary) -> bool:
	var header := state.duplicate()
	header.terrain = state.terrain.duplicate()
	header.terrain.blocks = {}
	header.water = []
	header.active = []
	var regions := {}
	for key: Vector2i in state.terrain.blocks:
		var region := key / REGION_PAGES
		if not regions.has(region):
			regions[region] = {}
		regions[region][key] = state.terrain.blocks[key]
	var count := 1 + regions.size()
	for field in ["water","active"]:
		count += ceili(state[field].size()/float(SECTION_POINTS))
	file.store_32(count)
	var remaining := MAX_BYTES
	var index := 0
	for field in ["header","blocks","water","active"]:
		var size: int = 1 if field == "header" else (regions.size() if field == "blocks" else ceili(state[field].size()/float(SECTION_POINTS)))
		var keys := regions.keys() if field == "blocks" else []
		for i in size:
			var part
			if field == "header":
				part = header
			elif field == "blocks":
				part = regions[keys[i]]
			else:
				part = state[field].slice(i*SECTION_POINTS,(i+1)*SECTION_POINTS)
			var raw := var_to_bytes([index,count,field,part])
			remaining -= raw.size()
			if remaining < 0:
				return false
			var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
			if packed.is_empty():
				return false
			file.store_32(raw.size())
			file.store_32(packed.size())
			file.store_buffer(digest(packed))
			file.store_buffer(packed)
			if file.get_error() != OK:
				return false
			index += 1
	return index == count

static func read_sections(file: FileAccess) -> Dictionary:
	var count := file.get_32()
	if count < 1 or count > 4096:
		return {}
	var state := {}
	var remaining := MAX_BYTES
	for index in count:
		if file.get_length()-file.get_position() < 40:
			return {}
		var size := file.get_32()
		var length := file.get_32()
		var checksum := file.get_buffer(32)
		if size < 1 or size > remaining or length < 1 or length > file.get_length()-file.get_position():
			return {}
		remaining -= size
		var packed := file.get_buffer(length)
		if checksum != digest(packed):
			return {}
		var raw := packed.decompress(size,FileAccess.COMPRESSION_ZSTD)
		if raw.size() != size:
			return {}
		var part = bytes_to_var(raw)
		if not part is Array or part.size() != 4 or part[0] != index or part[1] != count:
			return {}
		var data = part[3]
		if index == 0:
			if part[2] != "header" or not data is Dictionary or not data.get("terrain") is Dictionary or not data.terrain.get("blocks") is Dictionary or not data.get("water") is Array or not data.get("active") is Array:
				return {}
			state = data
		elif part[2] == "blocks" and data is Dictionary:
			var before: int = state.terrain.blocks.size()
			state.terrain.blocks.merge(data)
			if state.terrain.blocks.size() != before+data.size():
				return {}
		elif part[2] in ["water","active"] and data is Array and data.size() <= SECTION_POINTS:
			state[part[2]].append_array(data)
		else:
			return {}
	return state if file.get_position() == file.get_length() else {}

static func read_slot(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() <= 44 or file.get_length() > MAX_BYTES + 44:
		return {}
	if file.get_32() != WORLD_MAGIC:
		return {}
	var version := file.get_32()
	if version == FORMAT_VERSION:
		return read_sections(file)
	if version != 2:
		return {}
	var size := file.get_32()
	if size <= 0 or size > MAX_BYTES:
		return {}
	var checksum := file.get_buffer(32)
	var packed := file.get_buffer(file.get_length() - 44)
	if packed.is_empty() or checksum != digest(packed):
		return {}
	var raw := packed.decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size:
		return {}
	var state = bytes_to_var(raw)
	return state if state is Dictionary else {}


func load_game(world, slot: int) -> bool:
	if is_loading or is_saving or slot < 0 or slot >= SLOT_STRIDE * (BACKUPS+1):
		return false
	is_loading = true
	var state := read_slot(slot_path(slot))
	var success := not state.is_empty() and Snapshot.restore(world, state)
	is_loading = false
	if success:
		elapsed = 0.0
	return success


func save_terrain(terrain) -> bool:
	if is_saving or is_loading:
		return false
	if not is_instance_valid(terrain):
		return false
	var width: int = terrain.WIDTH
	var height: int = terrain.HEIGHT
	var data: PackedByteArray = terrain.materials.flatten()
	if width <= 0 or height <= 0 or data.size() != width * height:
		push_error("Ungueltige Terrain-Daten.")
		return false
	if not create_save_directory():
		return false

	is_saving = true
	var file = FileAccess.open_compressed(TERRAIN_TEST_PATH, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		is_saving = false
		push_error("Terrain-Datei konnte nicht geoeffnet werden: " + str(FileAccess.get_open_error()))
		return false

	file.store_32(TERRAIN_MAGIC)
	file.store_32(SAVE_VERSION)
	file.store_32(width)
	file.store_32(height)
	file.store_32(data.size())
	file.store_buffer(data)
	var error = file.get_error()
	file.close()
	is_saving = false
	if error != OK or not FileAccess.file_exists(TERRAIN_TEST_PATH):
		push_error("Terrain konnte nicht gespeichert werden.")
		return false

	print("Terrain-Testdatei geschrieben: ", data.size(), " Materialpixel.")
	print("Datei: ", ProjectSettings.globalize_path(TERRAIN_TEST_PATH))
	return true


# Liest und prueft die Datei, ohne die laufende Welt zu veraendern.
func read_terrain(terrain) -> bool:
	if is_saving or is_loading:
		return false
	validated_terrain.clear()
	if not is_instance_valid(terrain):
		return false
	is_loading = true
	var file = FileAccess.open_compressed(TERRAIN_TEST_PATH, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return terrain_read_failed("Datei fehlt oder ist nicht lesbar.")
	var expected_size: int = terrain.WIDTH * terrain.HEIGHT
	if file.get_length() != 20 + expected_size:
		file.close()
		return terrain_read_failed("Ungueltige Dateigroesse.")
	var magic = file.get_32()
	var version = file.get_32()
	var width = file.get_32()
	var height = file.get_32()
	var count = file.get_32()
	if magic != TERRAIN_MAGIC or version != SAVE_VERSION:
		file.close()
		return terrain_read_failed("Dateikennung oder Version ungueltig.")
	if width != terrain.WIDTH or height != terrain.HEIGHT or count != expected_size:
		file.close()
		return terrain_read_failed("Weltabmessungen oder Pixelanzahl ungueltig.")
	var data = file.get_buffer(count)
	file.close()
	if data.size() != expected_size:
		return terrain_read_failed("Materialdaten unvollstaendig.")
	for material in data:
		if material >= terrain.MaterialType.size():
			return terrain_read_failed("Unbekannte Material-ID.")
	validated_terrain = data
	is_loading = false
	print("Terrain-Testdatei erfolgreich geprueft: ", data.size(), " Materialpixel.")
	print("Version: ", version, " | Welt: ", width, " x ", height)
	print("Laufende Spielwelt unveraendert.")
	return true


func terrain_read_failed(message: String) -> bool:
	is_loading = false
	validated_terrain.clear()
	push_warning("Terrain laden: " + message)
	return false


# Testweise nur Terrain wiederherstellen; andere Weltobjekte bleiben bestehen.
func load_terrain(terrain) -> bool:
	if not read_terrain(terrain):
		return false
	is_loading = true
	var changed: int = terrain.restore_materials(validated_terrain)
	validated_terrain.clear()
	is_loading = false
	if changed < 0:
		push_warning("Terrain konnte nicht wiederhergestellt werden.")
		return false
	print("Terrain wiederhergestellt: ", changed, " Materialpixel geaendert.")
	return true


# Speichert nur die Wasserbelegung, nicht die abgeleiteten Grafikdaten.
func save_water(water, terrain) -> bool:
	if is_saving or is_loading:
		return false
	if not is_instance_valid(water) or not is_instance_valid(terrain):
		return false
	var width: int = terrain.WIDTH
	var height: int = terrain.HEIGHT
	var count: int = water.water_pixels.size()
	if width <= 0 or height <= 0 or count > water.MAX_WATER_PIXELS:
		push_warning("Ungueltige Wasserdaten.")
		return false
	var data := PackedByteArray()
	data.resize(count * 4)
	var offset: int = 0
	for pos in water.water_pixels.keys():
		if not pos is Vector2i:
			push_warning("Ungueltige Wasserposition.")
			return false
		if not terrain.is_water_passable(pos.x, pos.y):
			push_warning("Wasserposition ausserhalb des freien Terrains.")
			return false
		data.encode_u32(offset, pos.y * width + pos.x)
		offset += 4
	if not create_save_directory():
		return false
	is_saving = true
	var file = FileAccess.open_compressed(WATER_TEST_PATH, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		is_saving = false
		push_warning("Wasser-Datei konnte nicht geoeffnet werden.")
		return false
	file.store_32(WATER_MAGIC)
	file.store_32(SAVE_VERSION)
	file.store_32(width)
	file.store_32(height)
	file.store_32(count)
	file.store_buffer(data)
	var error = file.get_error()
	file.close()
	is_saving = false
	if error != OK or not FileAccess.file_exists(WATER_TEST_PATH):
		push_warning("Wasser konnte nicht gespeichert werden.")
		return false
	print("Wasser-Testdatei geschrieben: ", count, " Wasserpixel.")
	print("Datei: ", ProjectSettings.globalize_path(WATER_TEST_PATH))
	return true


# Prueft Wasserpositionen ohne die laufende Welt zu veraendern.
func read_water(water, terrain) -> bool:
	if is_saving or is_loading:
		return false
	validated_water.clear()
	if not is_instance_valid(water) or not is_instance_valid(terrain):
		return false
	is_loading = true
	var file = FileAccess.open_compressed(WATER_TEST_PATH, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return water_read_failed("Datei fehlt oder ist nicht lesbar.")
	var length: int = file.get_length()
	if length < 20 or length > 20 + water.MAX_WATER_PIXELS * 4:
		file.close()
		return water_read_failed("Ungueltige Dateigroesse.")
	var magic: int = file.get_32()
	var version: int = file.get_32()
	var width: int = file.get_32()
	var height: int = file.get_32()
	var count: int = file.get_32()
	if magic != WATER_MAGIC or version != SAVE_VERSION:
		file.close()
		return water_read_failed("Dateikennung oder Version ungueltig.")
	if width != terrain.WIDTH or height != terrain.HEIGHT or width <= 0 or height <= 0:
		file.close()
		return water_read_failed("Weltabmessungen ungueltig.")
	if count > water.MAX_WATER_PIXELS or length != 20 + count * 4:
		file.close()
		return water_read_failed("Wasseranzahl oder Dateigroesse ungueltig.")
	var data: PackedByteArray = file.get_buffer(count * 4) if count > 0 else PackedByteArray()
	file.close()
	if data.size() != count * 4:
		return water_read_failed("Positionsdaten unvollstaendig.")
	var seen: Dictionary = {}
	var positions: Array[Vector2i] = []
	for i in range(count):
		var index: int = data.decode_u32(i * 4)
		if index >= width * height:
			return water_read_failed("Wasserposition ausserhalb der Welt.")
		if seen.has(index):
			return water_read_failed("Doppelte Wasserposition.")
		seen[index] = true
		@warning_ignore("integer_division")
		var y: int = index / width
		positions.append(Vector2i(index % width, y))
	validated_water = positions
	is_loading = false
	print("Wasser-Testdatei erfolgreich geprueft: ", count, " Wasserpixel.")
	print("Version: ", version, " | Welt: ", width, " x ", height)
	print("Laufende Spielwelt unveraendert.")
	return true


func water_read_failed(message: String) -> bool:
	is_loading = false
	validated_water.clear()
	push_warning("Wasser laden: " + message)
	return false


func load_water(water, terrain) -> bool:
	if not read_water(water, terrain):
		return false
	is_loading = true
	var restored: bool = water.restore_water_positions(validated_water)
	var count: int = validated_water.size()
	validated_water.clear()
	is_loading = false
	if not restored:
		push_warning("Wasser laden: Positionen passen nicht zum aktuellen Terrain. Wasser unveraendert.")
		return false
	print("Wasser wiederhergestellt: ", count, " Wasserpixel.")
	return true


# Gemeinsamer Snapshot ohne Unterbrechung durch Physik-Ticks.
func save_world_layers(terrain, water) -> bool:
	if is_saving or is_loading:
		return false
	var width: int = terrain.WIDTH
	var height: int = terrain.HEIGHT
	var data: PackedByteArray = terrain.materials.flatten()
	var count: int = water.water_pixels.size()
	if data.size() != width * height or count > water.MAX_WATER_PIXELS:
		return false
	var positions := PackedByteArray()
	positions.resize(count * 4)
	var offset: int = 0
	for pos in water.water_pixels.keys():
		if not terrain.is_water_passable(pos.x, pos.y):
			push_warning("Welt speichern: ungueltige Wasserposition.")
			return false
		positions.encode_u32(offset, pos.y * width + pos.x)
		offset += 4
	if not create_save_directory():
		return false
	is_saving = true
	var file = FileAccess.open_compressed(WORLD_TEST_PATH, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		is_saving = false
		push_warning("Weltdatei konnte nicht geoeffnet werden.")
		return false
	file.store_32(WORLD_MAGIC)
	file.store_32(SAVE_VERSION)
	file.store_32(width)
	file.store_32(height)
	file.store_32(data.size())
	file.store_32(count)
	file.store_buffer(data)
	file.store_buffer(positions)
	var error = file.get_error()
	file.close()
	is_saving = false
	if error != OK:
		push_warning("Weltdatei konnte nicht gespeichert werden.")
		return false
	print("Welt-Testdatei geschrieben: ", data.size(), " Materialpixel, ", count, " Wasserpixel.")
	return true


func world_read_failed(message: String) -> bool:
	is_loading = false
	push_warning("Welt laden: " + message)
	return false


func load_world_layers(terrain, water) -> bool:
	if is_saving or is_loading:
		return false
	is_loading = true
	var file = FileAccess.open_compressed(WORLD_TEST_PATH, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return world_read_failed("Datei fehlt oder ist nicht lesbar.")
	var expected: int = terrain.WIDTH * terrain.HEIGHT
	var length: int = file.get_length()
	if length < 24 + expected or length > 24 + expected + water.MAX_WATER_PIXELS * 4:
		file.close()
		return world_read_failed("Dateigroesse ungueltig.")
	var magic: int = file.get_32()
	var version: int = file.get_32()
	var width: int = file.get_32()
	var height: int = file.get_32()
	var size: int = file.get_32()
	var count: int = file.get_32()
	if magic != WORLD_MAGIC or version != SAVE_VERSION or width != terrain.WIDTH or height != terrain.HEIGHT or size != expected or count > water.MAX_WATER_PIXELS or length != 24 + expected + count * 4:
		file.close()
		return world_read_failed("Dateikopf ungueltig.")
	var data: PackedByteArray = file.get_buffer(size)
	var raw: PackedByteArray = file.get_buffer(count * 4) if count > 0 else PackedByteArray()
	file.close()
	if data.size() != expected or raw.size() != count * 4:
		return world_read_failed("Material- oder Positionsdaten unvollstaendig.")
	for material in data:
		if material >= terrain.MaterialType.size():
			return world_read_failed("Unbekannte Material-ID.")
	var seen: Dictionary = {}
	var positions: Array[Vector2i] = []
	for i in range(count):
		var index: int = raw.decode_u32(i * 4)
		if index >= expected or seen.has(index):
			return world_read_failed("Wasserposition ungueltig oder doppelt.")
		if data[index] != terrain.MaterialType.LUFT:
			return world_read_failed("Wasser im gespeicherten festen Terrain.")
		seen[index] = true
		@warning_ignore("integer_division")
		var y: int = index / width
		positions.append(Vector2i(index % width, y))
	# Erst nach vollstaendiger Pruefung beide Layer synchron anwenden.
	var changed: int = terrain.restore_materials(data)
	if changed < 0:
		return world_read_failed("Terrain konnte nicht wiederhergestellt werden.")
	if not water.restore_water_positions(positions):
		return world_read_failed("Wasser-Wiederherstellung fehlgeschlagen; Terrain bereits geladen.")
	is_loading = false
	print("Welt wiederhergestellt: ", changed, " Materialpixel geaendert, ", count, " Wasserpixel.")
	return true

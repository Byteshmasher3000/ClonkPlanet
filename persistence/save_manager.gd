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
	if create_save_directory():
		print("SaveManager bereit.")
		print("Speicherordner: ", ProjectSettings.globalize_path(SAVE_DIRECTORY))


func create_save_directory() -> bool:
	var error = DirAccess.make_dir_recursive_absolute(SAVE_DIRECTORY)
	if error != OK:
		push_error("Speicherordner konnte nicht erstellt werden.")
		return false
	return true


# Vorlaeufige Testtaste, bis das Speichermenue existiert.
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.ctrl_pressed and event.keycode in [KEY_F11, KEY_F12]:
			var world = get_tree().current_scene
			if is_instance_valid(world):
				var terrain = world.get_node_or_null("Terrain")
				var water = world.get_node_or_null("Water")
				if is_instance_valid(terrain) and is_instance_valid(water):
					if event.keycode == KEY_F11:
						save_world_layers(terrain, water)
					else:
						load_world_layers(terrain, water)
					get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_F4, KEY_F11, KEY_F12] and event.shift_pressed:
			var world = get_tree().current_scene
			if is_instance_valid(world):
				var water = world.get_node_or_null("Water")
				var terrain = world.get_node_or_null("Terrain")
				if is_instance_valid(water) and is_instance_valid(terrain):
					if event.keycode == KEY_F4:
						save_water(water, terrain)
					elif event.keycode == KEY_F11:
						read_water(water, terrain)
					else:
						load_water(water, terrain)
					get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_F4, KEY_F11, KEY_F12]:
			var world = get_tree().current_scene
			if is_instance_valid(world):
				var terrain = world.get_node_or_null("Terrain")
				if is_instance_valid(terrain):
					if event.keycode == KEY_F4:
						save_terrain(terrain)
					elif event.keycode == KEY_F11:
						read_terrain(terrain)
					else:
						load_terrain(terrain)
					get_viewport().set_input_as_handled()


func save_terrain(terrain) -> bool:
	if is_saving or is_loading:
		return false
	if not is_instance_valid(terrain):
		return false
	var width: int = terrain.WIDTH
	var height: int = terrain.HEIGHT
	var data: PackedByteArray = terrain.materials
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
		if material > terrain.MaterialType.KOHLE:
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
	for pos in water.water_pixels:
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
	var data: PackedByteArray = terrain.materials
	var count: int = water.water_pixels.size()
	if data.size() != width * height or count > water.MAX_WATER_PIXELS:
		return false
	var positions := PackedByteArray()
	positions.resize(count * 4)
	var offset: int = 0
	for pos in water.water_pixels:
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
	if data.size() != expected or raw.size() != count * 4 or terrain.materials.size() != expected:
		return world_read_failed("Material- oder Positionsdaten unvollstaendig.")
	for material in data:
		if material > terrain.MaterialType.KOHLE:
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

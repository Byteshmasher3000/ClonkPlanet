extends Node

const MUSIC := "Music"
const EFFECTS := "Effects"
const SETTINGS := "user://audio.cfg"
var settings := ConfigFile.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings.load(SETTINGS)
	for channel in [MUSIC, EFFECTS]:
		if AudioServer.get_bus_index(channel) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, channel)
		apply_settings(channel)

	# The dummy driver never mixes or releases looping playback.
	if AudioServer.get_driver_name() == "Dummy":
		return
	var music := AudioStreamPlayer.new()
	music.bus = MUSIC
	music.stream = load("res://audio/abendwiese.wav")
	add_child(music)
	music.play()

func volume(channel: String) -> float:
	return clampf(settings.get_value(channel, "volume", 35 if channel == MUSIC else 80), 0, 100)

func muted(channel: String) -> bool:
	return settings.get_value(channel, "muted", false)

func apply_settings(channel: String) -> void:
	var index := AudioServer.get_bus_index(channel)
	var level := volume(channel) / 100.0
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(level, 0.0001)))
	AudioServer.set_bus_mute(index, muted(channel) or level == 0)

func change(channel: String, key: String, value: Variant) -> void:
	settings.set_value(channel, key, value)
	apply_settings(channel)
	if settings.save(SETTINGS) != OK:
		push_warning("Audioeinstellungen konnten nicht gespeichert werden.")

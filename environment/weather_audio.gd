extends Node

# Unpitched filtered noise. Separate loops drift apart to avoid a shared pulse.
const RATE := 22050
enum { WIND, RAIN, SNOW, THUNDER }
var channels: Array[AudioStreamPlayer] = []
var last_flash := 0.0
var thunder_in := -1.0

func make_sound(kind: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 72654 + kind
	var samples := PackedByteArray()
	var count := RATE * (4 + kind)
	samples.resize(count*2)
	var low := 0.0
	var mid := 0.0
	var deep := 0.0
	var drop := 0.0
	var patter := 0.0
	var soft := 0.0
	for i in count:
		var noise := rng.randf_range(-1,1)
		low += (noise-low)*0.065
		mid += (noise-mid)*0.44
		deep += (low-deep)*0.026
		var t := float(i)/count
		var sample := 0.0
		match kind:
			WIND:
				sample = (low-deep)*1.9*(0.66+0.24*sin(TAU*t)+0.1*sin(TAU*3*t))
			RAIN:
				# Sanftes Blätterrauschen und gedämpfte Tropfen statt scharfer Spitzen.
				if rng.randf() < 0.0016:
					drop = rng.randf_range(0.12,0.5)
				drop *= 0.995
				patter += (drop-patter)*0.025
				soft += (mid-soft)*0.31
				var swell := 0.92+0.055*sin(TAU*t)+0.025*sin(3*TAU*t)
				sample = ((soft-deep)*0.82+(mid-soft)*(0.16+patter))*swell
			SNOW:
				sample = (mid-low)*0.56 + low*0.52
			THUNDER:
				var attack := exp(-t*32)
				var rumble := exp(-t*4)*(0.7+0.22*sin(42*t)+0.08*sin(92*t))
				sample = tanh(deep*13*rumble + low*1.6*attack + noise*0.16*attack)
		sample *= minf(1.0,minf(i,count-i-1)/220.0)
		samples.encode_s16(i*2,clampi(roundi(sample*32767),-32767,32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = samples
	if kind != THUNDER:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream

func _ready():
	if AudioServer.get_driver_name() == "Dummy":
		return
	setup_channels(true)

func setup_channels(play: bool):
	for kind in 4:
		var channel := AudioStreamPlayer.new()
		channel.bus = GameAudio.EFFECTS
		channel.stream = make_sound(kind)
		channel.volume_db = -80
		add_child(channel)
		channels.append(channel)
		if play and kind != THUNDER:
			channel.play()

func mix_weather(nature, delta: float):
	if channels.is_empty() or nature.surface.is_empty():
		return
	var camera := get_viewport().get_camera_2d()
	var pos: Vector2 = camera.global_position if camera else nature.player.position
	var x := clampi(roundi(pos.x),0,nature.terrain.WIDTH-1)
	var outside := 1.0 - smoothstep(5,135,pos.y-nature.terrain.surface_height(x))
	if is_instance_valid(nature.player.inside):
		outside *= 0.35
	var snow: bool = nature.snowing(x)
	var precipitation := 0.0 if not nature.weather else (0.26 if nature.weather == 2 else 0.17)
	var levels := [0.035 + nature.wind*0.09, 0.0 if snow else precipitation, precipitation if snow else 0.0]
	for i in 3:
		var level := lerpf(channels[i].volume_linear, levels[i]*outside, 1-exp(-1.6*delta))
		channels[i].volume_linear = maxf(0.00001,level)
	if nature.flash > last_flash and nature.weather == 2:
		thunder_in = 0.35 + fposmod(nature.clock,1.2)
	last_flash = nature.flash
	channels[THUNDER].volume_linear = 0.65*outside
	if thunder_in > 0:
		thunder_in -= delta
		if thunder_in <= 0:
			channels[THUNDER].play()

extends Node
## First rain. The indoor and outdoor beds keep running across the door cut.
## The thunder and the stream can outlive a close hand movement.
const CampAudio := preload("res://src/rendering/camp_audio.gd")
const Seeds := preload("res://src/rendering/seed_audio.gd")
const PCM := preload("res://src/rendering/mess_sounds.gd")
# Per-cue linear levels before the scene fade. Source peaks differ across the bank.
const LEVEL := {"thunder":.44, "latch":.42, "lamp":.47, "drain":.32,
	"soil":.28, "mud":.27, "ribbon":.31, "drop":.19}
static var _synth: Dictionary[String, AudioStreamWAV] = {}
var _camp: CampAudio
var _tracks: Dictionary[String, AudioStreamPlayer] = {}
var _clock := 0.
var stopped := false


func _ready() -> void:
	_camp = get_parent() as CampAudio
	_camp.wind.stop()
	_camp.fire.stop()
	if _synth.is_empty():
		_synth["thunder"] = _rumble()
		_synth["spray"] = _drips(true)
		_synth["drop"] = _drips(false)
		_synth["drain"] = Seeds._earth("water")
		_synth["soil"] = Seeds._earth("cover")
	for key in ["rain_roof","rain_yard","roof_trickle","wind"]:
		_track(key,Sfx.stream_for(key))
	for key in _synth:
		_track(key,_synth[key])
	_track("latch",Sfx.stream_for("quarters_latch"))
	_track("lamp",Sfx.stream_for("lantern_bail"))
	_track("mud",Sfx.stream_for("step_mud"))
	_track("ribbon",Sfx.stream_for("curtain_soft"))
	_tracks["drain"].pitch_scale = .81
	_tracks["soil"].pitch_scale = .91
	_tracks["ribbon"].pitch_scale = 1.27
	_tracks["roof_trickle"].pitch_scale = .89
	for key in ["rain_roof","rain_yard","roof_trickle","wind","spray"]:
		_tracks[key].play()


func _track(key: String, clip: AudioStream) -> void:
	var p := AudioStreamPlayer.new()
	p.bus = Sfx.WORLD_BUS
	p.volume_linear = 0.
	p.stream = clip
	add_child(p)
	_tracks[key] = p


func sample(dt: float, outdoors: float, intensity: float, gain: float) -> void:
	if stopped:
		return
	_clock += dt
	var gust := .77+.12*sin(.91*_clock)+.11*sin(1.63*_clock)
	var rain := gain*intensity
	# Near the sill individual roof drips rise above the diffuse rain.
	var sill := 4.*outdoors*(1.-outdoors)
	_tracks["rain_roof"].volume_linear = rain*(1.-outdoors)*.66
	_tracks["rain_yard"].volume_linear = rain*(.15+.48*outdoors)*(.73+.27*gust)
	_tracks["roof_trickle"].volume_linear = rain*(.018+.12*sill+.007*outdoors)
	_tracks["spray"].volume_linear = rain*(.025+.12*outdoors)
	_tracks["wind"].volume_linear = gain*(.14+.68*outdoors)*gust*(.39+.61*intensity)
	for key: String in LEVEL:
		_tracks[key].volume_linear = gain*float(LEVEL[key])


func cue(key: String) -> void:
	if stopped or _camp.stopped or not LEVEL.has(key):
		return
	var p := _tracks[key]
	if key=="soil":
		_tracks["mud"].play()
	p.play()
	_camp.caption = key
	_camp.left = clampf(p.stream.get_length()/p.pitch_scale,.81,3.8)


func stop() -> void:
	stopped = true
	for p: AudioStreamPlayer in _tracks.values():
		p.stop()


# Low, shared body below a wider, broken roll. The two sides receive
# different returns from the forest, with a much softer high end in the tail.
static func _rumble() -> AudioStreamWAV:
	const RATE := 8000
	var rng := RandomNumberGenerator.new()
	rng.seed = 5729
	var wave := PackedFloat32Array()
	wave.resize(RATE*12)
	var high := 0.
	var mid := 0.
	var low := 0.
	var dc := 0.
	var echo := PackedFloat32Array()
	echo.resize(RATE*6)
	for i in echo.size():
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.,1.)
		high += .33*(noise-high)
		mid += .105*(high-mid)
		low += .062*(mid-low)
		dc += .031*(low-dc)
		var onset := smoothstep(.02,.34,t)
		var tail := 1.-smoothstep(3.21,5.97,t)
		var swell := exp(-.59*t)+.64*exp(-absf(t-1.6)*2.68)+.33*exp(-absf(t-3.1)*2.42)
		var snap := exp(-13.*absf(t-.35))+.44*exp(-17.*absf(t-.78))
		var pressure := 2.45*(low-dc)+.71*(mid-low)
		echo[i] = onset*(pressure*swell+.29*(high-low)*snap)
		var near := echo[i]
		var left := echo[i-1099] if i>=1099 else 0.
		var right := echo[i-1756] if i>=1756 else 0.
		wave[i*2] = tail*(near+.42*left+.08*right)
		wave[i*2+1] = tail*(near+.12*left+.52*right)
	var clip := PCM._wav(wave)
	clip.mix_rate = RATE
	clip.stereo = true
	return clip


# Scattered hits on leaves and puddles around the listener. Only the
# close drop has a long rising resonance followed by a smaller rebound.
static func _drips(looped: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5743
	var wave := PackedFloat32Array()
	var frames := roundi(PCM.RATE*(8.73 if looped else .33))
	wave.resize(2*frames)
	for j in (246 if looped else 2):
		var pan := rng.randf_range(.04,.96) if looped else .57
		var hz := rng.randf_range(590.,2820.) if looped else 540.+j*425.
		var level := rng.randf_range(.09,.87) if looped else (1. if j==0 else .29)
		var decay := rng.randf_range(194.,329.) if looped else 67.
		var start := rng.randi_range(0,frames-1) if looped else j*1980
		var length := roundi(PCM.RATE*7.5/decay)
		var l := sqrt(1.-pan)*level
		var r := sqrt(pan)*level
		for i in length:
			var t := float(i)/PCM.RATE
			var idx := ((start+i)%frames)*2
			var splash := rng.randf_range(-.8,.8)*exp(-t*470.)
			var ring := sin(TAU*hz*t*(1.+3.*t))*exp(-t*decay)
			var value := (splash+ring*(.53 if looped else .89))*smoothstep(0.,.0009,t)
			wave[idx] += l*value
			wave[idx+1] += r*value
	var clip := PCM._wav(wave)
	clip.stereo = true
	if looped:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = frames
	return clip

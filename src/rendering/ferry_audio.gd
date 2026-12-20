extends Node
## A shallow stream and wind in the willow. The listener is at the oars.
## The two beds have different periods. Stroke events use the blade phase,
## so easing off the oars leaves the sound of running water intact.
const PCM := preload("res://src/rendering/mess_sounds.gd")
const RATE := PCM.RATE
const LENGTHS := {&"river":6.37, &"wind":5.11, &"dip":0.68, &"lift":0.75, &"creak":0.48}
static var _cache: Dictionary[StringName,AudioStreamWAV] = {}
var _river := AudioStreamPlayer.new()
var _wind := AudioStreamPlayer.new()
var _voices: Array[AudioStreamPlayer] = []
var _levels := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var _slot := 0
var _phase := 0.0
var _gain := 0.0
var _stopped := false


func _ready() -> void:
	_rng.seed = 4197
	for key: StringName in LENGTHS:
		if not _cache.has(key):
			_cache[key] = _make(key)
	_bed(_river,&"river")
	_bed(_wind,&"wind")
	for i in 8:
		var player := AudioStreamPlayer.new()
		add_child(player)
		player.bus = Sfx.WORLD_BUS
		_voices.append(player)
		_levels.append(0.0)


func _bed(player: AudioStreamPlayer, key: StringName) -> void:
	add_child(player)
	player.bus = Sfx.WORLD_BUS
	player.volume_linear = 0.0
	player.stream = _cache[key]
	player.play()


func _play(key: StringName, db: float, pitch: float) -> void:
	if _stopped:
		return
	var clip: AudioStream = _cache[key] if _cache.has(key) else Sfx.stream_for(String(key))
	if not clip:
		return
	var player := _voices[_slot]
	_levels[_slot] = db_to_linear(db)
	player.stream = clip
	player.volume_linear = _gain*_levels[_slot]
	player.pitch_scale = pitch*_rng.randf_range(0.925,1.083)
	player.play()
	_slot = (_slot+1)%_voices.size()


func cue(id: StringName) -> void:
	match id:
		&"step":
			_play(&"step_mud" if _rng.randf()<0.27 else &"step_gravel",-9.5,0.93)
		&"plank":
			_play(&"step_player_board",1.0,1.02)
		&"board":
			_play(&"step_player_board",0.0,0.85)
			_play(&"creak",-16.0,0.72)
			_play(&"dip",-16.0,0.78)
		&"land":
			_play(&"step_player_board",1.0,0.78)
			_play(&"lift",-14.0,0.84)
			_play(&"creak",-15.0,0.86)
		&"box":
			_play(&"kit_clasp",1.5,0.89)
			_play(&"creak",-21.0,1.14)


func sample(t: float, phase: float, effort: float, speed: float, fade: float) -> void:
	if _stopped:
		return
	_gain = clampf(1.0-fade,0.0,1.0)
	var wake := smoothstep(0.03,1.55,absf(speed))
	_river.volume_linear = _gain*db_to_linear(-18.0+4.0*wake+sin(t*0.71))
	_river.pitch_scale = 0.95+0.12*wake
	_wind.volume_linear = _gain*db_to_linear(-22.0+1.6*sin(t*0.75)+1.2*sin(t*1.72))
	for i in _voices.size():
		if _voices[i].playing:
			_voices[i].volume_linear = _levels[i]*_gain
	if effort>0.02 and _phase!=phase:
		var strength := clampf(effort,0,1)
		var dip := _phase<0.05 or phase<_phase
		if dip and phase>=0.05:
			_play(&"dip",-17.0+7.0*strength,0.92+0.09*strength)
			_play(&"creak",-25.0+6.0*strength,1.0)
		if _phase<0.47 and phase>=0.47:
			_play(&"lift",-19.0+6.5*strength,0.99)
	_phase = phase


func stop() -> void:
	_stopped = true
	_river.stop()
	_wind.stop()
	for player in _voices:
		player.stop()


# Seeded PCM. Pressure at the ear is the sum of several bands of turbulence
# and short, pitched air pockets. The loaded pin slips against its bearing.
static func _make(key: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4907+hash(key)
	var seconds: float = LENGTHS[key]
	var loop := key==&"river" or key==&"wind"
	var samples := PackedFloat32Array()
	samples.resize(roundi(seconds*RATE))
	var bass := 0.0
	var body := 0.0
	var wash := 0.0
	var air := 0.0
	var old := 0.0
	var older := 0.0
	for i in samples.size():
		var n := rng.randf_range(-1,1)
		bass += (n-bass)*0.013
		body += (n-body)*0.073
		wash += (n-wash)*0.24
		air += (n-air)*0.73
		var t := float(i)/RATE
		var u := t/seconds
		var wet := wash-body
		var hiss := air-wash
		match key:
			&"wind":
				var breeze := sin(3.0*TAU*u+0.77*sin(TAU*u))
				var f := 0.105+0.025*breeze
				var y := (body-bass)*0.004+1.934*cos(f)*old-0.936*older
				older = old
				old = y
				samples[i] = (y + 0.43*(body-bass)+0.029*hiss)*(1.0+0.30*breeze)
			&"river":
				var ripple := 1.0+0.25*sin(TAU*u*7+1.6*sin(TAU*u*3))+0.19*sin(TAU*u*19)
				samples[i] = 0.64*(body-bass)+0.59*bass+(0.13*wet+0.045*hiss)*ripple
			&"creak":
				var strain := sin(PI*u)
				var grain := sin(109*t+sin(93*t)+0.3*body)
				var angle := TAU*(184*t+38*t*t)+1.75*sin(t*39)+0.28*grain
				var tone := sin(angle)+0.46*sin(2.06*angle)+0.17*sin(3.11*angle)
				samples[i] = (tone*(0.27+0.24*grain)+1.52*wet)*strain*strain*exp(-absf(u-.47)*7.5)
				samples[i] += (1.07*sin(t*817)+body)*exp(-23*t)
			&"dip", &"lift":
				var tail := exp(-u*4.3)
				var push := smoothstep(0.0,0.07,u)*tail
				var wave := sin(32*t+1.3*sin(47*t))
				var splash := exp(-absf(u-0.12)*36)+0.48*exp(-absf(u-0.28)*31)
				samples[i] = (body*1.15+0.22*wet)*push*(1.12+0.34*wave)
				samples[i] += (0.35*wet+0.117*hiss)*splash
	if key!=&"wind" and key!=&"creak":
		_bubbles(samples,rng,key)
	for i in samples.size():
		samples[i] *= smoothstep(0,40 if loop else 110,mini(i,samples.size()-1-i))
	var clip := PCM._wav(samples)
	if loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = samples.size()
	return clip


static func _bubbles(samples: PackedFloat32Array, rng: RandomNumberGenerator, key: StringName) -> void:
	var river := key==&"river"
	var lift := key==&"lift"
	for i in (780 if river else 195):
		var u := rng.randf()
		var start := roundi((u if river else u*u*0.86+0.032)*samples.size())
		var freq := rng.randf_range(380,2250) if lift else rng.randf_range(170,1170)
		var amp := rng.randf_range(0.052,0.276)*(0.51 if river else 1.0-u*0.54)
		var duration := roundi(rng.randf_range(7.1,14.4)*RATE/freq)
		var angle := TAU*freq/RATE
		for j in mini(samples.size()-start,duration):
			var k := float(j)/duration
			samples[start+j] += amp*sin(angle*j*(1.0+0.28*k))*sin(PI*k)*(1.0-k)

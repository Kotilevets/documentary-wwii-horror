extends Node
## Diegetic details for the walks. World already carries GameState's gain.
## Nothing here emits an AI stimulus or consumes the patrol's random stream.
const PCM := preload("res://src/rendering/mess_sounds.gd")
const Ferry := preload("res://src/rendering/ferry_audio.gd")
const RATE := PCM.RATE
const WELL := Vector3(-72.6,1.1,-5.7)
const ANVIL := Vector3(-18.,.81,-64.61)
const WHEEL := Vector3(-83.36,2.38,-68.86)
const BOAT := Vector3(84.12,.54,-7.18)
const HUT := Vector3(-34.11,1.31,68.)
const DISTANT := [
	[&"finch",&"reed",&"leaves",&"finch",&"hinge"],
	[&"reed",&"finch",&"leaves",&"reed",&"creak"],
	[&"finch",&"woodpecker",&"leaves",&"reed",&"woodpecker"],
	[&"crow",&"hinge",&"leaves",&"boards",&"crow"],
	[&"creak",&"crow",&"leaves",&"reed",&"leaves"],
	[&"crow",&"leaves",&"woodpecker",&"boards",&"leaves"]
]
const DRY := {
	&"boards":preload("res://assets/audio/sfx/floor_creak_02.ogg"),
	&"hinge":preload("res://assets/audio/sfx/door_creak_01.ogg"),
	&"leaves":preload("res://assets/audio/sfx/hay_rustle_01.ogg"),
}
static var _cache: Dictionary[StringName, AudioStream] = {}

var _flow: AudioStreamPlayer3D
var _engine: AudioStreamPlayer3D
var _second: AudioStreamPlayer3D
var _near: AudioStreamPlayer3D
var _far: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()
var _leg := 0
var _zone := "village"
var _seed := 0
var _clock := -1.
var _near_at := .0
var _far_at := .0
var _previous := &""
var _playing := false
var _raid := false
var _rise := .0
var _bank := 0


func build(leg: int, zone: String, seed_value: int) -> void:
	for p in [_flow,_engine,_second,_near,_far]:
		if is_instance_valid(p):
			p.free()
	_leg = leg
	_zone = zone
	_seed = seed_value+8237*leg+7713
	_bank = maxi(0,["village","river","woods"].find(zone))+(0 if leg<3 else 3)
	_flow = _player("RunningWater")
	_engine = _player("Overhead")
	_second = _player("Crossing")
	_near = _player("Landmark")
	_far = _player("Distant")
	_clock = -1.
	_playing = false
	_raid = false
	for key: StringName in DISTANT[_bank]:
		_sound(key)
	if leg==3:
		_engine.stream = _sound(&"propeller")
		_second.stream = _engine.stream
	if zone=="river" or zone=="woods":
		_flow.stream = _sound(&"river")
		_sound(&"dip")
	if zone=="village":
		_sound(&"dip")
		if leg<3:
			_sound(&"forge")
	_sound(&"creak")


func _player(label: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = label
	p.bus = Sfx.WORLD_BUS
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.volume_db = -80.
	p.panning_strength = .74
	p.attenuation_filter_db = -7.
	p.attenuation_filter_cutoff_hz = 5700.
	add_child(p)
	p.top_level = true
	return p


func _reset(t: float) -> void:
	_rng.seed = _seed
	_near_at = t+.37
	_far_at = t+_rng.randf_range(2.4,6.1)
	_previous = &""
	_raid = false
	_rise = .0
	for p in [_flow,_engine,_second,_near,_far]:
		p.stop()


func pose(clock: float, camera_at: Vector3, raid: float, active: bool) -> void:
	if not _near:
		return
	if _clock<.0 or clock<_clock:
		_reset(clock)
	var dt := clampf(clock-_clock,.0,.19)
	_clock = clock
	var audible := active and dt>.0 and GameState.world_volume()>.001
	if audible!=_playing:
		_playing = audible
		for p in [_flow,_engine,_second,_near,_far]:
			if p.playing or p.stream_paused:
				p.stream_paused = not audible
	if not audible:
		return
	_rise = move_toward(_rise,1.,dt*1.35)
	var flying := raid>.0 and _leg==3
	if flying:
		if not _raid:
			_raid = true
			_far.stop()
			_near.stop()
		_flyover(raid,camera_at,true)
		_flyover(raid,camera_at,false)
	elif _raid:
		_raid = false
		_engine.stop()
		_second.stop()
		_far_at = clock+_rng.randf_range(8.,13.)
		_near_at = clock+4.4
	if _flow.stream:
		_water(camera_at)
	if flying:
		return
	if clock>=_near_at:
		_local_cue(clock,camera_at)
	if clock>=_far_at:
		_distant_cue(clock,camera_at)


func _flyover(remaining: float, ear: Vector3, first: bool) -> void:
	# Same crossing paths as atmosphere77._pass. Sound lags the moving
	# aircraft by its flight to the ear, most noticeably near the horizon.
	var motor := _engine if first else _second
	var course := Vector3(.59,.0,-.807) if first else Vector3(-.427,.0,-.904)
	var centre := Vector3(21.,16.,-27.) if first else Vector3(-11.,18.5,-11.)
	var speed := 62.7 if first else 57.8
	var elapsed := 20.-remaining-(6.65 if first else 13.41)
	var delay := (centre+course*speed*elapsed).distance_to(ear)/342.
	var travel := speed*(elapsed-delay)
	var at := centre+course*travel
	at.y += .00061*travel*travel
	var radial := course.dot(at.direction_to(ear))
	var edge := smoothstep(.0,1.7,20.-remaining)*smoothstep(.0,2.1,remaining)
	var amplitude := _rise*edge*(.012+.223/(1.+ear.distance_squared_to(at)*.000186))
	motor.global_position = at
	motor.pitch_scale = (1. if first else .944)/(1.-speed*radial/342.)
	motor.volume_linear = amplitude
	if not motor.playing:
		motor.play(fposmod(elapsed,motor.stream.get_length()))


func _water(ear: Vector3) -> void:
	# Bank curves around two sides of the meadow. Farther up the woods
	# the same current narrows and is audible only along the stream bed.
	var river := _zone=="river"
	var at := Vector3(-34.37,.15,clampf(ear.z,-49.,-8.51))
	if river:
		at = Vector3(ear.x,.16,-73.)
		if 91.-ear.x<ear.z+73.:
			at = Vector3(91.,.16,ear.z)
	var distance := ear.distance_to(at)
	var level := 1.-smoothstep(3.,49. if river else 16.,distance)
	_flow.global_position = at
	_flow.pitch_scale = .964+.026*sin(_clock*.49) if river else 1.136
	_flow.volume_linear = level*_rise*(.146 if river else .093)*(.906+.074*sin(_clock*.313))
	if level>.0 and not _flow.playing:
		_flow.play(fposmod(_clock,_flow.stream.get_length()))
	elif level<=.0 and _flow.playing:
		_flow.stop()


func _play(p: AudioStreamPlayer3D, key: StringName, at: Vector3, db: float, speed: float) -> void:
	p.stream = _sound(key)
	p.global_position = at
	p.volume_db = db
	p.pitch_scale = speed
	p.play()


func _local_cue(t: float, ear: Vector3) -> void:
	_near_at = t+.67
	var event := &""
	var at := Vector3.ZERO
	var db := -19.
	if _zone=="village":
		if ear.distance_squared_to(WELL)<196.:
			at = WELL
			event = &"dip" if _leg>=3 or _rng.randf()<.53 else &"creak"
		elif _leg<3 and ear.distance_squared_to(ANVIL)<640.:
			at = ANVIL
			event = &"forge"
	elif _zone=="river":
		if ear.distance_squared_to(WHEEL)<677.:
			at = WHEEL
			event = &"creak"
		elif ear.distance_squared_to(BOAT)<190.:
			at = BOAT
			event = &"dip"
	elif ear.distance_squared_to(HUT)<202.:
		at = HUT
		event = &"boards"
	elif _flow.playing and ear.distance_squared_to(_flow.global_position)<54.:
		at = _flow.global_position
		event = &"dip"
	if event==&"":
		return
	_play(_near,event,at,db-.42*ear.distance_to(at),_rng.randf_range(.76,1.08))
	_near_at = t+_rng.randf_range(10.,21.)
	_far_at = maxf(_far_at,t+4.)


func _distant_cue(t: float, ear: Vector3) -> void:
	var cues: Array = DISTANT[_bank]
	var key: StringName = cues[_rng.randi_range(0,cues.size()-1)]
	if key==_previous:
		key = &"leaves" if key!=&"leaves" else &"creak"
	_previous = key
	var bird := key in [&"finch",&"reed",&"crow",&"woodpecker"]
	var offset := Vector3(_rng.randf_range(9.,19.),5. if bird else .9,.0)
	var pos := ear+offset.rotated(Vector3.UP,_rng.randf_range(-PI,PI))
	var level := -28. if bird else -21.
	_play(_far,key,pos,level+_rng.randf_range(-2.,1.1),_rng.randf_range(.83,1.13))
	_far_at = t+(_rng.randf_range(7.7,14.4) if _leg<3 else _rng.randf_range(13.7,24.8))
	_near_at = maxf(_near_at,t+1.97)


# Cache once per take, outside gameplay. The river and well use the same
# pressure and bubble model as the crossing in the epilogue.
static func _sound(key: StringName) -> AudioStream:
	if not _cache.has(key):
		if DRY.has(key):
			_cache[key] = DRY[key]
		elif key in [&"river",&"dip",&"creak"]:
			_cache[key] = Ferry._make(key)
		elif key==&"propeller":
			_cache[key] = _propeller()
		else:
			_cache[key] = _calls(key)
	return _cache[key]


static func _propeller() -> AudioStreamWAV:
	# Two engines beating a little out of step. Integer revolutions and
	# blade counts at both ends avoid a tick in the repeating waveform.
	var sample := PackedFloat32Array()
	sample.resize(3*RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 92321
	var rumble := .0
	var air := .0
	for i in sample.size():
		var a := TAU*i/sample.size()
		var left := 94.*a+.59*sin(a*3.)
		var right := 96.*a+.28*sin(a*4.)
		air = lerpf(air,rng.randf_range(-1.,1.),.237)
		rumble = lerpf(rumble,air,.073)
		var pulse := .39*sin(3.*left)+.27*sin(3.*right)+.076*sin(7.*right)
		pulse += .146*sin(6.*left)+.091*sin(9.*left)+.04*sin(15.*right)
		sample[i] = pulse+.38*rumble+.4*air*(.8+.2*sin(3.*right))
	var clip := PCM._wav(sample)
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = sample.size()
	return clip


static func _calls(key: StringName) -> AudioStreamWAV:
	var sample := PackedFloat32Array()
	sample.resize(2*RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var n := 4
	match key:
		&"reed": n = 3
		&"crow": n = 2
		&"forge": n = 3
		&"woodpecker": n = 10
	for k in n:
		var start := k*.196+(.337 if k>=2 else .0)
		var length := .136
		var hz := 2310.+k*173.
		match key:
			&"reed":
				start = .295*k+.071
				length = .23
				hz = 1780.-119.*k
			&"crow":
				start = .72*k
				length = .46
				hz = 367.-k*49.
			&"forge":
				start = .417*k+.064*k*k
				length = .605
				hz = 772.+21.*k
			&"woodpecker":
				start = .077*k+.0017*k*k
				length = .073
				hz = 486.+rng.randf_range(-26.,26.)
		var first := roundi(start*RATE)
		var phase := .0
		var grain := .0
		for i in mini(sample.size()-first,roundi(length*RATE)):
			var t := float(i)/RATE
			var u := t/length
			grain = lerpf(grain,rng.randf_range(-1.,1.),.45)
			var envelope := smoothstep(.0,.004,t)*(1.-smoothstep(.72,1.,u))
			var level := .0
			if key==&"woodpecker" or key==&"forge":
				phase = TAU*t*hz
				var strike := .541*sin(phase)+.61*sin(2.61*phase)+.26*sin(4.13*phase)
				level = strike*exp(-7.3*u)+2.4*grain*exp(-38.*u)
			elif key==&"crow":
				phase += hz*TAU*(1.+.145*sin(5.7*u)+.061*grain)/RATE
				level = sin(PI*u)*(.29*sin(phase)+.35*sin(2.15*phase)+.45*grain)
			else:
				var turn := .29*u if key==&"finch" else -.36*u
				phase += hz*TAU*(1.+turn+.062*sin(14.*u))/RATE
				level = sin(PI*u)*(.75*sin(phase)+.127*sin(2.*phase)+.052*grain)
			sample[first+i] += level*envelope
	return PCM._wav(sample)

extends Node
## All players live on World, which already carries the user's world gain.
## Separate timing from the guards. These sounds never wake an AI listener.
const Train := preload("res://src/rendering/road78_life_train.gd")
const PCM := preload("res://src/rendering/mess_sounds.gd")
const Ferry := preload("res://src/rendering/ferry_audio.gd")
const RATE := PCM.RATE
const LEAVES := preload("res://assets/audio/sfx/hay_rustle_01.ogg")
const CREAK := preload("res://assets/audio/sfx/floor_creak_02.ogg")
static var _cache: Dictionary[StringName, AudioStreamWAV] = {}
var _rng := RandomNumberGenerator.new()
var _engine: AudioStreamPlayer3D
var _wheels: AudioStreamPlayer3D
var _horn: AudioStreamPlayer3D
var _rain: AudioStreamPlayer3D
var _cue: AudioStreamPlayer3D
var _fires: Array[AudioStreamPlayer3D] = []
var _due := .0
var _gain := .0
var _last := -1.
var _zone := ""
var _muted := false
var _seed := 0


func build(zone: String, centres: Array, seed_value: int) -> void:
	_zone = zone
	_seed = seed_value + 71281
	match _zone:
		"rail":
			_engine = _source("Exhaust", _sound(&"exhaust"))
			_wheels = _source("Track", _sound(&"track"))
			_horn = _source("Whistle", _sound(&"whistle"))
		"marsh":
			_rain = _source("Rain", Sfx.stream_for("rain_yard"))
			_rain.panning_strength = .15
			_cue = _source("Water", _sound(&"dip"))
		"ash", "haven":
			for point: Vector3 in centres:
				var fire := _source("Crackle", _sound(&"fire"))
				fire.global_position = point
				_fires.append(fire)
			_cue = _source("Brush", LEAVES if _zone == "haven" else CREAK)


func _source(label: String, take: AudioStream) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = label
	player.stream = take
	player.bus = Sfx.WORLD_BUS
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.volume_db = -80.
	player.panning_strength = .72
	add_child(player)
	return player


func _loop(player: AudioStreamPlayer3D, gain: float, speed: float) -> void:
	if gain < .0005:
		if player.playing:
			player.stop()
		return
	player.volume_linear = gain * _gain
	player.pitch_scale = speed
	if not player.playing:
		player.play(fposmod(_last * speed, player.stream.get_length()))


func pose(clock: float, eye: Vector3, active: bool, train: Train, rain: float,
		plash: Vector3) -> bool:
	var dt := clock - _last
	if _last < .0 or dt < .0 or dt > 1.:
		for p in get_children():
			p.stop()
		_rng.seed = _seed
		_gain = .0
		_due = clock + _rng.randf_range(2., 5.)
		dt = .0
	_last = clock
	var silent := not active or GameState.world_volume() <= .001
	if _muted != silent:
		_muted = silent
		for p in get_children():
			if p.playing or p.stream_paused:
				p.stream_paused = silent
	if silent:
		return false
	_gain = move_toward(_gain, 1., clampf(dt,.0,.3))
	if train:
		_passing(train, eye, dt)
		return false
	for i in _fires.size():
		var source := _fires[i]
		var gain := .18 if _zone == "haven" else .111
		var reach := 1. - smoothstep(1., 25., eye.distance_to(source.global_position))
		_loop(source, gain * reach * reach, .87 + .079*i)
	if _rain:
		_rain.global_position = eye + Vector3(1.7, 4., .66)
		_loop(_rain, .18*sqrt(rain), .934+.052*rain)
	if clock < _due:
		return false
	var at := eye
	match _zone:
		"marsh":
			if eye.distance_squared_to(plash) > 441.:
				_due = clock + .94
				return false
			at = plash
		"haven":
			at += Vector3(6., 3.6, 0.).rotated(Vector3.UP, _rng.randf_range(-PI, PI))
		"ash":
			if not _fires:
				return false
			at = _fires[0].global_position
			for source in _fires:
				if eye.distance_squared_to(source.global_position) < eye.distance_squared_to(at):
					at = source.global_position
			if eye.distance_squared_to(at) > 2209.:
				_due = clock + 1.93
				return false
	_due = clock + _rng.randf_range(9., 19.)
	_cue.global_position = at
	_cue.volume_db = -18. - .39 * eye.distance_to(at)
	_cue.pitch_scale = _rng.randf_range(.68, 1.13)
	_cue.play()
	return _rain != null


func _passing(train: Train, eye: Vector3, dt: float) -> void:
	if not train.visible:
		_engine.stop()
		_wheels.stop()
		_horn.stop()
		return
	var axis := train.basis.x
	var delay := train.position.distance_to(eye) / 342.
	var at := train.position - axis * (delay * Train.SPEED) + Vector3.UP * 2.22
	var behind := clampf(axis.dot(at - eye), 9., train.length_m)
	_engine.global_position = at
	_horn.global_position = at
	_wheels.global_position = at - axis * behind - Vector3.UP
	var range_m := eye.distance_to(at)
	var far := 1. - smoothstep(80., 164., range_m)
	var gain := far / (1. + range_m*range_m*.00068)
	var doppler := 1. / (1. - axis.dot(at.direction_to(eye)) * Train.SPEED / 342.)
	_loop(_engine, .19*gain, doppler)
	var track_d := _wheels.global_position.distance_to(eye)
	_loop(_wheels, .177 * (1. - smoothstep(4., 128., track_d)), 1.)
	var until := train.until_centre + delay
	_horn.volume_linear = .084 * _gain * far
	_horn.pitch_scale = doppler
	if until <= 9. and until + dt > 9.:
		_horn.play()


static func _sound(key: StringName) -> AudioStreamWAV:
	if _cache.has(key):
		return _cache[key]
	if key == &"dip":
		_cache[key] = Ferry._make(key)
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var duration := 4.1
	match key:
		&"exhaust": duration = TAU * Train.R * 5. / Train.SPEED
		&"track": duration = Train.PITCH * 3. / Train.SPEED
		&"whistle": duration = 2.81
	var samples := PackedFloat32Array()
	samples.resize(roundi(duration * RATE))
	var bass := .0
	var body := .0
	var air := .0
	var phase := .0
	var snap := .0
	for i in samples.size():
		var t := float(i) / RATE
		var hiss := rng.randf_range(-1., 1.)
		air = lerpf(air, hiss, .61)
		body = lerpf(body, air, .186)
		bass = lerpf(bass, body, .047)
		var y := .0
		match key:
			&"exhaust":
				# Four exhaust beats for each revolution of the drivers.
				var beat := fposmod(20.*t/duration, 1.)
				var puff := smoothstep(.0,.05,beat) * exp(-4.71 * beat)
				y = .48*bass + puff*(.34*air + 1.04*body + .213*sin(419.*t))
			&"track":
				var joint := fposmod(3.*t/duration, 1.)
				var clack := exp(-46.*joint) + exp(-46.*fposmod(joint-.396, 1.))
				y = 1.41*bass + .27*body + clack*(.33*air + .62*sin(1021.*t))
			&"whistle":
				var valve := smoothstep(.0,.14,t) * (1. - smoothstep(1.12,1.55,t))
				valve += .69 * smoothstep(1.63,1.84,t) * (1. - smoothstep(2.08,2.55,t))
				phase += TAU * (323. + 17.*valve + 2.*sin(13.*t) + 11.*bass) / RATE
				y = valve*(.43*sin(phase) + .27*sin(phase*1.249) + .13*sin(phase*2.01) + .18*air)
			&"fire":
				snap *= .978
				if rng.randf() < .0013:
					snap = rng.randf_range(.17, .93)
				y = .24*bass + .07*body + snap*(.26*hiss + .81*body)
		samples[i] = y * smoothstep(.0, 60., mini(i, samples.size()-1-i))
	var clip := PCM._wav(samples)
	if key != &"whistle":
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = samples.size()
	_cache[key] = clip
	return clip

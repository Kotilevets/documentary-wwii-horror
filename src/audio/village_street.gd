extends Node
## Positional ambience only. Nothing here emits an AI noise, a report of
## a sighting or a panic spike. The clock comes from the street controller.
const Alarm := preload("res://src/audio/village_alarm.gd")
const RATE := Alarm.RATE
static var _column: AudioStreamWAV
static var _running: AudioStreamWAV
static var _crackle: AudioStreamWAV
var _feet: AudioStreamPlayer3D
var _run: AudioStreamPlayer3D
var _engine: AudioStreamPlayer3D
var _roofs: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	name = "StreetSounds"
	if not _column:
		var rng := RandomNumberGenerator.new()
		rng.seed = 259310
		_column = _tramp(rng, 5, 6, 11)
		_running = _tramp(rng, 3, 4, 12)
		_crackle = _wood(rng)
	Alarm._prepare()


func advance(t: float, motor_time: float, tank: Vector3, runners: Array[Vector3], families: Array[Vector3]) -> void:
	if _roofs.is_empty():
		# Three independent pitches and positions around the outskirts.
		for pt: Vector3 in [Vector3(-35, 3, -9), Vector3(36, 3, -3), Vector3(38, 3, -20)]:
			var p := Sfx.play_stream_at("village_roof", _crackle, pt, -1.5, 52., self, 0.88 + 0.11 * _roofs.size())
			_roofs.append(p)
	if motor_time < 28.0:
		if not _engine:
			_engine = Sfx.play_stream_at("village_motor", Alarm._tracks, tank, -10., 64., self)
		_engine.global_position = tank
		var strength := smoothstep(0.0, 3.2, motor_time) * (1.0 - smoothstep(21.0, 28.0, motor_time))
		_engine.volume_db = 3.4 + linear_to_db(maxf(.0001, strength))
		_engine.pitch_scale = .81 + .09 * smoothstep(0., 4., motor_time) + .17 * smoothstep(14., 22., motor_time)
	elif _engine:
		_hush(_engine)
		_engine = null
	if not runners.is_empty() and t < 18.7:
		var group := _centre(runners)
		if not _run:
			_run = Sfx.play_stream_at("village_run", _running, group, -1., 33., self)
		_run.global_position = group
		_run.volume_db = -1.6 + linear_to_db(maxf(.001, 1.0 - smoothstep(13., 18.7, t)))
	elif _run:
		_hush(_run)
		_run = null
	if not families.is_empty() and t >= 3.5 and t < 51.:
		var centre := _centre(families)
		if not _feet:
			_feet = Sfx.play_stream_at("village_feet", _column, centre, -6., 39., self)
		_feet.global_position = centre
		var gain := smoothstep(3.5, 7., t) * (1.0 - smoothstep(42., 51., t))
		_feet.volume_db = -.8 + linear_to_db(maxf(.0001, gain))
	elif _feet:
		_hush(_feet)
		_feet = null


static func _hush(p: AudioStreamPlayer3D) -> void:
	p.stop()
	p.queue_free()


static func _centre(heads: Array[Vector3]) -> Vector3:
	var at := Vector3.ZERO
	for point in heads:
		at += point
	at /= heads.size()
	at.y = .14
	return at


## Lay down paired heel and toe impacts on soft earth. Spacing and weight
## differ across walkers. Wrap the last footfalls into the loop head.
static func _tramp(rng: RandomNumberGenerator, walkers: int, duration: int, steps: int) -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(duration * RATE)
	for person in walkers:
		var shift := rng.randf()
		var weight := rng.randf_range(.15, .29)
		var total := steps + (person % 3) - 1
		var hz := rng.randf_range(84., 158.)
		for beat in total:
			var begin := roundi((beat + shift + rng.randf_range(-.076, .076)) * mix.size() / total)
			var amp := weight * rng.randf_range(.71, 1.16)
			var filtered := 0.0
			var earth := 0.0
			var grit := 0.0
			var scuff := rng.randf_range(.046,.124)
			for i in 3100:
				var s := float(i) / RATE
				var n := rng.randf_range(-1., 1.)
				# Soft ground damps the attack. Vary toe-off so it does not
				# become a second volley over the separate distant shots.
				filtered = lerpf(filtered, n, .21)
				earth = lerpf(earth, filtered, .13)
				grit = lerpf(grit, filtered - earth, .47)
				var heel := (.32 * sin(TAU * (hz - 93. * s) * s) + 1.61 * earth) * exp(-32. * s)
				var toe := (.82 * grit + .024 * n) * exp(-31. * absf(s - scuff))
				mix[posmod(begin + i, mix.size())] += amp * (heel + toe) * smoothstep(.0,.012,s)
	return Alarm._wave(mix, true)


static func _wood(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(5 * RATE)
	var lo := 0.0
	for i in samples.size():
		var n := rng.randf_range(-1., 1.)
		lo = lerpf(lo, n, .095)
		samples[i] = .34 * lo + .018 * n
	for crack in 268:
		var start := rng.randi_range(0, samples.size() - 1)
		var amp := .036 + pow(rng.randf(), 5.) * .44
		var pitch := rng.randf_range(.08, .73)
		for j in 307:
			var n := rng.randf_range(-1., 1.)
			samples[(start + j) % samples.size()] += amp * exp(-.022 * j) * (.44 * sin(j * pitch) + n)
	return Alarm._wave(samples, true)

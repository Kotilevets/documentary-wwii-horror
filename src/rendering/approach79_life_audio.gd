extends "res://src/rendering/road78_life_audio.gd"
## Local soundscape only, using the same World bus and volume controls
## as the last crossing. Nothing here emits AI stimuli.
const Convoy := preload("res://src/rendering/approach79_life_convoy.gd")
const Wheel := preload("res://src/rendering/approach79_life_mill.gd")
const TIN := preload("res://assets/audio/sfx/tin_clink_01.ogg")
const PAPER := preload("res://assets/audio/sfx/kit_rustle_01.ogg")
const STRAIN := preload("res://assets/audio/sfx/door_creak_01.ogg")
const PONDS := [Vector3(-65.,.076,-67.), Vector3(-34.,.076,-6.65),
		Vector3(-26.,.076,60.),Vector3(86.,.076,64.),Vector3(72.,.076,-67.)]
static var _river: AudioStreamWAV
static var _grind: AudioStreamWAV
var _vehicles: Array[AudioStreamPlayer3D] = []
var _water: Array[AudioStreamPlayer3D] = []
var _background: AudioStreamPlayer3D
var _loose: AudioStreamPlayer3D
var _previous_turn := -100000
var _last_flap := .0


func install(zone: String, seed_value: int, cars: int, feature: Vector3) -> void:
	_zone = zone
	_seed = seed_value
	match zone:
		"camp":
			_background = _source("Coals",_sound(&"fire"))
			_background.position = feature
			_cue = _source("Tin",TIN)
			_cue.position = Vector3(-34.,1.12,66.)
		"market":
			for i in cars:
				_vehicles.append(_source("Motor%d"%i,Sfx.stream_for("lorry_roll")))
			_cue = _source("Chain",TIN)
			_cue.position = Vector3(-89.,.88,65.)
		"school":
			_background = _source("Stove",_sound(&"fire"))
			_background.position = Vector3(33.,.56,67.)
			_cue = _source("Shutter",STRAIN)
			_cue.position = Vector3(36.,2.11,-67.)
			_loose = _source("Paper",PAPER)
			_loose.position = feature
		"mill":
			if not _river:
				_river = Ferry._make(&"river")
				_grind = Ferry._make(&"creak")
			for point: Vector3 in PONDS:
				var flow := _source("Current",_river)
				flow.position = point
				_water.append(flow)
			_cue = _source("Paddle",_sound(&"dip"))
			_cue.position = Wheel.EDGE
			_loose = _source("Pin",_grind)
			_loose.position = Wheel.AXLE


func _strike(player: AudioStreamPlayer3D, gain: float, ear: Vector3, pitch: float) -> void:
	var range_m := ear.distance_to(player.position)
	if range_m > 47.:
		return
	player.volume_linear = _gain * gain * (1.-smoothstep(4.,47.,range_m))
	player.pitch_scale = pitch
	player.play()


func tick(clock: float, ear: Vector3, active: bool, column: Convoy, mill: Wheel,
		flap: float) -> void:
	var dt := clock-_last
	if _last<.0 or dt<.0 or dt>1.:
		for node in get_children():
			node.stop()
		_rng.seed = _seed
		_gain = .0
		_due = clock + _rng.randf_range(3.,7.)
		dt = .0
		_previous_turn = -100000
	_last = clock
	var muted := not active or GameState.world_volume()<=.001
	if _muted!=muted:
		_muted = muted
		if muted:
			# AudioStreamPlayer3D queues play until the next physics frame.
			# Cancel pending starts as well as active sources. The ambient
			# loops will seek back to chapter time when the view returns.
			for node in get_children():
				node.volume_linear = .0
				node.stop()
	var strike := flap>.53 and _last_flap<=.53
	_last_flap=flap
	if muted:
		return
	_gain = move_toward(_gain,1.,minf(dt,.3))
	if column:
		_engines(column,ear)
	if mill:
		for i in _water.size():
			var flow := _water[i]
			var gain := .143 * (1.-smoothstep(2.,39.,ear.distance_to(flow.position)))
			_loop(flow,gain,.829+.075*i)
		var pulse := floori(mill.beats)
		if _previous_turn+1==pulse:
			_strike(_cue,.115,ear,_rng.randf_range(.8,1.04))
			if posmod(pulse,4)==1:
				_strike(_loose,.102,ear,_rng.randf_range(.5,.71))
		_previous_turn = pulse
		return
	if _background:
		var close := 1.-smoothstep(2.,29.,ear.distance_to(_background.position))
		_loop(_background,close*.156,.91)
	if strike and _loose and not _loose.playing:
		_strike(_loose,.212,ear,_rng.randf_range(.87,1.13))
	if clock>=_due:
		_due = clock+_rng.randf_range(12.,23.)
		_strike(_cue,.138,ear,_rng.randf_range(.67,.89))


func _engines(column: Convoy, ear: Vector3) -> void:
	for i in _vehicles.size():
		var engine := _vehicles[i]
		var truck := column.trucks[i]
		if not truck.visible:
			if engine.playing:
				engine.stop()
			continue
		var lag := truck.position.distance_to(ear)/342.
		var at := truck.position+column.axis*(1.9-lag*Convoy.SPEED)+Vector3.UP
		var d := ear.distance_to(at)
		var gain := (1.-smoothstep(90.,159.,d))/(1.+.00124*d*d)
		var speed := 1./(1.-column.axis.dot(at.direction_to(ear))*Convoy.SPEED/342.)
		engine.position = at
		_loop(engine,.271*gain,speed*(.914+.047*i))

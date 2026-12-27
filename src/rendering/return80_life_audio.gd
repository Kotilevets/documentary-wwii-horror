extends "res://src/rendering/road78_life_audio.gd"
## Sound is local to the chapter, always on World. A well has a very
## short echo. The bank responds to drops. No footsteps imply a pursuit.
const TIN := preload("res://assets/audio/sfx/tin_clink_01.ogg")
const DROP := preload("res://assets/audio/sfx/home_drop.ogg")
const PAPER := preload("res://assets/audio/sfx/kit_rustle_02.ogg")
const WELL := {"ash":Vector3(-85.,.82,-6.),"verge":Vector3(-32.,.82,-6.)}
static var _call: AudioStreamWAV
static var _flutter: AudioStreamWAV
static var _current: AudioStreamWAV
var _ears := Vector3.ZERO
var _flow: AudioStreamPlayer3D
var _brush: AudioStreamPlayer3D
var _echo: AudioStreamPlayer3D
var _wing: AudioStreamPlayer3D
var _bird: AudioStreamPlayer3D
var _answer_at := INF
var _next_rustle := .0


func install(zone: String, seed_value: int) -> void:
	_zone = zone
	_seed = seed_value
	if zone!="ash":
		if not _call:
			_call = _tit(false)
			_flutter = _tit(true)
		_wing = _source("Wings",_flutter)
		_bird = _source("Call",_call)
	if WELL.has(zone):
		_cue = _source("Well",DROP)
		_cue.position = WELL[zone]
		_echo = _source("Return",DROP)
		_echo.position = _cue.position + Vector3.DOWN*4.3
		_brush = _source("LooseBoard",CREAK if zone=="ash" else TIN)
	else:
		if not _current:
			_current = Ferry._make(&"river")
		_flow = _source("Stream",_current)
		_flow.panning_strength = .47
		_cue = _source("Droplet",_sound(&"dip"))
		_brush = _source("Pages",PAPER if zone=="class" else LEAVES)


func quiet(value: bool) -> void:
	if _muted==value:
		return
	_muted = value
	if _muted:
		_hush()


func _hush() -> void:
	for node in get_children():
		node.volume_linear = .0
		node.stop()
	_gain = .0
	_answer_at = INF


func _strike(player: AudioStreamPlayer3D, radius: float, level: float, pitch: float) -> void:
	if _muted or _gain<=.0:
		return
	var proximity := 1.-smoothstep(2.,radius,_ears.distance_to(player.position))
	if proximity<=.0:
		return
	player.volume_linear = _gain*level*proximity
	player.pitch_scale = pitch
	player.play()


func sing(cue: int, point: Vector3) -> void:
	if cue==1 and not _bird.playing:
		_bird.position = point
		_strike(_bird,33.,.067,_rng.randf_range(.85,1.08))
	elif cue==2:
		_wing.position = point
		_strike(_wing,16.,.165,_rng.randf_range(.89,1.14))


# Return the point where a drop met the stream, in world coordinates.
func tick(t: float, eye: Vector3, rustle: Vector3, active: bool) -> Vector3:
	_ears = eye
	var dt := t-_last
	if _last<.0 or dt<.0 or dt>1.:
		_hush()
		_rng.seed = _seed
		_due = t+_rng.randf_range(1.7,3.8)
		_next_rustle = t+_rng.randf_range(3.,6.)
		dt = .0
	_last = t
	quiet(not active or GameState.world_volume()<=.001)
	if not _muted:
		_gain = move_toward(_gain,1.,minf(dt,.3))
	if _flow and not _muted:
		_flow.position = Vector3(eye.x,-.24,27.)
		var gain := .192*(1.-smoothstep(3.,32.,absf(eye.z-27.)))
		_loop(_flow,gain,.91)
	if t>=_next_rustle:
		_brush.position = rustle
		_strike(_brush,39.,.133,_rng.randf_range(.68,.92))
		_next_rustle = t+_rng.randf_range(11.,23.)
	if t>=_answer_at:
		_strike(_echo,24.,.056,.69)
		_answer_at = INF
	if t>=_due:
		if _flow:
			var bridge := -78.+52.*clampi(roundi((eye.x+78.)/52.),0,3)
			var side := 1. if _rng.randi()%2 else -1.
			_cue.position = Vector3(bridge+side*5.36,-.229,27.+_rng.randf_range(-3.,3.))
			_strike(_cue,19.,.073,_rng.randf_range(.93,1.28))
			_due = t+_rng.randf_range(2.4,6.1)
			return _cue.position
		_strike(_cue,24.,.165,_rng.randf_range(.71,.951))
		_answer_at = t+.085
		_due = t+_rng.randf_range(4.6,9.3)
	return Vector3.INF


# Two soft descending notes, and the short rush of air on launch.
static func _tit(wings: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8081
	var samples := PackedFloat32Array()
	samples.resize(roundi(RATE*(.61 if wings else .421)))
	var phase := .0
	var low := .0
	var mid := .0
	for i in samples.size():
		var t := float(i)/RATE
		var wind := rng.randf_range(-1.,1.)
		low = lerpf(low,wind,.064)
		mid = lerpf(mid,wind,.39)
		if wings:
			var beat := fposmod(t*13.4-.97*t*t,1.)
			var beat_gain := smoothstep(.0,.11,beat)*exp(-6.*beat)
			var taper := 1.-smoothstep(.162,.604,t)
			samples[i] = taper*(1.9*low+.59*mid+.039*wind)*beat_gain
		else:
			var second := t>.151
			var u := clampf((t-.186)/.219 if second else t/.15,.0,1.)
			var trill := 74.*sin(16.*u)+33.*sin(74.*u)
			var hz := (3996. if second else 4590.)+351.*sin(PI*u)-1380.*u+trill
			phase += TAU*hz/RATE
			var gate := smoothstep(.0,.117,u)*(1.-smoothstep(.23,1.,u))
			samples[i] = gate*(sin(phase)+.083*wind+.15*mid)*(.78 if second else 1.)
	return PCM._wav(samples)

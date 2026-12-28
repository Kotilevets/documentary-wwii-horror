extends RefCounted
## A short performance on a stationary human rig. The post decides when.
## Never write Enemy state, bearings, hand signals or the search target.
const Rain := preload("res://src/ai/rain_gesture.gd")
const LENGTH := {
	&"helmet": 2.64, &"rub": 3.76, &"check": 3.42, &"yawn": 3.68, &"talk": 4.12,
	&"collar": 3.32, &"wipe": 2.95, &"shake": 3.05,
}
# Lower midrange energy of the four dry takes at 20 Hz. Interpolate the
# samples on the same clock as the turn and the one-shot from the mouth.
const VOICE := {
	"patrol_ask1": [0,6,2,5,9,6,2,4,6,1,6,9,8,4,0,0],
	"patrol_reply1": [4,9,9,7,5,2,5,6,6,2,1,4,3,0,0,0,0],
	"patrol_ask2": [4,9,9,9,8,7,4,1,2,1,6,7,6,1,0,0],
	"patrol_reply2": [1,6,2,2,1,0,7,9,9,9,8,8,5,1,7,8,6,3,3,2,5,5,2,2,1,0,0],
}
var action := &""
var age := 0.0
var look := Vector3.ZERO
var mouth := 0.0
var squint := 0.0
var reach := 0.0
var tilt := 0.0
var lift := 0.0
var rain: Rain
var check := Vector2.ZERO
var _sound: AudioStreamPlayer3D
var _line := ""
var _bearing := 0.0


func start(cue: StringName, line := "", bearing := 0.0) -> void:
	stop()
	action = cue
	_line = line
	_bearing = bearing


func stop() -> void:
	if is_instance_valid(_sound):
		_sound.stop()
		_sound.queue_free()
	_sound = null
	action = &""
	age = 0.0
	look = Vector3.ZERO
	mouth = 0.0
	squint = 0.0
	reach = 0.0
	tilt = 0.0
	lift = 0.0
	if rain:
		rain.clear()
	check = Vector2.ZERO


func _pulse(begin: float, top: float, hold: float, end: float) -> float:
	return smoothstep(begin, top, age) * (1.0 - smoothstep(hold, end, age))


func _crossed(when: float, delta: float) -> bool:
	return age >= when and age - delta < when


func advance(man: Enemy, delta: float) -> void:
	if action == &"":
		return
	var quiet := GameState.flag("reduce_motion")
	age += delta
	if age >= LENGTH[action] or (quiet and action != &"talk"):
		stop()
		return
	var cloth := false
	if rain == null and action in [&"collar", &"shake"]:
		rain = Rain.new()
	match action:
		&"collar":
			reach = _pulse(0.10, 0.91, 2.05, 2.99)
			lift = _pulse(0.95, 1.53, 2.45, 3.28)
			look = Vector3(0.24 * lift, -0.23 + 0.15 * lift, _pulse(0.0, 0.83, 2.41, 3.29))
			squint = 0.48 * _pulse(1.02, 1.34, 1.66, 2.07)
			rain.turn(man.visual, lift)
			cloth = _crossed(0.87, delta) or _crossed(2.16, delta)
		&"wipe":
			reach = _pulse(0.12, 0.89, 1.84, 2.77)
			var stroke := smoothstep(0.9, 1.8, age)
			look = Vector3(-0.15 + 0.24 * stroke, -0.11 - 0.09 * stroke, _pulse(0.0, 0.77, 2.06, 2.83))
			squint = _pulse(0.69, 0.94, 1.58, 2.05)
			cloth = _crossed(0.24, delta) or _crossed(1.92, delta)
		&"shake":
			reach = _pulse(0.03, 0.65, 2.10, 2.91)
			look = Vector3(-0.38, -0.38, _pulse(0.0, 0.63, 1.79, 2.92))
			squint = 0.32 * _pulse(0.82, 0.99, 1.58, 1.98)
			rain.shed(man.visual, age)
			cloth = _crossed(0.94, delta) or _crossed(1.55, delta)
		&"helmet":
			reach = _pulse(0.20, 0.98, 1.77, 2.54)
			tilt = _pulse(0.97, 1.27, 1.40, 1.78)
			look = Vector3(0.10, -0.15 + 0.085 * tilt, _pulse(0.0, 0.74, 1.54, 2.44))
			cloth = _crossed(0.26, delta) or _crossed(1.86, delta)
		&"rub":
			reach = _pulse(0.02, 0.81, 3.03, 3.74)
			look = Vector3(-0.035, -0.39, _pulse(0.0, 0.80, 2.58, 3.38))
			if _crossed(0.31, delta):
				_sound = Sfx.play_at("patrol_gloves", man.global_position + Vector3.UP * 1.29, 1.0, man)
		&"check":
			inspect_rifle(age)
			cloth = _crossed(0.32, delta) or _crossed(2.62, delta)
		&"yawn":
			mouth = _pulse(0.26, 1.43, 2.07, 2.99)
			squint = _pulse(0.42, 1.36, 2.27, 2.96)
			reach = _pulse(0.69, 1.51, 2.41, 3.34)
			look = Vector3(-0.13, 0.29 * mouth - 0.13 * _pulse(2.26, 2.94, 3.10, 3.63),
					_pulse(0.0, 0.64, 3.19, 3.67))
			if _crossed(0.12, delta):
				_sound = Sfx.play_at("patrol_yawn", man.global_position + Vector3.UP * 1.58, 1.0, man)
		&"talk":
			_talk(man, delta, quiet)
	if cloth:
		_sound = Sfx.play_at("kit_rustle", man.global_position + Vector3.UP * 1.3, 0.51, man)


## The living post uses the idle timer, the relief column its own clock.
func inspect_rifle(t: float) -> void:
	age = t
	check.x = _pulse(0.24, 1.15, 2.55, 3.38)
	check.y = _pulse(1.01, 1.59, 1.85, 2.55)
	look = Vector3(-0.13 + 0.56 * _pulse(0.92, 1.89, 2.24, 2.85),
			-0.47, _pulse(0.01, 0.73, 2.52, 3.14))


func _talk(man: Enemy, delta: float, quiet: bool) -> void:
	var answer := _line.begins_with("patrol_reply")
	var at := 1.97 if answer else 0.67
	if _crossed(at, delta):
		_sound = Sfx.play_at(_line, man.global_position + Vector3.UP * 1.59, 1.0, man)
	mouth = 0.0
	look = Vector3.ZERO
	if quiet:
		return
	var turn := _pulse(0.58, 1.33, 3.22, 4.11) if answer else _pulse(0.0, 0.67, 2.94, 3.94)
	var nod := _pulse(at - 0.26, at + 0.12, at + 0.21, at + 0.62)
	look = Vector3(_bearing, -0.032 - 0.105 * nod, turn)
	var t := (age - at) * 20.0
	var samples: Array = VOICE[_line]
	if t >= 0.0 and t < samples.size() - 1:
		mouth = 0.049 * lerpf(samples[int(t)], samples[int(t) + 1], fposmod(t, 1.0))


## Palm centre in the current head frame or two sliding gloves in front
## of the breast. The extra arc keeps a rising cuff outside the coat.
## Position of the opposing surface in open-glove space. A sentinel
## above one metre selects the sliding midplane, not a spherical stop.
func support109(side: float, hand: Transform3D, head: Transform3D) -> Vector3:
	if reach<=.0: return Vector3.ZERO
	var local := hand.affine_inverse()
	if action==&"rub":
		var other := local*palm(-side,hand,head).origin
		return Vector3(2.,other.y,other.z)
	if side<.0: return Vector3.ZERO
	match action:
		&"wipe", &"yawn":
			return local*(head*Vector3(.0,-.035,-.047))
		&"collar":
			return local*(Vector3(.083,1.431,-.071)+Vector3(.0,.071,.0)*lift)
	return Vector3.ZERO


func palm(side: float, rest: Transform3D, head: Transform3D) -> Transform3D:
	var target: Transform3D
	if side < 0.0 and action in [&"collar", &"wipe", &"shake"]:
		# The unarmed lookout keeps his other arm relaxed. On a rifle rig
		# this hand never leaves the fore-end.
		return rest
	if action == &"collar":
		var pinch := _pulse(0.78, 0.98, 2.26, 2.71)
		var raised := lift * pinch
		var point := Vector3(0.127, 1.431, -0.151) + Vector3(0.009, 0.088, 0.002) * raised
		var grip := Basis(Vector3.UP,0.68) * Basis(Vector3.RIGHT,2.38+0.38*raised)
		target = Transform3D(grip,point)
	elif action == &"wipe":
		# Open hand travels from the opposite cheek below the helmet rim,
		# following the head as the man dips his chin into the cuff.
		var stroke := smoothstep(0.89, 1.84, age)
		var x := lerpf(-0.047,0.112,stroke)
		var arc := 4.0 * stroke * (1.0-stroke)
		var point := Vector3(x,-0.053-0.012*stroke+0.022*arc,-0.147-0.025*arc+0.044*stroke*stroke)
		var pad := Basis(Vector3.UP,1.53-0.59*stroke) * Basis(Vector3.RIGHT,2.02+0.19*arc)
		target = head * Transform3D(pad,point)
	elif action == &"shake":
		target = Rain.flick(age)
	elif action == &"rub":
		var stroke := sin(11.9 * age - 0.46 * sin(age * 3.7)) * side * _pulse(0.74, 1.04, 2.82, 3.07)
		var slide := Vector3(0, 0.029, -0.034) * stroke
		target = Transform3D(Basis(Vector3.RIGHT, 2.26), Vector3(side * 0.01885, 1.29, -0.334) + slide)
	elif action == &"helmet":
		target = head * Transform3D(Basis(Vector3.UP, 0.51) * Basis(Vector3.RIGHT, 2.84),
				Vector3(0.145, 0.007 + 0.016 * tilt, -0.099))
	else:
		target = head * Transform3D(Basis(Vector3.UP, 1.23) * Basis(Vector3.RIGHT, 1.83),
				Vector3(0.048, -0.111, -0.133))
	var hand := rest.interpolate_with(target, reach)
	hand.origin += Vector3(0.046 * side, 0.0, -0.114) * sin(PI * reach)
	return hand

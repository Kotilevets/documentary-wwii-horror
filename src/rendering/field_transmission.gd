extends Node3D
## A short sweep across the carrier followed by three distinct, clipped
## fragments. Like the gate voices, the set is a world source, not AI noise.
signal message_heard
var _number_heard := false
var _word := -1
var _heard_time := 0.0

const Bay := preload("res://src/rendering/depot_load.gd")
const PCM := preload("res://src/rendering/mess_sounds.gd")
const WORDS := ["signal_call","signal_wagon","signal_gate"]
const ONSETS := [25.35,27.20,29.10]
const MIX := {
	&"rod": Vector2(-13.0,12.0),
	&"phones": Vector2(-14.0,11.0),
	&"search": Vector2(-9.0,13.0),
	&"carrier": Vector2(-18.0,11.0),
	&"cut": Vector2(-13.0,12.0),
}
static var _effects: Dictionary[StringName,AudioStreamWAV] = {}


func _ready() -> void:
	if _effects.is_empty():
		for key: StringName in MIX:
			_effects[key] = _make(key)


func silence() -> void:
	_word = -1
	for child in get_children():
		if child is AudioStreamPlayer3D:
			child.stop()
			child.queue_free()


func _cue(key: StringName, p: Vector3) -> void:
	var mix: Vector2 = MIX[key]
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_to(p)<mix.y:
		Sfx.play_stream_at("signal_"+String(key),_effects[key],p,mix.x,mix.y,self,1.0,true)


func advance(old: float, t: float, bay: Bay, crate: Node3D, rig: Node3D) -> void:
	if t<=old or not is_visible_in_tree() or Perception.is_suppressed():
		return
	if old==0.0:
		_number_heard = false
	var position_on_set := Bay.Cases.dial(crate)
	var threshold := Vector3(15.96,1,-77)
	if old<0.21 and t>=0.21:
		bay.sounds.cue(&"hinge",threshold)
	if old<4.01 and t>=4.01:
		bay.sounds.cue(&"latch",threshold)
	if old<7.02 and t>=7.02:
		bay.sounds.cue(&"slide",crate.global_position)
	if old<11.74 and t>=11.74:
		bay.sounds.cue(&"set",crate.global_position)
	for mark: float in [13.52,14.23,14.89,15.46]:
		if old<mark and t>=mark:
			_cue(&"rod",rig.grip())
	if old<17.27 and t>=17.27:
		_cue(&"phones",rig.ear(true))
	if old<21.86 and t>=21.86:
		_cue(&"search",position_on_set)
	if old<24.76 and t>=24.76:
		_cue(&"carrier",position_on_set)
	for i in WORDS.size():
		if old<ONSETS[i] and t>=ONSETS[i]:
			var camera := get_viewport().get_camera_3d()
			if camera and camera.global_position.distance_to(position_on_set)<12.0:
				var source := Sfx.play_at(WORDS[i],position_on_set,1.0,self,true)
				if i>0 and source and source.bus==Sfx.WORLD_BUS:
					_word = i
					_heard_time = 0.0
	if _word>0:
		_listen(t-old,position_on_set)
	if old<30.89 and t>=30.89:
		_cue(&"cut",position_on_set)


# Hearing only the call sign, the number or the destination is
# insufficient. Count time in range, independent of audio output volume.
func _listen(dt: float, point: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or camera.global_position.distance_to(point)>=12.0 or Sfx.is_occluded(point):
		_word = -1
		return
	_heard_time += dt
	if _heard_time>=0.95:
		if _word==1:
			_number_heard = true
		elif _number_heard:
			message_heard.emit()
		_word = -1


static func tune_at(t: float) -> float:
	# Sweep past the station, back off through the whistle, then trim.
	return 0.90*smoothstep(21.86,23.12,t)-0.37*smoothstep(23.23,24.14,t) \
			+0.094*smoothstep(24.18,24.70,t)


# Low and high cut on the same noise source. Two attenuated beats sweep
# in opposite directions and die away as the hand finds the station.
static func _make(key: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4198
	var length := 0.32
	match key:
		&"search": length = 2.98
		&"carrier": length = 6.32
		&"phones": length = 0.45
	var samples := PackedFloat32Array()
	samples.resize(roundi(PCM.RATE*length))
	var phase := 0.0
	var hi := 0.0
	var low := 0.0
	var tone := 0.0
	for i in samples.size():
		var t := float(i)/PCM.RATE
		var white := rng.randf_range(-1,1)
		hi = lerpf(hi,white,0.64)
		low = lerpf(low,white,0.22)
		var noise := hi-low
		var edge := smoothstep(0,0.006,t)*(1.0-smoothstep(length-0.046,length,t))
		match key:
			&"search":
				var detune := absf(tune_at(t+21.86)-0.624)
				phase += TAU*(96.0+detune*3900.0+6.0*sin(39*t))/PCM.RATE
				var whistle := exp(-detune*4.4)*smoothstep(0.004,0.09,detune)
				tone = noise*(0.25+minf(detune*3.2,0.85))+0.55*sin(phase)*whistle
				tone += 1.7*noise*exp(-28*t)
			&"carrier":
				var gain := 1.0
				for j in ONSETS.size():
					var u: float = t+24.76-ONSETS[j]
					gain -= 0.75*smoothstep(-0.10,0,u)*(1.0-smoothstep(1.05,1.44,u))
				tone = noise*gain*(0.80+0.12*sin(43*t)+0.08*cos(65*t))
			&"rod":
				tone = (sin(8768*t)+0.5*sin(17252*t)+noise)*exp(-57*t)
				tone += noise*0.68*sin(PI*t/length)
			&"phones":
				var echo := maxf(0,t-0.083)
				tone = (0.7*sin(1621*t)+noise)*exp(-25*t)+0.44*sin(3081*echo)*exp(-31*echo)
			&"cut":
				tone = (noise+sin(5600*t)*0.20)*exp(-14.0*t)
		samples[i] = edge*tone
	return PCM._wav(samples)

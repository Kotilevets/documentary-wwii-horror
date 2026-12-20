extends Node3D
## Short sounds of handling the load. Bake the mono clips together once,
## then attach a source to the contact point for each strike or scrape.
const PCM := preload("res://src/rendering/mess_sounds.gd")
const RATE := PCM.RATE
# Peak trim (dB), audible radius (m).
const MIX := {
	&"brake": Vector2(-9.0,22.0),
	&"latch": Vector2(-9.0,18.0),
	&"hinge": Vector2(-12.0,19.0),
	&"gate": Vector2(-5.5,22.0),
	&"door": Vector2(-6.0,21.0),
	&"lighter": Vector2(-13.0,16.0),
	&"slide": Vector2(-9.5,18.0),
	&"set": Vector2(-6.5,20.0),
	&"paper": Vector2(-12.0,12.5),
	&"pencil": Vector2(-13.0,10.5),
	&"lantern": Vector2(-9.0,14.0),
	&"clasp": Vector2(-8.5,15.0),
	&"lid": Vector2(-10.0,15.0)
}
static var _clips: Dictionary[StringName, AudioStreamWAV] = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if _clips.is_empty():
		_rng.seed = 3984
		for key: StringName in MIX:
			var samples := PackedFloat32Array()
			samples.resize(roundi(RATE * 0.54))
			match key:
				&"latch":
					_strike(samples,0.0,0.63,56,[786,2058,3499,4712])
					_strike(samples,0.072,1.0,30,[515,1356,2951,4292])
					_strike(samples,0.104,0.29,53,[515,1356,2951])
				&"gate":
					_strike(samples,0.0,1.0,22,[92,211,367,587,912])
					_strike(samples,0.041,0.57,34,[122,247,427,762])
					_strike(samples,0.074,0.23,31,[547,1213,1748,3193])
					_strike(samples,0.152,0.19,42,[147,713,1198])
				&"door":
					_strike(samples,0.0,0.34,41,[418,958,1786,4207])
					_strike(samples,0.022,1.0,26,[68,146,224,342,675])
					_strike(samples,0.065,0.36,44,[232,503,1090,1826])
				&"set":
					# One edge lands, then the opposite edge. The boards
					# and the hollow case share the low resonance.
					_strike(samples,0.0,0.72,24,[113,175,331,786,1035])
					_strike(samples,0.043,1.0,21,[113,226,422,583,954])
					_strike(samples,0.118,0.16,65,[262,582,1323])
				&"lighter":
					samples.resize(roundi(RATE*0.24))
					_strike(samples,0.0,0.52,76,[1392,3178,5360])
					for i in 12:
						_strike(samples,0.046+0.0038*i,0.15,532,[1639,4876])
					_strike(samples,0.096,1.0,62,[912,2493,3751,5493])
				&"slide":
					samples.resize(roundi(RATE*0.61))
					_scrape(samples)
				&"paper", &"pencil":
					_sheet(samples,key==&"pencil")
				&"lantern":
					_strike(samples,0.0,0.83,39,[162,436,629,1286])
					_strike(samples,0.061,0.44,23,[685,1732,2128,3677])
					_strike(samples,0.128,0.31,26,[685,1732,2128,3677])
				&"clasp":
					_strike(samples,0.0,0.73,48,[722,1472,2356])
					_strike(samples,0.115,1.0,42,[349,736,1281,3126])
				&"lid":
					samples.resize(roundi(RATE*1.41))
					_friction(samples,false)
					_strike(samples,1.27,1.6,34,[126,252,576])
				&"brake", &"hinge":
					samples.resize(roundi(RATE*(0.84 if key == &"brake" else 0.74)))
					_friction(samples,key == &"brake")
			_clips[key] = PCM._wav(samples)
	_rng.seed = 3907


func cue(key: StringName, at: Vector3) -> void:
	if not MIX.has(key) or not is_visible_in_tree() or Perception.is_suppressed() \
			or not GameState.flag("scenery") or GameState.flag("reduce_motion"):
		return
	var camera := get_viewport().get_camera_3d()
	var mix: Vector2 = MIX[key]
	if not camera or camera.global_position.distance_squared_to(at) >= mix.y * mix.y:
		return
	Sfx.play_stream_at("depot_"+String(key),_clips[key],at,mix.x,mix.y,self,
			_rng.randf_range(0.963,1.036),true)


func silence() -> void:
	for child in get_children():
		if child is AudioStreamPlayer3D:
			child.stop()
			child.queue_free()


# A short contact excites the panel. Higher modes die first. The same
# blow leaves a broadband tick, brighter on metal than on the planks.
func _strike(samples: PackedFloat32Array, start: float, gain: float, decay: float, modes: Array) -> void:
	var offset := roundi(RATE*start)
	for j in modes.size():
		var w := TAU*float(modes[j])*_rng.randf_range(0.992,1.008)/RATE
		var damping := decay*(1.0+0.42*j)
		var count := mini(samples.size()-offset,ceili(7.5*RATE/damping))
		var tail := exp(-damping/RATE)
		var level := gain*_rng.randf_range(0.81,1.0)/(1.0+0.21*j)
		for i in count:
			samples[offset+i] += level*sin(w*i)
			level *= tail
	var low := 0.0
	var colour := clampf(float(modes[0])/711.0,0.25,1.0)
	for i in mini(samples.size()-offset,256):
		low = lerpf(low,_rng.randf_range(-1,1),colour)
		samples[offset+i] += low*gain*1.35*exp(-i*0.017)


# Short pressure changes, with a pause as the pencil leaves the page.
func _sheet(samples: PackedFloat32Array, writing: bool) -> void:
	samples.resize(roundi(RATE*(1.56 if writing else 0.56)))
	var high := 0.0
	var low := 0.0
	for i in samples.size():
		var t := float(i)/RATE
		var u := float(i)/samples.size()
		var noise := _rng.randf_range(-1,1)
		high = lerpf(high,noise,0.59 if writing else 0.36)
		low = lerpf(low,high,0.16 if writing else 0.068)
		var rub := 0.65+0.18*sin(38*t)+0.13*sin(71*t+1.6*sin(12*t))
		if writing:
			rub *= 0.15+0.85*absf(sin(29*t+1.09*sin(8*t)))
			rub *= 1.0-smoothstep(0.48,0.51,u)*(1.0-smoothstep(0.57,0.61,u))
		else:
			rub *= 0.2+0.8*pow(sin(11.9*t),2)
		samples[i] = (high-low)*rub*smoothstep(0.0,0.05,u)*(1-smoothstep(0.84,1.0,u))


func _scrape(samples: PackedFloat32Array) -> void:
	var grain := 0.0
	var low := 0.0
	var prior := 0.0
	var older := 0.0
	# Granular friction excites a low, damped resonance in the floor.
	for i in samples.size():
		var t := float(i)/RATE
		var pressure := smoothstep(0,0.042,t)*(1.0-smoothstep(0.41,0.61,t))
		var drag := 0.58+0.14*sin(23*t)+0.23*sin(63*t+0.8*sin(41*t))
		grain = lerpf(grain,_rng.randf_range(-1,1),0.44)
		low = lerpf(low,grain,0.067)
		var input := pressure*drag*(grain-low)
		var wood := input+1.954*prior-0.961*older
		older = prior
		prior = wood
		samples[i] = input+0.021*wood
	for j in 17:
		_strike(samples,_rng.randf_range(0.023,0.51),_rng.randf_range(0.047,0.127),197,[223,531,984])


# A brake loses its high squeal as the wheel slows. The hinge binds and
# slips in short runs, with two pins sounding just out of tune.
func _friction(samples: PackedFloat32Array, brake: bool) -> void:
	var phase := 0.0
	var hiss := 0.0
	var rough := 0.0
	for i in samples.size():
		var t := float(i)/RATE
		var u := float(i)/samples.size()
		var noise := _rng.randf_range(-1,1)
		hiss = lerpf(hiss,noise,0.38)
		rough = lerpf(rough,noise,0.015)
		var env := smoothstep(0,0.074,u)*(1.0-smoothstep(0.51,0.995,u))
		if brake:
			phase += TAU*(1680-710*u+43*sin(35*t)+183*rough)/RATE
			var squeal := sin(phase)+0.31*sin(phase*1.53)
			samples[i] = env*(0.57*hiss+0.29*noise+0.29*squeal*(1.0-smoothstep(0.29,0.67,u)))
		else:
			var stress := 0.48+0.32*sin(21*t+0.4)+0.23*sin(51*t+1.9*sin(17*t))
			phase += TAU*(408-132*u+63*sin(15*t)+232*rough)/RATE
			var rasp := sin(phase)+0.46*sin(phase*2.08)+0.30*sin(phase*3.1)
			samples[i] = env*(0.25*hiss+maxf(0.0,stress+rough)*(0.57*rasp+0.32*noise))

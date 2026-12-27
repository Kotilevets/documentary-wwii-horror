extends "res://src/rendering/depot_sounds.gd"
## Same spatial bus as the gate sentries. Measured voice envelopes (50 ms).
const Truck := preload("res://src/rendering/north_lorry.gd")
const CUES := ["north_halt","north_papers","north_forward"]
const TIMES := [2.67,6.51,22.94]
const LIPS := [[1,4,9,9,8,2,3,0],[4,7,5,1,3,9,9,9,5,8,6,2,0,0,4,8,4,6,6,2,0],[5,9,9,9,4,7,8,5,0]]
var motor: AudioStreamPlayer3D
static var _foley: Dictionary[StringName,AudioStreamWAV] = {}


func _ready() -> void:
	super()
	if _foley.is_empty():
		for id: StringName in [&"crank",&"ratchet",&"stop",&"horn"]:
			_foley[id] = _make(id)


func _make(id: StringName) -> AudioStreamWAV:
	var x := PackedFloat32Array()
	x.resize(roundi(RATE*(2.42 if id==&"ratchet" else 0.83)))
	if id==&"stop":
		_strike(x,0,0.87,18,[153,229,486,1215])
		_strike(x,0.093,0.53,54,[441,2938,4322])
	elif id==&"horn":
		for i in x.size():
			var t := float(i)/RATE
			var w := t*TAU*(361.0-6*smoothstep(0.1,0.37,t))
			x[i] = smoothstep(0,0.04,t)*(1.0-smoothstep(0.34,0.43,t))*(
					sin(w)+0.49*sin(w*1.263)+0.56*sin(2*w)+0.17*sin(3*w))
	elif id==&"crank":
		for i in 7:
			_strike(x,0.092*i,0.36,103,[437,1286,2571])
		_strike(x,0.634,1.0,41,[246,963,1503])
	else:
		for i in 15:
			var u := float(i)/14.0
			_strike(x,0.16+1.98*acos(1-2*u)/PI,0.45,62,[341,997,2648])
		var w := 0.0
		for i in x.size():
			var t := float(i)/RATE
			w += TAU*(233+56*sin(t*4.2)+12*sin(t*31))/RATE
			var load := smoothstep(0.03,0.53,t)*(1.0-smoothstep(2.03,2.38,t))
			x[i] += load*(0.104*sin(w)+0.053*sin(3.12*w)+_rng.randf_range(-0.027,0.027))
	return PCM._wav(x)


func silence() -> void:
	super()
	motor = null


func _play(key: StringName, p: Vector3, level: float, pitch := 1.0) -> void:
	Sfx.play_stream_at("north_"+String(key),_foley[key],p,level,21.0,self,pitch,true)


func horn(truck: Truck) -> void:
	_play(&"horn",truck.body.to_global(Truck.FACE),-11.0)


func advance(old: float, t: float, truck: Truck, head: MeshInstance3D, hinge: Vector3,
		paper: Vector3) -> void:
	var hood := truck.to_global(Vector3(0,0.86,-1.89))
	if t<35.12:
		if not is_instance_valid(motor):
			motor = Sfx.play_at("lorry_roll",hood,0.63,self,true)
		if is_instance_valid(motor):
			var power := smoothstep(0,0.63,t)*(1.0-smoothstep(34.15,35.10,t))
			motor.global_position = hood
			motor.volume_db = -14.5+2.67*truck.speed+linear_to_db(maxf(0.0001,power))
			motor.pitch_scale = 0.69+0.094*truck.speed+0.012*sin(t*4.3)
	elif is_instance_valid(motor):
		motor.stop()
		motor.queue_free()
		motor = null
	var mouth := 0.0
	for i in CUES.size():
		if old<TIMES[i] and t>=TIMES[i]:
			Sfx.play_at(CUES[i],head.global_position,1.0,self,true)
		var frame: float = (t-TIMES[i])*20
		var samples: Array = LIPS[i]
		var j := floori(frame)
		if j>=0 and j<samples.size()-1:
			mouth = lerpf(samples[j],samples[j+1],frame-j)/9
	preload("res://src/rendering/performance84.gd").guard_mouth(head,t,mouth)
	if old<4.96 and t>=4.96:
		cue(&"brake",hood)
	if (old<5.70 and t>=5.70) or (old<16.9 and t>=16.9):
		_play(&"crank",truck.door.global_position,-11.0)
	if (old<8.5 and t>=8.5) or (old<15.4 and t>=15.4):
		cue(&"paper",paper)
	if (old<19.7 and t>=19.7) or (old<28.9 and t>=28.9):
		_play(&"ratchet",hinge,-8.5,1.0 if t<23 else 1.04)
	if (old<22.1 and t>=22.1) or (old<31.3 and t>=31.3):
		_play(&"stop",hinge,-7.0)

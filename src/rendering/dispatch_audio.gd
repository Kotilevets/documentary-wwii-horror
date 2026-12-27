extends "res://src/rendering/depot_sounds.gd"
## Foley stays local to the moving latch, leather, boots and office door.
const LINES := ["dispatch_report","dispatch_seal","dispatch_dismiss"]
const AT := [19.93,24.49,27.23]
const ENVELOPES := [
	[1, 5, 9, 8, 9, 6, 5, 9, 9, 9, 7, 9, 9, 6, 0, 4, 7, 3, 0],
	[3, 8, 9, 5, 5, 6, 9, 9, 7, 9, 9, 7, 9, 6, 1, 4, 9, 9, 6, 4, 8, 6, 5, 8, 8, 4, 3, 0],
	[3, 9, 3, 0, 1, 4, 4, 6, 9, 7, 1, 3, 9, 5, 1, 0]]
const THRESHOLD := Vector3(-4.84,1.02,-92.46)
static var _foley: Dictionary[StringName,AudioStreamWAV] = {}


func _ready() -> void:
	super()
	if not _foley.is_empty():
		return
	var noise := PackedFloat32Array()
	noise.resize(roundi(0.47*RATE))
	_strike(noise,0.0,1.0,26,[69,115,223,295,475])
	_strike(noise,0.062,0.72,29,[79,139,227,401])
	for j in 17:
		_strike(noise,0.02+j*0.011,0.064,95,[321,763,1247,2783])
	_foley[&"thud"] = PCM._wav(noise)
	noise.fill(0)
	for j in 3:
		_strike(noise,j*0.082,1.0-0.33*j,39,[1278,2415,3731,4799])
	_foley[&"ring"] = PCM._wav(noise)
	noise.fill(0)
	var phase := 0.0
	for j in noise.size():
		var t := float(j)/RATE
		phase += TAU*(211+128*sin(t*9.4)+9*sin(t*137))/RATE
		var strain := smoothstep(0.012,0.18,t)*(1.0-smoothstep(0.21,0.39,t))
		noise[j] = strain*(_rng.randf_range(-0.15,0.15)+sin(phase)+0.4*sin(2.07*phase))
	_foley[&"hide"] = PCM._wav(noise)


func _effect(key: StringName, p: Vector3, volume: float, reach: float) -> void:
	Sfx.play_stream_at("dispatch_"+String(key),_foley[key],p,volume,reach,self,1.0,true)


func advance(old: float, t: float, man: Node3D, officer: Node3D, bag: Node3D, truck: Node3D) -> void:
	var tail: Vector3 = truck.gate.global_position
	for at: float in [0.68,2.91,3.65]:
		if old<at and t>=at:
			Sfx.play_at("step_boot_board",tail,0.54,self,true)
	if old<1.08 and t>=1.08:
		cue(&"latch",tail)
	if old<1.32 and t>=1.32:
		cue(&"hinge",tail)
	if old<2.14 and t>=2.14:
		cue(&"gate",tail)
	for at: float in [6.45,6.99]:
		if old<at and t>=at:
			Sfx.play_at("step_boot",man.global_position,0.44,self,true)
	if old<5.18 and t>=5.18:
		_effect(&"thud",man.global_position,-7,17)
	for at: float in [5.26,13.50,23.32]:
		if old<at and t>=at:
			_effect(&"ring",bag.global_position,-12,14)
	for at: float in [4.08,21.43,25.79]:
		if old<at and t>=at:
			_effect(&"hide",bag.global_position,-16,12)
	for at: float in [15.42,33.67]:
		if old<at and t>=at:
			Sfx.play_at("quarters_latch",THRESHOLD,0.82,self,true)
	for at: float in [15.62,32.06]:
		if old<at and t>=at:
			Sfx.play_at("door_creak",THRESHOLD,0.66,self,true)
	if old<33.60 and t>=33.60:
		Sfx.play_at("door_hit",THRESHOLD,0.52,self,true)
	for i in LINES.size():
		var head: MeshInstance3D = man._head if i==0 else officer._head
		if old<AT[i] and t>=AT[i]:
			Sfx.play_at(LINES[i],head.global_position,1.0,self,true)
		var frames: Array = ENVELOPES[i]
		var f: float = (t-AT[i])*20.0
		var j := floori(f)
		if j>=0 and j<frames.size()-1:
			var opening := lerpf(frames[j],frames[j+1],f-j)/9
			preload("res://src/rendering/performance84.gd").guard_mouth(head,t,opening)
		elif j>=frames.size()-1 and j<=frames.size()+2:
			preload("res://src/rendering/performance84.gd").guard_mouth(head,-.1,.0)

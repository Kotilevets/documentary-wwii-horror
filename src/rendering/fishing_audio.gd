extends Node
## River ambience, two songbirds, the cast, the quill's plop and the room
## are all local to this memory and follow the World volume slider.
const Stream := preload("res://src/rendering/ferry_audio.gd")
const Stove := preload("res://src/rendering/dugout_audio.gd")
const PCM := preload("res://src/rendering/mess_sounds.gd")
const RATE := PCM.RATE
# Mouth opening sampled every 50 ms from the father's final Vorbis files.
const ENVELOPE := {
	1: [0,0,78,100,25,20,66,53,98,54,22,84,45,33,61,100,70,78,42,45,51,0,40,48,15,7,0,0,0,0,0,0,0,0,27,62,53,100,100,100,70,92,87,59,21,50,75,53,100,100,96,37,0,0,45,46,45,59,61,80,50,25,52,35,30,22,7,0,0,0,0,0,0,0,0,0,0,0,0,0],
	2: [0,10,37,16,100,100,78,68,33,17,63,93,78,31,6,0,0,0,0,0,0,0,36,100,44,0,25,100,95,100,12,70,84,42,46,88,67,59,96,89,55,64,100,87,20,7,20,78,24,21,49,51,45,57,100,77,38,14,6,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],
	4: [0,0,7,55,100,86,49,21,11,0,0,0,0,0,0,0,0,0,0,0,0,32,51,73,76,11,11,40,100,100,78,81,100,58,9,0,27,100,85,37,23,8,0,0,0,0],
	6: [0,42,88,100,86,97,100,81,56,20,34,58,42,16,6,0,0,0,0,0,0,0,0,83,100,44,14,0,93,58,78,95,96,27,12,9,50,100,53,0,13,0,0,0,0,0,0,0],
	8: [0,0,54,100,45,58,100,100,61,34,8,0,0,0,0,0,0,0,0,0,14,67,39,30,100,63,8,76,99,99,60,31,38,76,59,94,68,64,60,76,68,17,79,100,93,100,64,42,41,39,33,23,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
}
var river := Stream.new()
var voice := AudioStreamPlayer.new()
var birds := AudioStreamPlayer.new()
var fire := AudioStreamPlayer.new()
var played: Array[int] = []
var stopped := false
var _fx: Array[AudioStreamPlayer] = []
var _slot := 0
static var _clips := {}


func _ready() -> void:
	add_child(river)
	for p in [voice,fire,birds]:
		add_child(p)
		p.bus = Sfx.WORLD_BUS
	for i in 4:
		var p := AudioStreamPlayer.new()
		add_child(p)
		p.bus = Sfx.WORLD_BUS
		_fx.append(p)
	if _clips.is_empty():
		_clips[&"birds"] = _song()
		for id in [&"line",&"float",&"fish",&"drop",&"bite"]:
			_clips[id] = _splash(id)
	birds.volume_linear = 0.
	birds.stream = _clips[&"birds"]
	birds.play()
	fire.volume_linear = 0.
	fire.stream = Stove._clip(&"fire")
	fire.play()


func say(index: int, id: String, offset: float) -> void:
	if stopped:
		return
	var stream := Sfx.stream_for(id)
	if stream:
		voice.stream = stream
		voice.volume_db = Sfx.volume_of(id)
		voice.play(offset)
		played.append(index)


func cue(id: StringName) -> void:
	if stopped:
		return
	var p := _fx[_slot]
	_slot = (_slot+1)%_fx.size()
	p.stream = _clips[id]
	p.volume_db = {&"line":-16.,&"float":-13.,&"fish":-13.,&"drop":-16.,&"bite":-13.}[id]
	p.play()


func sample(t: float, room: float, fade: float, speaking: bool) -> void:
	if stopped:
		return
	var level := (1.-fade)*(.68 if speaking else 1.)
	var outside := level*(1.-room)
	river.sample(t,0.,0.,0.,1.-outside*.62)
	birds.volume_linear = outside*db_to_linear(-19.)
	fire.volume_linear = level*room*db_to_linear(-22.)


static func mouth(index: int, elapsed: float) -> float:
	if not ENVELOPE.has(index) or elapsed<0.:
		return 0.
	var shape: Array = ENVELOPE[index]
	var f := maxf(0.,elapsed*20.-.5)
	var i := floori(f)
	return lerpf(shape[i],shape[i+1],f-i)/100. if i+1<shape.size() else 0.


func stop() -> void:
	stopped = true
	river.stop()
	voice.stop()
	birds.stop()
	fire.stop()
	for p in _fx:
		p.stop()


static func _splash(id: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4561
	var length: float = {&"line":.42,&"float":.55,&"fish":1.46,&"drop":1.03,&"bite":.32}[id]
	var samples := PackedFloat32Array()
	samples.resize(int(length*RATE))
	var body := 0.
	var air := 0.
	var pop := 0.
	var hz := 1.
	var phase := 0.
	for i in samples.size():
		var t := float(i)/RATE
		var u := t/length
		var n := rng.randf_range(-1,1)
		body += (n-body)*.12
		air += (n-air)*.52
		var edge := smoothstep(0.,.012,t)*(1.-smoothstep(.8,1.,u))
		if id==&"line":
			samples[i] = ((air-body)+sin(3900.*t-2700.*t*t)*.026)*pow(sin(u*PI),2.)*edge
		elif id==&"bite":
			samples[i] = (sin(t*TAU*(525.+1132.*t))+.32*body)*exp(-20.*t)*edge
		else:
			if rng.randf()<.0042:
				pop = rng.randf_range(.34,.86)
				hz = rng.randf_range(260.,1280.)
			pop *= .983
			phase += hz*TAU/RATE
			var press := exp(-u*4.1)
			if id==&"fish":
				press += .84*exp(-absf(t-.38)*13.)+.47*exp(-absf(t-.72)*18.)
			elif id==&"drop":
				press += .65*exp(-absf(t-.16)*7.)
			var pitch := 344. if id==&"float" else 158.
			var strike := sin(TAU*(pitch+510.*t)*t)*exp(-26.*t)
			samples[i] = edge*((1.3*body+.47*air+pop*sin(phase))*press+.52*strike)
	return PCM._wav(samples)


static func _song() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(13.43*RATE))
	# Unequal answers from the willow and the far side of the stream.
	for phrase: Vector3 in [Vector3(.49,2390,4),Vector3(2.34,1730,2),Vector3(5.21,2450,6),
			Vector3(8.77,1860,3),Vector3(9.89,2420,3),Vector3(12.12,1770,2)]:
		for j in int(phrase.z):
			var index := int(RATE*(phrase.x+.202*j+.02*sin(j*7.)))
			var n := int(RATE*(.178-.015*(j%4)))
			var phase := 0.
			for i in n:
				var u := float(i)/n
				var hz := phrase.y*(1.+.13*sin(5.*u+.62*j)-.107*u+.032*sin(u*31.))
				phase += TAU*hz/RATE
				var a := .37 if phrase.y<2100 else .77
				samples[index+i] += a*pow(sin(PI*u),2.)*(sin(phase)+.08*sin(2.*phase))
	var stream := PCM._wav(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples.size()
	return stream

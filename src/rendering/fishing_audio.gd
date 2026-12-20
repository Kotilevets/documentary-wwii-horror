extends Node
## River ambience, two songbirds, the cast, the quill's plop and the room
## are all local to this memory and follow the World volume slider.
const Stream := preload("res://src/rendering/ferry_audio.gd")
const Stove := preload("res://src/rendering/dugout_audio.gd")
const PCM := preload("res://src/rendering/mess_sounds.gd")
const RATE := PCM.RATE
# Mouth opening sampled every 50 ms from the father's final Vorbis files.
const ENVELOPE := {
	1: [0,21,99,100,30,11,51,29,72,56,21,40,28,24,53,98,57,62,25,13,5,12,40,53,37,23,11,0,0,0,0,0,0,0,37,25,36,71,59,35,46,29,9,57,28,21,72,65,52,36,12,4,0,0,0,10,8,0,14,79,66,18,12,25,81,86,62,28,31,63,40,37,32,18,10,0,0,0,0,0],
	2: [0,0,30,28,14,38,100,96,56,15,10,40,60,57,55,41,29,13,7,0,0,0,0,0,0,0,3,23,63,42,18,5,0,34,42,58,29,27,50,19,13,27,53,40,17,60,53,23,24,42,44,38,9,5,0,0,0,0,31,98,72,21,7,19,65,21,19,13,60,61,52,44,33,17,5,0,0,0,0],
	4: [0,0,0,0,0,78,83,69,41,34,20,7,2,0,0,0,0,0,0,21,69,79,59,21,20,5,60,100,96,84,83,91,30,14,10,49,63,57,33,24,8,0,0,0,0],
	6: [0,5,60,65,37,45,64,87,66,15,6,17,45,43,28,14,10,4,0,0,0,0,3,48,100,70,19,9,3,54,50,55,75,45,21,11,33,54,55,40,16,9,2,0,0,0,0,0],
	8: [0,26,62,72,48,26,77,99,100,98,66,37,29,21,9,7,1,0,0,0,0,0,0,0,0,39,37,10,27,78,71,31,14,5,8,56,57,52,25,17,14,33,41,15,44,37,43,47,47,61,58,19,15,63,50,55,46,37,32,34,17,5,1,12,13,2,0,0,0,0,0]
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

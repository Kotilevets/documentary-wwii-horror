extends Node
## Short sounds local to the room. A pair of blown notes is answered by
## small footsteps outside. The whistle is synthesised once, on load.
const PCM := preload("res://src/rendering/mess_sounds.gd")
const Stove := preload("res://src/rendering/dugout_audio.gd")
const Morning := preload("res://src/rendering/morning_audio.gd")
const ENVELOPE := {
	1:[0,0,0,0,0,0,45,45,47,15,33,69,96,85,38,49,32,39,51,44,22,5,0,0,0,0,0,0,35,53,100,99,28,22,82,79,23,12,1,0,0,0,0],
	2:[0,1,8,40,92,100,42,21,51,75,59,51,39,26,13,5,0,0,0,0,12,47,61,69,61,20,12,65,56,14,8,27,98,79,57,27,14,3,0,0,0,0],
	3:[0,0,0,1,0,18,100,81,24,6,7,53,95,92,38,14,20,71,84,63,47,58,35,33,54,53,33,24,8,0,0,0,0,0,0,34,59,91,70,15,60,31,35,77,83,49,17,18,49,70,27,58,19,5,42,35,8,11,30,12,1,3,0,0,0,0,0,0],
	5:[1,49,76,100,38,92,80,43,13,6,30,40,30,24,5,0,0,0,0,0,0,95,97,25,52,75,50,80,85,53,62,67,16,5,2,38,45,38,27,6,0,0,0,0,0,0,7,75,63,17,5,42,80,52,20,6,55,37,21,50,41,32,24,9,0,0,0,0,0],
	6:[0,19,29,25,71,46,16,39,47,28,83,29,13,27,87,84,74,68,51,60,27,77,100,23,14,20,98,82,53,61,59,28,12,24,72,22,17,11,58,81,29,50,78,87,73,22,17,7,2,0,0,0,11,31,50,62,17,77,78,20,10,70,40,20,13,52,50,35,31,30,18,7,0,0,0,0,0],
	7:[0,32,59,100,44,13,8,67,46,58,54,44,52,18,5,42,57,33,36,33,73,62,41,32,16,0,0,0,0,0,0,0,0,0,15,89,82,53,53,73,17,8,57,53,9,8,1,70,96,86,89,43,57,70,88,32,12,8,37,54,52,25,6,0,0,0,0,0,0,0,0],
	8:[0,45,77,23,11,50,75,23,8,30,61,50,55,51,76,54,15,61,48,24,89,98,92,84,18,11,8,47,33,46,49,11,37,54,27,23,36,46,33,29,13,5,0,0,0,0,0,21,40,44,79,69,62,100,72,94,78,27,76,88,31,90,66,15,8,21,42,33,19,6,0,0,0,0,0],
	9:[0,66,100,55,58,65,36,17,27,72,79,47,98,66,16,12,77,57,60,18,65,21,16,43,68,71,35,59,54,38,12,40,34,19,4,0,0,0,0,0,0,56,84,54,26,74,62,65,49,35,80,84,31,14,63,32,47,39,26,16,3,0,0,0,0,0,25,93,60,20,57,57,96,79,60,19,32,83,28,10,5,30,48,39,33,12,0,0,0,0,0],
	10:[0,61,69,18,60,80,16,6,6,54,47,37,67,92,75,23,47,95,100,100,28,54,51,41,78,85,53,13,37,76,97,87,40,30,69,55,26,39,81,84,36,8,2,76,82,26,20,17,18,39,52,34,7,0,0,0,0,0,0],
	11:[0,39,84,81,89,47,22,25,54,77,63,29,56,81,64,52,39,69,99,100,38,18,3,3,56,72,47,56,53,64,21,8,47,27,11,28,58,37,23,11,3,25,35,27,14,5,0,0,0,0,0,30,39,69,66,42,10,9,0,25,100,79,81,53,21,52,76,28,86,33,24,62,41,45,69,20,8,17,57,61,50,44,30,14,8,2,0,0,0,0,0],
	12:[0,37,73,40,9,1,39,98,44,65,100,81,51,17,9,32,83,61,41,9,27,29,7,24,72,38,25,13,7,30,36,17,7,0,0,0,0,0,25,65,26,25,88,91,79,42,48,59,37,26,4,75,40,11,8,38,70,82,89,44,53,10,2,6,46,35,21,29,39,43,27,35,43,29,13,0,0,0,0,0],
	13:[0,37,58,47,31,9,28,34,9,2,15,66,31,72,19,6,11,95,87,49,70,41,70,30,78,89,66,39,69,24,8,29,7,23,63,100,65,38,11,38,61,43,76,75,72,20,17,100,92,32,14,15,48,52,54,29,6,0,0,0,0,0,0,0],
	14:[0,49,55,46,54,95,82,23,63,79,75,52,77,45,86,97,55,14,2,16,86,87,46,60,100,95,62,83,32,39,60,23,12,43,53,46,46,31,4,0,0,0,0,0,0],
	16:[0,32,20,10,35,80,97,35,11,3,24,49,39,59,66,18,65,52,47,25,28,38,23,5,0,0,0,0,0,0,47,100,88,56,17,6,2,56,61,80,64,60,26,10,5,49,60,54,22,10,0,0,0,0,0,0],
	18:[0,61,71,27,54,85,53,18,10,75,93,52,21,6,45,52,54,48,45,20,11,0,0,0,0,0,0,59,94,59,22,8,27,100,91,42,11,60,48,27,66,67,30,28,43,38,11,2,0,0,0,0,0,0]
}
const LEVEL := {&"knock":-12.,&"steps":-18.,&"drips":-19.,&"wrap":-17.,&"rest":-16.,
		&"cloth":-18.,&"flute":-12.,&"run":-15.}
static var _cache := {}
var voice := AudioStreamPlayer.new()
var hearth := AudioStreamPlayer.new()
var foley := AudioStreamPlayer.new()
var played: Array[int] = []
var marks: Array[StringName] = []
var stopped := false


func _ready() -> void:
	for p in [voice,hearth,foley]:
		add_child(p)
		p.bus = Sfx.WORLD_BUS
	if _cache.is_empty():
		_cache[&"rest"] = Stove._clip(&"settle")
		_cache[&"cloth"] = Morning._sound(&"cloth")
		_cache[&"wrap"] = Stove._clip(&"sheet")
		for id in [&"knock",&"steps",&"drips",&"flute",&"run"]:
			_cache[id] = _sound(id)
	hearth.stream = Stove._clip(&"fire")
	hearth.volume_linear = 0.
	hearth.play()


func say(index: int, clip: String, offset: float) -> void:
	if stopped:
		return
	var stream := Sfx.stream_for(clip)
	if stream:
		voice.stream = stream
		voice.volume_db = Sfx.volume_of(clip)
		voice.play(offset)
		played.append(index)


func cue(id: StringName) -> void:
	if stopped:
		return
	foley.stream = _cache[id]
	foley.volume_db = LEVEL[id]
	foley.play()
	marks.append(id)


func stop() -> void:
	stopped = true
	for p in [voice,foley,hearth]:
		p.stop()


static func mouth(index: int, elapsed: float) -> float:
	if not ENVELOPE.has(index) or elapsed<0.:
		return 0.
	var shape: Array = ENVELOPE[index]
	var f := maxf(0.,elapsed*20.-.5)
	var i := floori(f)
	return lerpf(shape[i],shape[i+1],f-i)/100. if i+1<shape.size() else 0.


static func _sound(id: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19772
	var duration: float = {&"knock":.73,&"steps":3.39,&"drips":1.35,&"flute":1.43,&"run":1.93}[id]
	var wave := PackedFloat32Array()
	wave.resize(roundi(PCM.RATE*duration))
	var air := 0.
	var low := 0.
	var phase := 0.
	for i in wave.size():
		var t := float(i)/PCM.RATE
		var n := rng.randf_range(-1.,1.)
		air += .41*(n-air)
		low += .037*(n-low)
		var x := 0.
		match id:
			&"flute":
				var second := t>=.53
				var a := t-.53 if second else t
				var life := .69 if second else .43
				var push := smoothstep(0.,.059,a)*(1.-smoothstep(life-.13,life,a))
				var hz := (992. if second else 1319.)*(.93+.071*push+.005*sin(30.*a)+.004*n)
				phase += TAU*hz/PCM.RATE
				x = (sin(phase)+.115*sin(phase*2.)+.052*sin(phase*3.))*push
				x += .56*(air-low)*smoothstep(0.,.02,a)*(1.-smoothstep(life-.18,life+.07,a))
			&"drips":
				var a := fposmod(t,.47)
				x = (sin(a*TAU*(615.+1837.*a))+.58*air)*exp(-a*34.)*smoothstep(0.,.006,a)
			_:
				var stride := .272 if id==&"knock" else (.831 if id==&"steps" else .237)
				var a := fposmod(t,stride)
				var step := floorf(t/stride)
				var h := 148. if id==&"knock" else 84.
				h += sin(5.*step)*5.
				x = sin(TAU*h*a)+.47*sin(TAU*2.56*h*a)+air*.61+low*2.74
				x *= exp(-a*22.)*smoothstep(0.,.007,a)
				x += low*exp(-absf(a-.099)*16.)
				if id==&"knock" and step>1.:
					x = 0.
				elif id!=&"knock":
					x *= (.31+.69*t/duration)*(.91+.09*cos(step*PI))
		wave[i] = x*smoothstep(0.,.013,minf(t,duration-t))
	if id==&"flute":
		for i in range(int(PCM.RATE*.104),wave.size()):
			wave[i] += .11*wave[i-int(PCM.RATE*.104)]
	return PCM._wav(wave)

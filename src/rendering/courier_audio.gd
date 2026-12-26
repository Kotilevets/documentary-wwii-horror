extends Node
## Short sounds local to the room. A pair of blown notes is answered by
## small footsteps outside. The whistle is synthesised once, on load.
const PCM := preload("res://src/rendering/mess_sounds.gd")
const Stove := preload("res://src/rendering/dugout_audio.gd")
const Morning := preload("res://src/rendering/morning_audio.gd")
const ENVELOPE := {
	1:[0,0,0,12,80,42,81,14,33,97,100,100,78,87,42,12,54,100,92,24,7,0,0,0,0,0,0,0,0,14,44,79,100,79,27,31,36,20,10,0,0,0,0],
	2:[0,0,15,19,19,97,100,65,16,36,62,43,29,11,0,0,0,0,0,0,0,0,0,19,34,61,23,25,100,100,15,11,31,100,80,31,20,8,0,0,0,0],
	3:[0,0,14,18,100,92,20,24,57,100,100,43,16,0,49,91,100,65,71,61,26,37,66,52,34,12,0,0,0,0,0,0,0,0,0,0,8,55,100,100,24,18,65,46,36,79,92,92,33,26,76,46,63,61,9,39,98,55,44,33,45,0,9,0,0,0,0,0],
	5:[0,0,46,77,96,70,100,100,66,50,32,50,32,6,0,0,0,0,0,0,69,100,37,78,100,75,95,69,76,94,43,42,18,56,80,42,23,0,0,0,0,0,0,0,0,41,96,26,0,20,100,73,21,14,58,98,76,63,100,84,50,22,0,0,0,0,0,0,0],
	6:[7,33,97,87,11,10,40,100,41,60,100,17,0,32,100,100,78,99,73,59,73,61,25,100,77,6,40,100,96,53,57,77,74,38,0,59,85,11,0,18,48,98,90,15,67,81,93,84,9,8,0,8,28,49,60,20,79,99,80,8,46,100,60,18,11,28,59,50,32,26,19,16,0,0,0,0,0],
	7:[0,28,59,100,97,20,36,75,84,100,100,91,88,85,21,8,34,74,42,19,20,84,100,100,66,25,0,0,0,0,0,0,0,0,0,0,7,52,100,90,75,74,59,24,60,35,7,0,67,99,58,69,50,54,41,12,53,84,64,16,0,53,78,54,11,7,0,0,0,0,0],
	8:[0,0,51,69,17,74,100,20,27,100,86,72,71,97,30,55,90,75,100,82,100,41,7,38,71,50,46,24,52,75,35,38,60,43,24,0,0,0,0,0,0,0,0,0,0,41,71,56,91,96,100,88,48,85,100,56,99,80,53,28,28,51,37,14,0,0,0,0,0,0,0,0,0,0,0],
	9:[0,56,100,100,90,100,63,11,30,100,100,94,100,61,42,45,100,73,90,22,8,78,35,23,51,93,75,22,82,100,53,23,26,33,15,0,0,0,0,0,0,0,0,0,0,51,73,36,68,92,89,81,72,100,68,23,31,44,38,22,0,0,0,0,0,0,0,0,0,0,17,64,57,10,56,75,78,28,50,72,72,35,29,13,47,33,12,0,0,0,0],
	10:[0,0,72,94,47,91,100,40,30,44,59,71,85,100,96,45,75,100,100,28,85,92,86,56,13,17,71,100,93,27,49,62,48,23,50,69,50,24,28,56,27,17,30,50,57,42,15,0,0,0,0,0,0,0,0,0,0,0,0],
	11:[0,41,100,91,100,73,25,14,50,92,86,19,49,100,100,100,72,100,100,71,6,6,17,84,77,43,69,58,70,29,7,43,75,9,12,56,53,34,0,6,30,32,19,8,0,0,0,0,0,0,0,20,39,61,56,47,8,10,0,71,100,73,83,80,0,60,71,19,68,19,37,48,50,13,35,47,9,6,6,17,58,57,45,40,24,7,8,0,0,0,0],
	12:[0,25,80,22,10,14,100,91,23,90,100,100,20,30,82,100,78,79,61,9,29,89,29,0,53,67,51,21,0,30,51,31,12,0,0,0,0,0,0,0,9,61,41,17,100,100,72,59,83,60,61,16,71,81,10,6,23,74,100,76,55,43,7,7,32,61,37,12,30,36,52,44,28,35,24,12,0,0,0,0],
	13:[0,0,50,96,87,37,38,92,100,50,12,74,100,49,100,60,14,75,100,79,76,81,100,52,42,98,100,95,51,48,46,18,37,41,7,14,50,89,68,49,49,42,59,66,70,73,28,51,77,78,20,16,29,43,45,29,13,9,0,0,0,0,0,0],
	14:[0,0,38,95,100,52,37,100,100,75,73,61,71,100,92,23,12,55,100,72,64,75,96,76,68,83,46,58,70,21,22,72,52,45,28,6,0,0,0,0,0,0,0,0,0],
	16:[0,0,85,55,12,88,100,67,24,63,80,100,100,81,100,98,61,72,27,49,55,29,6,0,0,0,0,0,0,0,0,0,82,95,33,14,21,83,100,93,57,62,22,19,0,36,100,81,8,7,0,0,0,0,0,0],
	18:[0,0,66,46,31,77,25,17,49,100,100,43,13,24,48,35,7,0,0,0,0,0,0,0,28,69,73,44,13,66,100,74,38,35,100,60,51,100,79,68,62,59,0,7,0,0,0,0,0,0,0,0,0,0]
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

extends Node
## The sentry and the first reply were recorded from the other side of
## the door. All voices, the hearth and foley share the World slider.
const PCM := preload("res://src/rendering/mess_sounds.gd")
const Stove := preload("res://src/rendering/dugout_audio.gd")
const ENVELOPE := {
	3:[0,62,89,29,15,10,44,76,87,66,16,12,59,69,27,15,22,91,100,80,59,68,43,25,13,6,0,0,0,0,0],
	4:[0,23,75,95,67,28,87,44,21,7,11,54,90,99,34,9,3,3,86,100,63,21,20,27,49,88,79,54,33,26,19,4,0,0,0,0,0],
	5:[0,36,54,81,50,13,4,1,27,66,77,72,25,31,25,12,4,11,52,43,14,9,17,87,100,95,84,77,65,62,58,38,29,22,11,5,0,0,0,0,0],
	8:[0,19,29,10,3,2,76,100,88,40,13,20,26,17,70,100,65,19,10,57,74,35,19,31,45,31,13,5,3,0,0,0,0,0,0],
	10:[0,44,75,38,20,46,100,44,19,25,91,99,51,42,53,69,69,66,47,39,20,13,2,0,0,0,0,0,0,0,0,0,0,18,28,58,81,45,45,44,12,44,55,25,77,57,35,46,34,12,3,34,39,13,8,3,32,33,24,9,1,0,0,0,0,0],
	12:[0,35,50,27,17,18,39,100,91,45,63,65,78,25,17,9,4,0,0,0,0,0,0]
}
const LEVEL := {&"cloth":-18.,&"bench":-18.,&"bread":-14.,&"lay":-21.}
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
		for id: StringName in LEVEL:
			_cache[id] = Stove._clip(&"settle") if id==&"lay" else _sound(id)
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
	rng.seed = 3881
	var duration: float = {&"cloth":1.36,&"bench":1.12,&"bread":.82}[id]
	var wave := PackedFloat32Array()
	wave.resize(roundi(PCM.RATE*duration))
	var low := 0.
	var mid := 0.
	var high := 0.
	var pulse := 0.
	var phase := 0.
	for i in wave.size():
		var t := float(i)/PCM.RATE
		var n := rng.randf_range(-1.,1.)
		low += .036*(n-low)
		mid += .21*(n-mid)
		high += .72*(n-high)
		var u := t/duration
		var x := 0.
		match id:
			&"cloth":
				var rub := exp(-absf(u-.23)*9.)+.78*exp(-absf(u-.62)*6.)
				x = (mid-.65*low+.079*high)*rub*(1.+.1*cos(160.*t))
			&"bench":
				var shift := exp(-pow((u-.35)*5.,2.))
				phase += TAU*(128.+62.*shift+4.*sin(t*72.))/PCM.RATE
				x = (sin(phase)+.33*sin(3.02*phase)+mid*3.)*shift*(.24+.07*sin(62.*t))
				x += (low*4.+sin(93.*t*TAU))*exp(-absf(u-.78)*28.)
			&"bread":
				if rng.randf()<.0037:
					pulse = rng.randf_range(.17,1.)
				pulse *= .966
				var crust := exp(-absf(u-.26)*12.)+.74*exp(-absf(u-.53)*16.)
				x = (high*maxf(.12,pulse)+mid*.31)*crust+mid*.07
		wave[i] = x*smoothstep(0.,.014,minf(t,duration-t))
	return PCM._wav(wave)

extends Node
## The sentry and the first reply were recorded from the other side of
## the door. All voices, the hearth and foley share the World slider.
const PCM := preload("res://src/rendering/mess_sounds.gd")
const Stove := preload("res://src/rendering/dugout_audio.gd")
const ENVELOPE := {
	3:[0,53,91,100,24,8,8,53,87,97,86,28,8,9,99,70,6,15,81,100,100,63,54,26,12,0,0,0,0,0,0],
	4:[0,13,100,71,74,100,42,9,0,37,61,78,94,88,37,0,0,6,49,100,100,60,16,18,29,37,74,72,49,30,15,0,0,0,0,0,0],
	5:[0,17,45,83,58,7,0,9,100,100,100,40,58,77,19,15,7,12,67,87,13,13,68,100,92,79,68,39,21,11,0,0,0,0,0,0,0,0,0,0,0],
	8:[0,0,34,29,18,8,9,100,100,94,57,19,16,68,26,87,100,99,56,8,25,45,64,59,18,7,31,32,17,0,0,0,0,0,0],
	10:[0,10,100,47,7,100,53,16,16,90,68,19,38,63,52,34,12,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,11,14,85,100,93,90,83,13,77,100,40,100,100,72,83,47,13,6,41,92,37,32,28,41,59,36,13,0,0,0,0,0],
	12:[0,57,90,59,58,50,50,100,100,88,79,68,91,58,0,10,9,0,0,0,0,0,0]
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

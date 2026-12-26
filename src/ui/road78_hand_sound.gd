extends RefCounted
## Small objects heard at arm's length. Separate mono stream for the
## passing carriages, so that a tap can sound over the wheel joints.
const RATE := 16000
static var cache := {}


static func get_tone(kind: String) -> AudioStreamWAV:
	if cache.has(kind):
		return cache[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	var length := RATE*7 if kind=="train" else int(RATE*.39)
	var data := PackedByteArray()
	data.resize(length*2)
	var low := 0.
	var wind := 0.
	for i in length:
		var t := i/float(RATE)
		var noise := rng.randf_range(-1.,1.)
		low += (noise-low)*.34
		wind += (low-wind)*.065
		var phase := TAU*t
		var value := 0.
		match kind:
			"train":
				var wheel := fmod(t,.61)
				var u := wheel if wheel<.165 else wheel-.165
				var rumble := 1.1*wind+sin(phase*52.)*.09+sin(phase*74.)*.065
				var joint := (low+sin(u*TAU*193.)*.4)*exp(-u*30.)
				var squeal := sin(phase*797.+3.*cos(phase*1.5))*.07*pow(sin(phase*.5),4.)
				value = (rumble+joint+squeal)*smoothstep(0.,.29,t)*smoothstep(0.,.61,7.-t)
			"voices":
				value = (sin(phase*387.)*.58+sin(phase*814.)*.28)*exp(-t*27.)
				value += noise*.51*exp(-t*145.)+sin(phase*184.)*exp(-t*52.)*.35
			"keys":
				var u := maxf(t-.052,0.)
				value = (sin(phase*1960.)*.31+sin(phase*2673.)*.28+noise*.16)*exp(-t*14.)
				value += (sin(TAU*2442.*u)+sin(TAU*1143.*u))*.22*exp(-u*18.)
			"water":
				var u := fmod(t,.082)
				value = (low*.64+sin(TAU*u*(350.+2300.*u))*.48*exp(-u*38.))*sin(PI*t/.39)
			_:
				value = (low*.61+sin(phase*286.)*.5+sin(phase*740.)*.34)*exp(-t*25.)
		data.encode_s16(i*2,roundi(clampf(value,-1.,1.)*29800.))
	stream.data = data
	cache[kind] = stream
	return stream

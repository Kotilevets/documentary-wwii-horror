extends RefCounted
## Close sounds at the ground, kept on the same local bus as the boy's voice.
const CampAudio := preload("res://src/rendering/camp_audio.gd")
const Cloth := preload("res://src/rendering/morning_audio.gd")
const Tin := preload("res://src/rendering/dugout_audio.gd")
const PCM := preload("res://src/rendering/mess_sounds.gd")
const LEVEL := {"dirt":-15.,"cover":-17.,"water":-14.,"stick":-16.,"cup":-19.,"pip":-24.,"cloth":-17.}
static var _cache := {}


static func play(sound: CampAudio, key: String) -> void:
	if sound.stopped:
		return
	if not _cache.has(key):
		match key:
			"cloth": _cache[key] = Cloth._sound(&"cloth")
			"cup": _cache[key] = Tin._clip(&"enamel")
			_: _cache[key] = _earth(key)
	sound.foley.stream = _cache[key]
	sound.foley.volume_db = LEVEL[key]
	sound.foley.play()
	sound.left = 1.53 if key=="water" else .85
	sound.caption = key


static func _earth(key: String) -> AudioStreamWAV:
	var length := 1.59 if key=="water" else .74
	var wave := PackedFloat32Array()
	wave.resize(roundi(PCM.RATE*length))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5502+key.length()
	var rough := 0.
	var soft := 0.
	var water := key=="water"
	var decay := 53. if key=="pip" else 15.
	for i in wave.size():
		var t := float(i)/PCM.RATE
		var noise := rng.randf_range(-1.,1.)
		rough += (.41 if water else .21)*(noise-rough)
		soft += .067*(rough-soft)
		var rub := soft+.27*rough
		var envelope := smoothstep(0.,.07,t)*(1.-smoothstep(.24,.69,t))
		if water:
			var flow := smoothstep(0.,.21,t)*(1.-smoothstep(1.09,1.52,t))
			wave[i] = (rough-soft)*.26*flow
		elif key in ["pip","stick"]:
			var tone := 827. if key=="pip" else 182.
			wave[i] = (.17*sin(TAU*t*tone)+rub)*exp(-t*decay)*smoothstep(0.,.004,t)
		else:
			var bite := .32*sin(t*TAU*(8.+.8*sin(t*7.)))
			wave[i] = rub*envelope*(.73+bite)
			if key=="dirt":
				wave[i] += .32*exp(-17.*t)*sin(TAU*(122.-62.*t)*t)
	# Separate impacts give the stream an uneven end as the last drops fall.
	for j in (104 if water else (32 if key in ["cover","dirt"] else 0)):
		var sec := rng.randf_range(.04,1.36 if water else .55)
		var start := int(sec*PCM.RATE)
		var hz := rng.randf_range(420.,1700.)
		var gain := rng.randf_range(.025,.105)
		for n in 600:
			var t := float(n)/PCM.RATE
			var pitch := hz*(1.+t*9. if water else 1.)
			wave[start+n] += gain*sin(TAU*pitch*t)*exp(-124.*t)
	return PCM._wav(wave)

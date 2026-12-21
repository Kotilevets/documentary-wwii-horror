extends RefCounted
## Reuse the local world bus. A spoon against enamel, a thin double puff
## of air and the bench creak are not part of the narrator's soundtrack.
const Morning := preload("res://src/rendering/morning_audio.gd")
const Stove := preload("res://src/rendering/dugout_audio.gd")
const PCM := preload("res://src/rendering/mess_sounds.gd")
const CampAudio := preload("res://src/rendering/camp_audio.gd")
const CUES := {"lifted":-16.,"wood":-17.,"seat":-19.,"cool":-20.,"tuck":-22.}
static var _cache := {}


static func cue(sound: CampAudio, key: String) -> void:
	if sound.stopped:
		return
	if not _cache.has(key):
		match key:
			"lifted": _cache[key] = Stove._clip(&"enamel")
			"seat": _cache[key] = Morning._sound(&"bench")
			"tuck": _cache[key] = Morning._sound(&"cloth")
			_: _cache[key] = _kitchen(key=="wood")
	sound.foley.stream = _cache[key]
	sound.foley.volume_db = CUES[key]
	sound.foley.play()
	sound.left = .86
	sound.caption = key


static func _kitchen(spoon: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5414
	var waves := PackedFloat32Array()
	waves.resize(roundi(PCM.RATE*(.39 if spoon else .91)))
	var air := 0.
	var soft := 0.
	for i in waves.size():
		var t := float(i)/PCM.RATE
		var noise := rng.randf_range(-1.,1.)
		air += .37*(noise-air)
		soft += .09*(air-soft)
		if spoon:
			var ring := sin(t*TAU*1160.)+.64*sin(t*TAU*2258.)
			var tap := sin(t*TAU*604.)+.45*air
			waves[i] = (ring*.51*exp(-24.*t)+tap*exp(-77.*t))*smoothstep(0.,.002,t)
		else:
			var v := t if t<.46 else t-.46
			var puff := smoothstep(.01,.12,v)*(1.-smoothstep(.16,.416,v))
			waves[i] = (air-soft)*puff*(.79 if t<.46 else 1.)
	return PCM._wav(waves)

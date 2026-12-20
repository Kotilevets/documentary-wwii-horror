extends Node3D
## Render once per kitchen, before the first cue. Keep wordless chatter
## out of the story voice slots and the player noise system.
const RATE := 16000
# Peak trim (dB), audible radius (m).
const MIX := {
	&"scoop": Vector2(-9.0, 12.0),
	&"pour": Vector2(-7.0, 13.0),
	&"tin": Vector2(-9.0, 14.0),
	&"spoon": Vector2(-13.0, 11.0),
	&"talk": Vector2(-9.0, 16.0),
}
var _sounds: Dictionary[StringName, AudioStreamWAV] = {}
var _voices: Array[AudioStreamWAV] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 3717
	_sounds[&"scoop"] = _liquid(false)
	_sounds[&"pour"] = _liquid(true)
	_sounds[&"tin"] = _metal(false)
	_sounds[&"spoon"] = _metal(true)
	for line in LINES:
		_voices.append(_murmur(line))


func cue(key: StringName, at: Vector3, id: int = 0) -> void:
	if not MIX.has(key) or not is_visible_in_tree() or Perception.is_suppressed() \
			or not GameState.flag("scenery") or GameState.flag("reduce_motion"):
		return
	var ear := get_viewport().get_camera_3d()
	var mix: Vector2 = MIX[key]
	if not ear or ear.global_position.distance_squared_to(at) >= mix.y * mix.y:
		return
	var voice := key == &"talk"
	var source := _voices[posmod(id, _voices.size())] if voice else _sounds[key]
	var pitch := 1.0 if voice else _rng.randf_range(0.963, 1.035)
	Sfx.play_stream_at("kitchen_" + String(key), source, at, mix.x, mix.y, self, pitch)


func silence() -> void:
	for child in get_children():
		if child is AudioStreamPlayer3D:
			child.stop()
			child.queue_free()


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.0001
	for value in samples:
		peak = maxf(peak, absf(value))
	var pcm := PackedByteArray()
	pcm.resize(2*samples.size())
	for i in samples.size():
		pcm.encode_s16(2*i, roundi(28400.0 * samples[i] / peak))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = pcm
	return clip


# Short inharmonic rings. A loose bail rattles twice against the side of
# the canteen. The little spoon rebounds faster and is damped by the soup.
func _metal(spoon: bool) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(roundi(RATE * (0.25 if spoon else 0.43)))
	var hits := [0.0, 0.034] if spoon else [0.0, 0.068, 0.105]
	var modes := [874.0, 1926.0, 3240.0, 4597.0] if spoon else [506.0, 1186.0, 1967.0, 3729.0]
	for k in hits.size():
		var start := roundi(hits[k]*RATE)
		var gain := pow(0.59, k)
		for j in modes.size():
			var w := TAU * float(modes[j]) / RATE * _rng.randf_range(0.989, 1.011)
			var decay := exp(-((34.0 if spoon else 21.0)+j*6.2) / RATE)
			var amp := gain * _rng.randf_range(0.63, 1.0)
			for i in samples.size()-start:
				samples[start+i] += sin(w*i)*amp
				amp *= decay
		for i in 96:
			samples[start+i] += _rng.randf_range(-1, 1)*gain*(1.0-float(i)/96.0)
	return _wav(samples)


func _liquid(pour: bool) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(roundi(RATE * (0.68 if pour else 0.48)))
	var low := 0.0
	for i in samples.size():
		var u := float(i) / samples.size()
		var env := smoothstep(0.0, 0.17, u)*(1.0-smoothstep(0.54, 0.93, u))
		low = lerpf(low, _rng.randf_range(-1, 1), 0.49 if pour else 0.27)
		samples[i] = low*env*(0.42 + 0.19*sin(33.0*u + 1.37*sin(61.0*u)))
	# Air pockets ring briefly, rising in pitch as they break the surface.
	# In the small tin the air column shortens steadily during the pour.
	for j in (134 if pour else 67):
		var u := _rng.randf()
		var start := int(u*(samples.size()-640))
		var hz := (416.0 + 358.0*u) if pour else (193.0 + 125.0*sin(PI*u))
		var w := TAU*hz*_rng.randf_range(0.49, 3.1)/RATE
		var amp := _rng.randf_range(0.08, 0.43)*(1.0-0.8*smoothstep(0.77, 1.0, u))
		var decay := 0.991 if j%9 == 0 else 0.982
		if j%9 == 0:
			amp *= 1.9
		for i in 640:
			samples[start+i] += amp*sin(w*i*(1.0 + i*0.0006))
			amp *= decay
	return _wav(samples)


# Wordless remarks. Keys every 90 ms set voicing, pitch and the first two
# vocal tract resonances. The first voice rises, the reply trails down.
const LINES := [
	[Vector4(0, 104, 300, 970), Vector4(0.58, 112, 409, 1200), Vector4(0.06, 108, 282, 876),
		Vector4(0.94, 125, 612, 1760), Vector4(0.32, 116, 412, 1200), Vector4(0.07, 110, 299, 1485),
		Vector4(0.48, 100, 315, 1750), Vector4(0.01, 113, 260, 1310), Vector4(0.85, 120, 575, 1230),
		Vector4(0.42, 129, 387, 1090), Vector4(0.07, 136, 300, 960), Vector4(0, 131, 260, 850)],
	[Vector4(0, 98, 320, 880), Vector4(0.91, 105, 574, 1040), Vector4(0.47, 96, 427, 930),
		Vector4(0.01, 93, 290, 1008), Vector4(0.44, 103, 318, 1780), Vector4(0.06, 105, 288, 1250),
		Vector4(0.81, 100, 493, 975), Vector4(0.59, 91, 400, 868), Vector4(0.24, 85, 310, 817),
		Vector4(0, 82, 289, 775)],
	[Vector4(0, 120, 290, 970), Vector4(0.62, 129, 367, 1260), Vector4(0.15, 128, 304, 1685),
		Vector4(0.74, 141, 366, 1874), Vector4(0.98, 119, 567, 984), Vector4(0.03, 116, 300, 900),
		Vector4(0.04, 118, 323, 1090), Vector4(0.87, 126, 469, 1780), Vector4(0.18, 115, 294, 1450),
		Vector4(0.84, 112, 543, 1180), Vector4(0.31, 108, 420, 970), Vector4(0, 98, 290, 881)],
]


func _murmur(keys: Array) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	const N := int(0.09*RATE)
	samples.resize((keys.size()-1)*N)
	var phase := 0.0
	var jitter := 1.0
	var old := 0.0
	var y := 0.0
	var yy := 0.0
	var z := 0.0
	var zz := 0.0
	var lp := 0.0
	for k in keys.size()-1:
		var a: Vector4 = keys[k]
		var b: Vector4 = keys[k+1]
		for i in N:
			var v := a.lerp(b, smoothstep(0.0, N, i))
			var breath := _rng.randf_range(-1, 1)
			phase += v.y*jitter/RATE
			if phase >= 1.0:
				phase -= 1.0
				jitter = _rng.randf_range(0.962, 1.04)
			# A soft onset, an abrupt close and a little unvoiced air.
			var pulse := phase * maxf(0.0, sin(phase*4.68))
			var x := (pulse-old)*v.x + breath*(0.004 + 0.012*v.x)
			old = pulse
			var first := x + 1.926*cos(TAU*v.z/RATE)*y - 0.927369*yy
			yy = y
			y = first
			var second := (x + 0.023*breath*maxf(0.0, 1.0-3.0*v.x)) \
					+ 1.91*cos(TAU*v.w/RATE)*z - 0.912025*zz
			zz = z
			z = second
			lp = lerpf(lp, y + 2.64*z, 0.44)
			samples[k*N+i] = lp*smoothstep(0.0, 0.32*N, k*N+i) \
					*smoothstep(0.0, 0.56*N, samples.size()-k*N-i)
	return _wav(samples)

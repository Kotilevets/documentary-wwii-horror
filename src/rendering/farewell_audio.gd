extends RefCounted
## Cloth, enamel, the wooden catch and two turns of a creaking wheel.
const CampAudio := preload("res://src/rendering/camp_audio.gd")
const Cloth := preload("res://src/rendering/morning_audio.gd")
const Tin := preload("res://src/rendering/dugout_audio.gd")
const Pond := preload("res://src/rendering/fishing_audio.gd")
const PCM := preload("res://src/rendering/mess_sounds.gd")
const VOLUME := {"wheel":-20.,"cloth":-17.,"soft":-20.,"cup":-22.,"enamel":-18.,
		"cord":-17.,"clasp":-13.,"creak":-15.,"river":-18.}
static var clips := {}


static func play(sound: CampAudio, key: String) -> void:
	if sound.stopped:
		return
	if not clips.has(key):
		match key:
			"wheel": clips[key] = _wheel()
			"cloth","cord": clips[key] = Cloth._sound(&"cloth")
			"soft": clips[key] = Tin._clip(&"settle")
			"enamel","cup": clips[key] = Tin._clip(&"enamel")
			"creak": clips[key] = Cloth._sound(&"bench")
			"clasp": clips[key] = Sfx.stream_for("kit_clasp")
			"river": clips[key] = Pond._song()
	sound.foley.stream = clips[key]
	sound.foley.volume_db = VOLUME[key]
	sound.foley.pitch_scale = .81 if key in ["cup","cord"] else 1.
	sound.foley.play()
	sound.caption = key
	sound.left = clampf(sound.foley.stream.get_length(),.84,2.16)


static func _wheel() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5612
	var sound := PackedFloat32Array()
	sound.resize(int(PCM.RATE*2.35))
	var grain := .0
	var phase := .0
	for i in sound.size():
		var t := float(i)/PCM.RATE
		grain += .135*(rng.randf_range(-1.,1.)-grain)
		var u := fposmod(t,1.12)
		var pressure := smoothstep(.032,.21,u)*(1.-smoothstep(.22,.74,u))
		phase += TAU*(128.+75.*pressure+3.1*sin(47.*u)+grain*9.)/PCM.RATE
		var rasp := .17*sin(phase)+.132*sin(phase*2.)+.07*sin(phase*3.)
		var knock := exp(-26.*fposmod(u,.56))
		var axle := (rasp+.67*grain)*pressure*(.85+.22*sin(t*49.))
		sound[i] = (axle+knock*(.36*sin(t*TAU*91.)+grain))*smoothstep(0.,.019,t)*(1.-smoothstep(1.77,2.32,t))
	return PCM._wav(sound)

extends RefCounted
## A dry pencil rubbing across the tooth of paper. Contact and lift
## control gain, so stopping in the free drawing area stops the sound.
static var _lead: AudioStreamWAV
var player := AudioStreamPlayer.new()


func mount(camp: Node) -> void:
	if not _lead:
		_lead = _make()
	player.bus = Sfx.WORLD_BUS
	player.stream = _lead
	player.volume_linear = 0.
	camp.add_child(player)
	player.play()


func rub(contact: float, t: float) -> void:
	player.volume_linear = contact*(.21+.037*sin(t*19.)+.022*sin(t*27.6))
	player.pitch_scale = 1.+.08*sin(t*13.3)


static func _make() -> AudioStreamWAV:
	const RATE := 22050
	var n := RATE*2
	var bytes := PackedByteArray()
	bytes.resize(n*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 73179
	var dust := .0
	var grain := .0
	var fibre := .0
	for i in n:
		var t := float(i)/RATE
		var v := rng.randf_range(-1.,1.)
		dust = lerpf(dust,v,.53)
		grain = lerpf(grain,dust,.17)
		fibre = lerpf(fibre,v,.041)
		var travel := sin(TAU*4.*t+.51*sin(15.7*t))
		var pressure := .11+absf(travel)*(.57+.23*sin(t*7.6))
		var s := ((dust-grain)*.51+fibre*.22)*pressure
		s *= smoothstep(0.,.003,minf(t,2.-t))
		bytes.encode_s16(i*2,roundi(32767.*s))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.data = bytes
	clip.mix_rate = RATE
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = n
	return clip

extends RefCounted
## Reuse the camp's local players. The buried hearth has gone cold.
const WorldSound := preload("res://src/rendering/camp_audio.gd")
const Room := preload("res://src/rendering/dugout_audio.gd")
const Summer := preload("res://src/rendering/fishing_audio.gd")
static var _grass: AudioStreamWAV
static var _song: AudioStreamWAV
var audio: WorldSound


func begin(local: WorldSound) -> void:
	audio = local
	audio.fire.stop()
	if not _grass:
		_grass = _field()
		_song = Summer._song()
	audio.fire.stream = _grass
	audio.fire.volume_linear = .0
	audio.fire.play()
	audio.wind.volume_linear = .0


func advance(dt: float, t: float) -> void:
	var fade := smoothstep(.0,1.3,t)
	audio.left = maxf(.0,audio.left-dt)
	audio.wind.volume_linear = (.16+.026*sin(t*.73))*fade
	audio.fire.volume_linear = (.18+.033*cos(t*.48))*fade


func step(n: int) -> void:
	audio.foot.stream = Sfx.stream_for("step_mud")
	audio.foot.volume_db = -12.9+1.7*float(n%2)
	audio.foot.pitch_scale = .86+.048*sin(n*4.91)
	audio.foot.play()
	audio.caption = "foot"
	audio.left = .48


func cue(id: String) -> void:
	var p := audio.foley
	if id=="song":
		p.stream = _song
		p.pitch_scale = .94
		p.volume_db = -20.
	else:
		p.stream = Room._clip(&"sheet" if id=="fold" else &"settle")
		p.pitch_scale = .84 if id=="fold" else .96
		p.volume_db = -13.5
	p.play()
	audio.caption = id
	audio.left = 2.37 if id=="song" else .91


# A few grasshoppers in the two banks of grass. Stagger the chirps so
# the intervals do not lock to the stride or the sound of the wind.
static func _field() -> AudioStreamWAV:
	const RATE := 22050
	var n := RATE*11
	var data := PackedByteArray()
	data.resize(n*4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 843
	for i in 14:
		var offset := roundi(RATE*(.47+.71*i+rng.randf_range(-.26,.19)))
		var hz := rng.randf_range(3595.,5100.)
		var pan := rng.randf_range(.09,.91)
		var ticks := rng.randi_range(3,7)
		var power := rng.randf_range(.012,.052)
		for j in ticks:
			var phase := rng.randf_range(.0,TAU)
			var air := .0
			for k in 708:
				var u := k/708.
				phase += TAU*(hz+175.*u)/RATE
				air = lerpf(air,rng.randf_range(-1.,1.),.71)
				var note := (.42+.58*sin(PI*(j+.4)/ticks))*sin(PI*pow(u,.65))
				var value := power*note*(.5*sin(phase)+.86*air)
				var at := (offset+j*966+k)*4
				data.encode_s16(at,roundi(value*(1.-pan)*32767.))
				data.encode_s16(at+2,roundi(value*pan*32767.))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.stereo = true
	clip.mix_rate = RATE
	clip.data = data
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = n
	return clip


func snap(first: bool) -> void:
	var p := audio.foley
	p.stream = _pluck()
	p.pitch_scale = .98 if first else 1.12
	p.volume_db = -6.5
	p.play()
	audio.caption = "snap"
	audio.left = .86


# Brief high crack against the slower rustle of the spur springing back.
static func _pluck() -> AudioStreamWAV:
	const RATE := 22050
	var data := PackedByteArray()
	data.resize(2*int(.67*RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 611
	var low := .0
	for i in data.size()/2:
		var sec := float(i)/RATE
		var noise := rng.randf_range(-1.,1.)
		low = lerpf(low,noise,.39)
		var rub := .19*exp(-7.*sec)*sin(77.*sec)*sin(39.*sec)
		var bite := exp(-90.*sec)+.73*exp(-146.*absf(sec-.041))
		var sound := low*rub+(.37*noise+.23*sin(3814.*sec)+.24*sin(7776.*sec))*bite
		data.encode_s16(i*2,roundi(clampf(sound,-1.,1.)*32767.))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = data
	return clip


func shutter() -> void:
	# Two short curtain movements and the spring winding down.
	const RATE := 22050
	var data := PackedByteArray()
	data.resize(int(.49*RATE)*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 626
	var air := .0
	for i in data.size()/2:
		var s := float(i)/RATE
		var white := rng.randf_range(-1.,1.)
		air = lerpf(air,white,.47)
		var pulse := exp(-48.*s)+.72*exp(-86.*absf(s-.079))+.35*exp(-38.*absf(s-.153))
		var note := .4*air+.23*sin(3814.*s)+.097*sin(9821.*s)
		var wind := .061*air*(.56+.44*sin(436.*s))*(1.-smoothstep(.19,.42,s))
		data.encode_s16(i*2,roundi((pulse*note+wind)*32767.))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = data
	audio.foley.stream = clip
	audio.foley.pitch_scale = 1.
	audio.foley.volume_db = -6.5
	audio.foley.play()
	audio.left = .91
	audio.caption = "camera"

extends "res://src/rendering/lida_sound.gd"
## Keep the motor separate from the keys and the record player's speech.
## The two layers of weather belong to the room, even during tape pause.
static var _room := {}
var drive := AudioStreamPlayer.new()


func _ready() -> void:
	super()
	drive.bus = Sfx.WORLD_BUS
	add_child(drive)
	wind.volume_db = -36.
	fire.stop()
	if _room.is_empty():
		_room["air"] = _rain()
		for key in ["motor","rewind","foot","light","fit","clack","paper","turn","play"]:
			_room[key] = _effect(key)
	fire.stream = _room["air"]
	fire.volume_db = -16.
	fire.play()


func set_paused(on: bool) -> void:
	for p in [wind,fire,voice,foot,foley,tune,drive]:
		p.stream_paused = on


func stop() -> void:
	drive.stop()
	super()


func cue(key: String) -> void:
	if not _room.has(key):
		super(key)
		if key=="notes":
			left = tune.stream.get_length()
		return
	caption = key
	left = 1.17
	if key=="air":
		return
	var p := foley
	if key in ["motor","rewind"]:
		p = drive
		left = _room[key].get_length()
	elif key=="foot":
		p = foot
	p.stream = _room[key]
	p.volume_db = -13. if key=="motor" else -11.
	p.pitch_scale = 1.
	p.play()


static func _wav(data: PackedFloat32Array, stereo := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size()*2)
	for i in data.size():
		bytes.encode_s16(i*2,roundi(clampf(data[i],-.94,.94)*32767.))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.stereo = stereo
	clip.mix_rate = RATE
	clip.data = bytes
	return clip


static func _rain() -> AudioStreamWAV:
	# A diffuse patter behind the glass. The channels share the low
	# rumble. Nearby drops excite short, uneven resonances in the pane.
	var rng := RandomNumberGenerator.new()
	rng.seed = 68205
	var n := RATE*6
	var data := PackedFloat32Array()
	data.resize(n*2)
	var mid := .0
	var low := .0
	var side := .0
	for i in n:
		mid = lerpf(mid,rng.randf_range(-1.,1.),.38)
		low = lerpf(low,mid,.052)
		side = lerpf(side,rng.randf_range(-1.,1.),.42)
		var center := mid*.139+low*.17
		var drift := .94+.12*sin(2.*TAU*i/n)+.05*sin(7.*TAU*i/n)
		var gain := drift*smoothstep(.0,42.,minf(i,n-1-i))
		data[2*i] = (center+side*.074)*gain
		data[2*i+1] = (center-side*.074)*gain
	for j in 229:
		var start := rng.randi_range(0,n-1)
		var hz := rng.randf_range(510.,2130.)
		var pan := rng.randf_range(.15,.85)
		var amp := rng.randf_range(.047,.24)
		var life := rng.randf_range(.004,.012)
		var tap := .0
		for i in int(5.*life*RATE):
			var t := float(i)/RATE
			tap = lerpf(tap,rng.randf_range(-1.,1.),.69)
			var note := .31*sin(TAU*hz*t)+.21*sin(TAU*358.*t)
			var drop := amp*(tap+note)*exp(-t/life)*smoothstep(.0,.00062,t)
			var k := 2*((i+start)%n)
			data[k] += drop*(1.-pan)
			data[k+1] += drop*pan
	var clip := _wav(data,true)
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = n
	return clip


static func _effect(key: String) -> AudioStreamWAV:
	var seconds := float({"motor":3.,"rewind":3.6,"light":.31,"fit":.36,"clack":.46}.get(key,.85))
	var data := PackedFloat32Array()
	data.resize(roundi(seconds*RATE))
	match key:
		"light":
			_strike(data,.0,1251.,.017,.33,.79)
			_strike(data,.034,2054.,.012,.21,.92)
			_strike(data,.045,494.,.029,.19,.38)
		"clack":
			_strike(data,.0,312.,.046,.39,.6)
			_strike(data,.004,623.,.037,.21,.56)
			_strike(data,.058,1494.,.023,.18,.42)
			_strike(data,.084,649.,.023,.11,.58)
		"fit":
			_strike(data,.0,874.,.009,.32,.88)
			_strike(data,.012,261.,.034,.23,.55)
			_strike(data,.019,192.,.055,.27,.15)
		"motor","rewind":
			_drive_sound(data,key=="rewind")
		"foot":
			_strike(data,.0,95.,.06,.31,.89)
			_strike(data,.096,158.,.055,.24,.64)
			for j in 27:
				var u := j/26.
				_strike(data,.045+.46*u,284.+96.*sin(4.2*u)+43.*cos(25.*u),
						.023,.103*sin(PI*u),.47)
		"play","paper","turn":
			_rustle(data,key)
	return _wav(data)


static func _drive_sound(data: PackedFloat32Array, rewind: bool) -> void:
	var phase := .0
	for i in data.size():
		var t := float(i)/RATE
		if rewind:
			var speed := smoothstep(.0,.49,t)*(1.-smoothstep(2.89,3.56,t))
			phase += TAU*(56.+speed*(323.-t*32.+4.*sin(19.*t)))/RATE
			var whine := .092*sin(phase)+.043*sin(phase*2.)+.029*sin(.518*phase)
			data[i] = whine*speed*(1.+.14*cos(phase*.073))
		else:
			# Unloaded motor. Mains hum cuts off first, then the shaft
			# coasts to a stop without the normal flutter of moving tape.
			var power := smoothstep(.0,.044,t)*(1.-smoothstep(2.42,2.52,t))
			var speed := smoothstep(.0,.34,t)*(1.-smoothstep(2.49,2.98,t))
			phase += TAU*(37.+157.*speed+1.53*sin(21.*t))/RATE
			var hum := .075*sin(TAU*100.*t)+.036*sin(TAU*200.*t)
			var bearing := .043*sin(phase)+.022*sin(phase*2.013)
			data[i] = hum*power+bearing*speed*(1.+.19*sin(phase*.121))


static func _rustle(data: PackedFloat32Array, key: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 68172
	var paper := key=="paper"
	var high := .0
	var low := .0
	for i in data.size():
		var t := float(i)/data.size()
		high = lerpf(high,rng.randf_range(-1.,1.),.41 if paper else .66)
		low = lerpf(low,high,.068 if paper else .27)
		var rub := .19+.08*sin(41.*t)+.061*sin(93.*t)
		var gain := sin(PI*t)*(.31 if key=="play" else rub)
		data[i] = (high-low)*gain
	if paper:
		_strike(data,.036,336.,.034,.22,.85)
		_strike(data,.66,488.,.023,.16,.84)
	elif key=="play":
		_strike(data,.0,283.,.034,.29,.69)

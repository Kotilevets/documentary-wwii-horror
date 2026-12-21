extends "res://src/rendering/camp_audio.gd"
## Local table sounds. The clock, little steel comb and wing stops have
## independent players so a new click cannot interrupt a voice or a note.
const RATE := 22050
static var _effects := {}
var tune := AudioStreamPlayer.new()
var knocks := 0


func _ready() -> void:
	for p in [wind,fire,voice,foot,foley,tune]:
		p.bus = Sfx.WORLD_BUS
		add_child(p)
	if _effects.is_empty():
		for id in ["air","box","lid","touch","pick","click","wind","wood","notes"]:
			_effects[id] = _make(id)
		_effects["cloth"] = Stove._clip(&"settle")
	fire.stream = _effects["air"]
	fire.volume_db = -21.
	fire.play()
	wind.stream = Sfx.stream_for("wind")
	wind.volume_db = -28.
	wind.play()


func stop() -> void:
	tune.stop()
	super()


func cue(key: String) -> void:
	var p := tune if key=="notes" else foot if key=="wood" else foley
	if key=="wind":
		knocks += 1
	p.stream = _effects[key]
	p.volume_db = -10. if key!="cloth" else -14.
	p.pitch_scale = 1.+.014*knocks if key=="wind" else 1.
	p.play()
	caption = key
	left = 1.17 if key!="wind" else .62


static func _strike(data: PackedFloat32Array, when: float, hz: float, life: float, amp: float, grit: float) -> void:
	var begin := roundi(when*RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(hz*37.)+begin
	var phi := .0
	for i in mini(int(life*RATE*6.),data.size()-begin):
		var s := float(i)/RATE
		phi += TAU*hz*(1.+.011*exp(-47.*s))/RATE
		var note := .64*sin(phi)+.23*sin(2.003*phi)+.108*sin(3.88*phi)
		var rub := grit*rng.randf_range(-1.,1.)*exp(-93.*s)
		data[i+begin] += amp*smoothstep(.0,.0013,s)*(note+rub)*exp(-s/life)


static func _make(id: String) -> AudioStreamWAV:
	var data := PackedFloat32Array()
	var seconds := float({"air":2.,"lid":1.95,"wood":.17,"wind":.37,"notes":8.}.get(id,.77))
	data.resize(roundi(seconds*RATE))
	match id:
		"air":
			_strike(data,.01,934.,.011,.168,.8)
			_strike(data,1.01,733.,.013,.152,.8)
		"box","click","pick":
			var hz := 2221. if id=="pick" else 1387. if id=="click" else 981.
			_strike(data,.0,hz,.024,.33,.62)
			_strike(data,.044,hz*1.41,.039,.19,.33)
			_strike(data,.067,441.,.024,.19,.78)
		"lid":
			for j in 71:
				var phase := j/70.
				_strike(data,.011+j*.021,343.+94.*sin(4.3*phase),.021,.052*sin(PI*phase),.7)
			_strike(data,1.61,181.,.064,.29,.45)
		"touch":
			_strike(data,.0,201.,.034,.39,.57)
			_strike(data,.041,579.,.022,.19,.5)
		"wind":
			for j in 5:
				_strike(data,.049*j,1191.+j*53.,.009,.187,.89)
				_strike(data,.049*j+.012,711.,.012,.154,.53)
		"wood":
			_strike(data,.0,812.,.016,.22,.33)
			_strike(data,.023,647.,.015,.15,.61)
		"notes":
			# Short original phrase in two answering halves.
			var sequence := [4,7,9,16,14,9,7,2,4,7,11,9,4,0]
			for i in sequence.size():
				var hz := 523.25*pow(2.,sequence[i]/12.)
				var beat := .35*i+(.67 if i>=7 else .0)
				_strike(data,beat,hz,.409,.184,.131)
				_strike(data,beat+.003,2.01*hz,.153,.048,.104)
				if i in [0,3,7,10,13]:
					_strike(data,beat,261.63 if i!=7 else 196.,.46,.103,.08)
	var clip := AudioStreamWAV.new()
	var bytes := PackedByteArray()
	bytes.resize(data.size()*2)
	for j in data.size():
		bytes.encode_s16(j*2,roundi(clampf(data[j],-.9,.9)*32767.))
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = bytes
	if id=="air":
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = data.size()
	return clip

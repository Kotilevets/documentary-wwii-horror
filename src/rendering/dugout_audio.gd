extends Node
## The room has its own world. Keep these non-positional sources on the
## player's World mix. The hearth carries across the cut to the cup.
const PCM := preload("res://src/rendering/mess_sounds.gd")
const MARKS := {4.01:&"sheet",7.11:&"settle",10.15:&"circle",24.81:&"point"}
static var _cache := {}
var speaker := AudioStreamPlayer.new()
var hearth := AudioStreamPlayer.new()
var paper := AudioStreamPlayer.new()
var played: Array[String] = []
var marks: Array[StringName] = []


func _ready() -> void:
	for p: AudioStreamPlayer in [speaker,hearth,paper]:
		add_child(p)
		p.bus = Sfx.WORLD_BUS
	for cue in MARKS.values():
		_clip(cue)
	hearth.stream = _clip(&"fire")
	hearth.volume_db = -24.5
	hearth.play()


func stop_lines() -> void:
	speaker.stop()
	paper.stop()


func at_cup(before: float, t: float, still: bool) -> void:
	hearth.volume_linear = db_to_linear(-24.5)*(1.0-smoothstep(4.8,6.3,t))
	if not still and before<1.43 and t>=1.43 and t<1.78:
		paper.stream = _clip(&"enamel")
		paper.volume_db = -24.0
		paper.play(t-1.43)


func advance(before: float, t: float, rows: Array, still: bool) -> void:
	for row: Dictionary in rows:
		if before < row.at and t >= row.at:
			var id: String = row.clip
			var stream := Sfx.stream_for(id)
			if stream:
				speaker.stream = stream
				speaker.volume_db = Sfx.volume_of(id)
				speaker.play(maxf(0.0,t-float(row.at)))
				played.append(id)
	if still:
		return
	for at: float in MARKS:
		if before < at and t >= at:
			var id: StringName = MARKS[at]
			paper.stream = _clip(id)
			paper.volume_db = -14.5 if id==&"sheet" else -17.0
			paper.play()
			marks.append(id)


# Paper fibres bow as the map opens. Graphite catches the grain in two
# passes per turn. The stove is a bed of filtered air with sparse pops.
static func _clip(id: StringName) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = 417
	var seconds: float = {&"sheet":3.11,&"settle":0.47,&"circle":1.37,&"point":0.32,&"fire":5.48,&"enamel":0.35}[id]
	var samples := PackedFloat32Array()
	samples.resize(roundi(PCM.RATE*seconds))
	var bass := 0.0
	var body := 0.0
	var air := 0.0
	var pop := 0.0
	for i in samples.size():
		var t := float(i)/PCM.RATE
		var n := rng.randf_range(-1,1)
		bass += (n-bass)*0.049
		body += (n-body)*0.24
		air += (n-air)*0.74
		var rub := air-body
		var u := t/seconds
		var a := 0.0
		match id:
			&"fire":
				if rng.randf()<0.00038:
					pop = rng.randf_range(0.13,0.94)
				pop *= 0.985
				a = 0.52*bass*(1.0+0.22*sin(3.17*t)) + (rub+0.33*sin(t*3430))*pop + body*0.07
			&"sheet":
				var swell := pow(maxf(0.0,sin(PI*u)),1.4)
				var wrinkle := exp(-absf(t-0.29)*12)+exp(-absf(t-1.34)*16)+exp(-absf(t-2.8)*12)
				a = (rub*0.6+body-bass)*(0.22*swell+0.48*wrinkle)*(0.86+0.13*sin(38*t))
			&"circle":
				var grain := sin(188*t+5*sin(23*t))
				a = (rub+0.06*grain+0.05*sin(t*3850+18*grain))*(0.65+0.25*sin(2*TAU*u)+0.1*grain)
				a *= smoothstep(0.0,0.055,u)*(1.0-smoothstep(0.88,1.0,u))
			&"settle":
				a = (body+0.22*sin(710*t))*exp(-14*t)+0.37*rub*exp(-absf(t-0.083)*39)
			&"enamel":
				a = (0.7*sin(t*1230)+body)*exp(-31*t)
				a += (0.32*sin(8320*t)+0.14*sin(14120*t))*exp(-18*t)
			&"point":
				a = exp(-57*t)*(sin(t*2370)+0.44*sin(t*4463)+body)+0.5*rub*exp(-21*t)
		samples[i] = a*smoothstep(0.0,0.0018,minf(t,seconds-t))
	var clip := PCM._wav(samples)
	if id==&"fire":
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = samples.size()
	_cache[id] = clip
	return clip

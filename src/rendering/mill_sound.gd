extends "res://src/rendering/depot_sounds.gd"
## Independent sources at the spindle, the saw cut, the bonnet and the chest.
const Works := preload("res://src/rendering/mill_works.gd")
const Delivery := preload("res://src/rendering/mill_delivery.gd")
const Transmission := preload("res://src/rendering/field_transmission.gd")
const TRUCK := {6.36:&"brake",9.37:&"latch",9.56:&"hinge",11.23:&"latch",11.31:&"hinge",
		12.96:&"gate",13.25:&"door"}
const CARGO := {15.06:&"slide",21.72:&"set",24.70:&"clasp",24.86:&"lid"}
const RECEIVER := {27.52:&"rod",29.32:&"rod",31.52:&"phones",35.86:&"search",38.79:&"carrier"}
static var _tone: AudioStreamWAV
static var _cut: AudioStreamWAV
var _motor: AudioStreamPlayer3D
var _spindle: AudioStreamPlayer3D
var _teeth: AudioStreamPlayer3D
var _radio := Transmission.new()


func _ready() -> void:
	super()
	add_child(_radio)
	if _tone == null:
		_tone = _blade(false)
		_cut = _blade(true)


# The axle and belts hum together. Loaded teeth add short, irregular
# impulses and filtered air. The two one-second loops use integer cycles.
static func _blade(loaded: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2738
	var samples := PackedFloat32Array()
	samples.resize(RATE)
	var low := 0.0
	var mid := 0.0
	for i in RATE:
		var t := TAU*i/RATE
		var noise := rng.randf_range(-1.0,1.0)
		low += 0.093*(noise-low)
		mid += 0.54*(noise-mid)
		var flutter := sin(15*t)
		var grain := sin(566*t+1.7*flutter+0.66*sin(7*t))
		if loaded:
			var pulse := pow(0.5+0.5*grain,3.0)
			samples[i] = (mid-low)*(0.7+0.9*pulse)+0.11*grain+0.06*sin(1132*t+4*flutter)
		else:
			samples[i] = 0.34*sin(60*t)+0.24*sin(105*t+0.25*flutter)+0.2*sin(181*t)+0.075*grain+low
		samples[i] *= smoothstep(0,32,mini(i,RATE-1-i))
	var clip := PCM._wav(samples)
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = RATE
	return clip


func advance(before: float, t: float, saw_clock: float, works: Works, delivery: Delivery) -> void:
	if Perception.is_suppressed():
		silence()
		return
	var load_factor := Works.cutting(saw_clock)
	var drive := works.focus()
	if not is_instance_valid(_spindle):
		_spindle = Sfx.play_stream_at("mill_blade",_tone,drive,-9.5,28.0,self,1.0,true)
		_teeth = Sfx.play_stream_at("mill_cut",_cut,drive,-15.0,25.0,self,1.0,true)
	_spindle.pitch_scale = 1.0-0.051*load_factor+0.006*sin(3.6*saw_clock)
	# Pull the saw back as he picks out the signalman's words.
	var duck := 10.0*smoothstep(41.1,41.9,t)*(1.0-smoothstep(48.3,49.7,t))
	_spindle.volume_db = -9.5-duck
	_teeth.volume_db = -14.0-duck+linear_to_db(maxf(load_factor,0.0001))
	_teeth.pitch_scale = _spindle.pitch_scale+0.015*sin(16.2*saw_clock)
	var truck := delivery.truck
	var hood := truck.to_global(Vector3(0,0.86,-1.89))
	if t<9.88:
		if not is_instance_valid(_motor):
			_motor = Sfx.play_at("lorry_roll",hood,0.63,self,true)
		if is_instance_valid(_motor):
			_motor.global_position = hood
			_motor.pitch_scale = 0.69+0.094*truck.speed
			_motor.volume_db = -17.0+1.32*truck.speed+linear_to_db(maxf(0.0001,1.0-smoothstep(8.83,9.88,t)))
	elif is_instance_valid(_motor):
		_motor.stop()
		_motor.queue_free()
		_motor = null
	if before>=t:
		return
	# On transmit, the microphone switch cuts the receiver hiss.
	if before < 41.85 and t >= 41.85:
		_radio.silence()
	for at: float in TRUCK:
		if before<at and at<=t:
			var back := at>=11.23 and at<=12.96
			cue(TRUCK[at],truck.to_global(Vector3(0,1,2.65)) if back else hood)
	for at: float in CARGO:
		if before<at and at<=t:
			cue(CARGO[at],delivery.crate.global_position)
	for at: float in RECEIVER:
		if before<at and at<=t:
			_radio._cue(RECEIVER[at],delivery.focus())


func silence() -> void:
	super()
	_radio.silence()
	_motor = null
	_spindle = null
	_teeth = null

extends Node
## The street beyond the west window. These are sounds of the landscape.
## Only the regular gunfire and stealth systems may startle or alert anyone.
const Beat := InvasionSequence.Beat
const WEST_ROAD := Vector3(-50.,1.15,-5.)
const WEST_EDGE := Vector3(-34.,1.15,13.)
const TAIL := 4.4
const RATE := 16000
static var _tracks: AudioStreamWAV
static var _burst: AudioStreamWAV
static var _strap: AudioStreamWAV
var _seq: InvasionSequence
var _motor: AudioStreamPlayer3D
var _time := .0
var _approach := .0
var _fading := .0
var _settle := .0
var _halt := Vector3.ZERO
var _first_evening := false
var _fired := false


func attach(level: LevelBase) -> void:
	name = "VillageAlarm"
	level.add_child(self)
	_seq = level.get_node("Invasion") as InvasionSequence
	_seq.beat_changed.connect(_change)
	_seq.soldier.scripted_finished.connect(_at_rest)
	# skip() sets ESCAPE directly when resuming a checkpoint.
	set_physics_process(false)


func _change(beat: InvasionSequence.Beat) -> void:
	_time = .0
	_fired = false
	_settle = .0
	if beat == Beat.PROLOGUE:
		_first_evening = not (get_parent() as LevelBase).again
		_prepare()
		set_physics_process(true)
	elif beat == Beat.ESCAPE:
		_silence()
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	_time += delta
	if _seq.beat == Beat.PROLOGUE and _first_evening:
		# Scale with --intro-scale. Opening the door early cuts the approach
		# short and cancels any cue that hasn't happened yet.
		var evening := 25. * _time / maxf(.01,_seq.prologue_time)
		if evening >= 14.:
			_approach = clampf((evening-14.)/11.,.0,1.)
			_column(_approach,.0)
		if evening >= 19.:
			_volley(Vector3(-42.,1.4,1.),false)
	elif is_instance_valid(_motor):
		_fading += delta
		if _fading < TAIL:
			_column(_approach,_fading/TAIL)
		else:
			_silence()
	# Leave the kicked door, falling plaster and first steps clear.
	if _seq.beat == Beat.SEARCH and _time >= 4.8:
		_volley(Vector3(-49.,1.4,14.),true)
	if _settle > .0:
		_settle -= delta
		if _settle <= .0:
			_buckle()


func _column(approach: float, away: float) -> void:
	var position := WEST_ROAD.lerp(WEST_EDGE, .755*approach + .245*away)
	var gain := lerpf(-13.,6.,smoothstep(.0,.94,approach))
	gain += linear_to_db(maxf(.001,1.-smoothstep(.0,1.,away)))
	if not is_instance_valid(_motor):
		_fading = .0
		_motor = Sfx.play_stream_at("village_tracks",_tracks,position,gain,128.,self)
	_motor.global_position = position
	_motor.pitch_scale = .89+.155*approach-.19*away
	_motor.volume_db = gain


func _silence() -> void:
	if is_instance_valid(_motor):
		_motor.stop()
		_motor.queue_free()
		_motor = null


func _volley(at: Vector3, distant: bool) -> void:
	if _fired:
		return
	_fired = true
	if not GunfireAmbience.muted:
		Sfx.play_stream_at("village_burst",_burst,at,6. if distant else 9.,150.,self,.91 if distant else 1.)


func _at_rest() -> void:
	# A chase postpones the actual stop. Do not schedule from the time of
	# the kick or play a second buckle when he leaves with the dog.
	if _seq.beat in [Beat.SEARCH,Beat.RETURN] and not _seq.soldier.has_script_route():
		_halt = _seq.soldier.global_position
		_settle = .39


func _buckle() -> void:
	var man := _seq.soldier
	if man.state != Enemy.State.PATROL or man.has_script_route() or not man.is_visible_in_tree() \
			or man.global_position.distance_squared_to(_halt) > .16:
		return
	var back := _seq.beat == Beat.RETURN
	Sfx.play_stream_at("village_strap",_strap,man.global_position+Vector3.UP*.99,
			-16. if back else -14.,8.,self,.9 if back else 1.)


static func _prepare() -> void:
	if _tracks:
		return
	# Separate seed so starting the chapter never changes patrol randomness.
	var rng := RandomNumberGenerator.new()
	rng.seed = 6901
	_tracks = _engine(rng)
	_burst = _shots(rng)
	_strap = _leather(rng)


static func _wave(values: PackedFloat32Array, repeat := false) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(values.size()*2)
	for i in values.size():
		pcm.encode_s16(i*2,roundi(clampf(values[i],-.97,.97)*32767.))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = pcm
	if repeat:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = values.size()
	return clip


static func _engine(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(4*RATE)
	var low := .0
	var rumble := .0
	for i in mix.size():
		var a := TAU*i/mix.size()
		var rev := 157.*a+3.1*sin(3.*a)+.43*sin(8.*a)
		low = lerpf(low,rng.randf_range(-1.,1.),.066)
		rumble = lerpf(rumble,low,.11)
		mix[i] = (.139*sin(rev)+.163*sin(2.*rev)+.069*sin(4.*rev)+.46*low+.61*rumble) \
				*(.9+.088*cos(7.*a)+.069*sin(5.*a))
		mix[i] += .057*sin(283.*a+2.6*cos(a*3.)) + .034*sin(505.*a+8.*sin(a))
	# Slightly different link spacing on either side. Wrap each ringing
	# decay into the start of the buffer, including the last pair of links.
	for count: int in [31,33]:
		for k in count:
			var start := roundi(mix.size()*(k+.44*sin(TAU*k/count))/count)+rng.randi_range(0,235)
			var strength := rng.randf_range(.53,.96)
			var metal := .0
			for j in 1930:
				var t := float(j)/RATE
				metal = lerpf(metal,rng.randf_range(-1.,1.),.39)
				var ring := .145*sin(TAU*409.*t)+.096*sin(TAU*642.*t)+.054*sin(TAU*1052.*t)
				mix[(start+j)%mix.size()] += strength*exp(-31.*t)*(ring+.52*metal)*smoothstep(.0,.004,t)
	return _wave(mix,true)


static func _shots(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(RATE)
	for start: float in [.0,.089,.185,.282]:
		var gain := rng.randf_range(.74,1.)
		for echo: float in [.0,.14,.316]:
			var first := roundi((start+echo)*RATE)
			var rumble := .0
			for j in 6400:
				var t := float(j)/RATE
				rumble = lerpf(rumble,rng.randf_range(-1.,1.),.17)
				var wave := .42*sin(TAU*(173.-t*354.)*t)*exp(-45.*t)+1.08*rumble*exp(-21.*t)
				mix[first+j] += gain*wave*exp(-8.8*echo)*smoothstep(.0,.002+echo*.062,t)
	return _wave(mix)


static func _leather(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(10100)
	var rustle := .0
	for i in mix.size():
		var t := float(i)/RATE
		rustle = lerpf(rustle,rng.randf_range(-1.,1.),.36)
		var flex := smoothstep(.0,.139,t)*(1.-smoothstep(.15,.359,t))
		var pull := .063*sin(TAU*t*(209.+133.*t))*(.8+.2*sin(t*288.))
		mix[i] = flex*(.21*rustle+pull)
		for contact: float in [.251,.354]:
			var u := t-contact
			if u >= .0:
				var ring := .172*sin(TAU*678.*u)+.118*sin(TAU*1241.*u)+.084*sin(TAU*2137.*u)
				mix[i] += exp(-23.*u)*ring*(1. if contact<.3 else .61)
	return _wave(mix)

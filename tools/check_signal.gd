extends "res://tools/check_receipt.gd"
## Follow the same instrument from the lid to the field post.
const Post := preload("res://src/rendering/depot_signal.gd")
const CUTS := {23:"gate",63:"door",88:"approach",139:"turn",173:"stand",195:"reach",
		216:"hand",235:"lift",254:"back",279:"steps",306:"carry",335:"align",
		358:"trestle",379:"lean",404:"socket",419:"swing",449:"extend",475:"mast",
		496:"full",518:"pick",544:"unhook",565:"cups",580:"raise",601:"band",
		622:"ear",640:"adjust",665:"knob",688:"whistle",710:"tune",735:"dial",
		758:"light",789:"listen",826:"signal",862:"cable",890:"receive",929:"silence",
		953:"nod",980:"end",1010:"yard"}
var post: Post
var _post_gap := 10.0
var _dial_error := 0.0
var _peak := 0.0
var _reach := 0
var _carrying := 0
var _heard_words: Array[String] = []
var _observed := -1.0


func _prepare() -> Dictionary:
	post = weather.detail.post
	_check(post.crate==receipt.crate and post.man!=receipt.clerk,"one receiver, two actors")
	_check(not post.man.is_in_group("enemies") and post.find_children("*","CollisionObject3D",true,false).is_empty(),
			"neither patrol nor shelter")
	# Skip the clerk's return without replaying any of his effects.
	bay.clock = Post.START-0.01
	receipt.clock = receipt.FINISH-0.03
	weather.detail.advance(0.01,0.2,-1)
	_check(receipt.radio.active and not post.man.visible and post.crate.position.is_equal_approx(Post.ORIGIN),
			"still observed after the clerk leaves")
	return {"name":"SIGNAL","frames":1020,"views":CUTS}


func _measure() -> void:
	var man := post.man
	for p: Vector3 in [bay.men[0].position,bay.men[1].position,Vector3(14.5,0,-72.5),
			Vector3(12.99,0,-74.77),Vector3(17.01,0,-74.77)]:
		_gap = minf(_gap,man.position.distance_to(p))
		# Distance to an oriented bounding rectangle of the travelling case.
		var q := post.crate.to_local(p+Vector3.UP*post.crate.position.y)
		_post_gap = minf(_post_gap,Vector2(maxf(0,absf(q.x)-0.56),maxf(0,absf(q.z)-0.21)).length())
	if not receipt.radio.active:
		_dial_error = INF
	_dial_error = maxf(_dial_error,receipt.radio.global_position.distance_to(Post.Cases.dial(post.crate)))
	if man.grip>=1:
		_carrying += 1
	if man.worn>=1 and post.strength>0.63:
		_reach += 1
	_peak = maxf(_peak,post.strength)
	error = maxf(error,man.contact_error)


func _result() -> void:
	print("SIGNAL man gap ",_gap," crate gap ",_post_gap," error ",error," facing ",_dial_error,
			" frames ",_carrying," live ",_reach," events ",_sounds)
	_check(_gap>0.55 and _post_gap>0.31,"clear of porters, guard and canvas posts")
	_check(error<0.0001 and _carrying>=146,"both hands stay on the rails")
	_check(_dial_error<0.0001 and post.crate.position.is_equal_approx(Post.POST),"dial followed the load")
	_check(post.extension==1.0 and post.rig.tubes.back().global_position.y>2.54,
			"mast extended in the open")
	_check(post.man.worn==1.0 and post.rig.headset.global_position.distance_to(
			post.man._head.global_position)<0.012,"headphones follow the face")
	_check(_peak>0.94 and _reach>165 and post.strength==0,"tuned, received, off air")


func _listen(key: String, audio: AudioStreamPlayer3D) -> void:
	if not key.begins_with("signal_"):
		return
	_check(Sfx.is_world_bus(audio.bus),"diegetic "+key)
	_sounds.append(key)
	if key in Post.Transmission.WORDS:
		_heard_words.append(key)
		var onset: float = Post.Transmission.ONSETS[Post.Transmission.WORDS.find(key)]
		_check(absf(post.clock-onset)<0.105 and audio.stream.get_length()>0.9 and
				audio.global_position.distance_to(Post.Cases.dial(post.crate))<0.0001,
				"voice comes from the receiver "+key)


func _sfx() -> void:
	if OS.get_cmdline_user_args().has("--walk"):
		print("SIGNAL sighted at ",_observed)
		_check(_observed>20.35 and _observed<25.35,"boy discovers the set after it leaves the bench")
	_check(_sounds.count("signal_rod")==4 and _sounds.count("signal_phones")==1,"telescoping sections and cups")
	_check(_sounds.count("signal_search")==1 and _sounds.count("signal_carrier")==1
			and _sounds.count("signal_cut")==1,"wave, carrier and cut")
	_check(_heard_words==Post.Transmission.WORDS,"three fragments, in order, exactly once")


func _modes() -> void:
	var detail := weather.detail
	detail.reset()
	detail.configure(true)
	for i in 930:
		detail.advance(0.1,0.2,-1)
	var before := post.clock
	var mark := post.rig.needle.transform
	_check(before>25.4 and before<26.2 and post.man.worn==1.0,"continuous from delivery to voice")
	Perception.push_suppression()
	weather._process(0.5)
	var silent := true
	for player in post.air.get_children():
		silent = silent and not player.playing
	_check(silent and post.clock==before,"no voice over a document")
	Perception.pop_suppression()
	weather.set_process(false)
	for i in 180:
		detail.advance(DT,0.9,i*DT)
	_check(post.clock==before and post.rig.needle.transform==mark and not receipt.radio.active,
			"danger holds tuning, breaks observation")
	_heard_words.clear()
	Sfx.played.connect(_listen)
	for i in 200:
		detail.advance(DT,0.9,-1)
	Sfx.played.disconnect(_listen)
	_check(_heard_words==["signal_wagon","signal_gate"],"resume without duplicate call")
	detail.configure(false)
	_check(not post.visible and post.clock==0 and post.extension==0 and post.tuning==0
			and receipt.lid==0 and not receipt.radio.active,"reduced motion resets the set")
	detail.configure(true)
	detail.advance(DT,0.9,-1)
	_check(not post.man.visible and not receipt.radio.active and post.visible,"no free observation on restart")
	scene.stage = scene.Stage.RELEASED
	detail.advance(DT,0.9,-1)
	_check(not post.visible and not receipt.radio.active,"leaving the yard ends the transmission")
	if DisplayServer.get_name()=="headless":
		scene.tree_exited.connect(_drain_audio)


func _drain_audio() -> void:
	# The receipt test leaves 3.2 simulated seconds after freeing the yard.
	# Pace those frames so the wall-clock mixer can release the last voices.
	var until := Time.get_ticks_msec()+600
	while Time.get_ticks_msec()<until:
		await get_tree().process_frame
		OS.delay_msec(10)


func _shot(i: int) -> void:
	var man := post.man
	var box := post.crate.position
	var eye := Vector3(14.55,1.52,-73.91)
	var target := Vector3(15.94,1.25,-76.55)
	var lamp := Vector3(15.31,1.96,-74.18)
	var power := 0.63
	var lens := 42.0
	if i<82:
		eye.x += 0.58*smoothstep(0,82,i)
	elif i<172:
		eye = Vector3(14.05,1.62,-73.62)
		target = man.position+Vector3.UP*1.35
		lens = lerpf(33,50,smoothstep(95,154,i))
	elif i<234:
		eye = Vector3(14.07,1.28,-74.94)
		target = box+Vector3(-0.39,0.074,0.028)
		lens = 40
		power = 0.36
	elif i<322:
		var s := smoothstep(234,322,i)
		eye = Vector3(12.13-0.31*s,1.47,-72.55+0.38*s)
		target = man.position+Vector3(0,1.13,-0.23)
		lamp = Vector3(12.21,2.44,-72.44)
		lens = lerpf(33,54,s)
		power = 0.87
	elif i<380:
		eye = Vector3(11.64,1.11,-73.49)
		target = box+Vector3(-0.16,0,0.035)
		lamp = Vector3(12.14,1.74,-73.52)
		lens = 42
		power = 0.48
	elif i<431:
		eye = Vector3(12.21,1.73,-73.25)
		target = Vector3(12.71,1.20,-73.66)
		lamp = Vector3(12.02,2.15,-73.19)
		lens = 37
		power = 0.34
	elif i<502:
		var s := smoothstep(431,475,i)
		eye = Vector3(11.79,1.24+0.62*s,-72.48)
		target = Vector3(12.72,1.33+0.66*s,-73.56)
		lamp = Vector3(12.14,2.05,-72.72)
		lens = lerpf(45,76,s)
		power = 0.49
	elif i<562:
		eye = Vector3(13.54,1.68,-73.27)
		target = box+Vector3(0.237,0.36,-0.055)
		lamp = Vector3(13.47,2.17,-73.35)
		lens = 39
		power = 0.37
	elif i<637:
		eye = Vector3(13.28,1.84,-74.36)
		target = man._head.global_position-Vector3.UP*0.06
		lamp = Vector3(13.42,2.17,-74.23)
		lens = 33
		power = 0.47
	elif i<707:
		eye = Vector3(13.37,1.62,-73.24)
		target = box+Vector3(0.053,0.32,-0.066)
		lamp = Vector3(13.37,1.89,-73.62)
		lens = 29
		power = 0.25
	elif i<759:
		eye = post.crate.to_global(Vector3(-0.245,0.407,0.24))
		target = Post.Cases.dial(post.crate)
		lamp = Vector3(12.21,1.99,-73.37)
		lens = 38
		power = 0.17
	elif i<846:
		eye = man.position+man.global_basis*Vector3(0.06,1.89,-0.87)
		target = man._head.global_position+Vector3(-0.046,0.0,0)
		lamp = Vector3(12.52,2.1,-74.11)
		lens = lerpf(36,28,smoothstep(766,846,i))
		power = 0.21
	elif i<942:
		eye = Vector3(13.82,1.70,-73.35-0.18*smoothstep(846,942,i))
		target = Vector3(12.84,1.47,-73.52)
		lamp = Vector3(13.37,2.07,-73.86)
		lens = 39
		power = 0.44
	else:
		var s := smoothstep(942,1019,i)
		eye = Vector3(11.53-0.94*s,1.63+0.51*s,-72.72+0.94*s)
		target = Vector3(12.92+0.43*s,1.41,-73.45)
		lamp = Vector3(11.97,2.38,-73.78)
		lens = lerpf(43,51,s)
		power = 0.63
	_camera(eye,target,lens)
	_bounce(lamp,power)


func _walk_start() -> Dictionary:
	post = weather.detail.post
	var record := not Engine.get_write_movie_path().is_empty()
	GameState.settings["sound_captions"] = true
	receipt.radio.fixed.connect(func(_target: GazeTarget): _observed = post.clock)
	if record:
		bay.started = true
		bay.clock = 59.0
		receipt.clock = receipt.FINISH
	return {"name":"SIGNAL","duration":36,"lead":0 if record else 65}


func _look(t: float) -> Vector3:
	var target := Vector3(16.32,1.62,-71.77)
	target = target.lerp(Vector3(15.85,2.22,-76.03),smoothstep(0.7,4.7,t))
	target = target.lerp(Vector3(15.0,2.17,-74.97),smoothstep(6.6,8.2,t))
	var track := post.crate.position+Vector3(0,0.91,0.23)
	target = target.lerp(track,smoothstep(8.15,9.3,t))
	target = target.lerp(Vector3(12.58,2.12,-73.69),smoothstep(15.5,17.92,t))
	target = target.lerp(Vector3(12.78,1.83,-73.36),smoothstep(18.2,21.5,t))
	target = target.lerp(Post.Cases.dial(post.crate),smoothstep(22.79,24.22,t))
	return target

extends "res://tools/check_garrison_life.gd"
## Pick up the original delivery at the second handoff. --walk uses live patrols and gaze.
const LoadCrew := preload("res://src/rendering/depot_load.gd")
const Rain := preload("res://src/rendering/garrison_weather.gd")
const Receipt := preload("res://src/rendering/depot_receipt.gd")
const VIEWS := {15:"door",47:"out",73:"sill",94:"pass",128:"cross",161:"turn",
		182:"desk",205:"lamp",226:"note",244:"order",281:"label",312:"reach",
		332:"clasp",353:"hand",376:"open",391:"dial",425:"set",441:"look",
		472:"ear",497:"sign",529:"pen",562:"ink",585:"pencil",622:"lift",
		662:"nod",693:"back",740:"return",772:"leaving",810:"inside",850:"close",
		884:"wait"}
var receipt: Receipt
var bay: LoadCrew
var weather: Rain
var _manual := false
var _sounds: Array[String] = []
var _written := 0
var _gap := 10.0


func _process(delta: float) -> void:
	if _manual:
		RenderingServer.force_draw(false,delta)


func _run() -> void:
	_manual = not Engine.get_write_movie_path().is_empty() and OS.get_cmdline_user_args().has("--offscreen")
	set_process(_manual)
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = false
	if OS.get_cmdline_user_args().has("--walk"):
		await _walk()
		return
	scene = _level(2,Vector3(8.49,1.58,-71.92),Vector3(17,1.22,-72),46)
	boy = scene.player
	boy.breath.set_physics_process(false)
	var street := scene.get_node("GarrisonStreet")
	street.set_process(false)
	street.set_physics_process(false)
	life = scene.get_node("GarrisonLife")
	life.set_process(false)
	Perception.set_act(0,0)
	scene.stage = scene.Stage.GARRISON
	scene.layout.open_barrier()
	weather = scene.get_node("FieldScenery/GarrisonWeather")
	weather.set_process(false)
	weather.sample(52.2)
	bay = weather.detail.delivery
	var guard := scene.get_node("YardGuard") as Enemy
	guard.show()
	guard.stand_down()
	guard.grotesque = 0.0
	guard._update_visual_params()
	guard.get_node("Chthonic")._sync_visibility()
	guard.gait._physics_process(DT)
	fill = OmniLight3D.new()
	fill.set_meta(&"visual_bounce",true)
	fill.omni_range = 7.64
	fill.light_size = 0.68
	fill.shadow_enabled = true
	scene.add_child(fill)
	for i in 12:
		await get_tree().physics_frame
	receipt = weather.detail.receipt
	receipt.radio.set_physics_process(false)
	_check(not receipt.radio.active and not receipt.radio.done,"no sight through closed wood")
	_check(receipt.crate == bay.cases[1] and scene.scout_targets().size()==3,"same case and three orders")
	_check(receipt._light.has_meta(&"visual_bounce") and not receipt.clerk.is_in_group("enemies"),
			"lantern and clerk never act as patrols")
	bay.started = true
	bay.clock = bay.FINISH-0.01
	weather.detail.advance(0.01,0.2,-1)
	var take := _prepare()
	Sfx.played.connect(_listen)
	Stealth.noise_emitted.connect(_noise)
	var record := not Engine.get_write_movie_path().is_empty()
	var roll := record and OS.get_cmdline_user_args().has("--roll")
	if roll:
		# A forced redraw can emit frame_post_draw twice on Windows.
		# Advance the actors once per movie tick, including on the first frame.
		await get_tree().process_frame
		print("TAKE START ",Engine.get_process_frames())
	for i in take.frames:
		weather._process(DT)
		life.advance(DT,boy.global_position)
		guard.gait._physics_process(DT)
		_shot(i)
		_measure()
		if roll:
			await get_tree().process_frame
		elif record and take.views.has(i):
			await _frames(3)
			_still(take.views[i])
	if roll:
		print("TAKE END ",Engine.get_process_frames()-1)
	_result()
	_check(noise==0 and scene.scouted.is_empty() and not Stealth.staring,"no free evidence")
	_sfx()
	Sfx.played.disconnect(_listen)
	Stealth.noise_emitted.disconnect(_noise)
	if not record:
		_modes()
	bay.silence()
	life.silence()
	await get_tree().create_timer(0.5,true,false,true).timeout
	scene.queue_free()
	await get_tree().create_timer(3.2,true,false,true).timeout
	_check(not is_instance_valid(bay),"all parts and voices released")
	print(take.name," failures ",failures)
	get_tree().quit(1 if failures else 0)


func _prepare() -> Dictionary:
	return {"name":"RECEIPT","frames":900,"views":VIEWS}


func _result() -> void:
	print("RECEIPT gap ",_gap," ink ",_written," error ",error," cues ",_sounds)
	_check(bay.done and receipt.lid==1 and receipt.radio.active and not receipt.clerk.visible
			and receipt.hinge.rotation.y==0 and receipt._light.light_energy==0,"left open after his return")
	_check(_gap>0.54 and _written>=45 and error<0.0001 and receipt.clerk.ink==1.0,
			"clear aisle and pencil touching the sheet")


func _listen(key: String, audio: AudioStreamPlayer3D) -> void:
	if bay.done and key.begins_with("depot_"):
		_sounds.append(key)
		_check(Sfx.is_world_bus(audio.bus),"diegetic "+key)


func _sfx() -> void:
	for key in ["hinge","latch","lantern","paper","clasp","lid","pencil"]:
		var count := 2 if key in ["hinge","latch","lantern","paper"] else 1
		_check(_sounds.count("depot_"+key)==count,key+" at the right count")


func _measure() -> void:
	var man := receipt.clerk
	for other in bay.men:
		_gap = minf(_gap,man.position.distance_to(other.position))
	if man.ink>0 and man.ink<1:
		_written += 1
		error = maxf(error,absf(man.paper.to_local(man.pencil.global_position).z-0.004))
	if receipt.clock<12.5 and receipt.radio.active:
		_check(false,"premature observation")


func _modes() -> void:
	var detail := weather.detail
	detail.reset()
	detail.configure(true)
	for i in 1425:
		detail.advance(DT,0.2,-1)
	var before := receipt.clock
	var mark := Receipt.Cases.handle(receipt.crate)
	_check(receipt.lid>0.1 and receipt.lid<0.9 and not receipt.radio.active,"walk from a cold start")
	Perception.push_suppression()
	weather._process(0.5)
	_check(receipt.clock==before,"menu holds the lid")
	Perception.pop_suppression()
	weather.set_process(false)
	for i in 193:
		detail.advance(DT,0.9,i*DT)
	_check(receipt.clock==before and mark==Receipt.Cases.handle(receipt.crate),"alert holds the lid")
	for i in 52:
		detail.advance(DT,0.1,-1)
	_check(receipt.radio.active and receipt.lid==1.0,"resumed onto dial")
	receipt.radio.held = 0.6
	detail.advance(DT,0.1,1.0)
	_check(not receipt.radio.active and receipt.radio.held==0,"danger breaks observation")
	detail.configure(false)
	_check(not receipt.visible and receipt._light.light_energy==0 and receipt.lid==0,"reduce motion")
	detail.configure(true)
	detail.advance(DT,0.2,-1)
	_check(not receipt.radio.active and bay.started,"restart on a closed case")


func _shot(i: int) -> void:
	var man := receipt.clerk
	var eye := Vector3(15.68,1.44,-73.70)
	var target := Vector3(15.96,1.07,-76.81)
	var lamp := Vector3(15.35,1.96,-74.18)
	var power := 0.63
	var lens := 42.0
	if i<84:
		eye.x += 0.20*smoothstep(0,84,i)
	elif i<172:
		eye = Vector3(14.03,1.44,-73.51)
		target = man.position+Vector3.UP*1.14
		lens = lerpf(39,57,smoothstep(95,154,i))
	elif i<230:
		eye = Vector3(13.96,1.02,-74.26)
		target = Vector3(14.68,1.12,-75.06)
		lens = 48
		power = 0.32
	elif i<302:
		eye = Vector3(14.66,1.61,-74.805)
		target = Vector3(14.98,1.34,-75.24)
		lens = 43
		power = 0.16
	elif i<384:
		eye = Vector3(14.435,1.6,-74.92)
		target = Vector3(14.99,1.28,-75.31).lerp(Vector3(15,1.47,-75.56),smoothstep(336,380,i))
		lens = 42
		power = 0.37
	elif i<436:
		eye = Vector3(14.82+0.07*smoothstep(384,436,i),1.57,-75.045)
		target = Vector3(14.992,1.428,-75.58)
		lamp = Vector3(14.62,1.89,-74.98)
		lens = 36
		power = 0.21
	elif i<490:
		eye = Vector3(14.15,1.76,-75.61)
		target = man._head.global_position-Vector3.UP*0.09
		lamp = Vector3(14.62,1.87,-75.73)
		lens = 31
		power = 0.22
	elif i<573:
		eye = man.paper.to_global(Vector3(-0.105,-0.06,0.345))
		target = man.paper.to_global(Vector3(0,-0.04,0))
		lamp = Vector3(14.56,1.98,-75.13)
		lens = 41
		power = 0.095
	elif i<680:
		eye = Vector3(13.99,1.54,-75.86)
		target = Vector3(14.91,1.41,-74.92)
		lamp = Vector3(14.58,1.91,-75.34)
		lens = 49
		power = 0.36
	elif i<804:
		eye = Vector3(14.69,1.7,-73.55)
		target = man.position+Vector3.UP*1.11
		lens = lerpf(53,34,smoothstep(690,800,i))
	else:
		var s := smoothstep(805,898,i)
		eye = Vector3(15.23,1.68,-73.62-0.64*s)
		target = Vector3(15.92,1.28,-76.74).lerp(Vector3(15,1.38,-75.58),s)
		lens = lerpf(42,35,s)
		power = 0.43
	_camera(eye,target,lens)
	_bounce(lamp,power)


func _walk_start() -> Dictionary:
	# Start the recorded excerpt just before the second case is set down.
	# Headless runs exercise both trips in real time before following the clerk.
	var record := not Engine.get_write_movie_path().is_empty()
	var lead := 0 if record else 33
	if record:
		bay.started = true
		bay.clock = 27.0
	return {"name":"RECEIPT","duration":33,"lead":lead}


func _look(t: float) -> Vector3:
	var target := Vector3(16.32,1.62,-71.77)
	target = target.lerp(Vector3(15.8,1.86,-75.77),smoothstep(0.7,4.7,t))
	target = target.lerp(Vector3(15.0,2.1,-74.94),smoothstep(6.5,9.7,t))
	target = target.lerp(Receipt.Cases.dial(receipt.crate),smoothstep(14.88,16.3,t))
	target = target.lerp(Vector3(15.98,1.82,-76.45),smoothstep(25.5,29.3,t))
	return target


func _walk() -> void:
	scene = load(str(GameState.ACTS[2].scene)).instantiate()
	scene.play_intro = false
	add_child(scene)
	boy = scene.player
	life = scene.get_node("GarrisonLife")
	weather = scene.get_node("FieldScenery/GarrisonWeather")
	bay = weather.detail.delivery
	for i in 12:
		await get_tree().physics_frame
	scene._apply_options(PackedStringArray(["--garrison","--pos=4.74,0.04,-69.37","--look=15.4,1.25,-72.15"]))
	scene.remember_place("Garrison")
	weather.sample(52.2)
	receipt = weather.detail.receipt
	var take := _walk_start()
	var lead: int = take.lead
	var hz := Engine.physics_ticks_per_second
	var suspicion := 0.0
	var old := boy.global_position
	Sfx.played.connect(_listen)
	print("WALK START ",Engine.get_process_frames())
	var watching := false
	for tick in (take.duration+lead)*hz:
		await get_tree().physics_frame
		var t := float(tick)/hz-lead
		var target := _look(t)
		boy.look_towards(target)
		if tick==hz:
			Input.action_press("move_forward")
		if boy.global_position.x>=9.30 or tick>=hz*3.7:
			Input.action_release("move_forward")
		if Stealth.staring and receipt.radio.held>0.25:
			watching = true
		for guard in get_tree().get_nodes_in_group("enemies"):
			suspicion = maxf(suspicion,guard.suspicion)
	Input.action_release("move_forward")
	print("WALK END ",Engine.get_process_frames()," ",boy.global_position," suspicion ",suspicion,
			" clock ",bay.clock," scouted ",scene.scouted," staring ",Stealth.staring)
	_check(bay.done and boy.global_position.distance_to(old)>3.6,"two cases")
	_sfx()
	_check(scene.guide_stage()=="GARRISON" and suspicion<1.0 and scene.scouted==["Radio"] and
			not Stealth.staring and watching,"one optional observation under live patrol")
	var saved: Dictionary = scene._story_state()
	scene.scouted.clear()
	receipt.radio.done = false
	scene._apply_story_state(saved)
	_check(receipt.radio.done and scene.scouted==["Radio"] and scene.scout_targets().size()==3,
			"restored without touching the orders")
	_check(GameState._clean_epilogue({"scouted":["Radio"],"memories":[],"album":[]},[]).scouted==["Radio"],
			"radio reaches the testimony")
	Sfx.played.disconnect(_listen)
	bay.silence()
	life.silence()
	scene.queue_free()
	await get_tree().create_timer(3.2,true,false,true).timeout
	# Fixed-step headless simulation can run much faster than the mixer.
	# Let its last boot and gear voices release in real time before quit.
	if DisplayServer.get_name()=="headless":
		var stop := Time.get_ticks_msec()+1200
		while Time.get_ticks_msec()<stop:
			OS.delay_msec(10)
			await get_tree().process_frame
	print(take.name," WALK failures ",failures)
	get_tree().quit(1 if failures else 0)

extends "res://tools/check_receipt.gd"
## Follow the sealed valise from the parked lorry to the officer's right hand.
const Detail := preload("res://src/rendering/dispatch.gd")
const North := preload("res://src/rendering/north_gate.gd")
const CUTS := {10:"bed",36:"latch",61:"tailgate",91:"first",112:"edge",133:"spring",
		150:"jump",162:"land",181:"upright",220:"watch",247:"step",274:"valise",
		318:"carry",357:"cross",406:"road",438:"lamp",470:"porch",505:"out",
		544:"turn",578:"meet",606:"report",641:"offer",667:"reach",689:"touch",
		703:"exchange",719:"glove",745:"seal",762:"stamp",778:"take",798:"reply",
		827:"leave",861:"part",907:"back",942:"cord",976:"in",1000:"shut",
		1064:"return",1145:"wet",1205:"end"}
var north: North
var detail: Detail
var _both := 0
var _carrying106 := true
var _shared106 := 0
var _worst := 0.0
var _lintel := 9.0
var _pass := 0
var _bag_id := 0
var _floor := 9.0


func _prepare() -> Dictionary:
	north = life.north
	detail = north.delivery
	scene.get_node("GarrisonStreet").restore_damage()
	scene.get_node("YardGuard").hide()
	life.rear.show()
	boy.global_position = Vector3(1.71,0.04,-99.46)
	scene.seven.set_physics_process(false)
	scene.dispatch.set_physics_process(false)
	north.started = true
	north.truck.show()
	north.clock = North.FINISH-0.01
	north.advance(DT,boy.global_position,-1,true)
	_bag_id = detail.bag.get_instance_id()
	var panel := detail.door.door.get_node("CommandPostDoor") as MeshInstance3D
	var bounds := panel.get_aabb()
	_check(bounds.size.z>1.2 and bounds.size.x<0.26 and bounds.position.z < -1.2,
			"office door runs north from the hinge even after the quarters are cached")
	_check(north.clock==North.FINISH and detail.clock==0 and not detail.bag.visible,"engine stopped first")
	_check(detail.find_children("*","CollisionObject3D",true,false).is_empty() and
			not detail.man.is_in_group("enemies") and not detail.officer.is_in_group("enemies"),"cosmetic actors")
	weather.sample(44.0)
	return {"name":"DISPATCH","frames":1230,"views":CUTS}


func _measure() -> void:
	var t := detail.clock
	var distance := maxf(detail.contact_error,maxf(detail.descent.contact_error,detail.door.contact_error))
	if distance>error:
		error = distance
		_worst = t
	if t<7:
		_lintel = minf(_lintel,detail.descent.clearance)
	if t>5.18 and detail.bag.visible:
		_floor = minf(_floor,detail.bag.to_global(Vector3(0,-0.388,0)).y)
	if detail.offered==1 and detail.accepted==1 and detail.bag.get_instance_id()==_bag_id:
		_both += 1
		var state := detail.support106
		var left: Vector4 = detail.man.gait._patrol._arms[1].get_instance_shader_parameter(&"grasp")
		var right: Vector4 = detail.officer.gait._patrol._arms[1].get_instance_shader_parameter(&"grasp")
		_carrying106 = _carrying106 and absf(state.x+state.y-1.)<.0001 and minf(left.z,right.z)<.001
		if state.x>.01 and state.y>.01:
			_shared106 += 1
			_carrying106 = _carrying106 and state.z>=0. and left.w<0. and right.w<0.
	if detail.bag.visible and t>18.91 and t<28:
		_gap = minf(_gap,detail.man.position.distance_to(detail.officer.position))
	if scene.dispatch.active:
		_pass += 1
		if t<5.77 or t>=18.91 or scene.receiving:
			_check(false,"one look cannot give the result")


func _result() -> void:
	print("DISPATCH error ",error," at ",_worst," head ",_lintel," gap ",_gap,
			" floor ",_floor," both ",_both," visible ",_pass," cues ",_sounds)
	_check(error<0.0001 and _lintel>0.02 and _floor>0.01,"clear of canvas and ground, hand contacts")
	_check(_carrying106 and _shared106>=4,"pouch supported during the glove change")
	_check(_gap>0.79 and _both>=11 and _pass>388,"shared handle and two observations")
	_check(detail.clock==Detail.FINISH and detail.door.lift==0 and not detail.officer.visible and
			not detail.bag.visible and detail.man.position.distance_to(Detail.Exit.HANDOFF)<0.01,
			"officer inside, messenger back at the truck")


func _listen(key: String, audio: AudioStreamPlayer3D) -> void:
	if key.begins_with("dispatch_"):
		_sounds.append(key)
		_check(Sfx.is_world_bus(audio.bus),"diegetic "+key)


func _sfx() -> void:
	for key in ["report","seal","dismiss","thud","hide","ring"]:
		var count := 3 if key in ["hide","ring"] else 1
		_check(_sounds.count("dispatch_"+key)==count,key+" at the right count")


func _modes() -> void:
	var ear := boy.global_position
	detail.reset()
	for i in 300:
		detail.advance(DT,ear)
	_check(scene.dispatch.active and not scene.receiving,"in view after the jump")
	scene.dispatch.done = true
	scene.dispatch.fixed.emit(scene.dispatch)
	_check(scene.saw_courier and not scene.dispatch.done and scene.scouted.is_empty(),"first sight only")
	for i in 400:
		detail.advance(DT,ear)
	_check(scene.dispatch.active and scene.receiving and scene.dispatch.held==0,"separate look at handover")
	var hold := detail.clock
	Perception.push_suppression()
	life.advance(DT,ear)
	_check(detail.clock==hold,"paused between hands")
	Perception.pop_suppression()
	GameState.settings["reduce_motion"] = true
	life.refresh()
	_check(not scene.saw_courier and not scene.dispatch.active and not detail.bag.visible and
			not detail.man.visible and not detail.officer.visible and detail.door.lift==0,"motion off")
	GameState.settings["reduce_motion"] = false
	life.refresh()
	scene.stage = scene.Stage.RELEASED
	life._process(DT)
	_check(not life.rear.visible and not scene.dispatch.active and detail.door.is_visible_in_tree()
			and detail.door.lift==0,"closed porch remains after release")


func _shot(i: int) -> void:
	var man := detail.man
	var officer := detail.officer
	var bag := detail.bag
	var eye := Vector3(8.81,1.88,-98.92)
	var target := Vector3(11.45,1.65,-97.85)
	var lamp := Vector3(10.49,2.13,-98.63)
	var lens := 35.0
	var power := 0.43
	if i<72:
		eye.x += 0.28*smoothstep(0,72,i)
	elif i<116:
		eye = Vector3(9.45,1.88,-99.02)
		target = Vector3(11.51,1.66,-97.97)
		lens = 45
		power = 0.22
	elif i<193:
		eye = Vector3(8.12,1.53,-100.36)
		target = Vector3(10.7,1.41,-97.85).lerp(Vector3(10.04,0.84,-97.85),smoothstep(127,159,i))
		lamp = Vector3(9.7,2.17,-98.96)
		lens = 51
	elif i<254:
		eye = Vector3(7.46,1.57,-99.09)
		target = man.position+Vector3.UP*1.23
		lamp = Vector3(8.08,1.87,-98.64)
		lens = 40
	elif i<311:
		eye = man.position+Vector3(-0.49,1.12,-1.37)
		target = bag.global_position-Vector3.UP*0.17
		lamp = man.position+Vector3(0,1.57,-1.03)
		power = 0.25
		lens = 39
	elif i<408:
		eye = Vector3(1.11,1.61,-100.32)
		target = man.position+Vector3.UP*1.04
		lamp = man.position+Vector3(-0.77,2.13,-1.14)
		power = 0.81
		lens = lerpf(31,43,smoothstep(321,395,i))
	elif i<465:
		eye = Vector3(-2.39,1.07,-96.77)
		target = man.position+Vector3.UP*1.08
		lamp = man.position+Vector3(-0.57,1.88,-1.21)
		power = 0.73
		lens = 35
	elif i<553:
		eye = Vector3(-1.36,1.76,-94.89)
		target = Vector3(-4.83,1.22,-92.56)
		lamp = Vector3(-3.64,1.82,-93.97)
		lens = 39
	elif i<639:
		eye = Vector3(-4.32,1.51,-93.87)
		target = man.position+Vector3.UP*1.48
		lamp = Vector3(-3.61,1.98,-93.18)
		lens = lerpf(54,36,smoothstep(561,599,i))
		power = 0.26
	elif i<682:
		eye = Vector3(-3.71,1.43,-94.36)
		target = Vector3(-3.91,1.22,-92.51)
		lamp = Vector3(-3.54,1.67,-93.41)
		lens = 39
		power = 0.28
	elif i<731:
		eye = Vector3(-3.74,1.43,-93.24)
		target = bag.global_position-Vector3.UP*0.07
		lamp = Vector3(-3.86,1.63,-93.18)
		power = 0.12
		lens = 43
	elif i<774:
		eye = bag.to_global(Vector3(0.097,-0.146,0.533))
		target = bag.to_global(Vector3(0,-0.207,0))
		lamp = eye+Vector3.UP*0.15
		power = 0.08
		lens = 39
	elif i<850:
		eye = Vector3(-3.71,1.65,-93.64)
		target = officer._head.global_position-Vector3.UP*0.103
		lamp = Vector3(-3.71,1.85,-93.02)
		power = 0.26
		lens = 34
	elif i<920:
		eye = Vector3(-2.8,1.53,-95.48)
		target = Vector3(-3.89,1.02,-92.55)
		lamp = Vector3(-3.81,1.81,-93.32)
		lens = 45
	elif i<968:
		eye = Vector3(-3.76,1.74,-92.32)
		target = officer.position+Vector3.UP*1.35
		lamp = Vector3(-4.73,1.97,-92.65)
		power = 0.24
		lens = 45
	elif i<1037:
		eye = Vector3(-2.73,1.69,-94.74)
		target = Vector3(-4.89,1.28,-92.46)
		lamp = Vector3(-3.94,1.92,-93.43)
		lens = 49
	else:
		eye = Vector3(3.69,1.6,-101.74)
		target = man.position+Vector3.UP*1.17
		lamp = man.position+Vector3(-0.67,1.87,-1.17)
		power = 0.8
		lens = lerpf(31,44,smoothstep(1050,1212,i))
	_camera(eye,target,lens)
	_bounce(lamp,power)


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
	north = life.north
	receipt = weather.detail.receipt
	GameState.settings["sound_captions"] = true
	detail = north.delivery
	scene._apply_options(PackedStringArray(["--garrison","--pos=-2.38,0.04,-96.43","--look=14,1.66,-97.85"]))
	scene.remember_place("Garrison")
	var hz := Engine.physics_ticks_per_second
	var suspicion := 0.0
	Sfx.played.connect(_listen)
	var record := not Engine.get_write_movie_path().is_empty()
	# Arrive too late to hear the radio. In a headless walk the player
	# waits through the shelling and the entire checkpoint sequence.
	weather.detail.post.clock = 32.0
	if record:
		scene.get_node("GarrisonStreet").restore_damage()
		north.started = true
		north.truck.show()
		north.clock = 33.99
	else:
		for i in 54*hz:
			await get_tree().physics_frame
			if north.clock>=33.99:
				break
		_check(scene.get_node("GarrisonStreet").finished and north.started,"arrival after the all clear")
	weather.sample(43.7)
	var old := boy.global_position
	print("WALK START ",Engine.get_process_frames())
	var watching := false
	var received := false
	var first := -1.0
	var last := -1.0
	for tick in 43*hz:
		await get_tree().physics_frame
		var t := detail.clock
		var seal := detail.bag.to_global(Detail.Bag.SEAL)
		var man := detail.man.position+Vector3.UP*1.41
		var target := Vector3(11.25,1.67,-97.85).lerp(man,smoothstep(3.47,5.34,t))
		target = target.lerp(seal,smoothstep(6.31,7.77,t)*(1.0-smoothstep(12.05,14.4,t)))
		target = target.lerp(Vector3(-3.87,1.45,-92.46),smoothstep(15.33,18.75,t))
		target = target.lerp(seal,smoothstep(20.76,22.17,t)*(1.0-smoothstep(25.28,27,t)))
		target = target.lerp(Vector3(-4.84,1.63,-92.46),smoothstep(28.11,31.61,t))
		target = target.lerp(man,smoothstep(33.64,36.98,t))
		boy.look_towards(target)
		if tick==hz/2:
			Input.action_press("move_forward")
		if boy.global_position.x>=2.61 or tick>=hz*3.0:
			Input.action_release("move_forward")
		if Stealth.staring and scene.dispatch.held>0.25:
			if scene.receiving:
				received = true
			else:
				watching = true
		if scene.saw_courier and first<0:
			first = t
		if scene.dispatch.done and last<0:
			last = t
		for guard in get_tree().get_nodes_in_group("enemies"):
			suspicion = maxf(suspicion,guard.suspicion)
	Input.action_release("move_forward")
	print("WALK END ",Engine.get_process_frames()," ",boy.global_position," suspicion ",suspicion,
			" clock ",detail.clock," scouted ",scene.scouted," two looks ",first," ",last)
	_check(boy.global_position.distance_to(old)>4.2 and detail.clock>=Detail.FINISH,"walk and delivery")
	_sfx()
	_check(scene.guide_stage()=="GARRISON" and suspicion<1.0 and scene.scouted==["Dispatch"] and
			not Stealth.staring and watching and received,"two looks under live patrol")
	_check(first>6.4 and first<18.9 and last>Detail.GIVE and last<27.62 and
			not scene.heard_seven,"observed without overhearing the call")
	var saved: Dictionary = scene._story_state()
	scene.scouted.clear()
	scene.dispatch.done = false
	scene._apply_story_state(saved)
	_check(scene.dispatch.done and scene.scouted==["Dispatch"] and scene.scout_targets().size()==3,
			"restored without touching the orders")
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
	print("DISPATCH WALK failures ",failures)
	get_tree().quit(1 if failures else 0)

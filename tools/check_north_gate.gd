extends "res://tools/check_receipt.gd"
## Test the moving checkpoint in isolation or follow both clues under live patrols.
const North := preload("res://src/rendering/north_gate.gd")
const Post := preload("res://src/rendering/depot_signal.gd")
const CUTS := {10:"far",54:"near",78:"hail",101:"halt",126:"braking",159:"seven",
		177:"crank",205:"ask",225:"open",249:"take",261:"get",284:"receive",
		312:"study",337:"label",355:"name",383:"seal",405:"read",432:"back",
		458:"give",469:"pass",492:"nod",519:"glass",546:"away",571:"handle",
		597:"touch",625:"raised",653:"boom",680:"wait",704:"wave",729:"move",
		752:"approach",783:"tyre",806:"axle",836:"rear",863:"curve",895:"lower",
		926:"shut",955:"return",987:"right",1026:"park",1066:"end"}
var north: North
var _lift := 1.0
var _see := 0
var _turns := Vector2i.ZERO
var _stable := true
var _lever := 0
var _through := 0
var _total := 0.0
var _slip := 0.0


func _prepare() -> Dictionary:
	north = life.north
	scene.get_node("GarrisonStreet").restore_damage()
	scene.get_node("YardGuard").hide()
	life.rear.show()
	boy.global_position = Vector3(-2.87,0.04,-96.8)
	scene.heard_seven = true
	scene.seven.set_physics_process(false)
	_check(not north.started and not scene.seven.active and not north.truck.visible,"waiting")
	_check(north.find_children("*","CollisionObject3D",true,false).is_empty() and
			not north.papers.driver.is_in_group("enemies"),"no new cover or AI")
	return {"name":"NORTH","frames":1080,"views":CUTS}


func _measure() -> void:
	var truck := north.truck
	error = maxf(error,maxf(north.papers.contact_error,north.bar.contact_error))
	var state := north.papers.support106
	if state.x>.01 and state.y>.01:
		_turns[int(north.clock>=12.)] += 1
		var grip := north.papers.closure106
		_stable = _stable and absf(state.x+state.y-1.)<.0001 and maxf(grip.x,grip.y)>.999
	if north.papers.inspecting>=1 and north.papers.held_by_guard and truck.opened==1:
		_see += 1
	if north.bar.grip>=1:
		_lever += 1
	if absf(truck.position.z-North.Barrier.AXLE.z)<2.86:
		_through += 1
		_lift = minf(_lift,north.bar.lift)
	_slip = maxf(_slip,_total-truck.travelled)
	_total = truck.travelled


func _result() -> void:
	print("NORTH read ",_see," crank ",_lever," clearance ",_lift," through ",_through,
			" error ",error," cues ",_sounds," at ",north.truck.position)
	_check(north.clock==North.FINISH and north.truck.position.x>13.9 and
			north.truck.position.z > -98.1 and _slip==0,"arrived in yard")
	_check(_stable and mini(_turns.x,_turns.y)>0,"wallet supported in both directions")
	_check(error<0.0001 and _see>=88 and _lever>=140,"paper and handle contacts")
	_check(_through>58 and _lift==1 and north.bar.lift==0,"arm clears all axles, returns")
	_check(north.sounds.motor==null and north._beam.light_energy==0 and
			not north.exhaust.visible and north.truck.opened==0,"engine off and glass up")


func _listen(key: String, audio: AudioStreamPlayer3D) -> void:
	if key.begins_with("north_") or key in Post.Transmission.WORDS:
		_sounds.append(key)
		_check(Sfx.is_world_bus(audio.bus),"diegetic "+key)


func _sfx() -> void:
	for key in ["halt","papers","forward","crank","ratchet","stop"]:
		var count := 2 if key in ["crank","ratchet","stop"] else 1
		_check(_sounds.count("north_"+key)==count,key+" at the right count")


func _modes() -> void:
	north.reset()
	var ear := boy.global_position
	scene.heard_seven = false
	_check(not north.advance(DT,ear,-1,true),"wait for dispatch")
	weather.detail.post.clock = 31.7
	_check(not north.advance(DT,ear,6.1,false) and not north.advance(DT,ear,-1,false),
			"wait for all clear")
	_check(north.advance(DT,ear,-1,true) and not scene.seven.active,"unheard truck, no clue")
	scene.heard_seven = true
	north.clock = North.Truck.DEPART
	var obstruction := Vector3(0,0,-99.6)
	for i in 145:
		north.advance(DT,obstruction,-1,true)
		if north.blocked:
			break
	var hold := north.clock
	var clearance := obstruction.z-north.truck.marks[0].global_position.z
	print("NORTH waiting at ",hold," clearance ",clearance)
	_check(hold>North.Truck.DEPART and clearance>0.70 and clearance<3.0,
			"brake before reaching the pedestrian")
	for i in 12:
		north.advance(DT,obstruction,-1,true)
	_check(north.clock==hold and north.blocked and north.bar.lift==1 and north.truck.speed==0,
			"wait for the boy")
	var patrol := scene.get_node("StreetPatrol") as Enemy
	var origin := patrol.global_position
	patrol.global_position = obstruction
	patrol.show()
	north.advance(DT,ear,-1,true)
	_check(north.blocked and north.clock==hold,"wait for patrol")
	patrol.hide()
	patrol.global_position = origin
	north.advance(DT,ear,-1,true)
	_check(not north.blocked and north.clock>hold and scene.seven.active,"restart after obstruction")
	Perception.push_suppression()
	hold = north.clock
	life.advance(DT,ear)
	_check(north.clock==hold and north.sounds.motor==null,"menu suspends vehicle")
	Perception.pop_suppression()
	GameState.settings["reduce_motion"] = true
	life.refresh()
	_check(not north.visible and not north.started and north._beam.light_energy==0 and
			not scene.seven.active,"no animated checkpoint")
	GameState.settings["reduce_motion"] = false
	life.refresh()
	life.advance(DT,ear)
	scene.stage = scene.Stage.RELEASED
	life._process(DT)
	_check(not life.rear.visible and not north.started and north.sounds.motor==null and
			not scene.seven.active,"gate clear after interview")


func _shot(i: int) -> void:
	var truck := north.truck
	var man := life.runners[0]
	var eye := Vector3(1.37,1.56,-99.25)
	var target := Vector3(0,1.44,-109)
	var lamp := Vector3(0.65,2.2,-103.23)
	var lens := 32.0
	var power := 0.48
	if i<67:
		eye.x -= 0.66*smoothstep(0,67,i)
	elif i<116:
		eye = Vector3(1.26,1.70,-108.35)
		target = man.global_position+Vector3.UP*1.31
		lamp = Vector3(0.84,2.31,-107.12)
		lens = 35
	elif i<168:
		eye = Vector3(-1.14,1.40,-104.57)
		target = truck.marks[0].global_position
		lens = lerpf(39,30,smoothstep(116,168,i))
	elif i<233:
		eye = Vector3(3.43,1.82,-105.38)
		target = Vector3(1.09,1.53,-107.15)
		lamp = Vector3(1.15,2.09,-106.14)
		lens = 35
	elif i<277 or (i>=443 and i<481):
		eye = Vector3(1.055,1.94,-107.84)
		target = Vector3(0.95,1.75,-107.14)
		lamp = Vector3(1.15,2.02,-107.52)
		lens = 42
		power = 0.16
	elif i<322 or (i>=399 and i<443):
		eye = Vector3(1.07,1.8,-108.07)
		target = man.global_position+Vector3(-0.13,1.43,-0.06)
		lamp = Vector3(1.14,1.97,-107.47)
		lens = 41
		power = 0.39
	elif i<399:
		var paper := north.papers.paper
		eye = paper.to_global(Vector3(0.119,0.055,0.454))
		target = paper.global_position
		lamp = eye+Vector3.UP*0.16
		lens = 39
		power = 0.07
	elif i<559:
		eye = Vector3(2.84,1.79,-105.88)
		target = Vector3(0.84,1.59,-107.09).lerp(Vector3(1.72,1.32,-105.47),smoothstep(510,556,i))
		lamp = Vector3(1.27,2.18,-106.04)
		lens = lerpf(41,58,smoothstep(510,556,i))
	elif i<618:
		eye = Vector3(1.4,1.60,-105.56)
		target = north.bar.handle()
		lamp = Vector3(1.49,1.71,-105.34)
		lens = 34
		power = 0.18
	elif i<674:
		eye = Vector3(-2.43,1.32,-98.92)
		target = Vector3(0.65,2.58,-104.35)
		lens = 51
	elif i<723:
		eye = Vector3(1.34,1.80,-107.02)
		target = man.global_position+Vector3.UP*1.27
		lens = 40
		lamp = Vector3(1.42,2.31,-106.55)
	elif i<769:
		eye = Vector3(-1.86,1.57,-100.81)
		target = truck.marks[0].global_position
		lens = 41
	elif i<828:
		eye = Vector3(-1.80,0.43,-103)
		target = Vector3(-0.57,0.68,-104.48)
		lamp = Vector3(-1.29,1.03,-104.11)
		lens = 52
	elif i<940:
		eye = Vector3(-4.76,3.03,-94.5)
		target = Vector3(1.19,1.52,-100.70).lerp(Vector3(0.80,1.83,-104.65),smoothstep(858,911,i))
		lamp = Vector3(-1.16,2.35,-100).lerp(Vector3(1.72,2.52,-103),smoothstep(858,911,i))
		lens = lerpf(48,24,smoothstep(858,911,i))
	else:
		eye = Vector3(15.69,1.60,-91.29)
		target = truck.position+Vector3.UP*1.25
		lamp = target+Vector3(1.62,1.16,2.21)
		lens = lerpf(30,41,smoothstep(944,1030,i))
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
	scene._apply_options(PackedStringArray(["--garrison","--pos=8.95,0.04,-70.42","--look=12.8,2.25,-73.72"]))
	scene.remember_place("Garrison")
	weather.sample(52.2)
	var hz := Engine.physics_ticks_per_second
	var suspicion := 0.0
	Sfx.played.connect(_listen)
	var record := not Engine.get_write_movie_path().is_empty()
	if record:
		bay.started = true
		bay.clock = Post.START+24.47
		receipt.clock = receipt.FINISH
	print("RADIO START ",Engine.get_process_frames())
	for i in (8 if record else 110)*hz:
		await get_tree().physics_frame
		var clock: float = weather.detail.post.clock
		if clock>31.64:
			break
		if clock<29.1 and scene.heard_seven:
			_check(false,"premature clue")
	print("RADIO END ",Engine.get_process_frames()," ",weather.detail.post.clock," heard ",
			scene.heard_seven," clues ",scene.scouted," at ",boy.global_position)
	_check(scene.heard_seven and not north.started and _sounds.has("signal_wagon") and
			_sounds.has("signal_gate") and scene.scouted.is_empty(),"heard the two fragments")
	var heard: Dictionary = scene._story_state()
	scene.heard_seven = false
	scene._apply_story_state(heard)
	_check(scene.heard_seven and not scene.seven.done,"remembered on resume")
	# Cut from the depot to the north street. Only the movie skips the shelling.
	scene._apply_options(PackedStringArray(["--pos=-3.13,0.04,-92.30","--look=0,2.32,-106.50"]))
	if record:
		scene.get_node("GarrisonStreet").restore_damage()
	else:
		for i in 19*hz:
			await get_tree().physics_frame
			if north.started:
				break
		_check(scene.get_node("GarrisonStreet").finished and north.started,"waited out the fire")
	var old := boy.global_position
	print("WALK START ",Engine.get_process_frames())
	var watching := false
	for tick in 37*hz:
		await get_tree().physics_frame
		var t := north.clock
		var mark := north.truck.marks[0].global_position
		var target := Vector3(0,2.38,-109).lerp(mark,smoothstep(3.84,5.48,t))
		var guard_at := life.runners[0].global_position + Vector3.UP*1.52
		target = target.lerp(guard_at,smoothstep(7.7,9.21,t)*(1.0-smoothstep(23.23,25.25,t)))
		target = target.lerp(north.truck.position+Vector3.UP*1.63,smoothstep(25.70,27.18,t))
		boy.look_towards(target)
		if tick==hz/2:
			Input.action_press("move_forward")
		if boy.global_position.z<=-96.4 or tick>=hz*2.7:
			Input.action_release("move_forward")
		if Stealth.staring and scene.seven.held>0.25:
			watching = true
		for guard in get_tree().get_nodes_in_group("enemies"):
			suspicion = maxf(suspicion,guard.suspicion)
	Input.action_release("move_forward")
	print("WALK END ",Engine.get_process_frames()," ",boy.global_position," suspicion ",suspicion,
			" clock ",north.clock," scouted ",scene.scouted," staring ",Stealth.staring)
	_check(boy.global_position.distance_to(old)>3.6 and north.clock>=North.FINISH,"walk and passage")
	_sfx()
	_check(scene.guide_stage()=="GARRISON" and suspicion<1.0 and scene.scouted==["Seven"] and
			not Stealth.staring and watching,"linked plate and radio under live patrol")
	var saved: Dictionary = scene._story_state()
	scene.scouted.clear()
	scene.seven.done = false
	scene._apply_story_state(saved)
	_check(scene.seven.done and scene.scouted==["Seven"] and scene.scout_targets().size()==3,
			"restored without touching the orders")
	saved.erase("heard_seven")
	scene._apply_story_state(saved)
	_check(not scene.seven.done and scene.scouted.is_empty(),"no plate without radio")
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
	print("NORTH WALK failures ",failures)
	get_tree().quit(1 if failures else 0)

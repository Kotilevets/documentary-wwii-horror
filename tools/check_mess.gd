extends "res://tools/check_garrison_life.gd"
## Real serving clock, real street alarm. Only the shot positions, the
## player's initial placement, weather and fill light are for the film.
const Street := preload("res://src/rendering/garrison_street.gd")
const Mess := preload("res://src/rendering/mess_queue.gd")
const VIEWS := {3:"yard",23:"cook",39:"scoop",54:"raise",68:"reach",80:"pour",89:"soup",101:"tin",
		114:"turn",135:"pass",157:"wait",177:"next",205:"second",245:"hand",265:"tip",281:"eat",317:"away",
		349:"ask",383:"reply",401:"pair",438:"meal",465:"both",486:"listen",508:"duck",533:"run",
		548:"escape",576:"shelter",619:"before",641:"blast",672:"after",728:"down",789:"peek",834:"return",
		869:"behind",909:"place",962:"check",1002:"again",1028:"last",1076:"end"}
var street: Street
var mess: Mess
var minimum := 20.0
var peak := 0.0
var stream := 0
var stopped := 0
var low := 0.0
var _worst := [0.0,0.0,0.0]
var _when := [0,0,0]
var _tick := 0


# Keep the movie clock in step with the mixer even on a desktop where
# the hidden window stops receiving automatic draws. Use this flag with
# --disable-render-loop. The normal project never forces a frame.
func _process(delta: float) -> void:
	RenderingServer.force_draw(false,delta)


func _run() -> void:
	set_process(not Engine.get_write_movie_path().is_empty() and OS.get_cmdline_user_args().has("--offscreen"))
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = false
	if OS.get_cmdline_user_args().has("--walk"):
		await _walk()
		return
	scene = _level(2,Vector3(8.7,1.58,-78.18),Vector3(12,1.4,-80),42)
	boy = scene.player
	boy.breath.set_physics_process(false)
	street = scene.get_node("GarrisonStreet")
	life = scene.get_node("GarrisonLife")
	life.set_process(false)
	street.set_process(false)
	street.set_physics_process(false)
	Perception.set_act(0,0)
	scene.stage = scene.Stage.GARRISON
	life.rear.show()
	mess = life.mess
	var weather := scene.get_node("FieldScenery/GarrisonWeather")
	weather.set_process(false)
	weather.sample(57.0)
	fill = OmniLight3D.new()
	fill.set_meta(&"visual_bounce", true)
	fill.omni_range = 6.4
	fill.light_size = 0.71
	fill.shadow_enabled = true
	scene.add_child(fill)
	for i in 12:
		await get_tree().physics_frame
	var lamp := scene.get_node("Environment/CookLamp") as OmniLight3D
	Stealth._scan_lights()
	_check(lamp.visible and lamp.has_meta(&"visual_bounce") and lamp not in Stealth._lights,"lamp excluded from detection")
	_check(mess.men.size() == 3 and mess.ware.tins.size() == 2, "one cook and two diners")
	_check(mess.find_children("*","CollisionObject3D",true,false).is_empty() and
			mess.find_children("*","Light3D",true,false).is_empty(),"no extra cover, lights or obstacles")
	for man in mess.men:
		_check(not man.is_in_group(&"enemies") and man in weather.steps.patrol._actors,"only a wet uniform and boots")
	Sfx.played.connect(_monitor)
	Stealth.noise_emitted.connect(_noise)
	var record := not Engine.get_write_movie_path().is_empty()
	var roll := record and OS.get_cmdline_user_args().has("--roll")
	if roll:
		print("TAKE START ", Engine.get_process_frames())
	for i in 1080:
		_tick = i
		if i == 480:
			boy.global_position = Vector3(7.5,0.04,-84)
		street._process(DT)
		life.advance(DT,boy.global_position)
		_observe(i)
		_shot(i)
		if roll:
			await RenderingServer.frame_post_draw
		elif record and VIEWS.has(i):
			await _frames(3)
			_still(VIEWS[i])
	if roll:
		print("TAKE END ", Engine.get_process_frames())
	print("MESS spacing ",minimum," peak ",peak," stream ",stream," grips ",_worst," at ",_when)
	_check(_worst.max() < 0.002, "hands on handles within two millimetres")
	_check(minimum > 0.61 and peak > 2.8 and peak < 3.8, "queue spacing and running speed")
	_check(stream in range(40,54) and cues.count("kitchen_pour")==2, "two audible pours")
	_check(cues.count("kitchen_scoop")==2 and cues.count("kitchen_tin")==2,"scoop then take bowl")
	_check(cues.count("kitchen_talk")>=4 and cues.count("kitchen_spoon")>=4,"voices and spoons")
	_check(stopped == 0 and street.finished and street.alert_time() < 0, "quiet through alarm")
	_check(noise == 0 and scene.scouted.is_empty() and not Stealth.staring,"no evidence")
	_check_stream_edges()
	_modes()
	Stealth.noise_emitted.disconnect(_noise)
	Sfx.played.disconnect(_monitor)
	if not record:
		_interruptions()
	life.silence()
	await get_tree().create_timer(0.45,true,false,true).timeout
	scene.queue_free()
	await get_tree().create_timer(3.2,true,false,true).timeout
	_check(not is_instance_valid(mess),"kitchen released")
	print("MESS failures ",failures)
	get_tree().quit(1 if failures else 0)


func _check_stream_edges() -> void:
	var ware := mess.ware
	var lip := ware.cup.position - ware.cup.basis.x * 0.079
	var end_y := lip.y - 0.0981
	var fall := sqrt((lip.y - end_y)/4.905)
	for age in [0.000001, 0.64+fall-0.000001]:
		ware.pour(age, end_y)
		_check(ware.flow.visible_instance_count == 0,"sub-millimetre stream hidden at "+str(age))
	for age in [0.001, 0.64+fall-0.001]:
		ware.pour(age, end_y)
		_check(ware.flow.visible_instance_count == ware.PARTS,"visible stream at "+str(age))
	ware.pour(0.0, end_y)


func _monitor(key: String, audio: AudioStreamPlayer3D) -> void:
	if key.begins_with("kitchen_"):
		cues.append(key)
		print("KITCHEN ",_tick," ",key)
		if mess._alarm:
			stopped += 1
		_check(Sfx.is_world_bus(audio.bus),"world audio "+key)


func _hand(index: int, side: int, target: Vector3) -> void:
	var man := mess.men[index]
	var arm := man.gait._patrol._arms[side]
	var joint: Vector4 = arm.get_instance_shader_parameter(&"joint")
	var actual := arm.to_global(Vector3(joint.y,joint.z,joint.w))
	var delta := actual.distance_to(target)
	if delta > _worst[index]:
		_when[index] = _tick
		_worst[index] = delta


func _observe(i: int) -> void:
	var ware := mess.ware
	var a := mess.men[1]
	var b := mess.men[2]
	var cook := mess.men[0]
	minimum = minf(minimum,minf(a.position.distance_to(b.position),minf(a.position.distance_to(cook.position),b.position.distance_to(cook.position))))
	peak = maxf(peak,maxf(a.gait.speed,b.gait.speed))
	if ware.flow.visible_instance_count > 0:
		stream += 1
	if not mess._alarm:
		_hand(0,1,ware.shaft.to_global(Vector3.UP*ware.LENGTH))
	for j in 2:
		_hand(j+1,0,ware.tins[j].to_global(ware.HANDLE))
		_hand(j+1,1,ware.spoons[j].global_position)
	match i:
		88: _check(mess.fill.x>0.1 and mess.fill.y==0 and ware.flow.visible_instance_count>0,"first tin filling")
		198: _check(mess.fill.x==1 and mess.fill.y==0 and b.position.distance_to(mess.FRONT)<0.02,"next man at boiler")
		297: _check(mess.fill.x>0.7 and mess.fill.y>0.95,"two rations")
		539:
			_check(mess.shelter.y>mess.shelter.x and mess.shelter.x>0.1,"separate departures")
			var old := mess.clock
			var start := a.position
			Perception.push_suppression()
			life.advance(2.0,boy.global_position)
			_check(mess.clock==old and a.position==start,"a document freezes their route")
			Perception.pop_suppression()
			life.set_process(false)
		640:
			low = mess.clock
			_check(mess.shelter==Vector2.ONE and a.gait.brace.x>0.93 and cook.gait.brace.x>0.9,"three heads down at impact")
		825: _check(mess.clock==low and mess.shelter.x<mess.shelter.y,"first man returns before second")
		1050: _check(mess.clock>low and mess.shelter.is_zero_approx(),"resume unfinished meal")


# Interrupt the first and second pour, queue handover, raised spoon and
# change of places. Each path is reversible from the exact stopped pose.
func _interruptions() -> void:
	var a := mess.men[1]
	var b := mess.men[2]
	var room := 9.0
	for point: float in [0.42,2.85,5.25,8.85,11.44,14.33,26.67,47.02,49.94]:
		mess.clock = point-DT
		mess.advance(DT,-1.0)
		var food := mess.fill
		var one := a.position
		var two := b.position
		for k in range(24,487,3):
			mess.advance(0.10,k*DT)
			room = minf(room,a.position.distance_to(b.position))
			if mess.ware.flow.visible_instance_count or a.position.x<=11.09 or b.position.x<=11.09 \
					or a.position.x>=12.76 or b.position.x>=12.76:
				room = 0.0
		_check(is_equal_approx(mess.clock,point) and mess.fill==food and a.position.is_equal_approx(one) and b.position.is_equal_approx(two),
				"same place and ration at %.2f" % point)
	_check(room > 0.61,"keep clear of wire, shed and other soldier")
	mess.advance(0.12,-1.0)
	_check(mess.clock<0.1 and mess.fill.is_zero_approx(),"next serving cycle")


func _modes() -> void:
	GameState.settings["reduce_motion"] = true
	life.refresh()
	_check(not mess.visible and mess.clock==0.0 and mess.ware.flow.visible_instance_count==0,"reduced motion")
	GameState.settings["reduce_motion"] = false
	GameState.settings["scenery"] = false
	life.refresh()
	_check(not life.visible and not life.bubbling,"scenery off")
	GameState.settings["scenery"] = true
	life.refresh()
	life.set_process(false)
	life.advance(DT,boy.global_position)
	_check(mess.visible and life.mess==mess and mess.men.size()==3,"resume once")


func _shot(i: int) -> void:
	var a := mess.men[1]
	var b := mess.men[2]
	var eye := Vector3(11.26,1.81,-77.21)
	var goal := Vector3(12.12,1.32,-79.77)
	var angle := 50.0
	_bounce(Vector3(11.68,2.52,-78.79),1.01)
	if i < 46:
		eye = Vector3(11.18,2.64,-77.09)
		angle -= 5.0*smoothstep(0,49,i)
	elif i < 109:
		eye = Vector3(11.20,1.912,-80.52)
		goal = Vector3(12.31,1.499,-80.64).lerp(Vector3(12.07,1.34,-79.94),smoothstep(42,78,i))
		angle = 41.0
		_bounce(Vector3(11.43,2.34,-79.90),0.42)
	elif i < 186:
		eye = Vector3(11.94,1.75,-77.05)
		goal = Vector3(12.05,1.15,-79.54)
		angle = 45.0
	elif i < 260:
		eye = Vector3(11.46,1.742,-80.282)
		goal = Vector3(12.40,1.53,-80.12)
		angle = 47.0
		_bounce(Vector3(11.37,2.43,-79.86),0.41)
	elif i < 307:
		eye = Vector3(11.30,1.56,-78.75)
		goal = Vector3(12.26,1.438,-78.21)
		angle = 37
		_bounce(Vector3(11.4,2.28,-78.94),0.5)
	elif i < 407:
		eye = Vector3(12.01,1.56,-79.83)
		goal = Vector3(12.04,1.366,-78.21)
		angle = 41
		_bounce(Vector3(12.07,2.32,-79.19),0.52)
	elif i < 505:
		eye = Vector3(11.87,1.58,-76.56)
		goal = Vector3(12.0,1.38,-78.28)
		angle = 40
		_bounce(Vector3(11.85,2.24,-77.41),0.58)
	elif i < 595:
		var s := smoothstep(507,572,i)
		eye = Vector3(11.92,1.57,-75.57+3.43*s)
		goal = (a.position+b.position)*0.5+Vector3.UP*1.03
		angle = 47
		_bounce(eye+Vector3(-0.49,1.15,0),1.27)
	elif i < 694:
		eye = Vector3(11.19,1.38,-75.93)
		goal = Vector3(12.37,1.26,-75.21)
		angle = 40
		_bounce(Vector3(11.65,2.17,-75.77),0.49)
	elif i < 798:
		var s := smoothstep(685,824,i)
		eye = Vector3(11.18,1.19+0.12*s,-80.12+0.26*s)
		goal = Vector3(12.53,1.225+0.041*s,-80.06)
		angle = 46.0
	elif i < 942:
		eye = Vector3(11.98,2.22,-80.09)
		goal = (a.position+b.position)*0.5+Vector3.UP*0.94
		angle = 34.0+19.0*smoothstep(807,891,i)
		_bounce(Vector3(11.39,3.01,-78.61),1.26)
	else:
		var s := smoothstep(945,1090,i)
		eye = Vector3(12.01,1.65,-76.45-0.31*s)
		goal = Vector3(12.01,1.38,-78.29)
		angle = 41
		_bounce(Vector3(11.89,2.31,-77.43),0.55)
	if i < 505 or (i >= 694 and i < 798) or i > 936:
		fill.light_energy *= 0.32
	_camera(eye,goal,angle)


# From outside the wire. Leave the normal AI, sight cone, weather, camera,
# HUD and controller active. No forced gestures or manual kitchen clock.
func _walk() -> void:
	scene = load(str(GameState.ACTS[2].scene)).instantiate()
	scene.play_intro = false
	add_child(scene)
	boy = scene.player
	life = scene.get_node("GarrisonLife")
	mess = life.mess
	for i in 12:
		await get_tree().physics_frame
	scene._apply_options(PackedStringArray(["--garrison","--pos=8.23,0.04,-76.45","--look=12,1.44,-79.95"]))
	scene.remember_place("Garrison")
	scene.get_node("FieldScenery/GarrisonWeather").sample(53.3)
	var hz := Engine.physics_ticks_per_second
	var suspicion := 0.0
	Sfx.played.connect(_monitor)
	print("WALK START ", Engine.get_process_frames())
	Input.action_press("move_forward")
	for tick in 19 * hz:
		await get_tree().physics_frame
		_tick = tick
		var t := float(tick)/hz
		var goal := Vector3(12.06,1.415,-79.98)
		goal = goal.lerp(Vector3(12.11,1.389,-78.18),smoothstep(4.53,7.17,t))
		goal = goal.lerp(Vector3(12.05,1.392,-79.85),smoothstep(7.5,8.48,t))
		goal = goal.lerp(Vector3(12.06,1.417,-78.18),smoothstep(9.71,12.41,t))
		boy.look_towards(goal)
		if boy.global_position.x >= 9.96:
			Input.action_release("move_forward")
		# Step sideways so the two men at the wall no longer overlap.
		if tick == 12*hz:
			Input.action_press("move_left")
		if boy.global_position.z < -79.44:
			Input.action_release("move_left")
		for guard in get_tree().get_nodes_in_group("enemies"):
			suspicion = maxf(suspicion,guard.suspicion)
	Input.action_release("move_forward")
	Input.action_release("move_left")
	_check(boy.global_position.z < -79.41 and boy.global_position.x < 10.77,"side step outside the wire")
	print("WALK END ", Engine.get_process_frames()," ",boy.global_position," suspicion ",suspicion," clock ",mess.clock)
	_check(cues.count("kitchen_pour")==2 and mess.fill.y > 0.5,"two meals in the regular level")
	_check(cues.has("kitchen_talk") and cues.has("kitchen_spoon"),"audible from the street")
	_check(scene.guide_stage()=="GARRISON" and scene.scouted.is_empty() and not Stealth.staring and suspicion==0.0,"no arrest or observation")
	Sfx.played.disconnect(_monitor)
	life.silence()
	scene.queue_free()
	await get_tree().create_timer(3.2,true,false,true).timeout
	print("MESS WALK failures ",failures)
	get_tree().quit(1 if failures else 0)

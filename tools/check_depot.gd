extends "res://tools/check_garrison_life.gd"
## Exercise the same truck, alarms and sound emitters as the depot.
const LoadCrew := preload("res://src/rendering/depot_load.gd")
const Rain := preload("res://src/rendering/garrison_weather.gd")
const VIEWS := {6:"yard",57:"reverse",109:"back",146:"axle",175:"brake",
		196:"open",222:"cab",245:"hands",262:"hinge",284:"down",298:"boot",312:"door",337:"away",
		354:"reach",375:"grip",403:"haul",426:"light",445:"spark",470:"draw",492:"puff",
		508:"swing",533:"turn",558:"canvas",585:"set",606:"release",661:"backward",702:"return",
		748:"again",783:"second",814:"out",858:"lift",904:"round",953:"face",985:"bench",
		1017:"place",1041:"both",1094:"rest"}
var bay: LoadCrew
var weather: Rain
var _manual := false
var clearance := 100.0
var max_speed := 0.0
var closest := 100.0
var contact := 0
var peak := 0.0
var frame := 0
var _spots: Array[Vector3] = []
var _sounds: Array[String] = []
var _old: Array[Vector3] = []
var _worst := 0
var _nearest := 0
var _touch := 0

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
	_check(bay.men==weather.detail.men and bay.men.size()==2,"original storemen")
	_check(bay.find_children("*","CollisionObject3D",true,false).is_empty() and
			bay.find_children("*","Light3D",true,false).is_empty(),"no new cover, lights or collision")
	_check(get_tree().get_nodes_in_group("scout_trucks").size()==4 and
			not bay.driver.is_in_group("enemies"),"same scouting targets")
	_check(not bay.started,"no premature start")
	for man in bay.men:
		_old.append(man.position)
	_spots = [guard.position,Vector3(17.01,0,-74.77),Vector3(12.99,0,-74.77)]
	Sfx.played.connect(_listen)
	Stealth.noise_emitted.connect(_noise)
	var record := not Engine.get_write_movie_path().is_empty()
	var roll := record and OS.get_cmdline_user_args().has("--roll")
	if roll:
		print("TAKE START ",Engine.get_process_frames())
	for i in 1110:
		frame = i
		weather._process(DT)
		life.advance(DT,boy.global_position)
		guard.gait._physics_process(DT)
		_shot(i)
		_measure()
		if roll:
			await RenderingServer.frame_post_draw
		elif record and VIEWS.has(i):
			await _frames(3)
			_still(VIEWS[i])
	if roll:
		print("TAKE END ",Engine.get_process_frames())
	print("FREIGHT gap ",clearance," at ",_nearest," closest ",closest," speed ",max_speed," at ",_worst,
			" error ",error," at ",_touch," contacts ",contact," cues ",_sounds)
	_check(bay.done and bay.gate==1.0 and bay.truck.door.rotation.y==0.0,"finished, door latched")
	_check(bay.driver.smoke.lit and peak>0.92,"driver lights up")
	_check(contact>890 and error<0.026,"both hands stay on the load")
	_check(clearance>0.46 and closest>0.66 and max_speed<3.1,"clearance and continuous paths")
	_check(scene.scouted.is_empty() and noise==0 and not Stealth.staring,"no free scouting or evidence")
	_delivery()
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
	print("FREIGHT failures ",failures)
	get_tree().quit(1 if failures else 0)


func _listen(key: String, audio: AudioStreamPlayer3D) -> void:
	if key.begins_with("depot_"):
		_sounds.append(key)
		_check(Sfx.is_world_bus(audio.bus),"diegetic "+key)


func _measure() -> void:
	for i in 2:
		var p := bay.men[i].position
		var speed := p.distance_to(_old[i])/DT
		if speed>max_speed:
			_worst = frame
			max_speed = speed
		_old[i] = p
		for point in _spots:
			if p.distance_to(point)<clearance:
				clearance = p.distance_to(point)
				_nearest = frame
		closest = minf(closest,p.distance_to(bay.men[1-i].position))
		if bay.contacts[i]==1.0 and not bay.done:
			contact += 1
			if bay.grips[i].error > error:
				_touch = frame
				error = bay.grips[i].error
	peak = maxf(peak,bay.driver.smoke.inhale)
	if frame==108:
		_check(bay.truck.spin>1.0 and is_instance_valid(bay._motor),"backing with motor and wheels")
	if frame==281:
		_check(bay.truck.door.rotation.y < -1.0 and bay.gate>0.5,"door and gate independently open")
	if frame==445:
		_check(bay.driver.smoke.flame.visible,"flame at the tip")
	if frame==620:
		_check(bay.cases[0].position.z < -75 and bay.cases[1].position.z > -73,"one down, one aboard")


func _delivery() -> void:
	for i in 2:
		var target := bay.Cases.BENCH+Vector3.UP*(bay.Cases.TOP+bay.Cases.HEIGHT*(i+0.5))
		_check(bay.cases[i].position.distance_to(target)<0.001,"two cases stacked flush")
	_check(_sounds.count("depot_slide")==2 and _sounds.count("depot_set")==2 and
			_sounds.count("depot_gate")==1 and _sounds.count("depot_lighter")==1,"one opening, two landings")


# Trigger from clear skies, from halfway to the canopy and from shelter.
# Check the narrowest passage at the corner of the newly placed trestle.
func _rain_routes() -> void:
	var bench := bay.Cases.BENCH
	var space := 10.0
	var grip := 0.0
	var detail := weather.detail
	for steps in [0,78,129,236]:
		detail.reset()
		detail.configure(true)
		for j in steps:
			detail.advance(DT,0.87,-1,false)
		for j in 1285:
			detail.advance(DT,0.17,-1)
			for man in bay.men:
				var p := man.position
				var dx := maxf(0,absf(p.x-bench.x)-0.68)
				var dz := maxf(0,absf(p.z-bench.z)-0.28)
				space = minf(space,Vector2(dx,dz).length())
			if j in [251,365,466,526,944]:
				var before := bay.clock
				for age in [0.83,5.51,9.30]:
					detail.advance(DT,0.74,age)
					grip = maxf(grip,maxf(bay.grips[0].error,bay.grips[1].error))
				_check(before==bay.clock,"alarm holds at frame "+str(j))
		_check(bay.done,"unload from rain phase "+str(steps))
	print("FREIGHT wet passage ",space," braced grip ",grip)
	_check(space>0.20 and grip<0.03,"boots clear of bench and hands on rails")


func _modes() -> void:
	_rain_routes()
	weather.detail.reset()
	weather.detail.configure(true)
	var pos := boy.global_position
	for i in 480:
		weather.detail.advance(DT,0.2,-1)
	var before := bay.clock
	var mark := bay.cases[0].position
	Perception.push_suppression()
	weather._process(0.5)
	_check(bay.clock==before and bay.cases[0].position==mark,"document holds both carriers")
	Perception.pop_suppression()
	weather.set_process(false)
	for i in 193:
		weather.detail.advance(DT,0.9,i*DT)
	_check(bay.clock==before and mark==bay.cases[0].position,"shelling holds the shared case")
	weather.detail.advance(DT,0.1,-1)
	_check(bay.clock>before and mark.distance_to(bay.cases[0].position)<0.07,"resume without a jump")
	weather.detail.configure(false)
	_check(not bay.visible and not bay.started and bay.gate==0.0,"reduced motion resets cargo")
	weather.detail.configure(true)
	weather.detail.advance(DT,0.2,-1)
	_check(bay.visible and bay.started and weather.detail.men.size()==2,"no extra porters")
	scene.stage = scene.Stage.RELEASED
	weather.detail.advance(DT,0.2,-1)
	_check(not bay.visible and not is_instance_valid(bay._motor),"depot silent after release")
	boy.global_position = pos


func _shot(i: int) -> void:
	var truck := bay.truck
	var driver := bay.driver
	var p := truck.position
	var eye := Vector3(12.22,2.52,-74.31)
	var target := p+Vector3(-1.22,1.22,0.12)
	var lamp := p+Vector3(-2.87,3.55,-2.61)
	var power := 1.5
	var lens := 29.0
	if i<116:
		eye = Vector3(12.09,2.51,-74.25)
		target = target.lerp(Vector3(16.34,1.12,-72.17),smoothstep(25,112,i))
	elif i<181:
		eye = Vector3(17.20,0.46,-74.71)
		target = p+Vector3(-1.11,0.58,-0.79)
		lamp = Vector3(18.64,1.78,-74.4)
		lens = 37
		power = 0.76
	elif i<243:
		eye = Vector3(19.39,1.62,-75.58)
		target = p+Vector3(0.93,1.58-0.34*smoothstep(211,243,i),-1.02)
		lamp = Vector3(19.66,2.68,-74.54)
		lens = lerpf(39,51,smoothstep(206,243,i))
		power = 0.79
	elif i<295:
		eye = Vector3(14.92,1.89,-71.46)
		target = Vector3(16.43,1.25,-71.83)
		lamp = Vector3(15.09,2.76,-72.18)
		lens = 57
		power = 0.84
	elif i<343:
		eye = Vector3(18.21,1.32,-75.64)
		target = Vector3(20.13,1.09,-73.22)
		lamp = Vector3(19.04,2.73,-74.94)
		lens = 42
		power = 0.97
	elif i<415:
		eye = Vector3(14.51,1.83,-71.91)
		target = Vector3(16.47,1.37,-71.85)
		lamp = Vector3(15.14,2.55,-71.92)
		lens = 52
		power = 0.75
	elif i<498:
		eye = truck.to_global(Vector3(-3.10,1.57,2.23))
		target = driver._head.global_position-Vector3.UP*0.117
		lamp = truck.to_global(Vector3(-2.72,2.12,1.35))
		lens = 26
		power = 0.41
	elif i<611:
		var c := bay.cases[0].position
		eye = Vector3(13.13,1.86,-72.91)
		target = c+Vector3.UP*0.27
		lamp = Vector3(14.78,2.7,-73.81)
		lens = 49
		power = 0.62
	elif i<748:
		eye = Vector3(12.51,1.94,-73.72)
		target = (bay.men[0].position+bay.men[1].position)*0.5+Vector3.UP*1.03
		lamp = Vector3(14.78,3.2,-72.37)
		lens = 42
		power = 0.79
	elif i<837:
		eye = Vector3(14.86,1.38,-72.04)
		target = Vector3(16.76,1.29,-71.84).lerp(bay.cases[1].position,smoothstep(776,836,i))
		lamp = Vector3(15.38,1.96,-71.40)
		lens = 47
		power = 0.57
	elif i<968:
		var c := bay.cases[1].position
		eye = Vector3(13.72,2.01,-74.35)
		target = c+Vector3.UP*0.22
		lamp = Vector3(14.5,3.02,-73.77)
		lens = 51
		power = 1.1
	elif i<1034:
		eye = Vector3(15.18,1.38,-73.63)
		target = Vector3(15,1.15,-75.46)
		lamp = Vector3(14.54,2.19,-74.68)
		lens = 49
		power = 0.44
	else:
		var s := smoothstep(1034,1110,i)
		eye = Vector3(12.56-0.84*s,2.21+0.37*s,-72.57)
		target = Vector3(16.05,1.12,-74.48)
		lamp = Vector3(14.61,3.02,-73.73)
		lens = 42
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
	scene._apply_options(PackedStringArray(["--garrison","--pos=4.74,0.04,-69.37","--look=15.4,1.25,-72.15"]))
	scene.remember_place("Garrison")
	weather.sample(52.2)
	var hz := Engine.physics_ticks_per_second
	var suspicion := 0.0
	var old := boy.global_position
	Sfx.played.connect(_listen)
	print("WALK START ",Engine.get_process_frames())
	for tick in 37*hz:
		await get_tree().physics_frame
		var t := float(tick)/hz
		var target := Vector3(16.32,1.62,-71.77)
		target = target.lerp(Vector3(15.15,1.71,-75.33),smoothstep(15.71,19.5,t))
		target = target.lerp(Vector3(16.23,1.63,-71.86),smoothstep(21.54,24.9,t))
		target = target.lerp(Vector3(15,1.69,-75.44),smoothstep(29.76,33.96,t))
		boy.look_towards(target)
		if tick==hz:
			Input.action_press("move_forward")
		if boy.global_position.x>=9.30 or t>=3.70:
			Input.action_release("move_forward")
		for guard in get_tree().get_nodes_in_group("enemies"):
			suspicion = maxf(suspicion,guard.suspicion)
	Input.action_release("move_forward")
	print("WALK END ",Engine.get_process_frames()," ",boy.global_position," suspicion ",suspicion,
			" clock ",bay.clock," scouted ",scene.scouted," staring ",Stealth.staring)
	_check(bay.done and boy.global_position.distance_to(old)>3.6,"two live trips")
	_delivery()
	_check(scene.guide_stage()=="GARRISON" and suspicion==0.0 and scene.scouted.is_empty() and
			not Stealth.staring,"normal patrol and observation")
	Sfx.played.disconnect(_listen)
	bay.silence()
	life.silence()
	scene.queue_free()
	await get_tree().create_timer(3.2,true,false,true).timeout
	print("FREIGHT WALK failures ",failures)
	get_tree().quit(1 if failures else 0)

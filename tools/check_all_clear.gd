extends "res://tools/check_garrison_life.gd"
## Play one uninterrupted exchange and its quiet tail. The camera, fill
## and the starting phase of the distant door are for the recording.
const Street := preload("res://src/rendering/garrison_street.gd")
const Frames := {
	8:"approach", 39:"post", 60:"curtain", 106:"first", 120:"turn", 134:"duck", 147:"blackout",
	155:"dash", 175:"sprint", 198:"corner", 218:"crates", 232:"knees",
	239:"before", 256:"blast", 274:"braced", 300:"check",
	312:"dark", 343:"empty", 366:"lamp", 389:"east", 413:"return",
	427:"cart", 449:"round", 475:"walk", 497:"road",
	514:"low", 544:"peek", 564:"listen", 585:"alone",
	601:"rest", 632:"home", 658:"still", 707:"lit"
}
var street: Street
var footfalls := Vector2i.ZERO
var reports: Array[String] = []
var clear := true
var closest := 100.0
var peak := Vector2.ZERO
var max_speed := 0.0
var last: Array[Vector3] = []
var _shot_index := 0


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = false
	if OS.get_cmdline_user_args().has("--walk"):
		await _street_walk()
		return
	scene = _level(2,Vector3(0,1.53,-82),Vector3(-6,2,-91),52)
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
	fill = OmniLight3D.new()
	fill.set_meta(&"visual_bounce", true)
	fill.omni_range = 7.7
	fill.light_size = 0.77
	fill.shadow_enabled = true
	scene.add_child(fill)
	for i in 12:
		await get_tree().physics_frame
	_check(life.runners.size() == 2 and life.rear.has_node("TransitCases") and
			(life.rear.has_node("Cart") or life.rear.has_node("Handcart")), "two men and both loads")
	_check(life.rear.find_children("*","CollisionObject3D",true,false).is_empty()
			and life.rear.find_children("*","Light3D",true,false).is_empty(), "rear outside gameplay physics")
	for man in life.runners:
		last.append(man.position)
		_check(not man.is_in_group("enemies") and man.gait._patrol != null, "supply detail, fitted human gait")
		var ordinary := true
		for root: Node in [man.get_node("Visual"),man.gear]:
			for part in root.find_children("*","GeometryInstance3D",true,false):
				ordinary = ordinary and part.get_instance_shader_parameter(&"grotesque") == 0.0
		_check(ordinary, "panic cannot pull the uniform or kit away from its owner")
	Sfx.played.connect(_monitor)
	Stealth.noise_emitted.connect(_noise)
	life.rooms[0].advance(4.23, Vector3(-3.9,0,-51))
	var record := not Engine.get_write_movie_path().is_empty()
	var roll := record and OS.get_cmdline_user_args().has("--roll")
	var before: Image
	if roll:
		print("TAKE START ", Engine.get_frames_drawn())
	for i in 720:
		_shot_index = i
		_take(i)
		_measure_paths()
		if roll:
			await RenderingServer.frame_post_draw
		elif record and Frames.has(i):
			await _frames(3)
			_still(Frames[i])
			if i in [60,239,514]:
				before = get_viewport().get_texture().get_image()
			if i in [147,256,544]:
				_region(before, Frames[i])
	if roll:
		print("TAKE END ", Engine.get_frames_drawn())
	print("ROUTES  peak ", peak, " closest ", closest, " max speed ", max_speed, " steps ", footfalls)
	_check(peak == Vector2.ONE and closest > 1.05 and clear and max_speed < 4.65, "both reach cover without touching a load or each other")
	_check(footfalls.x > 10 and footfalls.y > 10 and noise == 0, "distance-based footsteps without evidence")
	_check(reports == ["gunshot_far","gunfire_burst_far","garrison_thump"], "one exchange in the original order")
	_check(street.finished and street.alert_time() < 0 and not life._responding, "recovery completes")
	for man in life.runners:
		_check(man.position == man.STATIONS[man._index] and man.gait.speed == 0.0
				and man.gait.brace == Vector4.ZERO, "back at his station")
	_check(scene.scouted.is_empty() and not Stealth.staring, "observation unchanged")
	Stealth.noise_emitted.disconnect(_noise)
	Sfx.played.disconnect(_monitor)
	_interrupt()
	await get_tree().create_timer(0.35,true,false,true).timeout
	scene.queue_free()
	await get_tree().create_timer(1.0 if record else 3.2,true,false,true).timeout
	_check(not is_instance_valid(life), "all clear on level exit")
	print("RECOVERY failures ", failures)
	get_tree().quit(1 if failures else 0)


func _monitor(key: String, audio: AudioStreamPlayer3D) -> void:
	if key in ["gunshot_far","gunfire_burst_far","garrison_thump","quarters_latch"]:
		print("CUE ", key, " ", _shot_index)
		if key != "quarters_latch":
			reports.append(key)
	if key == "step_boot":
		for j in 2:
			if audio.get_parent() == life.runners[j]:
				footfalls[j] += 1


func _measure_paths() -> void:
	var a := life.runners[0]
	var b := life.runners[1]
	closest = minf(closest, a.position.distance_to(b.position))
	for j in 2:
		var man := life.runners[j]
		peak[j] = maxf(peak[j],man.progress)
		max_speed = maxf(max_speed, man.position.distance_to(last[j])/DT)
		last[j] = man.position
		clear = clear and man.position.z < -104.8
		for centre: Vector3 in [life.rear.CART,life.rear.STACK]:
			var dist := man.position - centre
			var edge := Vector2(maxf(0,absf(dist.x)-0.90),maxf(0,absf(dist.z)-1.59))
			clear = clear and edge.length() > 0.42


func _take(i: int) -> void:
	boy.global_position = Vector3(0,0,-82) if i < 90 else Vector3(0,0,-89.7)
	street._process(DT)
	life.advance(DT,Vector3(-3.9,0,-51) if i < 90 else boy.global_position)
	var a := life.runners[0]
	var b := life.runners[1]
	match i:
		89:
			_check(not street.running and life.rooms[0].aperture > 0.97, "occupied doorway on approach")
		142:
			_check(life.rooms[0].aperture == 0.0 and life.rooms[1].glow < 1.0, "door closes, first lamp dims")
		155:
			_check(a.progress > 0.21 and b.progress == 0.0, "two different reactions")
			var dark: Vector4 = street.panes.get_child(4).get_instance_shader_parameter(&"watch")
			var lit: Vector4 = street.panes.get_child(5).get_instance_shader_parameter(&"watch")
			_check(dark.x == 0.0 and lit.x == 1.0, "only the upper curtain is closed at first")
			var old := a.position
			var t := street.alert_time()
			Perception.push_suppression()
			street._process(2.0)
			life.advance(2.0,boy.global_position)
			_check(street.alert_time() == t and a.position == old, "document holds motion and timing")
			Perception.pop_suppression()
			life.set_process(false)
		255:
			_check(a.gait.brace.y > 0.92 and b.gait.brace.y > 0.92 and a.progress > 0.99 and b.progress > 0.99,
					"both down at the blast")
			_check(life.rooms[0].glow == 0.0 and life.rooms[1].glow == 0.0, "quarters dark")
			var eyelids: Vector4 = b._head.get_instance_shader_parameter(&"eyes")
			_check(eyelids.z > 0.91, "eyes shut under his raised arm")
		344:
			_check(street.finished and a.progress > 0.99 and b.progress > 0.99, "no immediate return")
		407:
			_check(a.progress > 0.99 and b.progress < 0.9 and life.rooms[0].glow > 0.55 and life.rooms[1].glow < 0.01,
					"staggered return")
		586:
			_check(a.gait.look_angles().x > 0.48 and b.gait.look_angles().x < -0.5, "check the other post before settling")
		597:
			_check(life.rooms[0].glow == 1.0 and life.rooms[1].glow == 1.0, "lamps relit")
	_frame(i, a.position, b.position)


func _frame(i: int, a: Vector3, b: Vector3) -> void:
	if i < 47:
		_camera(Vector3(-1.28-0.012*i,1.68,-84.33),Vector3(-7.09,2.49,-91.18), 42)
		_bounce(Vector3(-5.49,4.4,-89.17),0.54)
	elif i < 150:
		_camera(Vector3(-6.48,3.49,-88.71),Vector3(-7.32,3.66,-90.89),38)
		_bounce(Vector3(-5.06,4.47,-90.38),0.26)
	elif i < 203:
		_camera(Vector3(a.x-1.74,0.87,-104.29),a+Vector3(0,0.92,-0.16),52)
		_bounce(a+Vector3(-1.61,2.97,1.02),1.39)
	elif i < 234:
		_camera(Vector3(0.93,1.24,-105.42),b+Vector3(0,0.96,0),42)
		_bounce(Vector3(2.4,2.75,-106.14),1.18)
	elif i < 306:
		_camera(Vector3(1.54,1.26,-107.79),Vector3(3.13,1.28,-109.87),32)
		_bounce(Vector3(2.47,2.76,-108.58),0.83)
	elif i < 391:
		_camera(Vector3(-5.67,2.01,-86.34),Vector3(-8.33,2.51,-90.95),46)
		_bounce(Vector3(-7.14,3.74,-88.37),0.21)
	elif i < 438:
		_camera(Vector3(1.84,1.4,-104.43),b+Vector3(0,0.94,0),44)
		_bounce(b+Vector3(-0.74,2.82,1.12),1.12)
	elif i < 497:
		_camera(Vector3(a.x+2.04,1.02,-104.27),a+Vector3(0,0.94,-0.08),47)
		_bounce(a+Vector3(0.64,3.29,1.35),1.51)
	elif i < 585:
		_camera(Vector3(-4.84,1.5,-70.93),Vector3(-6.45,1.49,-70.54),32)
		_bounce(Vector3(-4.28,2.26,-69.18),0.45)
	elif i < 642:
		_camera(Vector3(0.49,1.34,-103.59),Vector3(1.81,1.39,-105.55),31)
		_bounce(Vector3(0.73,2.73,-104.49),0.72)
	else:
		var t := smoothstep(642,735,i)
		_camera(Vector3(-4.32+0.74*t,2.31,-85.35+0.68*t),Vector3(-8.09,2.47,-91.04),41)
		_bounce(Vector3(-5.49,4.4,-89.17),0.49)


func _interrupt() -> void:
	street.finished = false
	street.running = true
	street._elapsed = 3.22
	life.advance(DT,boy.global_position)
	GameState.settings["reduce_motion"] = true
	street._refresh()
	life.refresh()
	life.set_process(false)
	life.advance(1.0,boy.global_position)
	_check(life.runners[0].progress == 0.0 and life.rooms[1].glow == 1.0 and not life._responding,
			"reduced motion clears the response")
	GameState.settings["reduce_motion"] = false
	street._refresh()
	life.refresh()
	life.set_process(false)
	life.advance(DT,boy.global_position)
	_check(life.runners[0].progress > 0.6 and life.rooms[1].glow < 0.1, "resume from clock")
	scene.stage = scene.Stage.INTERROGATION
	boy.global_position = Vector3(78.55,1,-60)
	street._process(DT)
	life._process(DT)
	_check(not life.rear.visible and not life._responding and street.alert_time() < 0, "detention clears the far side")
	scene.stage = scene.Stage.RELEASED
	life._process(DT)
	_check(not life.rear.visible, "exit path clear on release")


# Cross the trigger with live physics, no lighting or lens overrides.
func _street_walk() -> void:
	var act = load(str(GameState.ACTS[2].scene)).instantiate()
	act.play_intro = false
	add_child(act)
	boy = act.player
	life = act.get_node("GarrisonLife")
	street = act.get_node("GarrisonStreet")
	var hz := Engine.physics_ticks_per_second
	for tick in 12:
		await get_tree().physics_frame
	act._apply_options(PackedStringArray(["--garrison","--pos=-0.16,0.04,-80.2","--look=0,1.52,-97"]))
	await get_tree().process_frame
	_check(not street.running and not street.finished, "before the corner")
	Sfx.played.connect(_monitor)
	Input.action_press("move_forward")
	var check_at := 0
	var dark := false
	var tucked := false
	var suspicion := 0.0
	for tick in 21 * hz:
		await get_tree().physics_frame
		if boy.global_position.z < -91.7:
			Input.action_release("move_forward")
		var t := street.alert_time()
		var pan := smoothstep(0.65,2.0,t) if t >= 0 else (1.0 if street.finished else 0.0)
		var aim := Vector3(-7.3,3.54,-91.0).lerp(Vector3(-0.15,1.34,-107),pan)
		if street.finished:
			aim = aim.lerp(Vector3(-6,3,-95.6),smoothstep(13.71,16.56,street._elapsed))
		boy.look_towards(aim)
		if t > 0.0:
			check_at += 1
			dark = dark or life.rooms[1].glow < 0.01
			tucked = tucked or (life.runners[0].progress > 0.99 and life.runners[1].progress > 0.99)
		for man in get_tree().get_nodes_in_group("enemies"):
			suspicion = maxf(suspicion, man.suspicion)
		if street.finished and t < 0.0:
			break
	Input.action_release("move_forward")
	Sfx.played.disconnect(_monitor)
	_check(check_at > 16 * hz and dark and tucked and street.finished, "walk through a complete exchange")
	_check(life.rear.visible and not life._responding and life.rooms[1].glow == 1.0, "day-to-day life resumes")
	_check(reports == ["gunshot_far","gunfire_burst_far","garrison_thump"], "no repeated reports")
	_check(footfalls.x > 10 and footfalls.y > 10, "both runners heard")
	_check(suspicion == 0.0 and act.scouted.is_empty() and act.guide_stage() == "GARRISON", "no false alarm or completed target")
	print("STREET walk ",boy.global_position," frames ",check_at," steps ",footfalls," suspicion ",suspicion," scouted ",act.scouted)
	await get_tree().create_timer(0.75,true,false,true).timeout
	print("WALK END ", Engine.get_frames_drawn())
	act.queue_free()
	await get_tree().create_timer(3.2,true,false,true).timeout
	print("RETURN WALK failures ", failures)
	get_tree().quit(1 if failures else 0)

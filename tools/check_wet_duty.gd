extends "res://tools/check_sentries.gd"
## Staged lenses in actual locations. The separate walk lets the regular
## simulation choose the gestures and tracks beside a moving player.
const Weather := preload("res://src/rendering/garrison_weather.gd")
const VIEWS := {
	2:"start",35:"front",52:"before",77:"hand",99:"collar",118:"high",144:"down",
	160:"brow",182:"lift",194:"palm",208:"cheek",235:"chin",
	258:"cuff",278:"wrist",289:"spray",297:"flick",308:"second",325:"rest",
	358:"yard",390:"cross",414:"splash",444:"march",472:"fly",511:"shelter",
	525:"heels",558:"step",598:"boot",631:"marks",648:"approach",672:"wet",684:"wash",
	700:"wetstep",711:"spatter",742:"puddle",768:"ripple",810:"quiet",847:"return",899:"last"
}
var weather: Weather
var boots: Node3D
var depot: Node3D
var left: Enemy
var yard: Enemy
var peak := 0
var shaken := 0
var voice := 0


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = false
	if OS.get_cmdline_user_args().has("--walk"):
		_key.free()
		_edge.free()
		await _walk()
		return
	scene = _level(2, Vector3(0, 1.41, -86.6), Vector3(-4.5, 1.2, -88), 41)
	boy = scene.player
	boy.breath.set_physics_process(false)
	street = scene.get_node("GarrisonStreet")
	street.set_process(false)
	street.set_physics_process(false)
	scene.stage = scene.Stage.GARRISON
	gun = scene.get_node("GunCrew")
	gate = scene.get_node("ExitGuard")
	walker = scene.get_node("StreetPatrol")
	left = scene.get_node("SentryLeft")
	yard = scene.get_node("YardGuard")
	_cast = [gun,gate,walker,left,yard]
	weather = scene.get_node("FieldScenery/GarrisonWeather")
	weather.set_process(false)
	weather.sample(19.0)
	boots = weather.steps
	depot = weather.detail
	scene.get_node("GarrisonLife").set_process(false)
	for lamp: OmniLight3D in [_key, _edge]:
		lamp.set_meta(&"visual_bounce", true)
		lamp.omni_range = 5.6
		lamp.light_size = 0.52
		scene.add_child(lamp)
	_key.shadow_enabled = true
	Perception.set_act(0, 0)
	for actor in _cast:
		actor.process_mode = Node.PROCESS_MODE_INHERIT
		actor.set_physics_process(false)
		actor.gait.set_physics_process(false)
		actor.get_node("Chthonic").set_physics_process(false)
		actor.show()
		actor.stand_down()
		actor._speech_timer = 60.0
		actor.grotesque = 0.0
		actor._update_visual_params()
		actor.get_node("Chthonic")._sync_visibility()
		actor.gait._physics_process(DT)
		actor.gait._physics_process(DT)
	for i in 12:
		await get_tree().physics_frame
	var coat: MeshInstance3D = gate.visual.get_node("Coat")
	var uniform := coat.mesh
	_home = gate.global_transform
	_gate_home = left.global_transform
	_check(gate.gait.at_rest() and left.gait.at_rest() and yard.gait.at_rest(), "three stationary posts")
	_check(weather.sheltered(Vector3(15,1.58,-75.5)) and not weather.sheltered(Vector3(16,1.54,-73.7)), "canvas boundary")
	_check(boots.soil.sample(Vector2(16.70,-73.70),1.0).y > 0.5 and boots.soil.sample(Vector2(0,-105.55),1.0).y < 0.5, "depot water and firm earth")
	var outside := scene.get_children().filter(func(node): return node is Enemy)
	_check(boots.patrol._actors.size() == outside.size()+16 and outside.all(func(node): return node in boots.patrol._actors)
			and scene.get_node("OfficeScene/Investigator") not in boots.patrol._actors, "patrol, supply detail, kitchen, relief, driver, clerk, signalman, courier and officer")
	_check(depot.find_children("*","CollisionObject3D",true,false).is_empty() and depot.find_children("*","Light3D",true,false).is_empty(), "no cover or light in AI")
	Stealth.noise_emitted.connect(_heard)
	Sfx.played.connect(_listen_boot)
	_movie = not Engine.get_write_movie_path().is_empty()
	_roll = _movie and OS.get_cmdline_user_args().has("--roll")
	if _roll:
		print("TAKE START ", Engine.get_frames_drawn())
	for i in 900:
		_shot(i)
		match i:
			99:
				_check(coat.mesh != uniform and coat.get_blend_shape_value(0) > 0.96, "right collar raised")
				var a: PackedVector3Array = uniform.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				if coat.mesh.get_blend_shape_count():
					var b: PackedVector3Array = coat.mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
					var rise := 0.0
					for j in a.size():
						rise = maxf(rise, b[j].y-a[j].y)
					print("LAPEL ", rise)
					_check(rise > 0.054, "cloth follows hand")
			155: _check(coat.mesh == uniform and gate.gait.idle.action == &"", "collar released")
			194: _check(left.gait.idle.reach > 0.92 and left.gait.idle.squint > 0.8, "eyelids close for wipe")
			351: _check(shaken >= 12 and yard.gait.idle.action == &"", "two flicks then return to stock")
			390: _check(depot.amount.x > 0.12 and depot.amount.y == 0.0, "staggered departures")
			518: _check(depot.amount == Vector2.ONE and weather.sheltered(depot.men[0].position)
					and weather.sheltered(depot.men[1].position), "both arrived under canvas")
			638: _check(boots.patrol.batch.visible_instance_count >= 7, "boots leave a trail in the mud")
			772: _check(peak > 0 and voice > 0, "spray and puddle sound")
			899: _check(not depot.seeking and depot.amount.y < 0.55 and depot.amount.x > depot.amount.y, "staggered return")
		if _roll:
			await RenderingServer.frame_post_draw
		elif _movie and VIEWS.has(i):
			await _frames(3)
			_still(VIEWS[i])
	if _roll:
		print("TAKE END ", Engine.get_frames_drawn())
	print("WET BOOTS ",boots.patrol.batch.visible_instance_count," marks, ",voice," audible splashes and ",shaken," drops")
	_check(gate.global_transform == _home and left.global_transform == _gate_home, "guards stay at posts")
	_check(_noise == 0 and scene.scouted.is_empty() and not Stealth.staring, "no evidence or detection")
	Sfx.played.disconnect(_listen_boot)
	Stealth.noise_emitted.disconnect(_heard)
	_modes()
	scene.queue_free()
	await get_tree().create_timer(3.3,true,false,true).timeout
	_check(not is_instance_valid(weather),"all equipment released")
	print("STORM failures ",failures)
	get_tree().quit(1 if failures else 0)


func _listen_boot(key: String, audio: AudioStreamPlayer3D) -> void:
	if key == "step_puddle" and audio.get_parent() == boots.patrol:
		voice += 1
		print("SPLASH ", Engine.get_frames_drawn()," ",audio.global_position)


func _modes() -> void:
	var pos: Vector3 = depot.men[1].position
	var time: Vector2 = boots.elapsed
	Perception.push_suppression()
	weather._process(0.7)
	_check(pos == depot.men[1].position and time == boots.elapsed, "a document pauses gait and footprints")
	Perception.pop_suppression()
	gate.gait.idle.start(&"collar")
	for i in 54:
		gate.gait._physics_process(DT)
	street.posts.clear()
	_check(gate.gait.idle.lift == 0.0 and gate.visual.get_node("Coat").mesh.get_blend_shape_count() == 0, "interrupted collar lowers")
	weather.configure(true,false,1)
	_check(not depot.men[0].visible and not boots._moving and boots._hits.all(func(hit): return hit.w == 0.0), "reduced motion stops splashes")
	weather.configure(false,false,1)
	_check(boots.batch.visible_instance_count == 0 and boots.patrol.batch.visible_instance_count == 0, "scenery off clears tracks")
	weather.configure(true,true,1)
	_check(depot.men.size() == 2 and boots.patrol._actors.count(walker) == 1, "no duplicate actors or steps")


func _view(eye:Vector3, focus:Vector3, angle:float, light:Vector3, energy:float) -> void:
	boy.camera.global_position = eye
	boy.camera.look_at(focus)
	boy.camera.fov = angle
	_key.global_position = light
	_key.light_energy = energy
	_edge.global_position = focus + Vector3(1.73,2.4,-1.46)
	_edge.light_energy = 0.63


func _shot(i: int) -> void:
	var t := minf(33.0,19.0+i*0.024) + 19.0*smoothstep(731,779,i)
	weather.sample(t)
	var foot_dt := DT * 0.46 if i >= 642 and i < 776 else DT
	boots.advance(foot_dt,weather.intensity,weather.wetness,weather.wind)
	if i < 50:
		_camera(gate,Vector3(1.45-0.01*i,1.44,-2.61),Vector3(0,1.13,0),45,1.33)
	elif i < 156:
		_camera(gate,Vector3(0.58,1.63,-0.98),Vector3(0.064,1.476,-0.084),37,1.16)
	elif i < 250:
		_camera(left,Vector3(0.36,1.60,-0.96),Vector3(0.042,1.52,-0.10),36,1.11)
	elif i < 351:
		if i < 286:
			_camera(yard,Vector3(1.11,1.37,-1.34),Vector3(0.31,1.21,-0.15),45,0.84)
		else:
			_camera(yard,Vector3(0.82,1.21,-0.98),Vector3(0.58,1.09,-0.26),42,1.08)
	elif i < 451:
		var s := smoothstep(343,472,i)
		_view(Vector3(15.38+0.69*s,1.48,-70.86),Vector3(20.24-4.43*s,1.0,-73.25-1.66*s),44,
				Vector3(17.91-3.85*s,3.54,-72.23),1.52)
	elif i < 519:
		_view(Vector3(14.86,1.31,-72.98),Vector3(15.09,1.17,-75.52),52,Vector3(14.55,2.38,-73.52),1.06)
	elif i < 642:
		if i == 519:
			_set_walker(Vector3(1.86,0,-94.5))
		var z := walker.position.z
		if i < 584:
			_view(Vector3(2.94,0.34,z-0.53),Vector3(1.86,0.20,z),36,Vector3(2.63,1.39,z-0.53),0.85)
		else:
			_view(Vector3(2.72,0.78,-95.46),Vector3(1.85,0.035,-96.21),42,Vector3(2.49,1.62,-96.12),0.52)
	elif i < 776:
		if i == 642:
			_set_walker(Vector3(0.66,0,-87.29))
		var z := walker.position.z
		_view(Vector3(1.43,0.23,z-0.43),Vector3(0.66,0.13,z-0.18),40,Vector3(1.81,1.46,z-0.45),0.53)
	else:
		var s := smoothstep(783,915,i)
		_view(Vector3(11.84-0.18*s,1.38,-73.32+0.3*s),Vector3(14.95+2.01*s,1.06,-75.55+0.98*s),49,
				Vector3(15.04,3.08,-73.15),1.34)
	# Keep the spectator out of the round-up and the restricted yard.
	var eye := boy.camera.global_position
	boy.global_position = Vector3(clampf(eye.x,-6,9.7),0.0,clampf(eye.z,-96,-50))
	weather._mix(DT)
	if i == 50:
		gate.gait.idle.start(&"collar")
	if i == 156:
		left.gait.idle.start(&"wipe")
	if i == 250:
		yard.gait.idle.start(&"shake")
	if i >= 351:
		depot.advance(DT,weather.intensity,-1.0,false)
	var walking := i >= 519 and i < 776
	_pose(foot_dt,walking)
	if yard.gait.idle.rain and yard.gait.idle.rain.spray:
		shaken = maxi(shaken,yard.gait.idle.rain.spray.multimesh.visible_instance_count)
	if i >= 642:
		for hit: Vector4 in boots._hits:
			if hit.w > 0.0 and hit.z < 0.42:
				peak += 1


func _set_walker(at:Vector3) -> void:
	_start_walk()
	walker.position = at
	walker.gait._has_last = false
	walker.gait._physics_process(DT)


func _walk() -> void:
	scene = load(str(GameState.ACTS[2].scene)).instantiate()
	scene.play_intro = false
	add_child(scene)
	boy = scene.player
	weather = scene.get_node("FieldScenery/GarrisonWeather")
	boots = weather.steps
	left = scene.get_node("SentryLeft")
	var right := scene.get_node("SentryRight") as Enemy
	for tick in 12:
		await get_tree().physics_frame
	scene._apply_options(PackedStringArray(["--garrison","--pos=-4.86,0.04,-50.82","--look=0,1.5,-45.2"]))
	scene.remember_place("Garrison")
	weather.sample(14.5)
	var hz := Engine.physics_ticks_per_second
	var suspicion := 0.0
	var seen: Array[StringName] = []
	var travelled := false
	var at := boy.global_position
	var previous := 0
	var marks := 0
	var splashes := 0
	print("WALK START ", Engine.get_frames_drawn())
	for tick in 19 * hz:
		await get_tree().physics_frame
		var t := float(tick)/hz
		var look := Vector3(0,1.48,-45.20)
		look = look.lerp(Vector3(-2.78,1.50,-45.2),smoothstep(3.49,5.74,t))
		look = look.lerp(Vector3(2.78,1.49,-45.2),smoothstep(7.42,8.94,t))
		var origin := boy.global_position + Vector3.UP*1.48
		var direction := Vector3(clampf((-0.65-boy.global_position.x)*0.87,0.0,1.25),0,-1).normalized()
		look = origin + (look-origin).slerp(direction*6.0,smoothstep(10.49,12.33,t))
		look = look.lerp(boy.global_position+Vector3.UP*0.02+direction*1.62,smoothstep(12.32,14.01,t))
		look = look.lerp(boy.global_position+Vector3.UP*1.49+direction*5.7,smoothstep(16.88,18.86,t))
		boy.look_towards(look)
		if t > 12.35 and not travelled:
			travelled = true
			Input.action_press("move_forward")

		for man: Enemy in [left,right]:
			var cue := man.gait.idle.action
			if cue != &"" and cue not in seen:
				seen.append(cue)
				print("POST ",cue," ",t," ",man.name," ",Perception.distortion)
		for guard in get_tree().get_nodes_in_group("enemies"):
			suspicion = maxf(suspicion,guard.suspicion)
		if boots.batch.visible_instance_count > previous:
			previous = boots.batch.visible_instance_count
			marks += 1
		for i in 3:
			if boots._hits[i].w > 0.0:
				splashes += 1
	Input.action_release("move_forward")
	print("WALK END ", Engine.get_frames_drawn(), " ",boy.global_position," suspicion ",suspicion,
			" marks ",marks," spray ticks ",splashes," actions ",seen)
	_check(&"collar" in seen and &"wipe" in seen, "weather gestures scheduled on duty")
	_check(boy.global_position.z < at.z-10.0 and splashes > 0 and marks > 0,"player leaves wet and muddy steps")
	_check(scene.guide_stage() == "GARRISON" and scene.scouted.is_empty() and suspicion == 0.0, "walk does not change observation or suspicion")
	scene.queue_free()
	await get_tree().create_timer(3.25,true,false,true).timeout
	print("STORM WALK failures ", failures)
	get_tree().quit(1 if failures else 0)

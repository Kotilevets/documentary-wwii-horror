extends "res://tools/check_garrison_life.gd"
## Play through the same barracks, checkpoints and mess as the regular
## level. Stage only the viewpoints and light for the close shots.
const Street := preload("res://src/rendering/garrison_street.gd")
const Relief := preload("res://src/rendering/guard_relief.gd")
const VIEWS := {9:"room",81:"open",120:"door",141:"first",166:"step",183:"second",
		211:"file",243:"corner",277:"split",304:"cross",328:"post",355:"raise",382:"clasp",
		402:"metal",421:"hands",448:"report",480:"reply",514:"leave",536:"other",
		578:"answer",606:"turn",634:"move",654:"passing",681:"change",702:"fresh",
		751:"patrol",798:"lane",851:"beyond",929:"shed",998:"yard",1111:"entry",
		1187:"gate",1224:"awning",1254:"arrive",1297:"queue",1338:"meal"}
var street: Street
var shift: Relief
var weather: Node
var lines: Array[String] = []
var apertures := 0.0
var peak := Vector2.ZERO
var spacing := 20.0
var step_size := 0.0
var last: Array[Vector3] = []
var post_drift := 0.0
var switches := Vector2i.ZERO
var clear := true
var _tick := 0
var _ear := Vector3.ZERO
var _manual := false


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
	scene = _level(2,Vector3(-3.1,1.52,-50.37),Vector3(-6.34,1.36,-52),46)
	boy = scene.player
	boy.breath.set_physics_process(false)
	street = scene.get_node("GarrisonStreet")
	life = scene.get_node("GarrisonLife")
	life.set_process(false)
	street.set_process(false)
	street.set_physics_process(false)
	Perception.set_act(0,0)
	scene.stage = scene.Stage.GARRISON
	scene.layout.open_barrier()
	life.rear.show()
	shift = life.relief
	weather = scene.get_node("FieldScenery/GarrisonWeather")
	weather.set_process(false)
	weather.sample(56.0)
	for guard in shift.posts:
		guard.process_mode = Node.PROCESS_MODE_INHERIT
		guard.set_physics_process(false)
		guard.gait.set_physics_process(false)
		guard.get_node("Chthonic").set_physics_process(false)
		guard.show()
		guard.stand_down()
		guard.grotesque = 0
		guard._update_visual_params()
		guard.get_node("Chthonic")._sync_visibility()
		guard.gait._physics_process(DT)
	fill = OmniLight3D.new()
	fill.set_meta(&"visual_bounce", true)
	fill.omni_range = 6.8
	fill.light_size = 0.63
	fill.shadow_enabled = true
	scene.add_child(fill)
	for i in 12:
		await get_tree().physics_frame
	_check(shift.men.size()==4 and shift.posts.size()==2, "two posts and two pairs")
	_check(shift.find_children("*","CollisionObject3D",true,false).is_empty() and
			shift.find_children("*","Light3D",true,false).is_empty(),"no new sight blockers or lights")
	for man in shift.men:
		last.append(man.position)
		_check(not man.is_in_group(&"enemies") and man in weather.steps.patrol._actors,"uniform registered for weather only")
	_check(not shift.started and not shift.visible, "off at spawn")
	Sfx.played.connect(_monitor)
	Stealth.noise_emitted.connect(_noise)
	var record := not Engine.get_write_movie_path().is_empty()
	var roll := record and OS.get_cmdline_user_args().has("--roll")
	if roll:
		print("TAKE START ", Engine.get_process_frames())
	for i in 1350:
		_tick = i
		for guard in shift.posts:
			guard.gait._physics_process(DT)
		life.advance(DT,boy.global_position)
		weather.steps.advance(DT,weather.intensity,weather.wetness,weather.wind)
		_shot(i)
		_measure(i)
		if roll:
			await RenderingServer.frame_post_draw
		elif record and VIEWS.has(i):
			await _frames(3)
			_still(VIEWS[i])
	if roll:
		print("TAKE END ", Engine.get_process_frames())
	print("WATCH ",shift.clock," spacing ",spacing," step ",step_size," drift ",post_drift," check ",peak," frames ",switches)
	_check(peak.x>0.97 and peak.y>0.97, "two full inspections")
	_check(switches.x>2 and switches.y>2 and shift.handed==[true,true],"two changes of watch")
	_check(spacing>0.67 and step_size<0.085,"pass one at a time without clipping")
	_check(clear and post_drift<0.0001 and noise==0 and scene.scouted.is_empty(),"no alert, extra noise, scouting or drift")
	_check(lines==shift.Voice.KEYS, "reports and replies in order")
	_check(apertures>1.55 and life.rooms[0].aperture==0.0, "door cleared and shut")
	_check(shift.men[2].position.distance_to(Vector3(12.44,0,-77.21))<0.04 and
			shift.men[3].position.distance_to(Vector3(11.51,0,-77.21))<0.04,"off duty at the kitchen")
	for j in 2:
		var g := shift.posts[j]
		var face := g.visual.get_node("Head") as MeshInstance3D
		_check(_match(face,shift.men[j]._head) and face.layers!=0 and g.gait.rifle.wood.layers!=0 and
				not shift.men[j].visible and shift.men[j+2].visible, "new portrait kept at post")
	Sfx.played.disconnect(_monitor)
	Stealth.noise_emitted.disconnect(_noise)
	if not record:
		_modes()
	life.silence()
	await get_tree().create_timer(0.5,true,false,true).timeout
	scene.queue_free()
	await get_tree().create_timer(3.2,true,false,true).timeout
	_check(not is_instance_valid(shift),"release scene")
	print("WATCH failures ",failures)
	get_tree().quit(1 if failures else 0)


func _match(a: MeshInstance3D,b: MeshInstance3D) -> bool:
	var x := a.material_override as ShaderMaterial
	var y := b.material_override as ShaderMaterial
	for key in [&"physique",&"grooming",&"features",&"scar"]:
		if x.get_shader_parameter(key)!=y.get_shader_parameter(key):
			return false
	return true


func _monitor(key: String, audio: AudioStreamPlayer3D) -> void:
	if key.begins_with("relief_"):
		lines.append(key)
		print("REPORT ",key," ",_tick," ",audio.global_position)
		_check(Sfx.is_world_bus(audio.bus),"local speech "+key)


func _measure(i: int) -> void:
	apertures = maxf(apertures,life.rooms[0].hinge.rotation.y)
	for j in 2:
		var post := shift.posts[j]
		post_drift = maxf(post_drift,post.global_position.distance_to(post._post.origin))
		clear = clear and post.suspicion == 0 and post.state == Enemy.State.PATROL
		peak[j] = maxf(peak[j],shift.men[j].gait.idle.check.y)
		if not shift._layers[j].is_empty():
			switches[j] += 1
			clear = clear and post.is_visible_in_tree() and shift.men[j+2].is_visible_in_tree()
	for k in 4:
		var man := shift.men[k]
		if not man.visible:
			continue
		step_size = maxf(step_size,man.position.distance_to(last[k]))
		last[k] = man.position
		for other in shift.men.slice(0,k):
			if other.visible:
				var dist := man.position.distance_to(other.position)
				if dist < spacing and dist < 0.67:
					print("NEAR ",i," ",man.name," ",other.name," ",dist)
				spacing = minf(spacing,dist)
	if i==159:
		_check(shift.men[0].visible and shift.men[1].visible and life.rooms[0].hinge.rotation.y>1.5,"two through the door")
	if i==598:
		_check(shift.handed==[true,false],"staggered handoff")

func _shot(i: int) -> void:
	var a := shift.men[0]
	var b := shift.men[1]
	var c := shift.men[2]
	var d := shift.men[3]
	var eye := Vector3(-3.52,1.58,-50.33)
	var target := Vector3(-6.43,1.31,-52)
	var lens := 42.0
	var lamp := Vector3(-4.22,2.44,-51.09)
	var power := 0.63
	if i<190:
		var s := smoothstep(0,193,i)
		eye = Vector3(-3.38+1.00*s,1.47,-50.04-0.18*s)
		target = target.lerp(Vector3(-5.27,1.16,-51.84),smoothstep(91,191,i))
		lens = 42.0-6.57*s
	elif i<259:
		eye = Vector3(-0.23,1.60,-45.97)
		target = (a.position+b.position)*0.5+Vector3.UP*1.12
		lamp = Vector3(-1.16,2.1,-48.3)
		power = 0.55
		lens = 47
	elif i<326:
		eye = Vector3(-0.13,3.33,-51.15)
		target = Vector3(0,1.12,-46.83)
		lamp = Vector3(0,3.45,-46.96)
		lens = 53
		power = 0.79
	elif i<411:
		eye = Vector3(-2.37,1.55,-46.25)
		target = Vector3(-1.54,1.362,-45.42)
		lamp = Vector3(-2.55,2.03,-46.27)
		power = 0.33
		lens = 43
	elif i<505:
		eye = Vector3(-2.14,1.51,-46.83)
		target = Vector3(-2.13,1.42,-45.23)
		lens = 44
		lamp = Vector3(-2.22,2.28,-46.11)
		power = 0.50
	elif i<612:
		eye = Vector3(2.07,1.56,-46.84)
		target = Vector3(2.13,1.408,-45.18)
		lens = 44
		lamp = Vector3(2.11,2.18,-46.47)
		power = 0.40
	elif i<716:
		eye = Vector3(0.10,1.75,-48.98)
		target = Vector3(2.12,1.19,-45.96)
		lamp = Vector3(1.09,2.97,-46.54)
		lens = 43
		power = 0.86
	elif i<862:
		eye = Vector3(1.01,1.37,c.position.z-2.27)
		target = (c.position+d.position)*0.5+Vector3.UP*1.05
		lamp = c.position+Vector3(-1.07,2.82,-1.47)
		lens = 39
	elif i<1041:
		eye = Vector3(5.15,1.58,c.position.z-2.17)
		target = (c.position+d.position)*0.5+Vector3.UP*1.15
		lamp = c.position+Vector3(-1.77,2.31,-1.26)
		lens = 35
	elif i<1182:
		eye = Vector3(13.45,1.66,-73.53)
		target = (c.position+d.position)*0.5+Vector3.UP*1.04
		lamp = Vector3(11.04,3.49,-72.23)
		lens = lerpf(29,54,smoothstep(1049,1171,i))
		power = 1.71
	elif i<1267:
		eye = Vector3(11.97,1.77,-78.42)
		target = (c.position+d.position)*0.5+Vector3.UP*1.14
		lens = lerpf(31,59,smoothstep(1185,1264,i))
		lamp = Vector3(11.33,2.61,-76.63)
		power = 0.65
	else:
		var s := smoothstep(1268,1350,i)
		eye = Vector3(11.06,2.94+0.71*s,-75.37)
		target = Vector3(12.05,1.29,-78.49)
		lamp = Vector3(11.59,3.08,-77.12)
		lens = 49
		power = 0.63
	_camera(eye,target,lens)
	_bounce(lamp,power)
	boy.global_position = Vector3(clampf(eye.x,-6,9.3),0.03,clampf(eye.z,-81,-46.2))


func _modes() -> void:
	var safe := true
	for frame in 451:
		shift.advance(DT,Vector3(10,0,-76),frame*DT)
		for j in [2,3]:
			var p := shift.men[j].position
			safe = safe and (p.x < 12.69 or p.z > -76.7)
		safe = safe and shift.men[2].position.distance_to(shift.men[3].position)>0.68
	_check(safe and shift.men[2].position.z < -77,"round the shed and return after shelling")
	shift.reset()
	life.rooms[0].reset()
	var ear := Vector3(0,0,-49.5)
	var gave_way := false
	for i in 450:
		shift.advance(DT,ear,-1)
		if i==150:
			life.rooms[0].alert(5.34,shift.owns_door())
			_check(life.rooms[0].hinge.rotation.y>1.5,"keep door clear of the second rifle")
		if i==200:
			var road := shift._walk_in[1]
			var d := shift._distance(shift.clock-shift.EXIT[1],road.length)
			gave_way = shift._blocked(road.sample(d+0.95)) and not shift._blocked(ear)
	_check(gave_way,"give way in the lane")
	var before := shift.clock
	var spot := shift.men[0].position
	Perception.push_suppression()
	life.advance(2,ear)
	_check(shift.clock==before and shift.men[0].position==spot,"document pauses relief")
	Perception.pop_suppression()
	life.set_process(false)
	var g := shift.posts[0]
	g.suspicion = 0.19
	shift.advance(DT,ear,-1)
	_check(shift.clock==before and shift._layers[0].is_empty() and g.visual.get_node("Head").layers>0,
			"suspicion immediately restores the real sentry")
	g.suspicion = 0.0
	shift.advance(DT,ear,5.34)
	_check(shift.clock==before and shift.men[0].gait.brace.x>0.94,"interrupt on impact")
	shift.advance(DT,ear,-1)
	_check(shift.clock>before,"resume once")
	GameState.settings["reduce_motion"] = true
	life.refresh()
	_check(not shift.visible and not street.posts.relieving and shift._layers[0].is_empty(),"reduced motion")
	GameState.settings["reduce_motion"] = false
	GameState.settings["scenery"] = false
	life.refresh()
	_check(not life.visible and not shift.started,"scenery off")
	GameState.settings["scenery"] = true
	life.refresh()
	life.set_process(false)
	shift.advance(DT,ear,-1)
	_check(shift.visible and shift.men.size()==4 and shift==life.relief,"no duplicate relief")


# No forced idle, staged light, post state or doorway. The normal player
# follows the detail from the barracks and watches from the exit lane.
func _walk() -> void:
	scene = load(str(GameState.ACTS[2].scene)).instantiate()
	scene.play_intro = false
	add_child(scene)
	boy = scene.player
	life = scene.get_node("GarrisonLife")
	shift = life.relief
	weather = scene.get_node("FieldScenery/GarrisonWeather")
	for i in 12:
		await get_tree().physics_frame
	var close := OS.get_cmdline_user_args().has("--near")
	var start := "-3.03,0.04,-51.39" if close else "-3.66,0.04,-52.10"
	scene._apply_options(PackedStringArray(["--garrison","--pos="+start,"--look=-6.46,1.29,-52"]))
	scene.remember_place("Garrison")
	weather.sample(54.5)
	var hz := Engine.physics_ticks_per_second
	var suspicion := 0.0
	var old := boy.global_position
	var nearest := 100.0
	var feared := false
	Sfx.played.connect(_monitor)
	print("WALK START ", Engine.get_process_frames())
	for tick in 25 * hz:
		await get_tree().physics_frame
		_tick = tick
		var t := float(tick)/hz
		var target := Vector3(-6.43,1.29,-52)
		var walk := shift.men[0].position.lerp(shift.men[1].position,0.46)+Vector3.UP*1.32
		target = target.lerp(walk,smoothstep(4.22,6.31,t))
		if close:
			target = target.lerp(Vector3(0.89,1.34,-49.66),smoothstep(6.48,7.77,t))
		target = target.lerp(Vector3(-0.15,1.36,-45.22),smoothstep(8.84,11.02,t))
		target = target.lerp(Vector3(-2.01,1.39,-45.32),smoothstep(11.25,12.88,t))
		target = target.lerp(Vector3(2.06,1.39,-45.34),smoothstep(15.96,17.74,t))
		target = target.lerp(Vector3(0.06,1.32,-45.35),smoothstep(21.33,23.41,t))
		boy.look_towards(target)
		if tick == int(8.91*hz) and not close:
			Input.action_press("move_left")
		if tick == int(9.10*hz):
			Input.action_press("move_forward")
		if boy.global_position.x >= -0.68 or t >= 10.48:
			Input.action_release("move_forward")
			Input.action_release("move_left")
		if shift.clock>12 and shift.clock<16 and not shift.posts[0]._covered.is_empty():
			feared = true
			if not shift._layers[0].is_empty() or shift.men[2].visible:
				clear = false
		for guard in get_tree().get_nodes_in_group("enemies"):
			suspicion = maxf(suspicion,guard.suspicion)
		for man in shift.men:
			if man.is_visible_in_tree():
				nearest = minf(nearest,boy.global_position.distance_to(man.position))
		for g in shift.posts:
			post_drift = maxf(post_drift,g.global_position.distance_to(g._post.origin))
	Input.action_release("move_forward")
	Input.action_release("move_left")
	print("WALK END ", Engine.get_process_frames()," ",boy.global_position," suspicion ",suspicion,
			" clock ",shift.clock," gap ",nearest," handed ",shift.handed," drift ",post_drift)
	_check(clear and close==feared,"fear keeps the original sentry until departure")
	print("WATCH fear during report ",feared)
	_check(boy.global_position.distance_to(old)>1.65 and nearest>0.62,"walk by the file")
	_check(lines==shift.Voice.KEYS and shift.handed==[true,true],"two unforced changes and four lines")
	_check(post_drift<0.08 and scene.guide_stage()=="GARRISON" and scene.scouted.is_empty()
			and not Stealth.staring and suspicion==0.0,"inspection and suspicion unchanged")
	Sfx.played.disconnect(_monitor)
	life.silence()
	scene.queue_free()
	await get_tree().create_timer(3.2,true,false,true).timeout
	print("WATCH WALK failures ",failures)
	get_tree().quit(1 if failures else 0)

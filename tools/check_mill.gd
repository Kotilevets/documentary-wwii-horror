extends "res://tools/check_order.gd"
## Instantiate a release checkpoint via the interview. Walk from the gate
## with --walk, or stage the same delivery in close-up with --roll.
const Mill := preload("res://src/act3/mill_detour.gd")
const VANTAGE := Vector3(0,0,-210)
const CUTS := {32:"yard",94:"teeth",126:"dust",163:"grille",191:"moving",236:"stop",
		278:"door",322:"men",354:"tail",379:"down",421:"wait",478:"slide",521:"grip",
		567:"carry",616:"turn",657:"rest",719:"lock",759:"open",783:"lid",825:"pole",
		883:"antenna",947:"phones",1001:"head",1054:"knob",1121:"tune",1187:"step",
		1233:"radio",1299:"end"}
var visit: Mill
var _cues: Array[String] = []


func _test_name() -> String:
	return "MILL"


func _released(heard := true, all := false) -> Node3D:
	var source := _fixture(all)
	source.heard_seven = heard
	if all:
		source.scouted.assign(["Trucks","Drums","GunNest","Radio","Seven","Dispatch"])
	source._set_dispatch_desk()
	if all:
		_fix(source.interrogation)
	_read(source.interrogation)
	_finish_interview(source.interrogation)
	_check(source.scouted.has("Route" if heard else "Waybill"),"read the paper at the desk")
	source.free()
	var scene := _resume_disk()
	for i in int(Engine.physics_ticks_per_second*1.85):
		await get_tree().physics_frame
	return scene


func _listen(id: String, source: AudioStreamPlayer3D) -> void:
	if id.begins_with("mill_") or id.begins_with("signal_") or id.begins_with("depot_") or id=="lorry_roll":
		if not _cues.has(id):
			_cues.append(id)
		if not Sfx.is_world_bus(source.bus):
			_check(false, "not on world bus "+id)


func _cam(eye: Vector3, aim: Vector3, field: float) -> void:
	_lens.global_position = VANTAGE + eye
	_lens.look_at(VANTAGE + aim)
	_lens.fov = field
	_lens.reset_physics_interpolation()


func _shot(t: float) -> void:
	var crate := visit.delivery.crate.position
	var lorry := visit.delivery.truck.position
	if t < 2.4:
		_cam(Vector3(-2.1+0.45*t,2.3,7.65),Vector3(1.54,2.03,-2.04),57)
	elif t < 4.65:
		_cam(Vector3(4.02-0.16*(t-2.4),1.81,-0.56),Vector3(3.43,1.131,-2.7),39)
	elif t < 7:
		_cam(Vector3(-7.86,1.12,3.38),lorry+Vector3(-1.6,1.31,0),32+13*smoothstep(4.67,6.2,t))
	elif t < 8.5:
		_cam(Vector3(5.96,1.29,-0.29),Vector3(6.41,0.962,-2.28),43)
	elif t < 10.2:
		_cam(Vector3(-6.48+0.43*(t-7),2.02,5.13),lorry+Vector3(0.2,1.36,0),48)
	elif t < 13.35:
		_cam(Vector3(1.78,1.62,4.10-0.24*(t-10.2)),Vector3(-2.85,1.18,0.0),46)
	elif t < 17.36:
		_cam(Vector3(0.54,2.10,2.18),crate,46)
	elif t < 22.32:
		_cam(Vector3(0.36-0.23*(t-17.36),1.62,4.54),crate+Vector3.UP*0.045,43)
	elif t < 26.4:
		_cam(Vector3(-0.86,1.74,3.50-0.085*(t-22.32)),Vector3(0.56,1.28,1.10),44)
	elif t < 30.7:
		_cam(Vector3(-1.27,1.69,2.52),Vector3(0.58,1.42+0.24*smoothstep(27,29,t),1.03),49)
	elif t < 34.5:
		_cam(Vector3(1.97,1.88,0.50),Vector3(0.56,1.53,1.42),43)
	elif t < 38.75:
		_cam(Vector3(-0.49,1.61+0.024*(t-34.5),1.86),visit.delivery.focus()-VANTAGE,37)
	elif t < 42.1:
		_cam(Vector3(-0.12+0.09*(t-38.75),1.47,2.91),Vector3(0.52,1.22,1.12),38)
	else:
		_cam(Vector3(-1.20+0.26*(t-42.1),2.15,7.80),Vector3(0.35,1.80,-1.26),56)


func _play(walk: bool) -> void:
	var scene := await _released()
	visit = scene.mill
	var boy := scene.get_node("Player") as Player
	var hz := Engine.physics_ticks_per_second
	var photos := OS.get_cmdline_user_args().has("--stills")
	_check(visit!=null and not visit.visiting and visit.yard==null,"optional fork, no yard yet")
	Sfx.played.connect(_listen)
	if walk:
		print("WALK START ",Engine.get_process_frames())
		for i in 6*hz:
			await get_tree().physics_frame
			if not visit.changing and not visit.visiting:
				boy.look_towards(Mill.FORK+Vector3.UP*1.38)
			if i==int(hz*0.32):
				Input.action_press("move_forward")
			if boy.global_position.distance_to(Mill.FORK)<2.36 or i>=int(hz*3.46):
				Input.action_release("move_forward")
			if i==int(hz*3.75):
				_check(visit.near_sign(),"the fork can be reached on foot "+str(boy.global_position))
				var press := InputEventAction.new()
				press.action = "interact"
				press.pressed = true
				get_viewport().push_input(press,true)
			if photos and i==3*hz:
				_save = "fork"
		Input.action_release("move_forward")
	else:
		boy.global_position = Mill.FORK+Vector3(0,0.05,1.8)
		visit.enter()
	for i in 4*hz:
		if visit.visiting and not visit.changing:
			break
		await get_tree().physics_frame
	_check(visit.visiting and not visit.changing and boy.is_physics_processing(),"arrived")
	if not visit.visiting:
		scene.queue_free()
		return
	if not walk:
		_lens = Camera3D.new()
		scene.add_child(_lens)
		_lens.near = 0.02
		_lens.make_current()
		scene.subtitle.hide()
		print("TAKE START ",Engine.get_process_frames())
	var peek := -1.0
	var saw := Vector3(3.33,1.64,-2.53)
	var final := Vector3(0.56,1.34,1.08)
	for tick in (49 if walk else 45)*hz:
		await get_tree().physics_frame
		_time = float(tick)/hz
		var t := _time
		var truck := visit.delivery.truck.position + Vector3(-0.78,1.43,0)
		var aim := saw.lerp(truck,smoothstep(2.28,4.6,t))
		aim = aim.lerp(visit.delivery.crate.position+Vector3.UP*0.21,smoothstep(9,13,t))
		aim = aim.lerp(final,smoothstep(21,24,t))
		aim = aim.lerp(saw,smoothstep(29.2,31.5,t)*(1.0-smoothstep(34.3,37.6,t)))
		aim = aim.lerp(visit.delivery.focus()-VANTAGE,smoothstep(37.6,39.6,t))
		if walk:
			aim = aim.lerp(Vector3(4.8,1.44,6.87),smoothstep(43.1,44.7,t))
			aim = aim.lerp(Vector3(0.0,1.44,11.5),smoothstep(44.7,46.3,t))
			if tick == int(hz*46.4):
				Input.action_press("move_forward")
			if scene._ending:
				Input.action_release("move_forward")
		boy.look_towards(VANTAGE+aim)
		if visit.cargo.done and peek<0:
			peek = t
		if tick==25*hz:
			_check(not visit.cargo.active and not visit.cargo.done and not scene.scouted.has("MillRadio"),
					"not while the chest is closed")
		if tick==32*hz:
			_check(not visit.cargo.done and not visit._clear_view(),"no recognition through the operator")
		if photos and tick%2==0 and CUTS.has(tick/2):
			_save = CUTS[tick/2]
	Input.action_release("move_forward")
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	print("MILL sight ",peek," position ",boy.global_position," cues ",_cues)
	_check(peek>=27.3 and scene.scouted==["Route","MillRadio"] and scene.scout_targets().size()==3,"observed after opening")
	_check(GameState.run.story.scouted.has("MillRadio") and GameState.run.checkpoint.marker=="Released","persist at the gate")
	for key in ["mill_blade","mill_cut","lorry_roll","depot_gate","depot_set","depot_lid","signal_rod","signal_search"]:
		_check(_cues.has(key),"heard "+key)
	if walk:
		_check(scene._ending and GameState.last_scouted.has("MillRadio"),"walk back into the woods")
	Sfx.played.disconnect(_listen)
	visit.delivery.silence()
	visit.sound.silence()
	_lens = null
	scene.queue_free()


func _routes() -> void:
	var plain := await _released(false)
	_check(plain.mill==null and plain.scouted==["Waybill"],"no fork from the paper alone")
	plain.free()
	var scene := await _released(true,true)
	visit = scene.mill
	_check(visit!=null and not visit.visiting and visit.yard==null,"no streaming on the road")
	var bad: Dictionary = GameState.run.duplicate(true)
	bad.story.heard_seven = false
	bad.story.scouted.append("MillRadio")
	var cleaned := GameState._clean_run(bad,[])
	_check(not cleaned.is_empty() and not cleaned.story.scouted.has("MillRadio")
			and not cleaned.story.scouted.has("Route"), "no route without hearing the order")
	var boy := scene.get_node("Player") as Player
	GameState.settings["reduce_motion"] = true
	boy.global_position = Mill.FORK+Vector3(0,0.06,1.9)
	Sfx.played.connect(_listen)
	visit.enter()
	var hz := Engine.physics_ticks_per_second
	for i in 3*hz:
		await get_tree().physics_frame
	_check(visit.visiting and not visit.changing and visit.clock>=Mill.READY and _cues.is_empty(),
			"reduced motion, open case, silent machinery")
	_check(not scene.scouted.has("MillRadio"),"arrival gives no automatic credit")
	boy.global_position = VANTAGE+Vector3(-4.7,0.04,7.95)
	for i in int(hz*1.5):
		boy.look_towards(visit.delivery.focus())
		await get_tree().physics_frame
	_check(visit.cargo.done and scene.scouted.size()==8 and scene.scouted.has("MillRadio")
			and scene.interview_note=="seal_kept","eight memories and the answer about the seal")
	Sfx.played.disconnect(_listen)
	GameState.settings["reduce_motion"] = false
	scene.free()
	scene = _resume_disk()
	_check(scene.mill!=null and scene.scouted.has("MillRadio") and scene.interview_note=="seal_kept",
			"resume with the receiver and a chance to hear the call")
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	await get_tree().process_frame
	_check(_legible(7) and scene._end_card_text().contains("3 из 3"),"seven visible rows, three orders")
	PauseMenu.close()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/epilogue.json"))
	var raw := {"album":[],"memories":[],"scouted":scene.scouted.duplicate(),"interview":"seal_kept"}
	var facts := GameState._clean_epilogue(raw,[])
	raw.scouted.erase("Route")
	_check(GameState._clean_epilogue(raw,[]).is_empty(),"orphaned observation rejected")
	var report := Report.extra_line(data.table,scene.scouted)
	_check(report.contains(data.table.mill) and not report.contains(data.table.route),"report actual cargo once")
	scene.free()
	var ep := preload("res://src/scenes/epilogue/epilogue.gd").new()
	ep.replay_facts = facts
	add_child(ep)
	await get_tree().process_frame
	_check(ep.lines.has(data.mill_memory),"heard the saw in the replay")
	ep.free()

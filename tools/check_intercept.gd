extends "res://tools/check_mill.gd"
## --walk resumes a v46-style checkpoint with the dial already seen.
## --roll skips the first 31 s of unloading and uses staged close-ups.
## Both listen in world space, then use the same report as the epilogue.
const HEARD := ["intercept_call","intercept_grid","intercept_digits"]
const FRAMES := {62:"fork",127:"fade",219:"woods",266:"pick",315:"call",357:"ear",
		415:"grid",481:"digits",546:"note",602:"path",690:"map",741:"way",
		798:"blank",873:"wrong",963:"bird",1042:"letter",1129:"digits2",
		1200:"number",1305:"signed",1432:"cup",1500:"quiet"}
var _voices: Array[String] = []


func _test_name() -> String:
	return "INTERCEPT"


func _record(id: String, audio: AudioStreamPlayer3D) -> void:
	if id in HEARD:
		_voices.append(id)
		_check(audio.bus==Sfx.WORLD_BUS and audio.stream.get_length()>1.0 and audio.pitch_scale==1.0,
				"recorded speech on the world bus "+id)


func _shot(t: float) -> void:
	if t < 2.75:
		_cam(Vector3(-1.20+0.18*t,2.15,7.80),Vector3(0.35,1.80,-1.26),54)
	elif t < 6.4:
		_cam(Vector3(-0.49,1.63+0.015*(t-2.75),1.86),visit.delivery.focus()-VANTAGE,39)
	elif t < 8.9:
		_cam(Vector3(-0.25,1.51,3.12),Vector3(0.56,1.25,1.1),40)
	elif t < 10.75:
		_cam(Vector3(2.58,1.65,-0.06),Vector3(1.15,1.31,1.34),34)
	elif t < 13.20:
		_cam(Vector3(1.94,1.52,0.43),visit.delivery.mouth()-VANTAGE+Vector3(-0.034,-0.06,0),34)
	elif t < 15.62:
		_cam(Vector3(0.48,1.58,2.25),visit.delivery.mouth()-VANTAGE+Vector3(-0.034,-0.06,0),34)
	elif t < 18.75:
		_cam(Vector3(-0.29,1.73,2.37),Vector3(0.98,1.51,1.35),34)
	else:
		_cam(Vector3(-1.26,1.53,4.02),Vector3(0.68,1.24,1.07),41)


func _table_for(seen: Array) -> Report:
	var table := Report.new()
	table.copy = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/epilogue.json")).table
	table.observations = seen.duplicate()
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	layer.add_child(table)
	return table


func _click(table: Report, choice: String) -> void:
	var event := InputEventMouseButton.new()
	event.position = table._stage.position + table.intercept_point(choice)*table._stage.scale
	event.pressed = true
	event.button_index = MOUSE_BUTTON_LEFT
	table._gui_input(event)


func _play(walk: bool) -> void:
	var scene := await _released()
	if walk:
		scene.scouted.append("MillRadio")
		scene.remember_place("Released")
		scene.free()
		scene = _resume_disk()
		for i in int(Engine.physics_ticks_per_second*1.85):
			await get_tree().physics_frame
	visit = scene.mill
	var boy := scene.get_node("Player") as Player
	var hz := Engine.physics_ticks_per_second
	var photos := OS.get_cmdline_user_args().has("--stills")
	Sfx.played.connect(_record)
	if not walk:
		boy.global_position = Mill.FORK+Vector3(0,0.05,1.8)
		visit.enter()
		for i in 4*hz:
			if visit.visiting and not visit.changing:
				break
			await get_tree().physics_frame
		visit.clock = 31.10
		visit._saw_time = visit.clock
		visit.delivery.sample(visit.clock,0.0)
		_lens = Camera3D.new()
		scene.add_child(_lens)
		_lens.near = 0.018
		_lens.make_current()
		scene.subtitle.hide()
	var table: Report
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	for tick in 52*hz:
		await get_tree().physics_frame
		_time = float(tick)/hz
		var t := _time
		if tick < 21*hz:
			if walk and t < 6.2:
				if not visit.changing and not visit.visiting:
					boy.look_towards(Mill.FORK+Vector3.UP*1.38)
				if tick==int(hz*0.32):
					Input.action_press("move_forward")
				if boy.global_position.distance_to(Mill.FORK)<2.36 or t>3.45:
					Input.action_release("move_forward")
				if tick==int(hz*3.75):
					_check(visit.near_sign(),"v46 save can return to the set")
					var press := InputEventAction.new()
					press.action = "interact"
					press.pressed = true
					get_viewport().push_input(press,true)
			elif visit.visiting:
				var aim := visit.delivery.focus()
				if walk:
					aim = aim.lerp(visit.delivery.mouth(),smoothstep(7.13,8.56,t))
					aim = aim.lerp(VANTAGE+Vector3(4.8,1.44,6.87),smoothstep(16.01,17.25,t))
					aim = aim.lerp(VANTAGE+Vector3(0,1.44,11.50),smoothstep(17.25,18.47,t))
					if tick==int(hz*18.5):
						Input.action_press("move_forward")
					if scene._ending:
						Input.action_release("move_forward")
				boy.look_towards(aim)
			if tick==7*hz:
				_check(visit.visiting and not visit.changing and (not walk or
						(visit.clock>=40 and visit.cargo.done)), "unloading not repeated")
			if tick==12*hz:
				_check(not scene.scouted.has("Intercept"),"wait for all three fragments")
			if tick==18*hz:
				_check(scene.scouted.has("Intercept") and scene.scouted.has("MillRadio")
						and GameState.run.story.scouted.has("Intercept"),"heard and saw, saved at release")
				_check(_voices==HEARD, "three lines in order "+str(_voices))
		if tick==21*hz:
			Input.action_release("move_forward")
			Sfx.played.disconnect(_record)
			if walk:
				_check(scene._ending and GameState.last_scouted.has("Intercept"),"heard across forest transition")
			var seen: Array = GameState.last_scouted.duplicate() if walk else scene.scouted.duplicate()
			_lens = null
			scene.queue_free()
			table = _table_for(seen)
			_check(table.route_pending() and not table.intercept_pending(),"route before message")
		if tick in [22*hz,23*hz,27*hz,30*hz,33*hz,34*hz,35*hz,38*hz]:
			_press(table,&"ui_right")
		if tick in [24*hz,28*hz,31*hz,36*hz,39*hz]:
			_press(table,&"interact")
		if tick==29*hz:
			_check(table.intercept_pending() and table.intercept_step==0,"the depot call sign is wrong")
		if tick==37*hz:
			_check(table.intercept_step==2 and not table._cup.visible,"call and letter remembered")
		if tick==40*hz:
			_check(table.intercept_solved and table._cup.visible,"message recorded")
		if tick==47*hz:
			table.take_cup()
		if tick==49*hz:
			_press(table,&"interact")
		if photos and tick%2==0 and FRAMES.has(tick/2):
			_save = FRAMES[tick/2]
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(table.drinking and table.route_solved and table.intercept_solved,"warm cup after transmission")
	table.queue_free()


func _routes() -> void:
	var scene := await _released(true,true)
	visit = scene.mill
	var boy := scene.get_node("Player") as Player
	var hz := Engine.physics_ticks_per_second
	GameState.settings["reduce_motion"] = true
	boy.global_position = Mill.FORK+Vector3(0,0.04,1.94)
	Sfx.played.connect(_record)
	visit.enter()
	for i in 3*hz:
		await get_tree().physics_frame
	_check(visit.visiting and visit.clock>=40 and visit._still and _voices.is_empty(),
			"reduced motion retains the message, no instant credit")
	var far := VANTAGE+Vector3(-4.45,0.04,9.31)
	var near := VANTAGE+Vector3(0,0.04,6.47)
	for tick in 22*hz:
		boy.look_towards(VANTAGE+Vector3(4,1.84,-1.25))
		if tick==4*hz:
			_check(visit.transmission.parts==1,"call first")
		if tick==6*hz:
			_check(visit.transmission.parts==2,"both words before the number")
			boy.global_position = far
		if tick==8*hz:
			_check(visit.transmission.missed and _voices==HEARD.slice(0,2)
					and not GameState.run.story.scouted.has("Intercept"),"lost digits outside earshot")
			boy.global_position = near
		if tick==16*hz:
			_check(not scene.scouted.has("Intercept"),"repetition starts from scratch")
		await get_tree().physics_frame
	Sfx.played.disconnect(_record)
	_check(_voices==HEARD.slice(0,2)+HEARD and scene.scouted.count("Intercept")==1,
			"only the full repetition counts")
	_check(not scene.scouted.has("MillRadio") and GameState.run.story.scouted.has("Intercept"),
			"hearing is independent of looking")
	scene.free()
	scene = _resume_disk()
	_check(scene.scouted.has("Intercept") and not scene.scouted.has("MillRadio") and scene.mill!=null,
			"listening alone survives disk and still allows a look")
	var bad: Dictionary = GameState.run.duplicate(true)
	bad.story.heard_seven = false
	var clean := GameState._clean_run(bad,[])
	_check(not clean.is_empty() and not clean.story.scouted.has("Intercept"),"no intercept without route")
	for i in 2*hz:
		await get_tree().physics_frame
	boy = scene.get_node("Player") as Player
	boy.global_position = Mill.FORK+Vector3(0,0.04,1.9)
	visit = scene.mill
	visit.enter()
	_voices.clear()
	Sfx.played.connect(_record)
	for i in 6*hz:
		if visit.visiting and not visit.changing:
			boy.look_towards(visit.delivery.focus())
		await get_tree().physics_frame
	Sfx.played.disconnect(_record)
	_check(scene.scouted.size()==9 and scene.scouted.has("MillRadio") and _voices.is_empty()
			and scene.interview_note=="seal_kept","late look, no duplicate call, nine facts")
	scene.free()
	scene = _resume_disk()
	_check(scene.mill==null and scene.scouted.has("Intercept") and scene.scouted.has("MillRadio"),
			"completed fork stays closed")
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	await get_tree().process_frame
	_check(_legible(7) and scene._end_card_text().contains("3 из 3"),"all notes fit, same three orders")
	PauseMenu.close()
	var raw := {"album":[],"memories":[],"scouted":scene.scouted.duplicate(),"interview":"seal_kept"}
	var facts := GameState._clean_epilogue(raw,[])
	raw.scouted.erase("Route")
	raw.scouted.erase("MillRadio")
	_check(GameState._clean_epilogue(raw,[]).is_empty(),"orphaned message rejected")
	scene.free()
	var ep := preload("res://src/scenes/epilogue/epilogue.gd").new()
	ep.replay_facts = facts
	add_child(ep)
	await get_tree().process_frame
	_check(ep.lines.count(ep.data.intercept_memory)==1 and ep.lines.count(ep.data.mill_memory)==1,
			"both memories in replay")
	ep._open_table()
	var table := ep._table
	_check(not table.choose_intercept("Дрозд") and not table.intercept_pending(),"no shortcut")
	for id in ["Trucks","Drums","GunNest"]:
		_check(table.place(id),"ordinary report "+id)
	_check(table.route_pending() and table.choose_route("Sawmill"),"route and observations coexist")
	for step in 3:
		table.take_cup()
		_check(not table.drinking and table.intercept_pending(),"cannot drink mid-message")
		_click(table,["Орёл","F","27"][step])
		_check(table.intercept_step==step and not table._cup.visible,"retry wrong answer")
		_click(table,["Дрозд","D","41"][step])
		_check(table.intercept_step==step+1,"click on tilted slip")
	await get_tree().process_frame
	_check(table.intercept_solved and table._cup.visible and not table.choose_intercept("41"),
			"completed once, cup ready")
	_check(table._voice.position.y+table._voice.get_minimum_size().y<table._cup.position.y,
			"longest report clears the cup")
	table.take_cup()
	_check(table.dialogue!=null and not table._slip.visible,"put down slip")
	_press(table,&"interact")
	_check(table.drinking and table.dialogue==null,"skip to cup")
	table.finish()
	ep._open_table()
	_check(ep._table.intercept_step==0 and ep._table.current()=="Trucks","fresh choices on replay")
	ep._table.finish()
	_check(ep._table==null and ep._line.visible and ep.replay_facts==facts,"skip returns to reading")
	ep.free()

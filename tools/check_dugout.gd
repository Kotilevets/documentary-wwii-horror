extends "res://tools/check_intercept.gd"
## Exercise the actual map response in the report viewport. Only the facts
## at the start of the report are supplied by this fixture.
const MOMENTS := {27:"question",76:"lamp",115:"book",142:"lift",170:"fold",208:"sheet",
		251:"face",311:"pen",336:"crossing",367:"bridge",407:"lost",448:"eyes",495:"ask",
		559:"father",610:"river",704:"tree",756:"willow",780:"boat",832:"thanks",882:"tea",
		915:"final",975:"reach",1030:"cup",1088:"water"}
const KNOWN := ["Route","MillRadio","Intercept"]


func _test_name() -> String:
	return "DUGOUT"


func _answered() -> Report:
	var table := _table_for(KNOWN)
	table.choose_route("Sawmill")
	for id in ["Дрозд","D","41"]:
		table.choose_intercept(id)
	return table


func _proof_shots(table: Report) -> void:
	table.take_cup()
	table.set_process(false)
	var grip := OS.get_cmdline_user_args().has("--cup")
	if grip:
		table._to_cup()
	for frame: int in MOMENTS:
		if grip != (frame>=936):
			continue
		if grip:
			table._process((frame/30.0 - 31.25) - table._seconds)
		else:
			table.dialogue.sample(frame/30.0)
		for i in 3:
			await get_tree().process_frame
		_save = MOMENTS[frame]
		await get_tree().process_frame
	table.finish()
	table.queue_free()


func _play(walk: bool) -> void:
	var table := _table_for(KNOWN) if walk else _answered()
	for i in 6:
		await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--proof"):
		await _proof_shots(table)
		return
	var photos := OS.get_cmdline_user_args().has("--stills")
	var start := 390 if walk else 0
	var hz := Engine.physics_ticks_per_second
	var heard := 0
	var marks := 0
	var count := (50 if walk else 37)*hz
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	for tick in count:
		await get_tree().physics_frame
		var frame := roundi(tick*30.0/hz)
		if tick % 2 != 0:
			continue
		if walk:
			match frame:
				30,54: _press(table,&"ui_right")
				83: _press(table,&"interact")
				151: _click(table,"Дрозд")
				224: _click(table,"D")
				292: _click(table,"41")
			if photos:
				var setup := {70:"way",143:"blank",199:"letter",274:"number",350:"ready"}
				if setup.has(frame):
					_save = setup[frame]
		if frame==start:
			_check(table.intercept_solved and table.dialogue==null,"route and three answers before dialogue")
			_press(table,&"interact")
		if table.dialogue!=null:
			heard = table.dialogue.sound.played.size()
			marks = table.dialogue.sound.marks.size()
		if photos and MOMENTS.has(frame-start):
			_save = MOMENTS[frame-start]
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(heard==7 and marks==4,"seven lines, page, crease, circle and tap")
	_check(table.drinking and table.dialogue==null,"conversation returns to the boy's hand")
	table.finish()
	table.queue_free()


func _routes() -> void:
	var original := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	var table := _table_for(["Route","MillRadio"])
	table.choose_route("Sawmill")
	table.take_cup()
	_check(table.drinking and table.dialogue==null and table._voice.text==table.copy.quiet,
			"the dial alone never reveals the crossing")
	table.finish()
	table.free()

	table = _answered()
	_press(table,&"interact")
	table.set_process(false)
	var scene := table.dialogue
	_check(scene!=null and not table.drinking and not table._cup.visible,"open the conversation once")
	if scene==null:
		table.free()
		GameState.settings["reduce_motion"] = original
		return
	var spoken: Array[String] = []
	var aligned := true
	var readable := true
	var ink := 0
	var lamp := scene.room.flame.transform
	for tick in range(1,625):
		table._process(0.05)
		var t := scene.elapsed
		if scene.caption.text!="" and not spoken.has(scene.caption.text):
			spoken.append(scene.caption.text)
			var line: Dictionary = scene.rows[spoken.size()-1]
			readable = readable and absf(t-line.at)<0.051 and scene.role.text==line.speaker.to_upper()
			readable = readable and scene.caption.get_minimum_size().x<=1780
		if t>=10.15 and t<=11.48:
			var angle := TAU*smoothstep(10.15,11.48,t)
			var target := scene.chart.CROSSING + Vector3(cos(angle),0,sin(angle))*scene.chart.PEN_RADIUS
			aligned = aligned and scene.man.tip().distance_to(target)<0.001
			ink += 1
	_check(aligned and ink>=25,"tip traces the mark within one millimetre")
	_check(lamp!=scene.room.flame.transform,"flame moves with the room light")
	_check(spoken.size()==7 and readable,"all seven speaker names and lines fit and appear on cue")
	_check(scene.sound.speaker.bus==Sfx.WORLD_BUS and scene.sound.played.size()==7
			and scene.sound.marks==[&"sheet",&"settle",&"circle",&"point"],"each cue plays once on World")
	table._process(0.1)
	_check(is_equal_approx(table._fade.modulate.a,1.0),"no bright frame between the two fades")
	_check(table.dialogue==null and table.drinking and table._voice.text==table.copy.dugout.after
			and scene.sound.hearth.playing,"the fire continues across the cut")
	table._process(1.6)
	_check(table._table._left.visible and table._table.hand.visible and scene.sound.paper.playing,
			"both hands hold the cup with a tap")
	table._process(4.9)
	_check(table._done and not scene.sound.hearth.playing,"the original ending still closes")
	table.free()
	await get_tree().process_frame

	GameState.settings["reduce_motion"] = true
	table = _answered()
	table.take_cup()
	table.set_process(false)
	scene = table.dialogue
	var lens := scene.room.camera.transform
	lamp = scene.room.flame.transform
	var pencil := scene.man.tip()
	table._process(5.0)
	_check(scene.still and lens==scene.room.camera.transform and lamp==scene.room.flame.transform
			and pencil.is_equal_approx(scene.man.tip()),"reduced motion holds the lamp, pencil and lens")
	_check(scene.sound.marks.is_empty() and scene.sound.played.size()==2
			and scene.caption.text==scene.rows[1].text,"reduced motion keeps speech without page sounds")
	scene.next.pressed.emit()
	_check(table.drinking and table.dialogue==null and not scene.sound.speaker.playing
			and scene.sound.hearth.playing,"the button skips cleanly")
	table.finish()
	table.free()
	await get_tree().process_frame

	GameState.settings["reduce_motion"] = original
	table = _answered()
	table.take_cup()
	table._process(4.1)
	_press(table,&"ui_cancel")
	_check(table._done and table.dialogue==null and not table.drinking,"cancel leaves the whole report")
	table.free()

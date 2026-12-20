extends "res://tools/check_ferry.gd"
const Visit := preload("res://src/scenes/epilogue/courier.gd")
const LESS := ["Radio","Seven","Dispatch","Route","Trucks"]
const FULL_TRACK := [1,2,3,4,5,6,8,11,13,14,15,16,17,18,19,20]
const SHORT_TRACK := [1,2,3,7,9,13,14,15,16,17,18,19,20]
const ALL_CLUES := ["Radio","Seven","Dispatch","Route","Intercept","MillRadio","GunNest","Trucks","Drums"]


func _test_name() -> String:
	return "COURIER"


func _portraits(f: Visit) -> void:
	for pose: Array in [["knock",Visit.Stage.KNOCK,1.78],
			["door",Visit.Stage.KNOCK,4.57],
			["come",Visit.Stage.NEWS,1.53],
			["walk",Visit.Stage.NEWS,2.87],
			["pair",Visit.Stage.NEWS,4.79],
			["rescued",Visit.Stage.NEWS,6.57],
			["boat",Visit.Stage.NEWS,8.64],
			["willow",Visit.Stage.NEWS,12.13],
			["square",Visit.Stage.NEWS,15.19],
			["ask",Visit.Stage.ASK,1.26],
			["road",Visit.Stage.REPLY,2.34,8],
			["mill",Visit.Stage.REPLY,1.03,11],
			["sister",Visit.Stage.BUNDLE,2.13],
			["reach",Visit.Stage.BUNDLE,4.72],
			["give",Visit.Stage.BUNDLE,5.74],
			["down",Visit.Stage.BUNDLE,6.53],
			["wrap",Visit.Stage.BUNDLE,8.93],
			["knot",Visit.Stage.OPEN,0.53],
			["pull",Visit.Stage.OPEN,0.88],
			["opening",Visit.Stage.OPEN,1.95],
			["carved",Visit.Stage.OPEN,3.82],
			["bird",Visit.Stage.OPEN,4.63],
			["father",Visit.Stage.OPEN,6.43],
			["palm",Visit.Stage.OPEN,10.41],
			["call",Visit.Stage.OPEN,16.5],
			["lift",Visit.Stage.CALL,0.42],
			["whistle",Visit.Stage.CALL,1.63],
			["run",Visit.Stage.CALL,3.86],
			["peek",Visit.Stage.CALL,4.61],
			["here",Visit.Stage.CALL,4.84],
			["mine",Visit.Stage.CALL,5.43],
			["last",Visit.Stage.CALL,6.14],
			["offer",Visit.Stage.CALL,6.34],
			["found",Visit.Stage.CALL,6.95],
			["return",Visit.Stage.CALL,7.86]]:
		if OS.get_cmdline_user_args().has("--tail") and pose[1]!=Visit.Stage.CALL:
			continue
		f._next(pose[1],pose[3] if pose.size()==4 else 0)
		f.elapsed = pose[2]
		f.clock += 1.41
		f._present()
		await _hold(pose[0])


func _play(walk: bool) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--low"):
		GameState.settings["graphics_quality"] = 0
		GameState.settings["reduce_motion"] = true
		GameState.settings["sound_captions"] = true
	var ep := _reader(LESS if walk else ALL_CLUES)
	if args.has("--proof"):
		await _hold("reader")
		ep._courier_button.pressed.emit()
		ep._courier.set_process(false)
		await _portraits(ep._courier)
		ep._courier.finish()
		ep.free()
		return
	ep._courier_button.pressed.emit()
	var f := ep._courier
	f.set_process(false)
	for i in 6:
		await get_tree().process_frame
	var ask := 564 if walk else 748
	var bundle := 768 if walk else 1126
	var open := bundle+265
	var call := open+503
	var shots := {57:"knock",145:"officer",226:"enter",274:"pair",335:"river",474:"boat",
			ask-19:"ask",ask+63:"answer",bundle+64:"sister",bundle+147:"hands",bundle+195:"place",
			bundle+252:"wrap",open+17:"cord",open+66:"fold",open+140:"bird",open+202:"father",
			open+297:"toy",open+411:"whistle",call+45:"blow",call+152:"boy",call+211:"place_bird",call+235:"return"}
	if not walk:
		shots[610] = "square"
		shots[919] = "selected"
		shots[1001] = "mill"
	var photos := args.has("--stills")
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	for i in (1800 if walk else 2160):
		if i==132 or i==open or i==call:
			_push(f)
		if i==ask:
			_check(f.stage==Visit.Stage.ASK,"wait for the first question")
			_push(f,&"ui_accept")
		if not walk:
			if i==895 or i==909:
				_push(f,&"ui_down")
			if i==928:
				_push(f)
		if i==bundle-17:
			_push(f,&"ui_up")
		if i==bundle:
			_push(f)
			_check(f.stage==Visit.Stage.BUNDLE,"ask about the bundle")
		f.advance(1./30.)
		if photos and shots.has(i):
			_save = shots[i]
		await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(f.sound.played==(SHORT_TRACK if walk else FULL_TRACK),"hears only the selected reports")
	_check(f.sound.marks==[&"knock",&"steps",&"drips",&"rest",&"cloth",&"wrap",&"flute",&"run"],
			"one whistle, then footsteps")
	_check(f.stage==Visit.Stage.CALL and f._black.modulate.a>.8,"give back the toy")
	f.finish()
	_check(ep._courier==null and ep._line.visible and ep._advance.has_focus(),"back on the same page")
	ep.free()


func _push(f: Visit, action := &"interact") -> void:
	var e := InputEventAction.new()
	e.pressed = true
	e.action = action
	f._input(e)


func _pass(f: Visit, seconds: float) -> void:
	for i in roundi(seconds*20.):
		f.advance(.05)


func _facts() -> void:
	# Check every subset, including stale ids from incomplete saves.
	var ids := ["Route","Intercept","MillRadio","GunNest","Trucks","Drums"]
	for mask in 64:
		var facts := ["Dispatch","Seven","Radio"]
		for i in ids.size():
			if mask & (1<<i):
				facts.append(ids[i])
		var ask := Visit.questions(facts)
		var ample := (mask&3)==3
		var accurate := Visit.account(facts)==([2,3,4,5,6] if ample else [2,3,7])
		for i in 3:
			accurate = accurate and ask.has(8+i)==facts.has(ids[3+i])
		var route := facts.has("Route")
		accurate = accurate and ask.has(11)==(route and facts.has("MillRadio"))
		accurate = accurate and ask.has(12)==(route and not facts.has("MillRadio"))
		_check(accurate,"only first-hand clues, combination "+str(mask))


func _routes() -> void:
	_facts()
	var old := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var ep := _reader(ALL_CLUES)
	var record := ep.replay_facts.duplicate(true)
	var button := ep._courier_button
	_check(button.visible and button.position.y>ep._morning_button.position.y+ep._morning_button.get_minimum_size().y
			and button.position.y+button.get_minimum_size().y<=1080,"final link fits on the page")
	ep._open_morning()
	ep._open_courier()
	_check(ep._courier==null and not button.visible,"do not interrupt breakfast")
	ep._morning.finish()
	_check(ep._courier==null and button.visible,"skipping breakfast is still a skip")
	button.grab_focus()
	var e := InputEventAction.new()
	e.action = &"interact"
	e.pressed = true
	ep._unhandled_input(e)
	var f := ep._courier
	_check(f!=null and not ep._line.visible and f.room.camera.current,"direct replay in its own room")
	if f==null:
		ep.free()
		return
	f.set_process(false)
	ep._open_table()
	ep._open_ferry()
	ep._open_fishing()
	ep._open_morning()
	ep._open_courier()
	_check(ep._table==null and ep._dream==null and ep._fishing==null and ep._morning==null and ep._courier==f,
			"one active scene")
	_pass(f,1.85)
	_push(f)
	_check(f.stage==Visit.Stage.KNOCK and f._caption.text==f.words.lines[0].text,"listen before opening")
	_check(f.sound.hearth.playing and f.sound.voice.bus==Sfx.WORLD_BUS and f.sound.foley.bus==Sfx.WORLD_BUS,
			"room and dialogue share the world bus")
	_pass(f,7.)
	_check(f.sound.played==[1] and f._cue.text==f.words.door,"wait for the player after the knock")
	var tap := InputEventMouseButton.new()
	tap.pressed = true
	tap.button_index = MOUSE_BUTTON_LEFT
	f._input(tap)
	_pass(f,2.92)
	_check(f.stage==Visit.Stage.NEWS and f.runner.visible,"admit the messenger")
	f.answer(8)
	_pass(f,18.)
	_check(f.stage==Visit.Stage.ASK and f.sound.played==[1,2,3,4,5,6],"the family and Kolya's boat")
	_check(f.pending==[8,9,10,11] and f.buttons[0].has_focus(),"four questions with exact facts")
	f.answer(12)
	_check(f.stage==Visit.Stage.ASK,"ignore a mismatched route")
	_push(f,&"ui_down")
	_push(f,&"ui_accept")
	_check(f.stage==Visit.Stage.REPLY and not f.pending.has(9),"ask about trucks first")
	_pass(f,8.)
	f.answer(9)
	_check(f.stage==Visit.Stage.ASK and not f.buttons[1].visible,"remove answered question")
	for i in [3,0,2]:
		f.buttons[i].pressed.emit()
		_pass(f,6.)
	_check(f.sound.played==[1,2,3,4,5,6,9,11,8,10] and f.pending.is_empty(),"free order, no duplicate answer")
	_check(f.buttons[-1].has_focus(),"last remaining item focused")
	_push(f)
	_pass(f,6.75)
	_check(f.parcel.global_position.distance_to(Visit.Room.BUNDLE)<.004,"set down the parcel on the wood")
	_push(f)
	_pass(f,2.)
	_check(f.stage==Visit.Stage.BUNDLE and f._cue.text==f.words.unwrap,"avoid skipping the handoff")
	_push(f)
	_pass(f,4.7)
	_check(f._caption.text==f.words.lines[14].text and f.parcel.bird.visible,"a wooden bird")
	_pass(f,12.)
	_check(f.stage==Visit.Stage.OPEN and f._cue.text==f.words.call and f.hands.visible and not f.boy.visible,
			"wait for the whistle")
	_push(f)
	_pass(f,5.42)
	_check(f._caption.text==f.words.lines[18].text and f.boy.visible,"hear and see the child")
	_pass(f,2.48)
	_check(f.parcel.bird.global_position.distance_to(f.boy.gift())<.001 and not f.hands.visible,
			"the toy comes to rest on the mitten")
	_check(f.sound.played.slice(-8)==[13,14,15,16,17,18,19,20],"the last exchange plays once")
	_pass(f,2.)
	_check(ep._camp!=null and not button.visible,"returning the whistle opens the camp")
	if ep._camp:
		ep._camp.finish()
	_check(ep._courier==null and button.visible and ep._advance.has_focus() and not f.sound.hearth.playing
			and not f.sound.voice.playing and not f.sound.foley.playing,"return in silence to the reader")
	await get_tree().process_frame
	button.pressed.emit()
	f = ep._courier
	_check(f.pending==[8,9,10,11] and f.sound.played.is_empty(),"fresh questions on replay")
	_push(f,&"ui_cancel")
	_check(ep._courier==null and ep._advance.has_focus(),"skip before the knock")
	ep._next_page()
	_check(not button.visible and ep._page==1,"replay only on the first page")
	_check(ep.replay_facts==record and GameState.last_epilogue==saved,"do not write new evidence")
	ep.free()
	await get_tree().process_frame
	GameState.settings["reduce_motion"] = true
	GameState.settings["graphics_quality"] = 0
	GameState.settings["sound_captions"] = true
	ep = _reader([])
	_check(ep._morning_button==null and ep._courier_button.visible,"reader without the dream")
	ep._courier_button.pressed.emit()
	f = ep._courier
	f.set_process(false)
	_pass(f,4.)
	_push(f)
	_pass(f,13.)
	var face := f.runner.face()
	_pass(f,1.28)
	_check(f._noise.visible and f.still and face.is_equal_approx(f.runner.face()),"reduced motion and captions")
	_check(f.pending.is_empty() and f.sound.played==[1,2,3,7] and f.buttons.size()==1,
			"without clues the forester provides a boat, no credit invented")
	_push(f)
	_pass(f,9.)
	_push(f)
	_pass(f,16.)
	_push(f)
	_pass(f,1.24)
	_check(f._noise.text==f.words.flute,"whistle caption")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	f._input(back)
	_check(ep._courier==null and ep._line.visible and f.sound.stopped,"gamepad cancel")
	ep.free()
	GameState.settings = old
	await get_tree().process_frame
	await _ordinary()


func _ordinary() -> void:
	# Private profile: complete a report without the intercepted message.
	GameState.last_scouted.assign(["Route"])
	var ep := preload("res://src/scenes/epilogue/epilogue.tscn").instantiate() as Epilogue
	add_child(ep)
	var table := ep._table
	table.choose_route("Sawmill")
	table.take_cup()
	table._process(6.5)
	_check(ep._page==-1 and ep._courier!=null and ep._table==null,"a route without a transmission also hears the news")
	if ep._courier:
		ep._courier.finish()
	_check(ep._story!=null and ep._story.is_running(),"continue the timed story")
	ep.free()
	GameState.load_progress()
	_check(GameState.last_epilogue.get("scouted",[])==["Route"],"do not invent a radio message on disk")
	await get_tree().process_frame

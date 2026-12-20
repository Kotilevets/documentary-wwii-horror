extends "res://tools/check_ferry.gd"
## Two takes with the game's normal framing. --walk starts as he wakes
## from the fishing sequence. --roll opens the morning on the first page.
const Fish := preload("res://src/scenes/epilogue/fishing.gd")
const TALKED := [0,1,2,3,4,5,6,7,8,9,11,12,13]
const QUIET := [0,1,2,3,4,5,10,11,12,13]
const DAWN_SHOTS := {43:"coat",147:"cup",254:"rise"}
const ASK_SHOTS := {49:"meal",72:"steps",111:"bench",167:"hello",239:"bowl",314:"ask",386:"answer"}
const LAST_SHOTS := {27:"reach",45:"bread",67:"pass",79:"gift",134:"nod",192:"take",214:"end"}
const Dawn := preload("res://src/scenes/epilogue/morning.gd")


func _test_name() -> String:
	return "MORNING"


func _portraits(f: Dawn) -> void:
	for shot: Array in [["lap",Dawn.Stage.WAKE,1.68],
			["star",Dawn.Stage.WAKE,3.12],
			["cup",Dawn.Stage.WAKE,5.6],
			["wake",Dawn.Stage.WAKE,8.48],
			["rise",Dawn.Stage.ASK,1.13],
			["food",Dawn.Stage.ASK,1.84],
			["enter",Dawn.Stage.ASK,1.97],
			["seated",Dawn.Stage.ASK,3.67],
			["hello",Dawn.Stage.ASK,5.62],
			["steam",Dawn.Stage.ASK,8.03],
			["ask",Dawn.Stage.ASK,10.55],
			["choice",Dawn.Stage.ASK,13.21],
			["tell",Dawn.Stage.TELL,1.55],
			["remember",Dawn.Stage.TELL,3.66],
			["reply",Dawn.Stage.TELL,7.53],
			["promise",Dawn.Stage.TELL,10.32],
			["silence",Dawn.Stage.QUIET,1.5],
			["listen",Dawn.Stage.QUIET,4.23],
			["offer",Dawn.Stage.OFFER,1.2],
			["no",Dawn.Stage.OFFER,2.97],
			["share",Dawn.Stage.OFFER,4.88],
			["reach",Dawn.Stage.SHARE,0.64],
			["break",Dawn.Stage.SHARE,1.34],
			["push",Dawn.Stage.SHARE,2.05],
			["rest",Dawn.Stage.SHARE,2.73],
			["smile",Dawn.Stage.SHARE,5.12],
			["take",Dawn.Stage.SHARE,6.21],
			["end",Dawn.Stage.SHARE,7.19]]:
		f._actions.hide()
		f.stage = shot[1]
		f.elapsed = shot[2]
		f.clock += 1.31
		f._present()
		await _hold(shot[0])


func _play(walk: bool) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--low"):
		GameState.settings["graphics_quality"] = 0
		GameState.settings["reduce_motion"] = true
		GameState.settings["sound_captions"] = true
	var ep := _reader(KNOWN)
	if args.has("--proof"):
		await _hold("reader")
		ep._morning_button.pressed.emit()
		ep._morning.set_process(false)
		await _portraits(ep._morning)
		ep._morning.finish()
		ep.free()
		return
	if walk:
		ep._summer_button.pressed.emit()
		var summer := ep._fishing
		summer.set_process(false)
		summer.stage = Fish.Stage.LET_GO
		summer.clock = 43.5
		summer.elapsed = 11.84
		summer._present()
	else:
		ep._morning_button.pressed.emit()
		ep._morning.set_process(false)
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var photos := args.has("--stills")
	if walk:
		for i in 210:
			if ep._fishing:
				ep._fishing.advance(1./30.)
			if ep._morning:
				ep._morning.set_process(false)
			if photos and i==57:
				_save = "father"
			await get_tree().process_frame
	var f := ep._morning
	_check(f!=null and ep._fishing==null,"wake at the table")
	if not f:
		ep.free()
		return
	var rise := 290 if walk else 266
	var decide := 743 if walk else 689
	var share := 1100 if walk else 1249
	for i in (1350 if walk else 1500):
		if i==rise or i==share:
			_key(f)
		if walk and i==701:
			_key(f,&"ui_right")
		if i==decide:
			_check(f._actions.visible and f._silence.has_focus()==walk,"choose a reply")
			_key(f,&"ui_accept")
		f.advance(1./30.)
		if photos:
			if DAWN_SHOTS.has(i):
				_save = DAWN_SHOTS[i]
			if ASK_SHOTS.has(i-rise):
				_save = ASK_SHOTS[i-rise]
			if i==decide-11:
				_save = "selected"
			if i==decide+52 or i==decide+108 or i==decide+234:
				_save = "reply"+str(i-decide)
			if i==share-16:
				_save = "share"
			if LAST_SHOTS.has(i-share):
				_save = LAST_SHOTS[i-share]
		await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(f.sound.played==(QUIET if walk else TALKED),"only the chosen lines play")
	_check(f.stage==Dawn.Stage.SHARE and f._black.modulate.a>.82,"share the bread and fade")
	_check(f.sound.marks==[&"cloth",&"bench",&"bread",&"lay"],"four sound cues")
	f.finish()
	_check(ep._morning==null and ep._line.visible and f.sound.stopped,"return to the page")
	ep.free()


func _key(f: Dawn, action := &"interact") -> void:
	var key := InputEventAction.new()
	key.pressed = true
	key.action = action
	f._input(key)


func _pass_time(f: Dawn, seconds: float) -> void:
	for i in roundi(seconds*20.):
		f.advance(.05)


func _routes() -> void:
	var old := GameState.settings.duplicate(true)
	var before := GameState.last_epilogue.duplicate(true)
	for clues: Array in [[],["Route","MillRadio"],["Intercept"]]:
		var locked := _reader(clues)
		locked._open_morning()
		_check(locked._morning==null and locked._morning_button==null,"respect the recorded route and message")
		locked.free()
	var ep := _reader(["Route","Intercept"])
	var evidence := ep.replay_facts.duplicate(true)
	var button := ep._morning_button
	_check(button.visible and button.position.y>ep._summer_button.position.y+ep._summer_button.get_minimum_size().y
			and button.position.y+button.get_minimum_size().y<=1080.,"morning fits beneath the summer")
	ep._open_table()
	ep._open_morning()
	_check(ep._morning==null and not button.visible,"do not cover the report")
	ep._table.finish()
	ep._open_fishing()
	ep._open_morning()
	_check(ep._morning==null and not button.visible,"no two memories at once")
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	ep._fishing._input(cancel)
	_check(ep._fishing==null and ep._morning==null and button.visible,"skip the summer without forcing breakfast")
	ep._open_fishing()
	var summer := ep._fishing
	summer.stage = Fish.Stage.LET_GO
	summer.elapsed = 15.59
	var tap := InputEventMouseButton.new()
	tap.pressed = true
	tap.button_index = MOUSE_BUTTON_LEFT
	summer._input(tap)
	var f := ep._morning
	_check(f!=null and ep._fishing==null and summer.sound.stopped,"continue at the cold cup")
	if not f:
		ep.free()
		return
	f.set_process(false)
	ep._open_fishing()
	ep._open_ferry()
	ep._open_table()
	ep._open_morning()
	_check(ep._morning==f and ep._fishing==null and ep._dream==null and ep._table==null,
			"reader remains behind the active scene")
	_check(f.room.camera.current and f.room.get_viewport().own_world_3d and f._stage.scale.x>.24,
			"room has its own viewport and camera")
	_check(f.sound.hearth.playing and f.sound.voice.bus==Sfx.WORLD_BUS and f.sound.foley.bus==Sfx.WORLD_BUS,
			"speech and effects on World")
	_pass_time(f,1.8)
	f._input(tap)
	_check(f.stage==Dawn.Stage.WAKE and f.room.coat.visible and not f.man.visible and f._caption.text==f.words.lines[0].text,
			"hear the sentry under the coat")
	_pass_time(f,8.)
	_check(f._cue.text==f.words.rise and f.sound.played==[0,1,2],"three voices from the doorway before the prompt")
	f._input(tap)
	_pass_time(f,2.15)
	var high := f.man.face()
	_check(f.stage==Dawn.Stage.ASK and f.man.visible and not f.room.coat.visible,"rise to the table")
	_pass_time(f,3.11)
	_check(high.y>f.man.face().y+.12 and f._caption.text==f.words.lines[3].text,"sit beside the boy")
	f.answer(false)
	_check(f.stage==Dawn.Stage.ASK and not f._actions.visible,"do not cut off the question")
	_pass_time(f,14.)
	_check(f._actions.visible and f._talk.has_focus() and f.sound.played==[0,1,2,3,4,5],"untimed answer")
	_key(f,&"ui_down")
	_check(f._silence.has_focus(),"select silence")
	_key(f,&"ui_left")
	_check(f._talk.has_focus(),"back to the fishing trip")
	_key(f)
	f.answer(false)
	_check(f.stage==Dawn.Stage.TELL and not f._actions.visible and f.told,"answer once")
	_pass_time(f,10.25)
	_check(f._caption.text==f.words.lines[9].text and f.sound.played==range(10),"recall the promise")
	_pass_time(f,12.)
	_check(f.stage==Dawn.Stage.OFFER and f._cue.text==f.words.share,"wait before breaking bread")
	var original := f.meal.bread()
	_key(f,&"ui_accept")
	_pass_time(f,1.61)
	_check(f.stage==Dawn.Stage.SHARE and f.meal.bread().distance_to(original)>.004,"tear the loaf")
	_pass_time(f,5.71)
	_check(f.meal.bread().z<-.036 and f.sound.played==TALKED,"move one half across the table")
	_check(f.sound.marks==[&"cloth",&"bench",&"bread",&"lay"],"no duplicate sounds")
	_pass_time(f,1.5)
	_check(ep._morning==null and ep._courier!=null and f.sound.stopped,"knock after sharing breakfast")
	if ep._courier:
		ep._courier.finish()
	_check(ep._morning==null and f.sound.stopped and not f.sound.voice.playing and not f.sound.hearth.playing
			and not f.sound.foley.playing and ep._advance.has_focus(),"natural return with no lingering audio")
	await get_tree().process_frame
	GameState.settings["reduce_motion"] = true
	GameState.settings["graphics_quality"] = 0
	GameState.settings["sound_captions"] = true
	button.grab_focus()
	var enter := InputEventAction.new()
	enter.pressed = true
	enter.action = &"interact"
	ep._unhandled_input(enter)
	f = ep._morning
	f.set_process(false)
	_check(f.still and f._noise.visible and f.room.dust==null and not f.told,"accessible replay starts fresh")
	_pass_time(f,8.36)
	_key(f)
	_pass_time(f,2.25)
	var face := f.man.face()
	var lens := f.room.camera.transform
	_pass_time(f,.9)
	_check(f.man.face().is_equal_approx(face) and f.room.camera.transform.is_equal_approx(lens),
			"reduced motion holds the shot")
	_pass_time(f,10.)
	f._silence.pressed.emit()
	_pass_time(f,2.34)
	_check(f.stage==Dawn.Stage.QUIET and not f.told and f._caption.text==f.words.lines[10].text,"respect his silence")
	_pass_time(f,12.)
	f._input(tap)
	_pass_time(f,3.65)
	_check(f.sound.played==QUIET and f.meal.bread().z<-.03,"silent route shares the same ending")
	var back := InputEventJoypadButton.new()
	back.pressed = true
	back.button_index = JOY_BUTTON_B
	f._input(back)
	_check(ep._morning==null and f.sound.stopped and ep._line.visible,"gamepad cancel restores the page")
	button.pressed.emit()
	ep._morning._input(cancel)
	_check(ep._morning==null and ep._advance.has_focus(),"cancel before first line")
	ep._next_page()
	_check(not button.visible and ep._page==1,"first page only")
	_check(ep.replay_facts==evidence and GameState.last_epilogue==before,"no changes to the saved story")
	ep.free()
	GameState.settings = old
	await get_tree().process_frame
	await _story_return()


func _story_return() -> void:
	# An ordinary ending in the test profile returns to the timed narrative.
	GameState.last_scouted.assign(["Route","Intercept"])
	var ep := preload("res://src/scenes/epilogue/epilogue.tscn").instantiate() as Epilogue
	add_child(ep)
	var table := ep._table
	table.choose_route("Sawmill")
	for part in ["Дрозд","D","41"]:
		table.choose_intercept(part)
	table.take_cup()
	_press(table,&"interact")
	_press(table,&"interact")
	var boat := ep._dream
	boat.stage = Ferry.Stage.TRACK
	boat.walking = Ferry.PATH
	_use(boat)
	for i in 142:
		boat.advance(.05,Vector2.ZERO)
	var fishing := ep._fishing
	fishing.stage = Fish.Stage.LET_GO
	fishing.elapsed = 18.72
	fishing.advance(.13)
	_check(ep._page==-1 and ep._morning!=null and ep._fishing==null,"ordinary ending reaches the morning")
	ep._morning.finish()
	_check(ep._story!=null and ep._story.is_running(),"resume the timed story")
	ep.free()
	GameState.load_progress()
	_check(GameState.last_epilogue.get("scouted",[])==["Route","Intercept"],"same observations on disk")
	await get_tree().process_frame

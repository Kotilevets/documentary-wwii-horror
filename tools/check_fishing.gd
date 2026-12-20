extends "res://tools/check_ferry.gd"
## Both passes use the regular cameras, timers, controls and mix. Start the
## longer pass by the openable tackle box, with captions and one early strike.
const Fish := preload("res://src/scenes/epilogue/fishing.gd")
const STILLS := {45:"bank",110:"dad",181:"point",241:"ready",280:"cast",323:"pad",
		373:"check",483:"wait",524:"dip",605:"leap",645:"catch",694:"proud",
		765:"silver",917:"release",962:"free",1045:"tomorrow",1162:"smile",
		1250:"cold",1367:"cup",1431:"morning"}


func _test_name() -> String:
	return "FISHING"


func _press_rod(f: Fish, action := &"interact") -> void:
	var key := InputEventAction.new()
	key.pressed = true
	key.action = action
	f._input(key)


func _play(walk: bool) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--low"):
		GameState.settings["graphics_quality"] = 0
		GameState.settings["reduce_motion"] = true
		GameState.settings["sound_captions"] = true
	var ep := _reader(KNOWN)
	if args.has("--proof"):
		await _hold("reader")
		ep._summer_button.pressed.emit()
		var preview := ep._fishing
		preview.set_process(false)
		await _portraits(preview)
		preview.finish()
		ep.free()
		return
	if walk:
		ep._ferry_button.pressed.emit()
		var ferry := ep._dream
		ferry.set_process(false)
		ferry.stage = Ferry.Stage.TRACK
		ferry.walking = Ferry.PATH
		ferry.clock = 36.
		ferry.elapsed = 4.55
		ferry.pitch = -.59
		ferry._present()
	else:
		ep._summer_button.pressed.emit()
		ep._fishing.set_process(false)
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	if walk:
		_use(ep._dream)
		for i in 210:
			if ep._dream:
				ep._dream.advance(1./30.,Vector2.ZERO)
			if ep._fishing:
				ep._fishing.set_process(false)
			if i==81 and args.has("--stills"):
				_save = "quill"
			await get_tree().process_frame
	var f := ep._fishing
	_check(f!=null and ep._dream==null,"reach the summer bank")
	if f==null:
		ep.free()
		return
	for tick in (1590 if walk else 1500):
		if tick==252:
			_press_rod(f)
		if walk and tick==468:
			_press_rod(f)
			_check(f.stage==Fish.Stage.AGAIN,"early strike")
		if walk and tick==505 and args.has("--stills"):
			_save = "retry"
		var beat := tick-99 if walk and tick>=468 else tick
		if beat==533 or beat==945:
			_press_rod(f)
		f.advance(1./30.)
		if args.has("--stills") and STILLS.has(beat) and (not walk or tick<468 or tick>=567):
			_save = STILLS[beat]
		await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(f.sound.played==range(10),"each line plays once")
	_check(f.stage==Fish.Stage.LET_GO and f._room.visible and f._black.modulate.a>.65,
			"back to the enamel cup before dawn")
	_check(f.misses==int(walk),"expected attempts")
	f.finish()
	_check(ep._fishing==null and ep._line.visible and f.sound.stopped,"return to the page")
	ep.free()


func _portraits(f: Fish) -> void:
	for shot: Array in [["bank",Fish.Stage.TALK,1.5],
			["dad",Fish.Stage.TALK,3.7],
			["point",Fish.Stage.TALK,5.93],
			["ready",Fish.Stage.TALK,8],
			["cast",Fish.Stage.CAST,0.95],
			["pad",Fish.Stage.CAST,2.5],
			["check",Fish.Stage.CAST,4.12],
			["wait",Fish.Stage.WATCH,1.68],
			["dip",Fish.Stage.WATCH,2.86],
			["tug",Fish.Stage.PULL,1.21],
			["leap",Fish.Stage.PULL,2.59],
			["catch",Fish.Stage.PULL,3.75],
			["proud",Fish.Stage.PULL,5.01],
			["silver",Fish.Stage.PULL,7.65],
			["free",Fish.Stage.LET_GO,0.5],
			["tomorrow",Fish.Stage.LET_GO,3.46],
			["smile",Fish.Stage.LET_GO,7.38],
			["cold",Fish.Stage.LET_GO,10.2],
			["cup",Fish.Stage.LET_GO,14.1],
			["morning",Fish.Stage.LET_GO,16.27]]:
		f.stage = shot[1]
		f.elapsed = shot[2]
		f.clock += 1.35
		f._present()
		await _hold(shot[0])


func _run_for(f: Fish, seconds: float) -> void:
	for i in roundi(seconds*20.):
		f.advance(.05)


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var before := GameState.last_epilogue.duplicate(true)
	for clues: Array in [["Route","MillRadio"],["Intercept"]]:
		var locked := _reader(clues)
		locked._open_fishing()
		_check(locked._summer_button==null and locked._fishing==null,"require both route and message")
		locked.free()
	var ep := _reader(["Route","Intercept"])
	var record := ep.replay_facts.duplicate(true)
	var button := ep._summer_button
	_check(button.visible and button.position.y>ep._ferry_button.position.y+ep._ferry_button.get_minimum_size().y
			and button.position.y+button.get_minimum_size().y<=1080.,"first page, below the crossing")
	ep._ferry_button.pressed.emit()
	ep._open_fishing()
	_check(ep._fishing==null and not button.visible,"do not interrupt the crossing")
	var crossing := ep._dream
	crossing.stage = Ferry.Stage.TRACK
	crossing.walking = Ferry.PATH
	_use(crossing)
	crossing.advance(.05,Vector2.ZERO)
	_use(crossing)
	_check(ep._dream==crossing,"opening the box cannot double-trigger")
	crossing.elapsed = 2.5
	_use(crossing)
	var f := ep._fishing
	_check(f!=null and not ep._line.visible and not button.visible,"advance from the quill")
	if f==null:
		ep.free()
		return
	f.set_process(false)
	ep._open_table()
	ep._open_ferry()
	ep._open_fishing()
	_check(ep._table==null and ep._dream==null and ep._fishing==f,"a single active scene")
	_check(f.world.camera.current and f._stage.scale.x>.25 and f._water.visible and not f._room.visible,
			"summer before the room")
	_check(f.sound.voice.bus==Sfx.WORLD_BUS and f.sound.birds.playing and f.sound.fire.volume_linear==0.,
			"ambient sound and dialogue use world volume")
	_press_rod(f)
	_check(f.stage==Fish.Stage.TALK,"wait for the father's instruction")
	_run_for(f,8.)
	_check(f._cue.text==f.words.cast and f.sound.played==[0,1],"invitation to cast")
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	f._input(click)
	_run_for(f,.75)
	_check(f.stage==Fish.Stage.CAST and f.world.gear.bobber().y>.75,"quill in the air")
	_run_for(f,5.95)
	_check(f.stage==Fish.Stage.WATCH and not f.ready_to_hook(),"settled by the lilies")
	_press_rod(f)
	_run_for(f,.2)
	_check(f.stage==Fish.Stage.AGAIN and f._cue.text==f.words.early,"premature strike gets advice")
	_run_for(f,5.)
	_check(f.ready_to_hook() and f.world.gear.bobber().y<-.12 and f._cue.text==f.words.strike,
			"quill dives before the strike")
	_run_for(f,1.75)
	_check(f.stage==Fish.Stage.AGAIN and f._cue.text==f.words.missed and f.misses==2,"missed the window")
	_run_for(f,14.)
	_check(f.ready_to_hook() and f.sound.played==[0,1,2],"third bite waits without repeating speech")
	_press_rod(f,&"ui_accept")
	_run_for(f,3.6)
	_check(f.stage==Fish.Stage.PULL and f.world.gear.fish_point().y>.05,"bring the carp to shore")
	_press_rod(f)
	_check(f.stage==Fish.Stage.PULL,"listen to both voices before releasing the carp")
	_run_for(f,9.6)
	_check(f._cue.text==f.words.release,"release prompt")
	_press_rod(f)
	_run_for(f,2.35)
	_check(f.world.gear.fish_point().y<-.45 and f._water.visible,"fish swims away")
	_run_for(f,9.55)
	_check(f._room.visible and not f._water.visible and f._black.modulate.a>.98,"cut in darkness")
	_check(f.world._mirror==null or f.world._mirror.render_target_update_mode==SubViewport.UPDATE_DISABLED,
			"no water reflection after waking")
	_run_for(f,1.85)
	_check(f._caption.text==f.words.lines[9].text and f.sound.played==range(10),"last call for father")
	_check(f.sound.birds.volume_linear<.0001 and f.sound.fire.volume_linear>.01,"fire replaces birds")
	_run_for(f,2.2)
	_check(f._caption.text==f.words.coat,"morning")
	_run_for(f,3.)
	_check(ep._morning!=null and ep._fishing==null and not button.visible and f.sound.stopped,
			"the cold cup leads into the morning")
	if ep._morning:
		ep._morning.finish()
	_check(ep._fishing==null and button.visible and ep._advance.has_focus() and f.sound.stopped
			and not f.sound.voice.playing and not f.sound.fire.playing,"automatic return and silence")
	await get_tree().process_frame
	GameState.settings["reduce_motion"] = true
	GameState.settings["graphics_quality"] = 0
	GameState.settings["sound_captions"] = true
	button.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	f = ep._fishing
	f.set_process(false)
	var pose := f.world.father.face()
	_run_for(f,8.)
	_check(f.still and f.misses==0 and f.world._mirror==null and f.world.father.face().is_equal_approx(pose),
			"fresh replay, low detail, still pose")
	_press_rod(f)
	_run_for(f,16.)
	_check(f.ready_to_hook() and not f.misses and f._ambience.visible and f._ambience.text==f.words.float,
			"captions and no deadline on first bite")
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	pad.button_index = JOY_BUTTON_B
	f._input(pad)
	_check(ep._fishing==null and ep._line.visible and f.sound.stopped,"gamepad cancel")
	button.pressed.emit()
	_press_rod(ep._fishing,&"ui_cancel")
	_check(ep._fishing==null and ep._advance.has_focus(),"skip before first word")
	ep._next_page()
	_check(not button.visible and ep._page==1,"only offer the replay on page one")
	_check(ep.replay_facts==record and GameState.last_epilogue==before,"leave the saved facts intact")
	ep.free()
	GameState.settings = settings
	await get_tree().process_frame

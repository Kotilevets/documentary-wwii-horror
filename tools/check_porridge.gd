extends "res://tools/check_camp.gd"
const Meal := preload("res://src/scenes/epilogue/porridge.gd")
const S := Meal.Step
const BEFORE := [101,102,103,104,105,106,107,108,109,110,111]
const REMEMBER := [112,113,114,115,117,118]
const QUIET := [116,117,118]


func _test_name() -> String:
	return "PORRIDGE"


func _play(walk: bool) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--low"):
		GameState.settings["graphics_quality"] = 0
		GameState.settings["reduce_motion"] = true
		GameState.settings["sound_captions"] = true
	var ep := _reader(["Route"] if walk else KNOWN)
	var proof := args.has("--proof") and DisplayServer.get_name()!="headless"
	if proof:
		await _hold("reader")
	ep._porridge_button.pressed.emit()
	var f := ep._camp
	f.set_process(false)
	if proof:
		await _poses(f)
	else:
		await _meal(f,walk)
	f.finish()
	_check(ep._camp==null and ep._advance.has_focus(),"return to the reader")
	ep.free()


func _poses(f: Meal) -> void:
	for pose: Array in [["offer",S.OFFER,1.93],["table",S.OFFER,5.4],["take",S.TAKE,.64],
			["grip",S.TAKE,1.12],["pull",S.TAKE,1.52],["lift",S.TAKE,1.96],["held",S.TAKE,2.42],
			["carry",S.CARRY,.2],["arrived",S.CARRY,1.4],["give",S.GIVE,.77],["reach",S.GIVE,1.65],
			["gift",S.GIVE,2.29],["leave",S.GIVE,2.85],["lap",S.GIVE,3.32],["mother",S.GIVE,4.12],
			["girl",S.GIVE,6.84],["dip",S.GIVE,8.52],["lips",S.GIVE,9.66],["seat",S.GIVE,13.85],
			["both",S.SIT,2.84],["home",S.SIT,8.39],["tree",S.SIT,13.42],["choice",S.CHOICE,1.8],
			["knife",S.SHARE,2.4],["peel",S.SHARE,8.13],["asked",S.SHARE,14.61],["share",S.SHARE,15.92],["thanks",S.SHARE,17.4]]:
		if f.step!=pose[1]:
			if f.step==S.CHOICE:
				f.answer(0)
			else:
				f._start(pose[1])
		if pose[0]=="arrived":
			f.walking = Camp.STOPS[0]
			f.yaw = 0.
		while f.elapsed<pose[2] and f.step==pose[1]:
			f.advance(1./30.,Vector2.ZERO)
		await _hold(pose[0])


func _meal(f: Meal, walk: bool) -> void:
	var shots := OS.get_cmdline_user_args().has("--stills") and DisplayServer.get_name()!="headless"
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var seen := 0
	var idle := 0
	var moved := false
	for i in 2400:
		match f.step:
			S.OFFER,S.GIVE:
				if f.elapsed>f.ready_at+1.23:
					_action(f)
			S.CARRY:
				if not moved and f.elapsed>.74:
					_action(f)
					moved = true
				elif moved and f.guided==-1:
					idle += 1
					if idle==39:
						_check(f.near(0),"walked to the bench")
						_action(f,&"ui_accept")
			S.CHOICE:
				if walk and f.elapsed>=1.14 and f.buttons[0].has_focus():
					_action(f,&"ui_down")
				if f.elapsed>=2.54:
					_action(f)
			S.SHARE,S.SILENCE:
				if f.elapsed>=f.ready_at+1.36:
					break
		f.advance(1./30.,Vector2.ZERO)
		if f.line and f.line!=seen and f.speech>.63:
			seen = f.line
			print("LINE ",seen," ",Engine.get_process_frames())
			if shots:
				_save = "line%02d"%(seen-100)
		if shots:
			for mark: Array in [[S.TAKE,28,"grip"],[S.TAKE,51,"lift"],[S.CARRY,20,"walk"],
					[S.CARRY,77,"hands"],[S.GIVE,65,"pass"],[S.GIVE,83,"give"],[S.GIVE,254,"spoon"],
					[S.GIVE,290,"taste"],[S.CHOICE,57,"choice"]]:
				if f.step==mark[0] and roundi(f.elapsed*30.)==mark[1]:
					print("MARK ",mark[2]," ",Engine.get_process_frames())
					_save = mark[2]
		await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(f.sound.played==BEFORE+(QUIET if walk else REMEMBER),"one complete branch")
	_check(f.answered==int(walk) and f._cue.text==f.meal.left,"wait before standing")
	_action(f)
	_check(f.step==S.DONE,"back in the clearing")


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var ep := _reader(KNOWN)
	var link := ep._porridge_button
	var facts := ep.replay_facts.duplicate(true)
	_check(link.visible and link.position.y>ep._camp_button.position.y+ep._camp_button.get_minimum_size().y
			and link.position.y+link.get_minimum_size().y<=1080,"meal fits on the first page")
	ep._open_courier()
	ep._open_camp(true)
	_check(ep._camp==null and not link.visible,"no meal under the courier scene")
	ep._courier.finish()
	ep._camp_button.pressed.emit()
	var f := ep._camp
	f.set_process(false)
	var bowl := f.bowl
	_check(f.step==S.FREE and not f.by_stove and f.walking.y>5.,"ordinary entry at the dugout")
	_check(bowl.global_position.distance_to(f.world.stations.plate.origin)<.001 and not bowl._arms.visible,
			"breakfast waits on the counter")
	for item: Dictionary in f.meal.lines:
		var clip := Sfx.stream_for(item.clip)
		_check(clip!=null and absf(clip.get_length()-item.seconds)<.052
				and absf(item.levels.size()-item.seconds*20.)<=1.05,"speech and gesture "+item.clip)
	_walk_to(f,Camp.Place.KITCHEN)
	_action(f)
	_move(f,11.4)
	_check(f.sound.played==[8,9,10] and f._cue.text==f.meal.offer,"cook still has his own introductory scene")
	_action(f)
	_check(f.step==S.OFFER and f.bowl==bowl,"same bowl when approaching in person")
	_move(f,1.44)
	_action(f)
	_check(f.line==101 and f._caption.text==f.meal.lines[0].text,"finish listening before reaching")
	_move(f,9.)
	_check(f.step==S.OFFER and f._cue.text==f.meal.lift,"wait to take the bowl")
	_action(f)
	_move(f,1.04)
	_check(f.step==S.TAKE and f.bowl._arms.visible and f.bowl.global_position.distance_to(
			f.world.stations.plate.origin)<.001,"hands on both sides before lifting")
	var framed := true
	for i in 50:
		f.advance(1./30.,Vector2.ZERO)
		var lens := f.world.camera
		for x in [-.106,.106]:
			var edge := bowl.to_global(Vector3(x,.052,0))
			var rect := Rect2(Vector2.ZERO,Vector2(lens.get_viewport().size))
			framed = framed and not lens.is_position_behind(edge) and rect.has_point(lens.unproject_position(edge))
	_check(framed,"both sides stay in frame through the lift")
	_check(f.step==S.CARRY and not f.near(0),"still at the kitchen when the hands withdraw")
	_action(f)
	_move(f,.3)
	_check(f.guided==0 and f.bowl==bowl,"automatic approach with one bowl")
	_action(f)
	_check(f.guided==-1 and f.step==S.CARRY,"stopping does not drop it")
	var p := f.walking
	f.look(Vector2(-.82,.29))
	_move(f,.34,Vector2.RIGHT)
	_check(f.walking.distance_to(p)>.46 and f.bowl.global_basis.y.dot(Vector3.UP)>.999,
			"free walk and turn without spilling")
	_action(f)
	_move(f,7.)
	_check(f.near(0) and f.guided==-1 and f._cue.text==f.meal.give,"wait for the player at the bench")
	_action(f)
	_move(f,2.38)
	_check(f.step==S.GIVE and f._hold>.99 and f.bowl._arms.visible,"support before release")
	_move(f,.98)
	_check(not f.bowl._arms.visible and f.bowl.global_position.distance_to(f.world.family.serving_place())<.001,
			"mother supports the same bowl")
	_action(f)
	_move(f,5.16)
	var spoon := f.world.family.mother._spoon
	_check(f.step==S.GIVE and f._taste>.29 and f._taste<.36 and absf(
			spoon.global_position.y-bowl.global_position.y-Meal.Bowl.FOOD)<.018,"spoon dips into the porridge")
	_move(f,1.18)
	_check(spoon.global_position.y>bowl.global_position.y+.21,"the child raises a spoonful")
	_move(f,6.)
	_check(f.step==S.GIVE and f._cue.text==f.meal.sit,"wait before sitting down")
	_action(f)
	_move(f,25.)
	_check(f.step==S.CHOICE and f.buttons[0].has_focus() and f.sound.played==[8,9,10]+BEFORE,
			"first conversation and the choice")
	var spot := f.walking
	_move(f,4.7,Vector2.DOWN)
	_check(f.walking==spot and f.step==S.CHOICE,"no movement or timeout while choosing")
	_action(f,&"ui_left")
	_check(f.buttons[1].has_focus(),"navigate to silence")
	_action(f,&"ui_right")
	_action(f,&"ui_accept")
	f.answer(1)
	_check(f.step==S.SHARE and f.answered==0 and not f._actions.visible,"first choice is final")
	_move(f,15.1)
	_check(f._sharing and spoon.global_position.z>f.bowl.global_position.z+.067,"she offers Kolya a taste")
	_move(f,6.)
	_check(f.sound.played==[8,9,10]+BEFORE+REMEMBER and f._cue.text==f.meal.left,"only the apple story")
	_action(f)
	_move(f,2.,Vector2.DOWN)
	_check(f.step==S.DONE and f.world.family.served and f.bowl.global_position.distance_to(
			f.world.family.serving_place())<.001,"the bowl stays with the girl")
	_walk_to(f,Camp.Place.KITCHEN)
	_action(f)
	_check(f.talking==Camp.Place.KITCHEN and f.step==S.DONE,"no second serving on replaying the cook")
	_action(f,&"ui_cancel")
	_check(f.sound.stopped and ep._camp==null and link.visible and ep._advance.has_focus(),
			"stop all sounds and return to reading")
	_check(GameState.last_epilogue==saved and ep.replay_facts==facts,"no memory written")
	await get_tree().process_frame
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	GameState.settings["sound_captions"] = true
	link.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	f = ep._camp
	f.set_process(false)
	_check(f.step==S.OFFER and f.by_stove and f.answered==-1 and f.sound.played.is_empty(),"clean replay at the stove")
	_move(f,9.)
	_action(f)
	_move(f,1.4)
	_check(f.still and not f.bowl._arms.visible and not f.bowl._vapour.visible and f._noise.text==f.meal.lifted,
			"low motion with captions")
	_move(f,2.)
	_action(f)
	_move(f,7.)
	_action(f)
	_move(f,8.85)
	_check(f._noise.text==f.meal.wood and f._noise.visible,"wooden spoon caption")
	_move(f,7.)
	_action(f)
	_move(f,24.)
	var view := f.world.camera.transform
	f.buttons[1].pressed.emit()
	_move(f,4.)
	_check(f.step==S.SILENCE and f.answered==1 and f.world.camera.transform.is_equal_approx(view),
			"quiet branch holds the camera")
	_move(f,11.)
	_check(f.sound.played==BEFORE+QUIET,"no father's story in silence")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	f._input(back)
	_check(f.ended and f.sound.stopped and ep._line.visible,"gamepad exit")
	ep._next_page()
	_check(not link.visible and ep._page==1,"only the opening page")
	ep.free()
	GameState.settings = settings
	await get_tree().process_frame
	await _cancels()


func _cancels() -> void:
	var ep := _reader([])
	for stop in [S.OFFER,S.CARRY,S.CHOICE]:
		ep._porridge_button.pressed.emit()
		var f := ep._camp
		f.set_process(false)
		if stop!=S.OFFER:
			_move(f,8.9)
			_action(f)
			_move(f,3.)
		if stop==S.CHOICE:
			_action(f)
			_move(f,7.)
			_action(f)
			_move(f,16.)
			_action(f)
			_move(f,21.)
		_check(f.step==stop,"arrive before cancel "+str(stop))
		_action(f,&"ui_cancel")
		_check(ep._camp==null and f.sound.stopped and not f.sound.voice.playing and ep._advance.has_focus(),
				"cancel in state "+str(stop))
		await get_tree().process_frame
	ep.free()

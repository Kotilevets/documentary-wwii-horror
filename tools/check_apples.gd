extends "res://tools/check_camp.gd"
const Apples := preload("res://src/scenes/epilogue/apples.gd")
const A := Apples.Beat
const FRAMES61 := [
	[A.BRANCH,1.66,"title"],[A.BRANCH,4.2,"branch"],
	[A.FIRST,1.36,"reach"],[A.FIRST,2.4,"hold"],[A.FIRST,3.54,"turn"],[A.FIRST,5.08,"first"],
	[A.TURN,1.27,"grass"],[A.TURN,2.72,"man"],[A.TURN,3.57,"call"],[A.TURN,5.86,"eyes"],
	[A.TOKEN,1.68,"hand"],[A.TOKEN,3.72,"token"],[A.TOKEN,5.24,"kept"],[A.TOKEN,6.99,"inspect"],
	[A.SECOND,1.88,"other"],[A.SECOND,3.6,"pick"],[A.SECOND,5.04,"lower"],
	[A.PAIR,2.91,"pair"],[A.GIVE,.57,"begin"],[A.GIVE,1.84,"offer"],[A.GIVE,2.83,"reply"],
	[A.GIVE,3.86,"pass"],[A.GIVE,4.47,"touch"],[A.GIVE,5.36,"away"],[A.GIVE,6.94,"yours"],
	[A.SMILE,1.61,"apple"],[A.SMILE,3.16,"up"],[A.SMILE,5.81,"smile"],
	[A.END,3.52,"friends"],[A.END,7.53,"end"]]


func _test_name() -> String:
	return "APPLES"


func _play(walk: bool) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--low"):
		GameState.settings["graphics_quality"] = 0
		GameState.settings["reduce_motion"] = true
	if walk or args.has("--low"):
		GameState.settings["sound_captions"] = true
	var ep := _reader(["Route"] if walk else KNOWN)
	var images := DisplayServer.get_name()!="headless" and args.has("--stills")
	var proof := args.has("--proof") and images
	if proof:
		await _hold("reader")
	ep._last_plot = int(walk)
	ep._last_postscript = int(walk)
	ep._apples_button.pressed.emit()
	var f := ep._apples
	f.set_process(false)
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var last := -1
	for tick in 3450:
		if f.part!=last:
			last = f.part
			print("PART ",last," ",Engine.get_process_frames())
		var steer := Vector2.ZERO
		if walk and f.part==A.TOKEN and f.elapsed>=3.43 and not f.remembered:
			_recall(f)
		if f.elapsed>=f.ready_at+(1.76 if f.part==A.TOKEN else 1.08):
			if f.part==A.END:
				break
			_action(f)
		elif walk and f.part==A.TOKEN and f.elapsed>=3.54 and f.elapsed<7.12:
			steer = Vector2(.42,.12)*sin(TAU*(f.elapsed-3.54)/3.58)
		f.advance(1./30.,steer)
		for pose: Array in FRAMES61:
			if f.part==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				var tag := str(pose[2])
				print("MARK ",tag," ",Engine.get_process_frames())
				if proof:
					await _hold(tag)
				elif images:
					_save = tag
		if not proof:
			await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(f.part==A.END and f._actions.visible and f.buttons[0].has_focus(),"finish together")
	var expected := [611,614,612] if walk else [611,612]
	_check(f.sound.played==expected,"two voices and optional memory")
	_check(f.plot==int(walk) and f.gift==int(walk),"right tree and object")
	_check(_received(f),"the actual second apple in the friend's hand")
	_action(f)
	_check(ep._apples==null and ep._advance.has_focus(),"return to the reader")
	ep.free()


func _received(f: Apples) -> bool:
	var v := f.visit
	return v.second.global_position.distance_to(v.palm.to_global(v.palm.center(v.R2)))<.001 and not v.right.visible


func _recall(f: Apples) -> void:
	var key := InputEventMouseButton.new()
	key.button_index = MOUSE_BUTTON_RIGHT
	key.pressed = true
	f._input(key)


func _go(f: Apples) -> void:
	_move(f,maxf(f.ready_at-f.elapsed,.0)+.16)
	var waiting: bool = f._actions.visible if f.part==A.END else f._cue.visible and f._cue.text==f.words.prompts[f.part]
	_check(waiting and not f.line,"wait for action "+str(f.part))
	_action(f)


func _meeting(f: Apples, side: int) -> void:
	f.set_process(false)
	var v := f.visit
	var one := f.tree.fruit
	var two := f.tree.second
	var from := two.position
	_check(f.plot==side and f.gift==side and f.world.family==null,"same plot, no old camp cast")
	_check(v.token.name==(&"Float" if not side else &"Whistle"),"matching keepsake")
	_check(v.quiet==bool(side) and f._noise.visible,"motion and captions")
	_check(one.position==Apples.Orchard.LOW_APPLE and from==Apples.Orchard.SECOND_APPLE and one!=two,
			"two distinct fruit on the spur")
	_recall(f)
	_action(f)
	_move(f,2.1)
	_check(f.part==A.BRANCH and not f.remembered and not f._cue.visible,"no accidental advance or early memory")
	_go(f)
	_move(f,2.04)
	_check(one.position==Apples.Orchard.LOW_APPLE and v.left.visible,"fingers reach the fruit before picking")
	_move(f,4.59)
	_check(f._steps==3 and not v.friend.visible and f.sound.played.is_empty(),"steps behind the player")
	_check(one.position.is_equal_approx(v.FIRST) and two.position==from and one.has_node("Stem"),"only one picked")
	_go(f)
	_move(f,3.54)
	_check(v.friend.visible and f.line==611 and f._caption.text==f.words.lines[0].text,"recognition")
	_go(f)
	_move(f,1.)
	_recall(f)
	_check(not f.remembered and not f._hint.visible,"wait for the hand")
	_move(f,3.)
	var palm := v.palm.transform
	_move(f,.91,Vector2.ONE)
	_check(v.token.is_visible_in_tree() and f._hint.visible and not palm.basis.is_equal_approx(v.palm.basis),
			"inspect the object")
	_move(f,1.3)
	if side:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_X
		button.pressed = true
		f._input(button)
	else:
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_SPACE
		f._input(key)
	_recall(f)
	_action(f)
	_move(f,.32)
	_check(f.part==A.TOKEN and f.remembered and f.line==613+side and f.sound.played.size()==2
			and not f._hint.visible and not f._cue.visible,"old line once, even after the initial prompt")
	_check(f._voice.clip==("farewell_17" if side else "farewell_13"),"chosen words at the cart")
	_go(f)
	_move(f,2.66)
	_check(not v.token.visible and two.position==from and v.right.visible,"empty palm, right hand reaches")
	_move(f,3.88)
	_check(two.position.is_equal_approx(v.OTHER) and two.has_node("Stem"),"pluck the second apple")
	_go(f)
	_move(f,.5)
	_check(v.left.visible and v.right.visible and one.position.distance_to(two.position)>.14,"one in each hand")
	_go(f)
	_move(f,2.71)
	_check(f.line==612 and f._caption.text==f.words.lines[1].text and v.right.visible,"Nikolai answers as he offers it")
	_move(f,1.6)
	var gap := two.global_position.distance_to(v.palm.to_global(v.palm.center(v.R2)))
	_check(gap<.001 and v.right.visible,"both hands at the same fruit")
	_move(f,2.4)
	_check(_received(f),"Nikolai lets go")
	_go(f)
	_move(f,4.)
	_check(_received(f) and two.position.y>1.36,"friend holds the fruit by his heart")
	_go(f)
	_move(f,4.21)
	_check(f.part==A.END and _received(f) and v.left.visible and one==f.tree.fruit and two==f.tree.second,
			"same two fruit in the last frame")
	_check(f.sound.played==[611,613+side,612],"three lines exactly")
	_go(f)
	_check(f.ended and f.sound.stopped and not f.sound.voice.playing and not f.sound.fire.playing,"silence on return")


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var held := Inventory.items().duplicate()
	GameState.settings["sound_captions"] = true
	GameState.settings["reduce_motion"] = false
	var ep := _reader(KNOWN)
	var facts := ep.replay_facts.duplicate(true)
	var entry := ep._apples_button
	await get_tree().process_frame
	var original := ep.size
	for dims in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._years_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y,"reader fits "+str(dims))
	ep.size = original
	entry.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	_check(ep._apples!=null and ep._years==null and not entry.visible,"direct keyboard entry")
	ep._open_years()
	_check(ep._years==null,"one scene at a time")
	_meeting(ep._apples,0)
	_check(ep._apples==null and ep._advance.has_focus() and ep.replay_facts==facts,"resume unchanged reader")
	ep._next_page()
	_check(not entry.visible,"only on page one")
	ep.free()
	await get_tree().process_frame
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	ep = _reader([])
	ep._last_plot = 1
	ep._last_postscript = 1
	ep._years_button.pressed.emit()
	var years := ep._years
	years.set_process(false)
	for i in 10:
		if i==1:
			_move(years,10.)
		else:
			_move(years,years.ready_at+.16)
			_action(years)
	_move(years,years.ready_at+.18)
	_check(years._actions.visible and years.buttons[0].has_focus() and years.buttons[1].text.ends_with(Apples.story().entry),
			"return by default, optional reunion")
	_action(years,&"ui_down")
	_action(years,&"ui_accept")
	_check(years.ended and years.sound.stopped and ep._years==null and ep._apples!=null,"stop years before the reunion")
	_meeting(ep._apples,1)
	await get_tree().process_frame
	for stop in [A.FIRST,A.TOKEN,A.GIVE,A.END]:
		ep._apples_button.pressed.emit()
		var f := ep._apples
		f.set_process(false)
		_check(not f.remembered and f.tree.second.position==Apples.Orchard.SECOND_APPLE,"fresh branch on replay")
		for i in int(stop):
			_move(f,f.ready_at+.16)
			_action(f)
		_move(f,3.5)
		if stop==A.TOKEN:
			_recall(f)
			_check(f.line==614,"right click memory")
		_check(f.part==stop,"exit stage "+str(stop))
		var back := InputEventJoypadButton.new()
		back.button_index = JOY_BUTTON_B
		back.pressed = true
		f._input(back)
		_check(f.ended and f.sound.stopped and ep._advance.has_focus() and ep._apples==null,"cancel by controller")
		await get_tree().process_frame
	_check(ep._last_plot==1 and ep._last_postscript==1,"plot and gift unchanged")
	ep.free()
	_check(saved==GameState.last_epilogue and held==Inventory.items(),"no campaign writes")
	GameState.settings = settings

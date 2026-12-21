extends "res://tools/check_camp.gd"
const Memory := preload("res://src/scenes/epilogue/lida.gd")
const B := Memory.Beat
const FRAMES64 := [
	[B.HOME,2.4,"title"],[B.HOME,6.43,"table"],[B.OPEN,.29,"lid"],[B.OPEN,1.43,"hinge"],
	[B.OPEN,3.54,"open"],[B.OPEN,7.37,"box"],[B.LIFT,.95,"take"],[B.LIFT,2.12,"lift"],
	[B.LIFT,3.41,"lower"],[B.LIFT,5.77,"broken"],[B.TRAY,1.85,"tray"],[B.TRAY,5.45,"lost"],
	[B.TRAY,7.21,"spool"],[B.TRAY,9.01,"button"],[B.ALIGN,1.31,"wing"],[B.ALIGN,3.44,"match"],
	[B.PRESS,1.03,"carry"],[B.PRESS,2.46,"press"],[B.PRESS,4.36,"fixed"],
	[B.CHECK,.81,"check"],[B.CHECK,3.11,"perch"],[B.LESSON,2.48,"lesson"],
	[B.WIND,1.54,"key"],[B.WIND,3.03,"wind"],[B.FLY,1.54,"flight"],[B.FLY,4.68,"boy"],
	[B.GIVE,.57,"before"],[B.GIVE,2.61,"hold"],[B.GIVE,3.62,"give"],[B.GIVE,4.32,"hands"],
	[B.GIVE,5.27,"palms"],[B.GIVE,7.31,"given"],[B.KEEP,1.18,"child"],[B.KEEP,4.46,"family"],
	[B.KEEP,5.67,"end"]]


func _test_name() -> String:
	return "LIDA"


func _joy_button(f: Memory, id: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = id
	event.pressed = true
	f._input(event)


func _mouse_button(f: Memory, id: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = id
	event.pressed = true
	f._input(event)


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
	ep._lida_button.pressed.emit()
	var f := ep._lida
	f.set_process(false)
	var old := GameState.has_reunion_photo()
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var last := -1
	for tick in 3450:
		if f.part!=last:
			last = f.part
			print("PART ",last," ",Engine.get_process_frames())
		var frame := roundi(f.elapsed*30.)
		if walk and f.part==B.TRAY and frame<365:
			if frame in [181,238,310]:
				_mouse_button(f,MOUSE_BUTTON_WHEEL_DOWN)
		elif walk and f.part==B.ALIGN and f.adjusted<4 and f._available():
			_action(f,&"ui_up")
		elif walk and f.part==B.WIND and f.ticks<8 and f._available():
			_mouse_button(f,MOUSE_BUTTON_WHEEL_DOWN)
		elif walk and f.part==B.FLY and frame==229:
			_joy_button(f,JOY_BUTTON_X)
		elif f.elapsed>=f.ready_at+1.04:
			if f.part==B.KEEP:
				break
			_action(f)
		f.advance(1./30.,Vector2.ZERO)
		var tag := ""
		for pose: Array in FRAMES64:
			if f.part==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				tag = str(pose[2])
		if f.part==B.WIND and f.ticks==8 and roundi(f.elapsed*30.)==roundi((f.ready_at+.48)*30.):
			tag = "done"
		if tag!="" and (walk or tag not in ["spool","button"]):
			print("MARK ",tag," ",Engine.get_process_frames())
			if proof:
				await _hold(tag)
			elif images:
				_save = tag
		if not proof:
			await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(f.part==B.KEEP and f._actions.visible and f.buttons[0].has_focus() and f.gift==1.,"finish in the child's hands")
	_check(f.sound.played==[641,642,643,644,645,646,647,648],"eight voices in order")
	_check(f.ticks==8 and f.angle==1. and f._driven==8,"two turns")
	_check(old==GameState.has_reunion_photo(),"no change to the album")
	_action(f)
	_check(ep._lida==null and ep._advance.has_focus(),"return to the reader")
	ep.free()


func _wait_action(f: Memory) -> void:
	_move(f,maxf(f.ready_at-f.elapsed,.0)+.17)
	_check((f._cue.visible or (f.part==B.KEEP and f._actions.visible)) and not f.line and f._available(),"prompt in step "+str(f.part))


func _go(f: Memory) -> void:
	_wait_action(f)
	_action(f)


func _tabletop(f: Memory, manual: bool) -> void:
	f.set_process(false)
	var work := f.shop
	var view := f.home.camera
	_move(f,2.1)
	_mouse_button(f,MOUSE_BUTTON_LEFT)
	_check(f.part==B.HOME and f.line==641 and work.tit.position.is_equal_approx(Memory.Shop.BASE+Memory.Shop.Box.NEST),
			"wait for the boy before opening")
	_go(f)
	_move(f,3.98)
	_check(f.part==B.OPEN and f.line==642 and work.box._lid.rotation.x<-1.7 and work.loose.visible,
			"open clasp, lid and compartment")
	_go(f)
	_move(f,2.21)
	_check(work.tit.position.y>.90 and work.grip.visible,"lift clear of the rim")
	_move(f,2.66)
	_check(f.line==643 and work.tit.position.is_equal_approx(Memory.Shop.REST) and not work.grip.visible,
			"damaged toy on table")
	var angle := work.tit._wings[1].rotation.z
	_check(angle<-.74 and not work.tit._pin.visible,"front wing is loose")
	_go(f)
	_move(f,2.)
	_action(f,&"ui_left")
	_check(f.slot==2 and f.line==644,"do not change focus during speech")
	_wait_action(f)
	if manual:
		_mouse_button(f,MOUSE_BUTTON_WHEEL_DOWN)
		_move(f,.91)
		_check(f.slot==0 and f._role.text.contains(f.words.items[0]),"spool and thread")
		_action(f,&"ui_right")
		_move(f,.91)
		_check(f.slot==1 and f._role.text.contains(f.words.items[1]),"pearl button")
		_action(f)
		_move(f,1.)
		_check(f.part==B.TRAY and f.slot==2 and f._role.text.contains(f.words.items[2]),"guide back to axle")
	_check(view.unproject_position(work.loose.global_position).distance_to(Vector2(960,540))<300.,
			"pin in view")
	_action(f)
	_wait_action(f)
	if manual:
		_mouse_button(f,MOUSE_BUTTON_WHEEL_UP)
		_wait_action(f)
		_check(f.adjusted==1 and is_equal_approx(f.raised,.25),"one notch up")
		_action(f,&"ui_down")
		_wait_action(f)
		_check(f.adjusted==0 and is_zero_approx(f.raised),"one notch down")
		for i in 4:
			_action(f,&"ui_right")
			_wait_action(f)
			_check(f.adjusted==i+1 and f.part==B.ALIGN,"lift "+str(i))
	else:
		_action(f)
		_action(f)
		_check(f.part==B.ALIGN,"cannot insert before alignment")
		_wait_action(f)
	_check(f.raised==1. and absf(work.tit._wings[1].rotation.z)<.001 and work.loose.visible,
			"align without seating the pin")
	_action(f)
	_move(f,2.9)
	_check(f.part==B.PRESS and work.tit._pin.visible and not work.loose.visible,"switch to the seated pin")
	_move(f,.41)
	_check(work.tit._pin.position.is_equal_approx(Memory.Shop.Tit.PIN) and f.sound.caption=="click","cap flush")
	_go(f)
	_move(f,.85)
	_check(work.tit._wings[1].rotation.x<-.33 and work.tit._wings[0].rotation.x>.33,"both wings move")
	_go(f)
	_move(f,1.15)
	_check(f.line==646 and f.angle==.0,"Lida gives winding instructions")
	_go(f)
	_wait_action(f)
	if manual:
		for i in 8:
			_mouse_button(f,MOUSE_BUTTON_WHEEL_DOWN)
			_wait_action(f)
			_check(f.ticks==i+1 and f._driven==i+1 and is_equal_approx(f.angle,(i+1.)/8.),"quarter "+str(i+1))
	else:
		for i in 2:
			_action(f)
			_action(f)
			_wait_action(f)
			_check(f.ticks==4*(i+1) and f.part==B.WIND,"single-action turn "+str(i+1))
	_action(f,&"ui_right")
	_check(f._driven==8 and f.angle==1. and (f.sound as Memory.RoomSound).knocks==8,"cannot overwind")
	_action(f)
	_move(f,3.68)
	_check(f.part==B.FLY and f.line==647 and f._role.text=="ВНУК","the boy watches it fly")
	_go(f)
	_move(f,1.53)
	_check(f.line==648 and f._role.text=="ЛИДА","offer the gift")
	for i in 7:
		_move(f,.72)
		_check(work.tit.position.is_equal_approx(Memory.Shop.handover(f.gift)) and
				work.tit.position.y>=.759 and f.pair.visible,"shared support "+str(i))
	_go(f)
	_wait_action(f)
	_check(f.gift==1. and work.tit.position.is_equal_approx(Vector3(.268,.872,.015)),
			"base in the grandson's hands")
	var count := f.sound.played.size()
	_joy_button(f,JOY_BUTTON_X)
	_move(f,.23)
	_check(f.part==B.KEEP and not f._cue.visible and f.sound.caption=="wood" and f.sound.played.size()==count,
			"repeat only the mechanism")
	_go(f)


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var found := GameState.archive.duplicate()
	var held := Inventory.items().duplicate()
	var prior := GameState.has_reunion_photo()
	var run := GameState.run.duplicate(true)
	GameState.settings["reduce_motion"] = false
	var ep := _reader(KNOWN)
	var entry := ep._lida_button
	await get_tree().process_frame
	var original := ep.size
	for dims in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._behind_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y,"fits "+str(dims))
	ep.size = original
	entry.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	var f := ep._lida
	ep._open_photo()
	_check(f!=null and ep._photo==null and not entry.visible and not f.from_photo,"exclusive direct entry")
	_tabletop(f,true)
	_check(f.ended and f.sound.stopped and ep._lida==null and ep._advance.has_focus(),"return to the reader")
	_check(f.sound.played==[641,642,643,644,645,646,647,648],"all lines once")
	ep._next_page()
	_check(not entry.visible,"first page only")
	ep.free()
	await get_tree().process_frame
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	GameState.settings["sound_captions"] = true
	ep = _reader([])
	ep._last_plot = 1
	ep._last_postscript = 1
	ep._photo_button.pressed.emit()
	var photo := ep._photo
	photo.set_process(false)
	for i in 3:
		_move(photo,photo.ready_at+.19)
		_action(photo)
	_move(photo,.68)
	_action(photo,&"ui_up")
	_action(photo)
	_move(photo,9.81)
	_check(photo._actions.visible and photo.buttons[0].has_focus() and photo.buttons[1].text.ends_with(
			ep._behind_button.get_meta("label")),"optional memory after naming the missing person")
	_action(photo,&"ui_down")
	_action(photo,&"ui_accept")
	var memory := ep._behind
	memory.set_process(false)
	for i in 7:
		_move(memory,memory.ready_at+.29)
		_action(memory)
	_move(memory,5.24)
	_check(memory._actions.visible and memory.buttons[0].has_focus() and
			memory.buttons[1].text.ends_with(Memory.story().entry),"optional visit to Lida at the signature")
	_action(memory,&"ui_right")
	_action(memory,&"interact")
	f = ep._lida
	_check(f!=null and f.from_photo and memory.ended and memory.sound.stopped and ep._behind==null,
			"continue the visit with no previous sound")
	_check(f.still and f._noise.visible,"reduced motion and captions")
	_tabletop(f,false)
	photo = ep._photo
	_check(f.ended and f.sound.stopped and photo!=null and photo.resume_pose,"finish the memory to resume the portrait")
	photo.set_process(false)
	_move(photo,4.82)
	_check(photo.plot==1 and photo._white.modulate.a==.0 and photo.sound.caption=="camera" and
			photo.sound.played.is_empty(),"no flash, repeated voices or wrong plot")
	_action(photo,&"ui_cancel")
	_check(ep._photo==null and ep._advance.has_focus(),"cancel without placing a print")
	ep._lida_button.pressed.emit()
	f = ep._lida
	f.set_process(false)
	_move(f,2.)
	_joy_button(f,JOY_BUTTON_B)
	_check(f.ended and f.sound.stopped and not f.sound.voice.playing and ep._advance.has_focus()
			and ep._last_plot==1 and ep._last_postscript==1,"stop voice and keep choices")
	_check(saved==GameState.last_epilogue and held==Inventory.items() and found==GameState.archive
			and prior==GameState.has_reunion_photo() and run==GameState.run,"campaign, inventory and archive intact")
	ep.free()
	GameState.settings = settings

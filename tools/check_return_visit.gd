extends "res://tools/check_first.gd"
const Visit := preload("res://src/scenes/epilogue/return_visit.gd")
const S := Visit.Beat
const FRAMES68 := [
	[S.HOME,2.4,"title"],[S.HOME,5.55,"home"],
	[S.LIGHT,.85,"lamp"],[S.LIGHT,2.71,"warm"],[S.LIGHT,4.6,"portrait"],
	[S.FAULT,.98,"start"],[S.FAULT,2.54,"still"],[S.FAULT,4.5,"fault"],
	[S.REMOVE,.47,"right"],[S.REMOVE,1.33,"rim"],[S.REMOVE,2.23,"lift"],
	[S.REMOVE,3.2,"away"],[S.REMOVE,5.57,"empty"],
	[S.FIT,1.16,"slack"],[S.FIT,1.94,"pinch"],[S.FIT,2.55,"belt"],
	[S.FIT,3.05,"pulley"],[S.FIT,3.8,"taut"],
	[S.RESEAT,1.15,"grip"],[S.RESEAT,2.15,"carry"],[S.RESEAT,2.8,"hub"],[S.RESEAT,3.65,"seated"],
	[S.THREAD,1.63,"spool"],[S.THREAD,2.56,"leader"],[S.THREAD,3.84,"thread"],[S.THREAD,5.5,"ready"],
	[S.PLAY,.96,"play"],[S.PLAY,3.05,"meter"],[S.PLAY,6.32,"hear"],[S.PLAY,9.16,"print"],
	[S.PLAY,14.15,"listen"],[S.PLAY,19.87,"signed"],[S.PLAY,22.68,"rain"],[S.PLAY,31.66,"voice"],
	[S.AFTER,1.16,"silence"],[S.AFTER,3.46,"grandson"],[S.AFTER,5.44,"hello"],
	[S.CHOICE,1.67,"choose"],[S.TOY,.87,"key"],[S.TOY,2.4,"wing"],[S.TOY,4.79,"tit"],[S.TOY,6.95,"hop"],
	[S.END,1.41,"room"],[S.END,3.93,"window"],[S.END,5.7,"last"]]


func _test_name() -> String:
	return "RETURN VISIT"


func _clean() -> void:
	for suffix in [".tape",".tape.tmp",".tape.bak",".first.png.note",".first.png.note.tmp",".first.png.bak.note"]:
		if FileAccess.file_exists(GameState.save_path+suffix):
			DirAccess.remove_absolute(GameState.save_path+suffix)
	super()


func _button(f: Visit, id: JoyButton, press := true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = id
	event.pressed = press
	f._input(event)


func _play(walk: bool) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_isolate()
	GameState.load_progress()
	var args := OS.get_cmdline_user_args()
	if args.has("--low"):
		GameState.settings["graphics_quality"] = 0
		GameState.settings["reduce_motion"] = true
	GameState.settings["sound_captions"] = walk
	var plan: Array[int] = [0]
	if walk:
		plan.assign([1,2,0])
	_check(GameState.keep_family_tape(plan),"prepare the family recording")
	var note := -1
	if args.has("--exposure") or not args.has("--low"):
		var image: Image
		if args.has("--exposure"):
			var file := Engine.get_write_movie_path().get_base_dir().path_join("exposure.png")
			image = Image.load_from_file(file)
		else:
			image = _chart(walk)
		note = 1 if walk else 0
		_check(GameState.keep_first_print(image) and GameState.keep_first_inscription(note),"signed print for the visit")
	var before := _visit_snapshot()
	var ep := _reader(KNOWN)
	var images := DisplayServer.get_name()!="headless" and args.has("--stills")
	var proof := args.has("--proof") and images
	if proof:
		await _hold("reader")
	ep._visit_button.pressed.emit()
	var f := ep._visit
	if not f:
		_check(false,"open the visit")
		ep.free()
		_clean()
		return
	f.set_process(false)
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var last := -1
	var heard: Array[int] = []
	for tick in 5400:
		if f.part!=last:
			last = f.part
			print("PART ",last," ",Engine.get_process_frames())
		var frame := roundi(f.elapsed*30.)
		match f.part:
			S.FIT:
				if frame in [40,115]:
					_button(f,JOY_BUTTON_A,frame==40)
				if frame>=115 and f.belt>=1. and f.elapsed>=f.ready_at+.83:
					_action(f)
			S.PLAY:
				if f.monitor.line>=0 and (heard.is_empty() or heard.back()!=f.monitor.line):
					heard.append(f.monitor.line)
			S.AFTER:
				pass
			S.CHOICE:
				if frame>=84:
					_action(f)
			S.END:
				if f.elapsed>=f.ready_at+1.4:
					break
			_:
				if f.elapsed>=f.ready_at+.83:
					_action(f)
		f.advance(1./30.,Vector2.ZERO)
		var tag := ""
		for pose: Array in FRAMES68:
			if f.part==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				tag = str(pose[2])
		if tag!="":
			print("MARK ",tag," ",Engine.get_process_frames())
			if proof:
				await _hold(tag)
			elif images:
				_save = tag
		if not proof:
			await get_tree().process_frame
	_check(f.part==S.END and f.order==plan,"the visit ends by the window")
	_check(f.sound.played==[681,682,683,684,685,686,687,688,689,690],"ten spoken lines in order")
	_check(heard==_visit_lines(plan) and not f.monitor.playing,"the exact family conversation")
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_action(f)
	_check(ep._visit==null and ep._advance.has_focus(),"return to the account")
	ep.free()
	_check(_visit_snapshot()==before,"no changes to any keepsake")
	GameState.load_progress()
	_check(GameState.family_tape()==plan and GameState.first_inscription()==note and GameState.has_first_print()==(note>=0),
			"reload the same recording and photograph")
	_clean()


func _visit_lines(order: Array[int]) -> Array[int]:
	var lines: Array[int] = []
	for topic in order:
		for i in 3:
			lines.append(4+3*topic+i)
	return lines


func _routes() -> void:
	_isolate()
	GameState.load_progress()
	GameState.settings["graphics_quality"] = 1
	var ep := _reader(KNOWN)
	var entry := ep._visit_button
	await get_tree().process_frame
	var size_before := ep.size
	for dims: Vector2 in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._tape_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y
				and ep._fiction_note.get_global_rect().position.y>=.0,"last entry fits "+str(dims))
	ep.size = size_before
	var blank := _visit_snapshot()
	entry.pressed.emit()
	_check(ep._visit==null and ep._tape!=null and ep._tape.for_visit,"record a conversation first")
	if ep._tape:
		_action(ep._tape,&"ui_cancel")
	_check(ep._tape==null and ep._visit==null and ep._advance.has_focus() and _visit_snapshot()==blank,
			"cancel before recording without creating an album")
	var order: Array[int] = [1,2,0]
	GameState.save_run(GameState.ACTS[0].scene,1,{"index":-1,"marker":""},{"beat":"ESCAPE"},{})
	_check(GameState.keep_family_tape(order) and GameState.keep_first_print(_chart(false))
			and GameState.keep_first_inscription(2) and GameState.keep_reunion_photo(1),
			"a signed photograph, a family portrait and a three-question recording")
	var before := _visit_snapshot()
	entry.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	var f := ep._visit
	if not f:
		_check(false,"open the visit with the recorded questions")
		ep.free()
		_clean()
		return
	f.set_process(false)
	ep._open_tape()
	_check(f.part==S.HOME and f.order==order and not ep._tape and not entry.visible,"one memory at a time")
	_check(f.room.photo!=null and f.room.inscribed,"bring the signed print to the table")
	_repair_visit(f)
	_visit_controls(f)
	_visit_listen(f,order)
	_action(f,&"ui_down")
	_action(f)
	_check(f.part==S.REWIND and f.travel>0.,"listen again from the end of the reel")
	for i in 90:
		if f.part!=S.REWIND:
			break
		f.advance(.1,Vector2.ZERO)
	_check(f.part==S.PLAY and f.travel<.1,"rewind to the leader automatically")
	_move(f,1.9)
	_check(f.monitor.playing and f.monitor.index==0 and f.monitor.line==7,"restart with the first saved question")
	_visit_listen(f,order,true)
	_action(f)
	_check(f.part==S.TOY,"wind the little bird")
	_visit_prompt(f)
	_action(f)
	_check(f.part==S.END,"last look around the room")
	_visit_prompt(f)
	_action(f)
	_check(f.ended and not f.monitor.playing and not ep._visit and ep._advance.has_focus(),"return to the account")
	_check(_visit_snapshot()==before,"repair and replay preserve the checkpoint, photographs, note and tape")
	ep._last_plot = 1
	ep._open_tape(true)
	var old := ep._tape
	if old:
		old.set_process(false)
		_move(old,old.ready_at+.25)
		_check(old._rows==4 and old.buttons[2].is_visible_in_tree() and old.order==order,"visit on the saved tape menu")
		old.buttons[2].pressed.emit()
	f = ep._visit
	_check(f!=null and not ep._tape and old.ended and f.order==order,"continue from the earlier recording")
	if f:
		f.set_process(false)
		_repair_visit(f)
		_move(f,1.15)
		var total := f.monitor.duration
		_button(f,JOY_BUTTON_X)
		_action(f,&"ui_right")
		_action(f,&"ui_left")
		_action(f)
		_check(f.part==S.AFTER and not f.monitor.playing and f.travel==total,"skip takes a paused tape to its end")
		_move(f,9.)
		_action(f,&"ui_up")
		_action(f)
		_check(f.ended and f.resume_pose and ep._photo!=null and ep._photo.resume_pose
				and ep._photo.plot==1,"leave the toy alone and return to the same apple tree")
		if ep._photo:
			_action(ep._photo,&"ui_cancel")
	_check(_visit_snapshot()==before,"the alternative ending leaves the family album intact")
	ep._next_page()
	_check(not entry.visible,"only on the opening page")
	ep.free()
	GameState.load_progress()
	_check(GameState.family_tape()==order and GameState.first_inscription()==2 and GameState.reunion_in_meadow()
			and GameState.has_checkpoint(0),"all three keepsakes and the active checkpoint survive reload")
	_clean()
	await get_tree().process_frame
	_visit_without_photo()


func _visit_snapshot() -> Dictionary:
	var state := {
		"run":GameState.run.duplicate(true), "ending":GameState.last_epilogue.duplicate(true),
		"docs":GameState.archive.duplicate(), "items":Inventory.items().duplicate(),
		"order":GameState.family_tape(), "note":GameState.first_inscription(),
		"photo":GameState.has_first_print(), "meadow":GameState.reunion_in_meadow()
	}
	for suffix: String in ["",GameState.PRINT_SUFFIX,GameState.PRINT_SUFFIX+GameState.INSCRIPTION_SUFFIX,
			GameState.TAPE_SUFFIX,GameState.TAPE_SUFFIX+".bak"]:
		var path := GameState.save_path+suffix
		if FileAccess.file_exists(path):
			state[path] = FileAccess.get_file_as_bytes(path)
	return state


func _visit_prompt(f: Visit) -> void:
	_move(f,maxf(.0,f.ready_at-f.elapsed)+.25)
	if f.elapsed<f.ready_at:
		_move(f,f.ready_at-f.elapsed+.25)


func _repair_visit(f: Visit) -> void:
	for beat in [S.HOME,S.LIGHT,S.FAULT,S.REMOVE]:
		_action(f)
		_check(f.part==beat,"wait for the prompt "+str(beat))
		if beat==S.REMOVE:
			_move(f,2.4)
			_visit_grip(f,f.room.deck.reel_grip(),"lift by the rim")
		_visit_prompt(f)
		_action(f)
	_move(f,1.2)
	_check(f.part==S.FIT and f.lift>.999 and f.belt<.001,"remove the reel before fitting the belt")
	_button(f,JOY_BUTTON_A)
	_move(f,.6)
	_button(f,JOY_BUTTON_A,false)
	var at := f.belt
	_visit_grip(f,f.room.deck.belt_grip(),"hold the belt on its moving edge")
	_move(f,.75)
	if f.still:
		_check(f.belt>at,"reduced motion lets one press finish the repair")
		_move(f,5.)
	else:
		_check(f.part==S.FIT and at>.0 and at<1. and is_equal_approx(f.belt,at),"releasing A holds the partly fitted belt")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		f._input(click)
		_move(f,.37)
		click.pressed = false
		f._input(click)
		var held := f.belt
		_move(f,.37)
		_check(held>at and is_equal_approx(held,f.belt),"hold and release the left mouse button")
		var key := InputEventAction.new()
		key.action = &"interact"
		key.pressed = true
		f._input(key)
		_move(f,5.)
		key.pressed = false
		f._input(key)
	_check(f.part==S.FIT and f.belt>.999,"resume and seat the belt without advancing")
	_visit_prompt(f)
	_action(f)
	_check(f.part==S.RESEAT,"replace the empty reel")
	_move(f,2.6)
	_visit_grip(f,f.room.deck.reel_grip(),"grip the reel on the return trip")
	_visit_prompt(f)
	_action(f)
	_check(f.part==S.THREAD and f.lift<.001,"the reel sits on the spindle before threading")
	_move(f,2.9)
	_visit_grip(f,Visit.Room.Deck.tip_at(f.thread)+Vector3.BACK*.004,"guide the tape over the head")
	_visit_prompt(f)
	_check(f.thread>.999,"seat the leader")
	_action(f)
	f._set_away(true)
	_move(f,1.13)
	_check(f.elapsed==0. and not f.monitor.playing,"leaving the window before pressing play suspends the visit")
	f._set_away(false)
	_move(f,1.03)
	_check(f.part==S.PLAY and f.monitor.playing,"play the saved tape")


func _visit_grip(f: Visit, point: Vector3, label: String) -> void:
	_check(f.room.hands.visible and f.room.hands.tip_position().distance_to(point)<.00005,label)


func _visit_controls(f: Visit) -> void:
	_move(f,1.15)
	var at := f.monitor.elapsed
	var travel := f.travel
	var caption := f.monitor.text
	f._set_away(true)
	_move(f,.5)
	_check(f.monitor.paused and f.monitor.elapsed==at,"suspend an active question")
	f._set_away(false)
	_check(not f.monitor.paused,"resume an active question on return")
	_button(f,JOY_BUTTON_X)
	_button(f,JOY_BUTTON_X,false)
	f._set_away(true)
	f._set_away(false)
	_move(f,.8)
	_check(f.monitor.paused and f.monitor.elapsed==at and f.travel==travel and not caption.is_empty()
			and f.monitor.text==caption,"pause stops the voice, caption and reels together")
	_button(f,JOY_BUTTON_X)
	_button(f,JOY_BUTTON_X,false)
	_move(f,.24)
	_check(not f.monitor.paused and f.monitor.elapsed>at and f.travel>travel,"resume from the same spot")
	_action(f,&"ui_right")
	_move(f,.86)
	_check(f.monitor.index==1 and f.monitor.line==10 and f.travel>travel,"next question follows the original order")
	_action(f,&"ui_left")
	_move(f,.86)
	_check(f.monitor.index==0 and f.monitor.line==7 and f.travel<travel,"seek back to the first question")
	_button(f,JOY_BUTTON_X)
	_button(f,JOY_BUTTON_LEFT_SHOULDER)
	var end_topic := f.travel
	_move(f,.31)
	_check(f.monitor.index==2 and f.monitor.paused and f.travel==end_topic,
			"previous question wraps to the last saved one without releasing pause")
	_button(f,JOY_BUTTON_RIGHT_SHOULDER)
	_move(f,.31)
	_check(f.monitor.paused and f.travel==0. and not f.room.hands.visible,
			"seeking to zero never repeats the hand movement")
	_button(f,JOY_BUTTON_X)
	_move(f,.86)
	_check(f.monitor.index==0 and f.monitor.line==7,"next question wraps back to the start")


func _visit_listen(f: Visit, order: Array[int], repeated := false) -> void:
	var heard := []
	var expected := _visit_lines(order)
	for tick in 700:
		if f.part!=S.PLAY:
			break
		if f.monitor.line>=0 and (heard.is_empty() or heard.back()!=f.monitor.line):
			heard.append(f.monitor.line)
		f.advance(.1,Vector2.ZERO)
	_check(not f.monitor.playing and heard==expected,"hear every exchange in order "+str(order))
	if not repeated:
		_check(f.part==S.AFTER,"the voice runs out before the card appears")
	for tick in 220:
		if f.part!=S.AFTER:
			break
		f.advance(.1,Vector2.ZERO)
	_visit_prompt(f)
	_check(f.part==S.CHOICE and f.buttons[0].has_focus() and f.buttons[2].is_visible_in_tree(),
			"wind the bird, replay or leave")


func _visit_without_photo() -> void:
	_isolate()
	GameState.load_progress()
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	GameState.settings["sound_captions"] = true
	var order: Array[int] = [0]
	_check(GameState.keep_family_tape(order) and not GameState.has_first_print(),"one answer and no photograph")
	var before := _visit_snapshot()
	var ep := _reader(KNOWN)
	ep._open_visit(true)
	var f := ep._visit
	_check(f!=null and f.still and f.order==order and f.room.photo==null and not f.room.inscribed,
			"direct low-motion visit without a print")
	if f:
		f.set_process(false)
		_repair_visit(f)
		_move(f,.85)
		_check(f.monitor.line==4,"hear the single saved question")
		_button(f,JOY_BUTTON_B)
		_check(f.ended and not f.monitor.playing and not ep._visit,"cancel during playback")
		if ep._photo:
			_action(ep._photo,&"ui_cancel")
	ep.free()
	_check(before==_visit_snapshot(),"cancelling creates no photo and does not change progress or the take")
	_clean()

extends "res://tools/check_camp.gd"
const Seeds := preload("res://src/scenes/epilogue/seeds.gd")
const Mail := preload("res://src/scenes/epilogue/road_mail.gd")
const B := Mail.Beat
const FRAMES58 := [[B.CALL,1.64,"runner"],[B.CALL,3.41,"arrive"],[B.CALL,5.32,"reply"],
		[B.CALL,7.31,"face"],[B.CALL,9.86,"offer"],[B.TAKE,.76,"receive"],[B.TAKE,1.82,"take"],
		[B.TAKE,3.23,"folded"],[B.FIRST,1.32,"top"],[B.FIRST,2.91,"half"],[B.OPEN,1.43,"corner"],
		[B.OPEN,2.44,"edge"],[B.OPEN,3.32,"open"],[B.OPEN,4.39,"us"],[B.STUDY,1.35,"tree"],
		[B.STUDY,4.95,"boys"],[B.NOTE,.61,"out"],[B.NOTE,1.57,"turn"],[B.NOTE,1.91,"flip"],
		[B.NOTE,2.42,"over"],[B.NOTE,3.55,"back"],[B.NOTE,5.26,"mother"],[B.NOTE,9.33,"question"],
		[B.NOTE,13.21,"thanks"],[B.NOTE,15.15,"choice"],[B.AGAIN,1.81,"again"],
		[B.FOLD,1.27,"reverse"],[B.FOLD,3.61,"close"],[B.FOLD,6.31,"crease"],[B.FOLD,7.35,"small"],
		[B.PATH,1.54,"walk"],[B.PATH,5.38,"bed"],[B.BUD,1.17,"young"],[B.BUD,3.61,"leaves"],
		[B.BUD,7.67,"marker"]]


func _test_name() -> String:
	return "LETTER"


func _play(walk: bool) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--low"):
		GameState.settings["graphics_quality"] = 0
		GameState.settings["reduce_motion"] = true
		GameState.settings["sound_captions"] = true
	var ep := _reader(["Route"] if walk else KNOWN)
	var images := DisplayServer.get_name()!="headless" and args.has("--stills")
	var proof := args.has("--proof") and images
	if proof:
		await _hold("reader")
	ep._last_plot = int(walk)
	ep._last_postscript = int(walk)
	ep._letter_button.pressed.emit()
	var f := ep._camp
	f.set_process(false)
	var a := f.mail
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var last := -1
	var reread := false
	for tick in 3410:
		if a.beat!=last:
			last = a.beat
			print("PART ",last," ",Engine.get_process_frames())
		if a.beat==B.NOTE and f._actions.visible:
			if walk and not reread and f.elapsed>=f.ready_at+.66 and f.buttons[0].has_focus():
				_action(f,&"ui_down")
			if f.elapsed>=f.ready_at+1.87:
				_action(f)
				reread = true
		elif a.beat==B.STUDY:
			if f.elapsed>=5.67:
				_action(f)
		elif f.elapsed>=f.ready_at+1.15:
			if a.beat==B.BUD:
				break
			_action(f)
		var steer := Vector2.ZERO
		if walk and reread and a.beat==B.STUDY:
			steer = Vector2.UP if f.elapsed<1.91 else Vector2(.58,.3)
		f.advance(1./30.,steer)
		for pose: Array in FRAMES58:
			if a.beat==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				var tag := str(pose[2])
				if reread and a.beat in [B.STUDY,B.NOTE]:
					tag += "2"
				print("MARK ",tag," ",Engine.get_process_frames())
				if proof:
					await _hold(tag)
				elif images:
					_save = tag
		if not proof:
			await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(a.beat==B.BUD and f._actions.visible and f.buttons[0].has_focus(),"finish by the apple seedling")
	_check(f.sound.played==range(401,410),"nine voices, reading the note only once")
	_check(f.plot==int(walk) and a.bed==f.bed and a.postscript==int(walk),"remember the plot and the gift")
	_action(f)
	_check(ep._camp==null and ep._advance.has_focus(),"return to the reader")
	ep.free()

func _ready_for(f: Seeds, beat: int) -> void:
	_move(f,maxf(0.,f.ready_at-f.elapsed)+.17)
	var prompt: bool = f._actions.visible if beat in [B.NOTE,B.BUD] else (
			f._cue.visible and f._cue.text==f.mail.info.prompts[beat])
	_check(f.mail.beat==beat and prompt,"wait for action "+str(beat))


func _read_sheet(f: Seeds) -> void:
	f.set_process(false)
	var a := f.mail
	var page := a.page
	var mat := page._paper
	_check(a.postscript==-1 and mat.get_shader_parameter("message")==Mail.NOTES[0],
			"no invented gift on a fresh reading")
	_check(a.plant.get_parent()==f.bed and not f.world.family.boy.visible,"plant on the selected patch")
	for row: Dictionary in a.info.lines:
		var clip := Sfx.stream_for(row.clip)
		_check(clip!=null and absf(clip.get_length()-row.seconds)<.053
				and absf(row.levels.size()-row.seconds*20.)<=1.05,"speech envelope "+row.clip)
	_move(f,2.)
	_action(f)
	_check(a.beat==B.CALL and a.runner.visible and not page.hands.visible,"do not interrupt the messenger")
	_ready_for(f,B.CALL)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	f._input(click)
	_move(f,.83)
	_check(a.runner.receiving.visible and not page.hands.visible and f._noise.text==a.info.paper,"take one sheet")
	_ready_for(f,B.TAKE)
	_check(page.hands.visible and not a.runner.visible and mat.get_shader_parameter("folds").x<-.99,
			"twice folded")
	_action(f)
	_move(f,1.4)
	_action(f)
	_check(a.beat==B.FIRST and mat.get_shader_parameter("folds").w>.87,"lift the top edge")
	_ready_for(f,B.FIRST)
	_check(mat.get_shader_parameter("folds").z>.99 and mat.get_shader_parameter("folds").x<-.99,
			"still folded across")
	_action(f)
	_ready_for(f,B.OPEN)
	_check(mat.get_shader_parameter("folds").x>.99 and mat.get_shader_parameter("picture")==Mail.DRAWING,
			"colour drawing on the front")
	_action(f)
	_ready_for(f,B.STUDY)
	_check(a.inspect.x<-.03 and f._role.text==a.info.guide,"first look at the tree")
	_move(f,3.5)
	_check(a.inspect.x>.04 and not a.manual,"then look at the two boys")
	var pointer := InputEventMouseMotion.new()
	pointer.relative = Vector2(-1500.,0.)
	f._input(pointer)
	_move(f,1.2)
	_check(a.manual and is_equal_approx(snappedf(a.inspect.x,.001),-.067),"mouse takes over and stops at edge")
	_move(f,2.3,Vector2(1.,-1.))
	_check(a.inspect.x>.06 and a.inspect.y>.05,"stick pans in two axes")
	_action(f)
	_move(f,4.4)
	_check(absf(page.sheet.rotation.y)>3.13 and f.line==405 and not f._actions.visible,"mother reads the back")
	var camera := f.world.camera
	var frame := Rect2(Vector2.ZERO,Vector2(camera.get_viewport().size))
	for x: float in [-.15,.15]:
		for y: float in [-.105,.105]:
			var p := page.sheet.to_global(Vector3(x,y,0.))
			_check(not camera.is_position_behind(p) and frame.has_point(camera.unproject_position(p)),
					"whole letter in view "+str(Vector2(x,y)))
	_ready_for(f,B.NOTE)
	_check(a.read and f.buttons[0].has_focus() and f.buttons[1].text.ends_with(a.info.choices[1]),"read again menu")
	_action(f,&"ui_down")
	_action(f,&"ui_accept")
	_move(f,3.3)
	_check(a.beat==B.STUDY and not a.manual,"turn back to the picture")
	_ready_for(f,B.STUDY)
	_action(f)
	_ready_for(f,B.NOTE)
	_check(f.sound.played==range(401,408),"silent rereading")
	f.buttons[0].pressed.emit()
	_ready_for(f,B.FOLD)
	_check(mat.get_shader_parameter("folds").x<-.99 and mat.get_shader_parameter("folds").z<-.99,
			"close both folds")
	_action(f)
	_move(f,5.1)
	_check(f.line==408 and f._role.text.contains("ПАМЯТИ") and not page.visible,"remember the boy")
	_ready_for(f,B.PATH)
	_action(f)
	_move(f,3.24)
	_check(f.line==409 and a.plant.is_visible_in_tree(),"answer by the sprout")
	_ready_for(f,B.BUD)
	_check(f.sound.played==range(401,410),"complete dialogue without repeats")
	_action(f)
	_check(f.ended and f.sound.stopped,"leave in silence")


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var held := Inventory.items().duplicate()
	GameState.settings["sound_captions"] = true
	GameState.settings["reduce_motion"] = false
	var ep := _reader(KNOWN)
	var facts := ep.replay_facts.duplicate(true)
	var entry := ep._letter_button
	await get_tree().process_frame
	var original := ep.size
	for dims in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._rain_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y,"reader fits "+str(dims))
	ep.size = original
	entry.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	_check(ep._camp.letter_plot==0 and not entry.visible,"direct entry by lantern")
	_read_sheet(ep._camp)
	_check(ep._camp==null and ep._advance.has_focus() and ep.replay_facts==facts,"resume same facts")
	ep._next_page()
	_check(not entry.visible,"first page only")
	ep.free()
	await get_tree().process_frame
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	ep = _reader([])
	for choice in [1,0]:
		ep._last_plot = choice
		ep._farewell_button.pressed.emit()
		var f := ep._camp
		f.set_process(false)
		for i in 4:
			_move(f,f.ready_at-f.elapsed+.18)
			_action(f)
		_move(f,13.)
		f.buttons[choice].pressed.emit()
		for i in 2:
			_move(f,f.ready_at-f.elapsed+.18)
			_action(f)
		_move(f,15.)
		_action(f)
		_move(f,4.81)
		_action(f,&"ui_down")
		_action(f)
		_check(f.rain!=null and f.postscript==choice,"decision survives until night")
		if f.rain==null:
			break
		var rain := f.rain
		for i in 8:
			_move(f,8.2 if rain.beat==Seeds.Rain.Beat.PATH else f.ready_at+.18)
			_action(f)
		_move(f,13.)
		_check(f._actions.visible and f.buttons[1].text.ends_with(Mail.copy().invite),"follow up after the rain")
		_action(f,&"ui_down")
		_action(f)
		_check(f.ended and f.sound.stopped and rain.audio.stopped and ep._camp!=null and ep._camp!=f,
				"night stops before daylight")
		if ep._camp==null or ep._camp==f:
			break
		f = ep._camp
		f.set_process(false)
		_check(f.plot==choice and f.mail.postscript==choice and f.mail.page._paper.get_shader_parameter(
				"message")==Mail.NOTES[choice+1],"same plot and right postscript "+str(choice))
		_action(f,&"ui_cancel")
		await get_tree().process_frame
	for stop in [B.CALL,B.FIRST,B.STUDY,B.NOTE,B.FOLD,B.BUD]:
		ep._letter_button.pressed.emit()
		var f := ep._camp
		f.set_process(false)
		var a := f.mail
		_check(a.postscript==0 and f.plot==0,"reopen with the last choice")
		for i in 9:
			if a.beat==stop:
				break
			_move(f,f.ready_at+.18)
			_action(f)
		_move(f,16. if stop==B.NOTE else 2.48)
		_check(a.beat==stop and f.still,"reach scene with reduced motion "+str(stop))
		if stop==B.STUDY:
			_check(a.inspect==Mail.CENTRE,"no automatic pan")
		var back := InputEventJoypadButton.new()
		back.button_index = JOY_BUTTON_B
		back.pressed = true
		f._input(back)
		_check(f.ended and f.sound.stopped and not f.sound.voice.playing and ep._advance.has_focus()
				and ep._camp==null,"gamepad exit "+str(stop))
		await get_tree().process_frame
	ep.free()
	_check(saved==GameState.last_epilogue and held==Inventory.items(),"unchanged evidence and inventory")
	GameState.settings = settings

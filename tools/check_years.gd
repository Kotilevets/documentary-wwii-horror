extends "res://tools/check_camp.gd"
const Years := preload("res://src/scenes/epilogue/years.gd")
const Y := Years.Part
const FRAMES60 := [
	[Y.RETURN,1.58,"title"],[Y.RETURN,4.71,"woods"],
	[Y.PATH,.81,"road"],[Y.PATH,3.19,"trail"],[Y.PATH,5.71,"cross"],[Y.PATH,7.89,"door"],
	[Y.RUIN,2.75,"home"],[Y.RUIN,5.38,"beams"],[Y.STEPS,2.2,"steps"],
	[Y.TREE,.41,"ground"],[Y.TREE,3.48,"trunk"],[Y.TREE,6.8,"tree"],
	[Y.FRUIT,.26,"branch"],[Y.FRUIT,2.69,"apples"],[Y.FRUIT,5.9,"apple"],
	[Y.POCKET,1.64,"reach"],[Y.POCKET,3.25,"folded"],[Y.OPEN,1.53,"turn"],[Y.OPEN,3.13,"half"],
	[Y.DRAWING,1.37,"corner"],[Y.DRAWING,3.59,"boys"],[Y.DRAWING,5.92,"picture"],
	[Y.BOTH,1.06,"up"],[Y.BOTH,3.2,"pair"],[Y.BOTH,4.58,"memory"],[Y.BOTH,6.22,"side"],
	[Y.END,1.16,"lower"],[Y.END,2.94,"look"],[Y.END,4.13,"answer"],[Y.END,6.14,"grown"],
	[Y.END,9.63,"light"],[Y.END,13.44,"end"]]


func _test_name() -> String:
	return "YEARS"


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
	ep._years_button.pressed.emit()
	var f := ep._years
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
		if f.part==Y.PATH:
			if walk:
				if f.elapsed<2.75:
					steer = Vector2(0.,-.82)
				elif f.elapsed<5.75:
					steer.x = .34*sin(TAU*(f.elapsed-2.75)/3.)
				elif not f.automatic:
					_action(f)
		elif f.elapsed>=f.ready_at+(2.37 if f.part==Y.BOTH else 1.17):
			if f.part==Y.END:
				break
			_action(f)
		elif walk and f.part==Y.BOTH and f.elapsed>3.17 and f.elapsed<7.77:
			steer = Vector2(.29,.25)*sin(TAU*(f.elapsed-3.17)/4.6)
		f.advance(1./30.,steer)
		for pose: Array in FRAMES60:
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
	_check(f.part==Y.END and f._actions.visible and f.buttons[0].has_focus(),"finish under the tree")
	_check(f.sound.played==[601,602,603,605,604],"four lines and the boy's question")
	_check(f.plot==int(walk) and f.progress==Years.LENGTH,"return to the right spot")
	_check(f.manual==false and not f.page.visible,"picture lowered")
	_action(f)
	_check(ep._years==null and ep._advance.has_focus(),"return to the reader")
	ep.free()


func _continue_walk(f: Years) -> void:
	_move(f,maxf(.0,f.ready_at-f.elapsed)+.17)
	var waiting: bool = f._actions.visible if f.part==Y.END else f._cue.visible and f._cue.text==f.words.prompts[f.part]
	_check(waiting,"prompt "+str(f.part))
	_action(f)


func _return_to_camp(f: Years) -> void:
	f.set_process(false)
	_check(f.plot==0 and f.world.family==null and f.tree.position.is_equal_approx(Vector3(2.062,0.,4.241)),
			"the pip beside the lantern and an empty camp")
	_action(f)
	_move(f,2.)
	_check(f.part==Y.RETURN and f.line==601 and not f._cue.visible and f._noise.visible,"wait for the voice")
	f.look(Vector2(.58,.0))
	_continue_walk(f)
	_check(f._angle.x<-.55 and f._target.is_zero_approx(),"ease back towards the path after looking around")
	_move(f,1.7)
	var at := f.progress
	_action(f)
	_move(f,1.)
	_check(not f.automatic and f.progress==at and f._cue.text==f.words.resume,"pause on the path")
	_move(f,3.,Vector2.DOWN)
	_check(f.progress==0.,"back to the start")
	_move(f,1.,Vector2.UP)
	_check(not f.automatic and f.progress>1.5 and f._steps>0,"walk forward")
	_move(f,.6,Vector2.RIGHT)
	_check(f._angle.x<-.4,"look around while stopped")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	f._input(click)
	_check(f.automatic and f._target==Vector2.ZERO,"resume and look ahead")
	_move(f,10.)
	_check(f.part==Y.RUIN and f.line==602 and f.progress==Years.LENGTH,"reach the ruined doorway")
	_continue_walk(f)
	_check(f.part==Y.STEPS,"at the threshold")
	_continue_walk(f)
	_check(f.part==Y.TREE and f.tree.fruit.is_inside_tree(),"the apple tree")
	_continue_walk(f)
	f.look(Vector2(7.,-9.))
	_move(f,5.)
	_check(f.part==Y.FRUIT and f._angle.is_equal_approx(Vector2(-.15,.12)),"limit motion near the apple")
	_continue_walk(f)
	_move(f,3.7)
	var folds: Vector4 = f.page._paper.get_shader_parameter("folds")
	_check(f.page.visible and folds.x<-.99 and folds.z<-.99 and f.page._paper.get_shader_parameter("weathered"),
			"old paper folded twice")
	_continue_walk(f)
	_move(f,3.3)
	folds = f.page._paper.get_shader_parameter("folds")
	_check(folds.x<-.99 and folds.z>.99,"lift the flap")
	_continue_walk(f)
	_move(f,3.67)
	folds = f.page._paper.get_shader_parameter("folds")
	_check(folds.x>.99 and folds.z>.99 and f.line==603 and f.page._paper.get_shader_parameter("picture")==Years.Paper.Mail.DRAWING,
			"open the original drawing")
	_continue_walk(f)
	_move(f,4.1)
	_check(f.line==605 and f._role.text==str(f.words.memory).to_upper(),"the voice is a memory")
	var cam := f.world.camera
	var mid := cam.get_viewport().get_visible_rect().get_center().x
	var paper := cam.unproject_position(f.page.sheet.global_position)
	var trunk := cam.unproject_position(f.tree.global_position+Vector3.UP)
	_check(paper.x<mid and trunk.x>mid,"drawing left, tree right")
	_move(f,.7,Vector2.RIGHT)
	_check(f.manual and f.move_sheet.x>.1 and cam.unproject_position(f.page.sheet.global_position).x>paper.x,
			"move the drawing next to the trunk")
	_continue_walk(f)
	_move(f,4.6)
	_check(not f.page.visible and f.line==604 and not f.manual and not f._cue.visible,"lower the picture before the final line")
	_continue_walk(f)
	_check(f.ended and f.sound.stopped and f.sound.played==[601,602,603,605,604],"each line once")


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var held := Inventory.items().duplicate()
	GameState.settings["sound_captions"] = true
	GameState.settings["reduce_motion"] = false
	var ep := _reader(KNOWN)
	var facts := ep.replay_facts.duplicate(true)
	var entry := ep._years_button
	await get_tree().process_frame
	var original := ep.size
	for dims in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._reply_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y,"reader fits "+str(dims))
	ep.size = original
	entry.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	_check(ep._years!=null and ep._camp==null and not entry.visible,"direct entry by keyboard")
	_return_to_camp(ep._years)
	_check(ep._years==null and ep._advance.has_focus() and ep.replay_facts==facts,"resume the same page")
	ep._next_page()
	_check(not entry.visible,"offer the memory only on page one")
	ep.free()
	await get_tree().process_frame
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	ep = _reader([])
	ep._last_plot = 1
	ep._last_postscript = 1
	ep._reply_button.pressed.emit()
	var reply := ep._camp
	reply.set_process(false)
	for i in 11:
		_move(reply,reply.ready_at+.18)
		_action(reply)
	_move(reply,reply.ready_at+.18)
	_check(reply._actions.visible and reply.buttons[0].has_focus() and reply.buttons[1].text.ends_with(Years.story().entry),
			"choose between the reader and the orchard")
	_action(reply,&"ui_down")
	_action(reply,&"ui_accept")
	_check(reply.ended and reply.sound.stopped and ep._camp==null and ep._years!=null,"close the reply before the walk")
	for stop in [Y.PATH,Y.FRUIT,Y.BOTH,Y.END]:
		if ep._years==null:
			ep._years_button.pressed.emit()
		var f := ep._years
		f.set_process(false)
		_check(f.still and f.plot==1 and f.tree.position.is_equal_approx(Vector3(-2.878,0.,4.131))
				and f.page._paper.get_shader_parameter("message")==Years.Paper.Mail.NOTES[2],"same tree and postscript by the clothesline")
		for i in 11:
			if f.part==stop:
				break
			if f.part==Y.PATH:
				_move(f,10.)
			else:
				_move(f,f.ready_at+.18)
				_action(f)
		_move(f,1.17)
		_check(f.part==stop,"reach reduced motion stage "+str(stop))
		var back := InputEventJoypadButton.new()
		back.button_index = JOY_BUTTON_B
		back.pressed = true
		f._input(back)
		_check(f.ended and f.sound.stopped and not f.sound.voice.playing and not f.sound.fire.playing
				and ep._advance.has_focus() and ep._years==null,"gamepad exit "+str(stop))
		await get_tree().process_frame
	_check(ep._last_plot==1 and ep._last_postscript==1,"no change to the gift or plot")
	ep.free()
	_check(saved==GameState.last_epilogue and held==Inventory.items(),"unchanged evidence and inventory")
	GameState.settings = settings

extends "res://tools/check_camp.gd"
const Seeds := preload("res://src/scenes/epilogue/seeds.gd")
const Reply := preload("res://src/scenes/epilogue/reply.gd")
const B := Reply.Part


func _test_name() -> String:
	return "REPLY"
const FRAMES59 := [[B.WAIT,1.71,"start"],[B.WAIT,4.84,"wait"],[B.READY,.27,"desk"],[B.READY,2.77,"grip"],
		[B.PLANT,2.8,"stem"],[B.PLANT,5.2,"tip"],[B.PLANT,8.91,"leaves"],[B.TIE,1.25,"stake"],
		[B.TIE,3.73,"knot"],[B.TIE,6.98,"choice"],[B.SKY,2.4,"sky"],[B.SKY,4.5,"drawn"],
		[B.MARGIN,1.11,"free"],[B.MARGIN,2.43,"line"],[B.MARGIN,4.42,"mark"],
		[B.FIRST,2.27,"pen"],[B.FIRST,5.93,"word"],[B.LAST,4.2,"when"],[B.LAST,9.57,"promise"],
		[B.LAST,12.36,"words"],[B.SIGN,1.9,"name"],[B.SIGN,4.2,"signature"],
		[B.READ,1.78,"read"],[B.READ,4.22,"letter"],[B.FOLD,1.81,"fold"],
		[B.FOLD,3.79,"close"],[B.FOLD,5.88,"fish"],[B.GIVE,.29,"offer"],
		[B.GIVE,1.83,"both"],[B.GIVE,2.84,"alone"],[B.GIVE,4.15,"answer"],
		[B.GIVE,6.65,"chest"],[B.GIVE,9.32,"end"]]


func _button(f: Seeds, down: bool, erase := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT if erase else MOUSE_BUTTON_LEFT
	event.pressed = down
	f._input(event)


func _point(f: Seeds, at: Vector2) -> void:
	var evt := InputEventMouseMotion.new()
	evt.relative = (at-f.reply.sketch.cursor)/(.0024*112.*GameState.mouse_factor())
	f._input(evt)


func _heart(f: Seeds) -> void:
	var t := f.elapsed
	if t<1.1 or t>=4.7:
		return
	var u := clampf((t-1.59)/2.61,0.,1.)*TAU
	var p := Vector2(247.+21.*pow(sin(u),3.),53.-1.45*(13.*cos(u)-5.*cos(2.*u)-2.*cos(3.*u)-cos(4.*u)))
	_point(f,f.reply.sketch.cursor.lerp(p,smoothstep(1.1,1.57,t)))
	if t>=1.59 and t<4.21 and not f.reply.writing:
		_button(f,true)
	if t>=4.21 and f.reply.writing:
		_button(f,false)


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
	ep._reply_button.pressed.emit()
	var f := ep._camp
	f.set_process(false)
	var a := f.reply
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var last := -1
	for tick in 3850:
		if a.part!=last:
			last = a.part
			print("PART ",last," ",Engine.get_process_frames())
		if a.part==B.TIE and f._actions.visible:
			if walk and f.elapsed>=f.ready_at+.71 and f.buttons[0].has_focus():
				_action(f,&"ui_down")
			if f.elapsed>=f.ready_at+1.93:
				_action(f)
		elif a.part==B.MARGIN:
			if not walk:
				_heart(f)
			if f.elapsed>= (1.92 if walk else 5.46):
				_action(f)
		elif f.elapsed>=f.ready_at+(2.21 if a.part==B.READ else 1.04):
			if a.part==B.GIVE:
				break
			_action(f)
		f.advance(1./30.,Vector2.ZERO)
		for pose: Array in FRAMES59:
			if a.part==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				var tag := str(pose[2])
				print("MARK ",tag," ",Engine.get_process_frames())
				if proof:
					await _hold(tag)
				elif images:
					_save = tag
		if not proof:
			await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(a.part==B.GIVE and f._actions.visible and f.buttons[0].has_focus(),"reply delivered")
	_check(f.sound.played==range(501,509),"eight voices in order")
	_check(f.plot==int(walk) and a.bed==f.bed and a.sky==int(walk),"remember the plot and drawing")
	_check(a.sketch.marked!=walk,"optional pencil mark")
	_action(f)
	_check(ep._camp==null and ep._advance.has_focus(),"return to the reader")
	ep.free()

func _wait_for(f: Seeds, part: int) -> void:
	_move(f,maxf(f.ready_at-f.elapsed,.0)+.18)
	var prompt: bool = f._actions.visible if part in [B.TIE,B.GIVE] else f._cue.visible and f._cue.text==f.reply.info.prompts[part]
	_check(f.reply.part==part and prompt and f._caption.text.is_empty(),"player controls the next beat "+str(part))


func _joy(f: Seeds, id: JoyButton, down: bool) -> void:
	var key := InputEventJoypadButton.new()
	key.button_index = id
	key.pressed = down
	f._input(key)


func _margin(f: Seeds) -> void:
	var a := f.reply
	var s := a.sketch
	var original := s.canvas.get_data()
	_check(not s.marked and f._role.text==a.info.guide,"free drawing is optional")
	_point(f,Vector2(220,25))
	_move(f,.1)
	_button(f,true)
	_point(f,Vector2(245,50))
	_button(f,false)
	_check(s.marked and s.canvas.get_pixel(232*4,37*4).a>.33,"mouse draws through release even within a frame")
	_button(f,true,true)
	_check(not s.marked and original==s.canvas.get_data(),"erase restores the original drawing")
	_joy(f,JOY_BUTTON_X,true)
	_move(f,1.8,Vector2.ONE)
	_joy(f,JOY_BUTTON_X,false)
	_check(a.part==B.MARGIN and s.cursor==s.MARGIN.end and s.marked,"stick stays within the margin")
	_joy(f,JOY_BUTTON_Y,true)
	_check(not s.marked and original==s.canvas.get_data(),"gamepad erases only the margin")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	f._input(key)
	_move(f,.57,Vector2.LEFT)
	key.pressed = false
	f._input(key)
	_check(s.marked and a.part==B.MARGIN and not a.writing,"space draws without accepting")
	key.keycode = KEY_BACKSPACE
	key.pressed = true
	f._input(key)
	_check(not s.marked and original==s.canvas.get_data(),"backspace clears ink")
	_point(f,Vector2(228,37))
	_move(f,.1)
	_button(f,true)
	_point(f,Vector2(258,67))
	_move(f,.033)
	_check(f._noise.text==a.info.scratch and a.sound.player.volume_linear>.0,"contact and caption")
	_check(a.pen.pencil.global_position.distance_to(a.page.to_global(s.tip))<.00001,"graphite meets the drawing")
	_button(f,false)
	_move(f,.44)
	_check(a.sound.player.volume_linear==.0 and s.tip.z>.0,"lift pencil in silence")
	var done := InputEventMouseButton.new()
	done.pressed = true
	done.button_index = MOUSE_BUTTON_MIDDLE
	f._input(done)
	_check(a.part==B.FIRST and not a.writing,"continue with mouse alone")


func _write_reply(f: Seeds) -> void:
	f.set_process(false)
	var a := f.reply
	var page := a.page
	var s := a.sketch
	_check(a.plant.get_parent()==f.bed and a.runner.visible and not page.visible,"begin at the apple tree")
	for row: Dictionary in a.info.lines:
		var clip := Sfx.stream_for(row.clip)
		_check(clip!=null and absf(clip.get_length()-row.seconds)<.053
				and absf(row.levels.size()-row.seconds*20.)<=1.05,"voice and envelope "+row.clip)
	_move(f,1.4)
	_action(f)
	_check(a.part==B.WAIT and f.line==501,"do not interrupt Kolya")
	_wait_for(f,B.WAIT)
	_button(f,true)
	_button(f,false)
	_wait_for(f,B.READY)
	_check(a.desk.visible and a.pen.visible and not page.hands.visible and s.canvas.get_used_rect().size==Vector2i.ZERO,
			"start with an empty sheet and two writing hands")
	_action(f)
	_move(f,4.1)
	_action(f)
	_check(a.part==B.PLANT and s.canvas.get_used_rect().size.x>300 and f.sound.caption=="scratch","pencil draws progressively")
	_wait_for(f,B.PLANT)
	_action(f)
	_wait_for(f,B.TIE)
	_check(f.buttons[0].has_focus() and f.buttons[1].text.ends_with(a.info.choices[1]),"sun or birds")
	_action(f,&"ui_down")
	_action(f)
	_wait_for(f,B.SKY)
	_check(a.sky==1 and s.canvas.get_region(Rect2i(100,20,300,180)).get_used_rect().has_area(),"draw birds")
	_action(f)
	_wait_for(f,B.MARGIN)
	_margin(f)
	var mark := s.canvas.get_pixel(243*4,52*4)
	_check(mark.a>.38,"pencil mark remains")
	for part in [B.FIRST,B.LAST,B.SIGN]:
		_wait_for(f,part)
		_check(s.canvas.get_pixel(243*4,52*4)==mark,"letter does not erase the drawing")
		_action(f)
	_wait_for(f,B.READ)
	_check(page.hands.visible and not a.pen.visible and not a.desk.visible and page._paper.get_shader_parameter("picture")==s.texture,
			"read the very same drawing")
	var camera := f.world.camera
	var frame := Rect2(Vector2.ZERO,Vector2(camera.get_viewport().size))
	for x: float in [-.15,.15]:
		for y: float in [-.105,.105]:
			_check(frame.has_point(camera.unproject_position(page.sheet.to_global(Vector3(x,y,.0)))),"entire sheet in view")
	_action(f)
	_wait_for(f,B.FOLD)
	var fold: Vector4 = page._paper.get_shader_parameter("folds")
	_check(fold.x<-.99 and fold.z<-.99,"fold twice before handing over")
	_action(f)
	_move(f,1.21)
	_check(page.visible and a.runner.receiving.visible and page.transform==a.runner.paper(),"both hands on one letter")
	_move(f,3.21)
	_check(not a.runner.receiving.visible and page.visible and f.line==508,"courier takes it and promises")
	_wait_for(f,B.GIVE)
	_check(f.sound.played==range(501,509) and not page.visible and not a.desk.visible,"eight lines and final sprout")
	_action(f)
	_check(f.ended and f.sound.stopped and not a.sound.player.playing,"stop all sound")


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var held := Inventory.items().duplicate()
	GameState.settings["sound_captions"] = true
	GameState.settings["reduce_motion"] = false
	var ep := _reader(KNOWN)
	var facts := ep.replay_facts.duplicate(true)
	var entry := ep._reply_button
	await get_tree().process_frame
	var original := ep.size
	for dims in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._letter_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y,"reader fits "+str(dims))
	ep.size = original
	entry.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	_check(ep._camp.letter_plot==0 and ep._camp.write_reply and not entry.visible,"direct entry by lantern")
	_write_reply(ep._camp)
	_check(ep._camp==null and ep._advance.has_focus() and ep.replay_facts==facts,"resume same facts")
	ep._next_page()
	_check(not entry.visible,"offer the memory only on page one")
	ep.free()
	await get_tree().process_frame
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	ep = _reader([])
	ep._last_plot = 1
	ep._last_postscript = 1
	ep._letter_button.pressed.emit()
	var letter := ep._camp
	letter.set_process(false)
	for i in 8:
		_move(letter,letter.ready_at+.16)
		_action(letter)
	_move(letter,10.)
	_check(letter._actions.visible and letter.buttons[0].has_focus() and letter.buttons[1].text.ends_with(Reply.story().invite),
			"answer or return at the end of the letter")
	_action(letter,&"ui_down")
	_action(letter,&"ui_accept")
	_check(letter.ended and letter.sound.stopped and ep._camp!=letter and ep._camp!=null,"stop the original letter before replying")
	if ep._camp!=null and ep._camp!=letter:
		var f := ep._camp
		f.set_process(false)
		_check(f.reply!=null and f.mail==null and f.plot==1 and f.postscript==1 and f.still,"return to the clothesline")
		_action(f,&"ui_cancel")
		_check(f.ended and not f.reply.sound.player.playing and ep._advance.has_focus(),"cancel at the start")
	await get_tree().process_frame
	for stop in [B.TIE,B.MARGIN,B.FIRST,B.GIVE]:
		ep._reply_button.pressed.emit()
		var f := ep._camp
		f.set_process(false)
		var a := f.reply
		_check(not a.sketch.marked and a.sky==-1 and f.still and f.plot==1,"fresh sheet and same plot")
		for i in 11:
			if a.part==stop:
				break
			_move(f,f.ready_at+.18)
			_action(f)
		_move(f,f.ready_at+.18 if stop==B.TIE else 1.7)
		if stop==B.MARGIN:
			_button(f,true)
			_move(f,.17,Vector2.ONE)
			_check(a.sky==0 and a.writing and a.sketch.marked,"sun then free pencil")
		_check(a.part==stop,"reach reduced motion stage "+str(stop))
		_joy(f,JOY_BUTTON_B,true)
		_check(f.ended and f.sound.stopped and not f.sound.voice.playing and not a.sound.player.playing
				and ep._advance.has_focus() and ep._camp==null,"gamepad exit "+str(stop))
		await get_tree().process_frame
	_check(ep._last_postscript==1,"the gift is unchanged")
	ep.free()
	_check(saved==GameState.last_epilogue and held==Inventory.items(),"unchanged evidence and inventory")
	GameState.settings = settings

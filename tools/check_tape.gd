extends "res://tools/check_first.gd"
const Visit := preload("res://src/scenes/epilogue/tape.gd")
const S := Visit.Beat
const FRAMES67 := [
	[S.HOME,2.4,"title"],[S.HOME,5.75,"pair"],[S.PHOTO,1.52,"camera"],[S.PHOTO,5.3,"print"],
	[S.THREAD,.1,"deck"],[S.THREAD,1.3,"grip"],[S.THREAD,2.3,"guide"],[S.GUIDE,.41,"hook"],
	[S.GUIDE,1.69,"thread"],[S.GUIDE,3.3,"end"],[S.LOAD,1.05,"load"],[S.LOAD,2.53,"release"],
	[S.LOAD,3.52,"ready"],[S.ASK,.98,"rec"],[S.ASK,1.8,"lit"],[S.ASK,2.77,"questions"],
	[S.LIVE,1.3,"boy"],[S.LIVE,5.43,"lida"],[S.LIVE,8.73,"answer"],
	[S.STOP,.96,"stop"],[S.STOP,2.24,"still"],[S.REWIND,.95,"key"],[S.REWIND,2.58,"rewind"],
	[S.PLAY,.92,"play"],[S.PLAY,3.13,"meter"],[S.PLAY,6.42,"hear"],[S.PLAY,9.33,"sound"],
	[S.PLAY,14.01,"room"],[S.END,2.27,"smile"],[S.END,6.09,"family"],[S.RESULT,2.14,"keep"],
	[S.PRIOR,2.49,"saved"]]


func _test_name() -> String:
	return "TAPE"


func _clean() -> void:
	for suffix in [".tape",".tape.tmp",".tape.bak",".first.png.note",".first.png.bak.note"]:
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
	var ep := _reader(KNOWN)
	var images := DisplayServer.get_name()!="headless" and args.has("--stills")
	var proof := args.has("--proof") and images
	var plan: Array = [1,2,0] if walk else [0]
	if proof:
		await _hold("reader")
	ep._tape_button.pressed.emit()
	var f := ep._tape
	f.set_process(false)
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var last := -1
	var heard: Array[int] = []
	var playback: Array[int] = []
	for tick in 4850:
		if f.part!=last:
			last = f.part
			print("PART ",last," ",Engine.get_process_frames())
		var frame := roundi(f.elapsed*30.)
		match f.part:
			S.ASK:
				var count := f.order.size()
				var start := 97 if count==0 else 31
				if frame==start:
					var pick := f._choices.find(plan[count]) if count<plan.size() else f._choices.size()
					for i in pick:
						_action(f,&"ui_down")
				if frame==start+47:
					_action(f)
			S.LIVE,S.PLAY:
				var stream := heard if f.part==S.LIVE else playback
				if f.monitor.line>=0 and not stream.has(f.monitor.line):
					stream.append(f.monitor.line)
			S.END:
				pass
			S.RESULT:
				if frame==107:
					_check(GameState.family_tape().is_empty(),"audition is private")
					_action(f)
			S.PRIOR:
				if frame>=104:
					break
			_:
				if f.elapsed>=f.ready_at+.95:
					_action(f)
		f.advance(1./30.,Vector2.ZERO)
		var tag := ""
		for pose: Array in FRAMES67:
			if f.part==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				tag = str(pose[2])
				if f.part==S.LIVE or (f.part==S.ASK and not f.order.is_empty()):
					tag += str(f.order.size())
		if tag!="":
			print("MARK ",tag," ",Engine.get_process_frames())
			if proof:
				await _hold(tag)
			elif images:
				_save = tag
		if not proof:
			await get_tree().process_frame
	_check(f.part==S.PRIOR and f.saved and f.order==plan,"the approved take")
	_check(heard==playback and heard.size()==plan.size()*3,"all voices replay in order")
	_check(f.sound.played==[671,672,673,674,684,685],"table dialogue in order")
	_action(f)
	_check(ep._tape==null and ep._advance.has_focus(),"return to the reader")
	ep.free()
	GameState.load_progress()
	_check(GameState.family_tape()==plan,"the chosen questions survive reload")
	if walk and not args.has("--desk"):
		var menu := preload("res://src/ui/main_menu.tscn").instantiate()
		add_child(menu)
		var book: ArchiveUI = menu._archive
		menu.archive_button.pressed.emit()
		_check(book.is_open,"open the archive")
		if not book._tape.visible:
			book._tape_button.pressed.emit()
		if not book._tape.playing:
			book._tape.toggle_play()
		for i in (38 if proof else 338):
			if i==(20 if proof else 145):
				book._tape.step(1)
			if i in [13 if proof else 80,31 if proof else 212] and images:
				_save = "album" if book._tape.index==0 else "next"
				print("MARK ",_save," ",Engine.get_process_frames())
			await get_tree().process_frame
		_check(book._tape.visible and book._tape.index==1,"play saved take in album")
		book.close()
		menu.free()
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_clean()


func _routes() -> void:
	_isolate()
	GameState.load_progress()
	GameState.settings["graphics_quality"] = 1
	_check(GameState.keep_first_print(_chart(false)) and GameState.keep_first_inscription(2)
			and GameState.keep_reunion_photo(1),"two pictures and a dedication in the album")
	var png := GameState.save_path+GameState.PRINT_SUFFIX
	var photo := FileAccess.get_file_as_bytes(png)
	var profile := FileAccess.get_file_as_bytes(GameState.save_path)
	var path := GameState.save_path+GameState.TAPE_SUFFIX
	var facts := GameState.last_epilogue.duplicate(true)
	var items := Inventory.items().duplicate()
	var checkpoint := GameState.run.duplicate(true)
	var docs := GameState.archive.duplicate()
	var ep := _reader(KNOWN)
	await get_tree().process_frame
	var entry := ep._tape_button
	var size_before := ep.size
	for dims: Vector2 in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._keepsake_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y,"tape entry fits "+str(dims))
	ep.size = size_before
	entry.pressed.emit()
	var f := ep._tape
	if not f:
		_check(false,"open the recorder from the account")
		ep.free()
		_clean()
		return
	f.set_process(false)
	ep._open_lida()
	_check(not ep._lida and not entry.visible and f.part==S.HOME,"one memory at a time")
	var full := [2,0,1]
	_record_tape(f,full)
	_hear_tape(f,full,true)
	_check(GameState.family_tape().is_empty() and not FileAccess.file_exists(path)
			and f.buttons[0].text.ends_with(f.words.save),"listening alone does not save a take")
	_action(f,&"ui_down")
	_action(f)
	_check(f.part==S.REWIND,"rewind for a second listen")
	_roll_tape(f)
	_hear_tape(f,full,false)
	_check(f.part==S.RESULT and not FileAccess.file_exists(path),"repeat without recording or saving again")
	_action(f)
	_tape_prompt(f)
	_check(f.part==S.PRIOR and f.saved and f.buttons[3].has_focus() and GameState.family_tape()==full,
			"accept all three exchanges in the chosen order")
	_action(f)
	_check(not ep._tape and ep._advance.has_focus(),"return to the reader")
	var original := FileAccess.get_file_as_bytes(path)
	GameState.load_progress()
	_check(GameState.family_tape()==full and not original.is_empty(),"load the accepted conversation")
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	GameState.settings["sound_captions"] = true
	for replace in [false,true]:
		entry.pressed.emit()
		f = ep._tape
		f.set_process(false)
		_tape_prompt(f)
		_check(f.part==S.PRIOR and f.order==full and f.still and f.buttons[0].has_focus(),"open on saved recording")
		if not replace:
			_action(f)
			_move(f,2.4)
			_check(f.part==S.PLAY and f.monitor.playing and f.monitor.line==10,"listen to the saved take")
			_action(f)
			_tape_prompt(f)
			_check(f.part==S.PRIOR and not f.monitor.playing,"skip back to the saved take")
		_action(f,&"ui_down")
		_action(f)
		_check(f.part==S.HOME and f.order.is_empty() and f.prior==full,"a separate new take")
		_record_tape(f,[1])
		_hear_tape(f,[1],true)
		_check(f.buttons[0].text.ends_with(f.words.replace) and f.buttons[2].text.ends_with(f.words.keep)
				and GameState.family_tape()==full and FileAccess.get_file_as_bytes(path)==original,
				"the old take stays until explicit replacement")
		if replace:
			_action(f)
			_tape_prompt(f)
			_check(f.part==S.PRIOR and f.saved and GameState.family_tape()==[1],"replace with one exchange")
			_action(f)
		else:
			_action(f,&"ui_up")
			_action(f)
			_check(GameState.family_tape()==full and FileAccess.get_file_as_bytes(path)==original,"decline replacement")
		_check(not ep._tape and f.ended and not f.monitor.playing and ep._advance.has_focus(),"close cleanly")
	ep._last_plot = 1
	ep._open_keepsake(true)
	var signed_print := ep._keepsake
	signed_print.set_process(false)
	_move(signed_print,signed_print.ready_at+.28)
	_action(signed_print,&"ui_left")
	_action(signed_print)
	_check(ep._keepsake==null and ep._tape!=null and ep._tape.from_photo,
			"from the signed print to the family tape")
	if ep._tape==null:
		ep.free()
		_clean()
		return
	f = ep._tape
	f.set_process(false)
	_tape_prompt(f)
	_action(f,&"ui_left")
	_action(f)
	_check(ep._photo!=null and ep._photo.resume_pose and ep._photo.plot==1,"back under the same apple tree")
	if ep._photo:
		_action(ep._photo,&"ui_cancel")
	_check(facts==GameState.last_epilogue and docs==GameState.archive and GameState.run==checkpoint
			and Inventory.items()==items and FileAccess.get_file_as_bytes(GameState.save_path)==profile,
			"the recording does not alter campaign progress or documents")
	ep._next_page()
	_check(not entry.visible,"first page only")
	ep.free()
	GameState.load_progress()
	_check(GameState.family_tape()==[1] and FileAccess.get_file_as_bytes(path+".bak")==original,
			"reload the replacement and retain the previous take as backup")
	_check(GameState.first_inscription()==2 and GameState.reunion_in_meadow() and FileAccess.get_file_as_bytes(png)==photo,
			"both photographs and the dedication survive unchanged")
	_clean()
	await get_tree().process_frame
	_record_for_return()


func _record_for_return() -> void:
	_isolate()
	GameState.load_progress()
	_check(GameState.keep_reunion_photo(1) and not GameState.has_first_print(),"only the meadow portrait")
	var ep := _reader(KNOWN)
	ep._visit_button.pressed.emit()
	var f := ep._tape
	if not f:
		_check(false,"record a conversation from the future visit")
		ep.free()
		_clean()
		return
	f.set_process(false)
	_record_tape(f,[2])
	_hear_tape(f,[2],true)
	_check(GameState.family_tape().is_empty(),"the return never saves an unconfirmed recording")
	_action(f)
	_tape_prompt(f)
	_check(f.for_visit and f.saved and f.buttons[2].has_focus(),"offer to return after saving the first take")
	_action(f)
	var later := ep._visit
	_check(f.ended and not ep._tape and later!=null and later.order==[2],"play the newly confirmed question")
	if later:
		var photo := later.room.photo
		_check(photo!=null and not later.room.inscribed and photo.mesh.material.get_shader_parameter("face")
				==load("res://assets/textures/ui/reunion_meadow.png"),"show the meadow portrait when there is no print")
		_action(later,&"ui_cancel")
	ep.free()
	GameState.load_progress()
	_check(GameState.family_tape()==[2] and GameState.reunion_in_meadow() and not GameState.has_first_print(),
			"the new tape and original meadow photo survive a cancelled visit")
	_clean()


func _tape_prompt(f: Visit) -> void:
	_move(f,maxf(.0,f.ready_at-f.elapsed)+.2)
	# A late voice cue can extend the wait, or the closing scene can open the menu.
	if f.elapsed<f.ready_at:
		_move(f,f.ready_at-f.elapsed+.2)


func _record_tape(f: Visit, topics: Array) -> void:
	for i in S.ASK:
		_action(f)
		_check(f.part==i,"wait for cue "+str(i))
		if i in [S.THREAD,S.GUIDE,S.LOAD]:
			_move(f,1.51)
			var leader := Visit.Room.Deck.tip_at(f.thread)+Vector3.BACK*.004
			_check(f.room.hands.visible and f.room.hands.tip_position().distance_to(leader)<.00005,
					"grip the moving leader "+str(i))
		_tape_prompt(f)
		_action(f)
	var remaining := [0,1,2]
	for i in topics.size():
		_tape_prompt(f)
		var labels: bool = f.part==S.ASK and f.buttons[0].has_focus() and f._rows==remaining.size()+int(i>0)
		for j in remaining.size():
			labels = labels and f.buttons[j].text.ends_with(f.words.questions[remaining[j]])
		_check(labels and (i==0 or f.buttons[remaining.size()].text.ends_with(f.words.end)),
				"only questions still available, then stop "+str(remaining))
		var row := remaining.find(topics[i])
		if row==2:
			_action(f,&"ui_left")
		elif row==1:
			_action(f,&"ui_down")
		_action(f)
		remaining.remove_at(row)
		_move(f,.94)
		_action(f)
		_check(f.part==S.LIVE and f.monitor.playing and f.monitor.line==4+3*topics[i]
				and f.order==topics.slice(0,i+1),"record the selected exchange without skipping "+str(topics[i]))
		_move(f,f.monitor.duration-f.monitor.elapsed+.2)
	if not remaining.is_empty():
		_tape_prompt(f)
		_check(f.part==S.ASK and f.buttons[remaining.size()].text.ends_with(f.words.end),"stop after one answer")
		_action(f,&"ui_up")
		_action(f)
	_check(f.part==S.STOP and f.order==topics and f.travel>0. and not f.monitor.playing,"stop the selected take")
	_tape_prompt(f)
	_action(f)
	_roll_tape(f)


func _roll_tape(f: Visit) -> void:
	_check(f.part==S.REWIND and f.travel>0.,"start rewinding at the end of the recording")
	_tape_prompt(f)
	_check(is_zero_approx(f.travel),"back at the leader")
	_action(f)
	_move(f,.91)
	_check(f.part==S.PLAY and f.monitor.playing and f.mode==3,"playback starts with the key")


func _hear_tape(f: Visit, topics: Array, first: bool) -> void:
	_move(f,1.33)
	if first:
		var at := f.monitor.elapsed
		var reel := f.travel
		var caption := f.monitor.text
		_button(f,JOY_BUTTON_X)
		_button(f,JOY_BUTTON_X,false)
		_move(f,.84)
		_check(f.monitor.paused and f.monitor.elapsed==at and f.travel==reel and not caption.is_empty()
				and caption==f.monitor.text,"pause freezes the voice, caption and reels")
		_button(f,JOY_BUTTON_X)
		_move(f,.2)
		_check(not f.monitor.paused and f.monitor.elapsed>at and f.travel>reel,"continue from the same spot")
	var heard := []
	var expected := []
	for topic: int in topics:
		for k in 3:
			expected.append(4+3*topic+k)
	for tick in 600:
		if f.part!=S.PLAY:
			break
		if f.monitor.line>=0 and (heard.is_empty() or heard.back()!=f.monitor.line):
			heard.append(f.monitor.line)
		f.advance(.1,Vector2.ZERO)
	_check(heard==expected and not f.monitor.playing,"hear every recorded line in order "+str(topics))
	_check(f.part==(S.END if first else S.RESULT),"closing scene only on first audition")
	_tape_prompt(f)
	_check(f.part==S.RESULT and f.buttons[0].has_focus() and f._rows==3,"save, listen again or cancel")

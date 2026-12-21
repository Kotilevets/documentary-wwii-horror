extends "res://tools/check_first.gd"
const Visit := preload("res://src/scenes/epilogue/keepsake.gd")
const S := Visit.Beat
const FRAMES66 := [
	[S.HOME,2.52,"title"],[S.HOME,6.1,"table"],[S.PRINT,1.08,"pair"],[S.PRINT,4.41,"print"],
	[S.TURN,1.33,"hold"],[S.TURN,1.95,"lift"],[S.TURN,2.57,"edge"],[S.TURN,3.19,"back"],
	[S.TURN,3.7,"lower"],[S.TURN,6.77,"blank"],[S.CHOOSE,1.7,"decide"],[S.CHOOSE,4.49,"choices"],
	[S.CHOOSE,6.47,"pick"],[S.WRITE,1.48,"start"],[S.WRITE,4.06,"pen"],[S.WRITE,7.23,"word"],
	[S.WRITE,9.12,"second"],[S.WRITE,12.41,"lines"],[S.WRITE,15.18,"name"],[S.WRITE,18.16,"stroke"],
	[S.WRITE,20.13,"leaf"],[S.WRITE,21.94,"apple"],[S.WRITE,24.27,"signed"],
	[S.READ,2.17,"read"],[S.MOUNT,1.67,"return"],[S.MOUNT,3.13,"settle"],
	[S.MOUNT,5.87,"together"],[S.MOUNT,8.07,"spread"],[S.BOTH,2.6,"family"],
	[S.BOTH,7.79,"both"],[S.BOTH,10.22,"turn"],[S.BOTH,12.86,"reread"],[S.BOTH,16.33,"last"]]


func _test_name() -> String:
	return "KEEPSAKE"


func _clean() -> void:
	for suffix in [".first.png.note",".first.png.bak.note"]:
		for ext in ["",".tmp"]:
			if FileAccess.file_exists(GameState.save_path+suffix+ext):
				DirAccess.remove_absolute(GameState.save_path+suffix+ext)
	super()


func _button(f: Visit, id: JoyButton, press := true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = id
	event.pressed = press
	f._input(event)


func _seed(ep: Epilogue, walk: bool) -> void:
	if DisplayServer.get_name()=="headless":
		_check(GameState.keep_first_print(_chart(walk)),"test chart in dummy renderer")
	elif OS.get_cmdline_user_args().has("--exposure") and not Engine.get_write_movie_path().is_empty():
		var file := Engine.get_write_movie_path().get_base_dir().path_join("exposure.png")
		_check(GameState.keep_first_print(Image.load_from_file(file)),"use the accepted orchard photograph")
	else:
		ep._first_button.pressed.emit()
		var scene := ep._first
		_to_finder(scene)
		if walk:
			for i in 8:
				_mouse_button(scene,MOUSE_BUTTON_WHEEL_UP)
			_move(scene,1.)
		for i in 5:
			await get_tree().process_frame
		_take(scene)
		_wait_prompt(scene)
		_action(scene)
		_wait_prompt(scene)
		_action(scene)
		_check(GameState.has_first_print(),"captured a new print in the garden")


func _play(walk: bool) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_isolate()
	var args := OS.get_cmdline_user_args()
	if args.has("--low"):
		GameState.settings["graphics_quality"] = 0
		GameState.settings["reduce_motion"] = true
	GameState.settings["sound_captions"] = walk
	var ep := _reader(KNOWN)
	var images := DisplayServer.get_name()!="headless" and args.has("--stills")
	var proof := args.has("--proof") and images
	await _seed(ep,walk)
	if not GameState.has_first_print():
		ep.free()
		_clean()
		return
	var initial := FileAccess.get_file_as_bytes(GameState.save_path+GameState.PRINT_SUFFIX)
	if proof:
		await _hold("reader")
	ep._keepsake_button.pressed.emit()
	var f := ep._keepsake
	f.set_process(false)
	var choice := 2 if args.has("--third") else int(walk)
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var last := -1
	for tick in 3940:
		if f.part!=last:
			last = f.part
			print("PART ",last," ",Engine.get_process_frames())
		var frame := roundi(f.elapsed*30.)
		match f.part:
			S.CHOOSE:
				if (choice>0 and frame==157) or (choice==2 and frame==178):
					_action(f,&"ui_down")
				if frame==223:
					_action(f)
			S.READ:
				if frame==148:
					_check(GameState.first_inscription()==-1,"preview has no durable effects")
					_action(f)
			S.BOTH:
				if not walk and frame>=263:
					break
				if frame in [277,415]:
					_button(f,JOY_BUTTON_X)
				if frame>=506:
					break
			_:
				if f.part!=S.WRITE and f.elapsed>=f.ready_at+1.04:
					_action(f)
		f.advance(1./30.,Vector2.ZERO)
		var tag := ""
		for pose: Array in FRAMES66:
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
	_check(f.part==S.BOTH and f.saved and f.mounted>.999,"signed photo in the spread")
	_check(f.sound.played==[661,662,663,664,665,666,667,668],"eight voices in order")
	_check(f.selected==choice and GameState.first_inscription()==choice,"chosen text")
	_action(f)
	_check(ep._keepsake==null and ep._advance.has_focus(),"return to the reader")
	ep.free()
	GameState.load_progress()
	_check(GameState.first_inscription()==choice and initial==FileAccess.get_file_as_bytes(
			GameState.save_path+GameState.PRINT_SUFFIX),"same photo and note on disk")
	if walk:
		var menu := preload("res://src/ui/main_menu.tscn").instantiate()
		add_child(menu)
		var book: ArchiveUI = menu._archive
		menu.archive_button.pressed.emit()
		_check(book.is_open and book._showing_first,"open the actual album")
		for i in (21 if proof else 234):
			if i==(10 if proof else 93):
				book._photo_flip.pressed.emit()
			if i in [6,17 if proof else 135] and images:
				_save = "archive" if i==6 else "reverse"
				print("MARK ",_save," ",Engine.get_process_frames())
			await get_tree().process_frame
		_check(book._showing_back,"the inscription is available in the archive")
		book.close()
		menu.free()
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_clean()


func _prompt(f: Visit) -> void:
	_move(f,maxf(.0,f.ready_at-f.elapsed)+.2)


func _routes() -> void:
	_isolate()
	var ep := _reader(KNOWN)
	var entry := ep._keepsake_button
	await get_tree().process_frame
	var size_before := ep.size
	for dims: Vector2 in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._first_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y
				and ep._fiction_note.get_global_rect().position.y>=.0,"last entry fits "+str(dims))
	ep.size = size_before
	var facts := GameState.last_epilogue.duplicate(true)
	var items := Inventory.items().duplicate()
	var checkpoint := GameState.run.duplicate(true)
	var docs := GameState.archive.duplicate()
	entry.pressed.emit()
	_check(ep._keepsake==null and ep._first!=null and ep._first.sign_after,"take a photograph first")
	_joy_button(ep._first,JOY_BUTTON_B)
	_check(ep._first==null and not GameState.has_first_print() and not ep._keepsake,"no placeholder on cancel")
	entry.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	var camera := ep._first
	_to_finder(camera)
	_take(camera)
	_wait_prompt(camera)
	_action(camera)
	_wait_prompt(camera)
	_check(camera.buttons[0].has_focus() and camera.saved,"direct continuation after acceptance")
	_action(camera)
	var f := ep._keepsake
	if f==null:
		_check(false,"first print route")
		ep.free()
		_clean()
		return
	f.set_process(false)
	var initial := FileAccess.get_file_as_bytes(GameState.save_path+GameState.PRINT_SUFFIX)
	ep._open_lida()
	_check(not ep._lida and not ep._first and f.snapshot.get_data()==GameState.first_print().get_data(),
			"only the accepted frame")
	for i in 3:
		_action(f)
		_check(f.part==i,"wait for the voice "+str(i))
		_prompt(f)
		_action(f)
	_prompt(f)
	_check(f.part==S.CHOOSE and f.buttons[0].has_focus() and f.reverse>.999,"three options after turning")
	_action(f,&"ui_left")
	_action(f)
	_move(f,3.8)
	_check(f.part==S.WRITE and f.selected==2 and f.progress>.09 and f.room.hands.visible,"wrap to the third line")
	for i in 6:
		_move(f,.77)
		var p := f.room.point
		var tip := Vector3((p.x-600.)*.0002,(400.-p.y)*.0002,p.z*.006)
		_check(tip.distance_to(f.room.hands.tip_position())<.00005,"graphite follows the ink "+str(i))
	_button(f,JOY_BUTTON_X)
	_move(f,3.)
	_check(f.line==665 and f.elapsed<12.,"no speeding through speech")
	_move(f,9.)
	_button(f,JOY_BUTTON_X,false)
	_prompt(f)
	_check(f.part==S.READ and f.buttons[0].has_focus() and GameState.first_inscription()==-1,
			"preview does not save")
	_action(f,&"ui_down")
	_action(f)
	_prompt(f)
	_check(f.part==S.CHOOSE and f.buttons[2].has_focus(),"reconsider the dedication")
	_action(f,&"ui_right")
	_action(f)
	_move(f,26.3)
	_check(f.selected==0 and f.part==S.READ and f.sound.played.size()==6,"the voices do not repeat")
	_action(f)
	_check(f.part==S.MOUNT and f.saved and GameState.first_inscription()==0,"save only on acceptance")
	_prompt(f)
	_action(f)
	_prompt(f)
	_button(f,JOY_BUTTON_X)
	_move(f,2.4)
	_check(f.part==S.BOTH and f.reverse>.999 and f._read.visible and f._actions.visible,"turn the photograph over")
	_action(f)
	_check(not ep._keepsake and ep._advance.has_focus(),"resume the account")
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	for replace in [false,true]:
		entry.pressed.emit()
		f = ep._keepsake
		f.set_process(false)
		_prompt(f)
		_check(f.part==S.BOTH and f.reverse>.999 and f.selected==0 and f.still and f.sound.played.is_empty(),
				"reopen on the signed side")
		_button(f,JOY_BUTTON_X)
		_move(f,2.4)
		_action(f,&"ui_down")
		_action(f)
		_prompt(f)
		f.buttons[1].pressed.emit()
		_move(f,26.3)
		_check(f.part==S.READ and f.selected==1 and f.buttons[0].text.ends_with(f.words.replace)
				and GameState.first_inscription()==0,"explicit consent to replace")
		if replace:
			_action(f)
			_prompt(f)
			_action(f)
			_prompt(f)
			_check(f.reverse<.001 and f.mounted>.999,"remount after an edit")
			_action(f)
		else:
			_button(f,JOY_BUTTON_B)
			_check(f.ended and f.sound.stopped and GameState.first_inscription()==0,"cancel leaves the old note")
	ep._last_plot = 1
	ep._open_keepsake(true)
	f = ep._keepsake
	f.set_process(false)
	_prompt(f)
	_action(f)
	_check(ep._photo!=null and ep._photo.resume_pose and ep._photo.plot==1,"same group under the apple tree")
	_action(ep._photo,&"ui_cancel")
	_check(facts==GameState.last_epilogue and docs==GameState.archive and GameState.run==checkpoint and
			Inventory.items()==items,"leave the campaign and documents alone")
	ep._next_page()
	_check(not entry.visible,"first page only")
	ep.free()
	GameState.load_progress()
	_check(GameState.first_inscription()==1 and initial==FileAccess.get_file_as_bytes(
			GameState.save_path+GameState.PRINT_SUFFIX),"keep the exact PNG and changed note after reload")
	_clean()

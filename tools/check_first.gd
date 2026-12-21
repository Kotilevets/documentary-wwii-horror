extends "res://tools/check_camp.gd"
const Memory := preload("res://src/scenes/epilogue/first.gd")
const B := Memory.Beat
const FRAMES65 := [
	[B.ARRIVE,2.4,"title"],[B.ARRIVE,7.19,"pair"],[B.PRINT,.84,"raise"],
	[B.PRINT,4.27,"old"],[B.ASK,2.7,"ask"],[B.ASK,6.37,"reply"],
	[B.SET,.23,"hold"],[B.SET,1.9,"up"],[B.SET,2.82,"over"],[B.SET,3.98,"touch"],
	[B.SET,4.47,"rest"],[B.SET,5.23,"back"],[B.SET,7.02,"boy"],
	[B.LESSON,3.2,"lesson"],[B.AIM,1.04,"wide"],[B.AIM,2.1,"call"],
	[B.AIM,4.45,"look"],[B.AIM,6.5,"macro"],[B.AIM,9.3,"apple"],
	[B.AIM,12.67,"finder"],[B.PROOF,.92,"raise_print"],[B.PROOF,3.44,"proof"],
	[B.ALBUM,2.86,"album"],[B.ALBUM,7.96,"kept"],[B.ALBUM,9.03,"end"]]


func _test_name() -> String:
	return "FIRST"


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


func _isolate() -> void:
	GameState.save_path = "user://first_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	GameState.reset()
	GameState.settings["graphics_quality"] = 1


func _clean() -> void:
	for suffix in ["",".tmp",".bak",".first.png",".first.png.tmp",".first.png.bak"]:
		if FileAccess.file_exists(GameState.save_path+suffix):
			DirAccess.remove_absolute(GameState.save_path+suffix)


# The dummy renderer has no pixels to read. Exercise the very same crop and
# acceptance workflow there with a deterministic 1920 x 1080 test chart.
func _chart(inverted: bool) -> Image:
	var chart := Image.create(1920,1080,false,Image.FORMAT_RGBA8)
	chart.fill(Color.MAGENTA)
	chart.fill_rect(Memory.Stage.GATE,Color.GREEN if inverted else Color.YELLOW)
	chart.fill_rect(Rect2i(240,60,106,108),Color.BLUE)
	chart.fill_rect(Rect2i(1536,904,144,116),Color.RED)
	return Memory.Stage.develop(chart)


func _take(f: Memory) -> void:
	var real := DisplayServer.get_name()!="headless"
	var original := f.stage.expose() if real else _chart(f.exposures>0)
	if real:
		_mouse_button(f,MOUSE_BUTTON_LEFT)
	else:
		f._review(original)
	_check(f.part==B.PROOF and f.frame_image!=null,"shutter")
	if f.frame_image:
		_check(f.frame_image.get_size()==Vector2i(1200,800) and original.get_data()==f.frame_image.get_data(),
				"uncaptioned viewport matches exposure")
		if real:
			var a := original.get_pixel(452,246)
			_check(a!=original.get_pixel(264,623) and a!=original.get_pixel(851,379),"real scene data")


func _play(walk: bool) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_isolate()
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
	ep._first_button.pressed.emit()
	var f := ep._first
	f.set_process(false)
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var last := -1
	var initial := PackedByteArray()
	for tick in 3640:
		if f.part!=last:
			last = f.part
			print("PART ",last," ",Engine.get_process_frames())
		var frame := roundi(f.elapsed*30.)
		var stick := Vector2.ZERO
		if f.part==B.AIM:
			if f.exposures==0:
				if frame>=78 and frame<158 and frame%8==0:
					_mouse_button(f,MOUSE_BUTTON_WHEEL_UP)
				if frame>=143 and frame<=184:
					stick = Vector2(-.34,-.14)
				if frame in [135,209,329,353]:
					_joy_button(f,JOY_BUTTON_X)
				if frame>=227 and frame<=273:
					stick = Vector2(.075,.12)
				if frame>=236 and frame<259 and frame%10==0:
					_mouse_button(f,MOUSE_BUTTON_WHEEL_DOWN)
				if (walk and frame==355) or frame==389:
					if proof:
						await _hold("actual")
					_take(f)
					if not f.frame_image:
						break
					initial = f.frame_image.get_data()
			else:
				if frame>=29 and frame<99 and frame%10==0:
					_joy_button(f,JOY_BUTTON_LEFT_SHOULDER)
				if frame>=23 and frame<=68:
					stick = Vector2(.57,.03)
				elif frame>=119 and frame<=168:
					stick = Vector2(-.23,-.03)
				if frame==149:
					_joy_button(f,JOY_BUTTON_X)
				if frame==209:
					if proof:
						await _hold("second")
					_take(f)
					_check(f.frame_image!=null and initial!=f.frame_image.get_data(),"retake changes the image")
		elif f.part==B.PROOF:
			if walk and f.exposures==1 and frame==113:
				_action(f,&"ui_down")
			if frame==146:
				_action(f)
		elif f.elapsed>=f.ready_at+1.09:
			if f.part==B.ALBUM:
				break
			_action(f)
		f.advance(1./30.,stick)
		var tag := ""
		for pose: Array in FRAMES65:
			if f.part==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				tag = str(pose[2])
				if f.exposures==1 and f.part==B.AIM or f.exposures==2 and f.part==B.PROOF:
					tag += "2"
		if tag!="":
			print("MARK ",tag," ",Engine.get_process_frames())
			if proof:
				await _hold(tag)
			elif images:
				_save = tag
		if not proof:
			await get_tree().process_frame
	_check(f.part==B.ALBUM and f._actions.visible and f.buttons[0].has_focus() and f.saved,"save the chosen frame")
	_check(f.sound.played==[651,652,653,654,655,656,657,658],"eight voices in order")
	_check(f.exposures==(2 if walk else 1),"exposure count")
	var content := f.frame_image.get_data() if f.frame_image else PackedByteArray()
	if images and f.saved and not Engine.get_write_movie_path().is_empty():
		var file := Engine.get_write_movie_path().get_base_dir().path_join("exposure.png")
		_check(GameState.first_print().save_png(file)==OK,"export actual print")
	_action(f)
	_check(ep._first==null and ep._advance.has_focus(),"return to the reader")
	ep.free()
	GameState.load_progress()
	_check(GameState.has_first_print() and GameState.first_print().get_data()==content,"disk copy matches preview")
	if walk and GameState.has_first_print():
		var menu := preload("res://src/ui/main_menu.tscn").instantiate()
		add_child(menu)
		var book: ArchiveUI = menu._archive
		menu.archive_button.pressed.emit()
		_check(book.is_open and book._showing_first,"open the actual album")
		for i in (9 if proof else 156):
			if i==6 and images:
				_save = "archive"
				print("MARK archive ",Engine.get_process_frames())
			await get_tree().process_frame
		book.close()
		menu.free()
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_clean()


func _wait_prompt(f: Memory) -> void:
	_move(f,maxf(.0,f.ready_at-f.elapsed)+.17)
	_check(f._available() and not f.line,"wait for step "+str(f.part))


func _to_finder(f: Memory) -> void:
	f.set_process(false)
	for i in B.AIM:
		_wait_prompt(f)
		_check(f._cue.visible and f._black.modulate.a<.01 and not f._actions.visible,
				"legible action "+str(i))
		_action(f)
		if f.part==B.SET:
			_move(f,4.27)
			_check(f.put>.65 and f.stage.bird.position.is_equal_approx(Memory.Stage.Pair.PERCH),
					"feet of base on the branch while still held")
	_move(f,.85)
	_check(f.part==B.AIM and f.finder.mode==Memory.Finder.Mode.FINDER and not f.stage.pair._boy.visible,
			"behind the lens")
	_action(f)
	_check(f.exposures==0,"wait for the boy")
	_wait_prompt(f)


func _routes() -> void:
	_isolate()
	var chart := _chart(false)
	_check(chart.get_pixel(4,4)==Color.BLUE and chart.get_pixel(1191,793)==Color.RED and
			chart.get_pixel(953,714)==Color.YELLOW and chart.get_format()==Image.FORMAT_RGB8,"crop from real gate")
	_check(Memory.Stage.develop(null)==null and Memory.Stage.develop(chart)==null,"no fallback for a bad capture")
	var ep := _reader(KNOWN)
	var entry := ep._first_button
	await get_tree().process_frame
	var size_before := ep.size
	for dims: Vector2 in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._lida_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y
				and ep._fiction_note.get_global_rect().position.y>=.0,"fits "+str(dims))
	ep.size = size_before
	var facts := GameState.last_epilogue.duplicate(true)
	var items := Inventory.items().duplicate()
	var checkpoint := GameState.run.duplicate(true)
	var docs := GameState.archive.duplicate()
	entry.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	var f := ep._first
	ep._open_lida()
	_check(f!=null and ep._lida==null and not entry.visible,"only one memory open")
	_to_finder(f)
	_move(f,1.3,Vector2(.9,-.91))
	_check(f.turn.x>.91 and f.turn.y<-.91,"move camera with the stick")
	for i in 12:
		_mouse_button(f,MOUSE_BUTTON_WHEEL_UP)
	_move(f,.97)
	_check(f.zoom>.999 and f.stage.camera.position.z<.55,"actual dolly")
	_joy_button(f,JOY_BUTTON_LEFT_SHOULDER)
	_move(f,.87)
	_check(is_equal_approx(snappedf(f.zoom,.01),.9),"zoom out one notch")
	_mouse_button(f,MOUSE_BUTTON_RIGHT)
	_move(f,.09)
	_check(f.sound.caption=="wood" and f.sound.played.size()==7,"wind-up without replaying speech")
	for y in [-1,1]:
		for x in [-1,1]:
			for z in [0.,.35,.67,1.]:
				f.stage.compose(Vector2(x,y),z)
				var rect := Rect2(Memory.Stage.GATE)
				var cam := f.stage.camera
				var head := cam.unproject_position(Vector3(-.044,1.27,0.))
				var foot := cam.unproject_position(Vector3(0.,1.14,0.))
				_check(rect.has_point(head) and rect.has_point(foot),"inside the view "+str([x,y,z]))
	if DisplayServer.get_name()=="headless":
		_action(f)
		_check(f.part==B.AIM and f._notice==f.words.lost and not GameState.has_first_print(),"no dummy capture")
	f._review(chart)
	_wait_prompt(f)
	_check(f.buttons[0].has_focus() and not GameState.has_first_print(),"preview alone awards nothing")
	_action(f,&"ui_down")
	_action(f)
	_check(f.part==B.AIM and not f.frame_image and not GameState.has_first_print(),"retake without saving")
	_wait_prompt(f)
	f._review(_chart(true))
	_wait_prompt(f)
	_joy_button(f,JOY_BUTTON_B)
	_check(not GameState.has_first_print() and f.ended and f.sound.stopped and ep._advance.has_focus(),
			"cancel a retake at no cost")
	_check(GameState.keep_first_print(chart) and GameState.keep_reunion_photo(1),"start with both pages")
	ep._last_plot = 1
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	GameState.settings["sound_captions"] = true
	ep._open_lida(true)
	var home := ep._lida
	home.set_process(false)
	for i in 21:
		_move(home,maxf(.0,home.ready_at-home.elapsed)+.19)
		if home._actions.visible:
			break
		_action(home)
	_check(home._actions.visible and home.buttons[0].has_focus() and home.buttons[1].text.ends_with(
			Memory.story().entry),"optional trip after the gift")
	_action(home,&"ui_right")
	_action(home)
	f = ep._first
	if f==null:
		_check(false,"Lida route")
		ep.free()
		_clean()
		return
	_check(f.from_photo and home.ended and home.sound.stopped and ep._lida==null and f.still and f._noise.visible,
			"continue with the chosen settings")
	_to_finder(f)
	var proposal := _chart(true)
	for replace in [false,true]:
		f._review(proposal)
		_wait_prompt(f)
		_action(f)
		_move(f,.1)
		_check(f.comparing and f.buttons[0].has_focus() and f._old.visible and f._new.visible
				and GameState.first_print().get_data()==chart.get_data(),"explicit replacement required")
		if replace:
			_action(f,&"ui_right")
		_action(f)
		_wait_prompt(f)
		_check(f.part==B.ALBUM and f.saved==replace and f.frame_image.get_data()==GameState.first_print().get_data()
				and f.frame_image.get_data()==(proposal if replace else chart).get_data(),"chosen picture "+str(replace))
		_action(f)
		_check(ep._photo!=null and ep._photo.resume_pose and ep._photo.plot==1,"back under the same tree")
		_action(ep._photo,&"ui_cancel")
		if not replace:
			ep._open_first(true)
			f = ep._first
			_to_finder(f)
	_check(facts==GameState.last_epilogue and docs==GameState.archive and GameState.run==checkpoint and
			Inventory.items()==items and GameState.reunion_in_meadow(),"no other profile changes")
	ep._next_page()
	_check(not entry.visible,"first page only")
	ep.free()
	GameState.load_progress()
	_check(GameState.has_first_print() and GameState.first_print().get_data()==proposal.get_data()
			and GameState.reunion_in_meadow(),"actual replacement after loading")
	_clean()

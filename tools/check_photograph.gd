extends "res://tools/check_camp.gd"
const Photo := preload("res://src/scenes/epilogue/photograph.gd")
const F := Photo.Beat
const ORDER62 := [4,2,5,0,1,3]
const FRAMES62 := [
	[F.LOG,1.56,"title"],[F.LOG,2.77,"sit"],[F.LOG,5.47,"log"],
	[F.POCKET,1.39,"voice"],[F.POCKET,2.73,"reach"],[F.POCKET,3.54,"pull"],[F.POCKET,5.61,"hold"],
	[F.OLD,.24,"hands"],[F.OLD,2.17,"paper"],[F.OLD,4.78,"photo"],
	[F.FACES,1.06,"list"],[F.MISSING,1.88,"one"],[F.MISSING,5.97,"missing"],
	[F.POSE,.78,"two"],[F.POSE,2.56,"shoulder"],[F.POSE,4.49,"together"],
	[F.POSE,4.84,"flash"],[F.NEW,2.27,"new"],[F.ALBUM,2.18,"kept"],[F.ALBUM,4.12,"end"]]


func _test_name() -> String:
	return "PHOTOGRAPH"


func _click_photo(f: Photo, pos: Vector2) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = f.reader.get_global_transform_with_canvas()*pos
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	f._input(mouse)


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
	ep._photo_button.pressed.emit()
	var f := ep._photo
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
		if f.part==F.FACES and f.elapsed>=f.ready_at+(.86 if f.reader.visited else 1.64):
			var count := f.reader.visited.size()
			if walk and count<6:
				_click_photo(f,f.reader.spots[ORDER62[count]].get_center())
			else:
				_action(f)
		elif f.part!=F.FACES and f.elapsed>=f.ready_at+1.01:
			if f.part==F.ALBUM:
				break
			_action(f)
		elif walk and f.part==F.OLD and f.elapsed>=.77 and f.elapsed<4.77:
			steer = Vector2(.137,-.047)*sin(TAU*(f.elapsed-.77)/4.)
		f.advance(1./30.,steer)
		var tag := ""
		for pose: Array in FRAMES62:
			if f.part==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				tag = str(pose[2])
		if f.part==F.FACES and f.line and roundi(f.speech*30.)==44:
			tag = "face"+str(f.reader.active)
		if tag!="":
			print("MARK ",tag," ",Engine.get_process_frames())
			if proof:
				await _hold(tag)
			elif images:
				_save = tag
		if not proof:
			await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(f.part==F.ALBUM and f._cue.visible,"finish at the album")
	_check(f.reader.visited==(ORDER62 if walk else [0,1,2,3,4,5]),"all six faces")
	var expected := [621]
	for id: int in f.reader.visited:
		expected.append(id+622)
	expected.append_array([628,629])
	_check(f.sound.played==expected and expected.size()==9,"nine voices in order")
	_check(f.plot==int(walk) and f.reader.last_print and GameState.has_reunion_photo(),"photo in the archive")
	_action(f)
	_check(ep._photo==null and ep._advance.has_focus(),"return to the reader")
	ep.free()


func _step_photo(f: Photo) -> void:
	_move(f,maxf(f.ready_at-f.elapsed,.0)+.16)
	_check((f._cue.visible or (f.part==F.MISSING and f._actions.visible and f.buttons[0].has_focus())) and not f.line,"wait for action "+str(f.part))
	_action(f)


func _to_faces(f: Photo) -> void:
	f.set_process(false)
	var card := f.plate.print_card
	_move(f,.61)
	_action(f)
	_check(not card.visible and f.part==F.LOG,"no early advance or print")
	_step_photo(f)
	_move(f,1.66)
	_check(f.line==621 and not card.visible,"first line before the print leaves the pocket")
	_move(f,3.98)
	_check(card.visible and card.transform.is_equal_approx(f.plate.pair.card_pose()),"take the print by the edge")
	_step_photo(f)
	_move(f,4.52)
	var cam := f.plate.camera
	var aperture := cam.get_viewport().get_visible_rect()
	for x in [-.075,.075]:
		for y in [-.05,.05]:
			var p := card.to_global(Vector3(x,y,0.))
			_check(not cam.is_position_behind(p) and aperture.has_point(cam.unproject_position(p)),"paper corner in frame")
	_step_photo(f)
	_move(f,.62)
	_check(f.part==F.FACES and f.reader.visible and f.reader.visited.is_empty(),"fresh old photograph")


func _all_faces(f: Photo) -> void:
	var r := f.reader
	_click_photo(f,Vector2(103.,142.))
	_check(not f.line and r.visited.is_empty(),"click on the forest has no effect")
	_action(f,&"ui_left")
	_check(r.cursor==6,"wrap to the choice to put it down")
	_action(f,&"ui_right")
	for i in 6:
		_check(r.point(r.spots[i].get_center())==i and r.point(r.labels[i].position+Vector2(25,21))==i,
				"face and name "+str(i))
	for id: int in ORDER62:
		if id==4:
			_click_photo(f,r.labels[id].position+Vector2(42.,18.))
		else:
			_click_photo(f,r.spots[id].get_center())
		_move(f,.72)
		_check(f.line==622+id and r.active==id and r._description.text==f.words.people[id].story,
				"correct biography and voice "+str(id))
		_action(f)
		_click_photo(f,r.spots[(id+1)%6].get_center())
		_check(f.line==622+id and r.cursor==id,"do not overlap voices "+str(id))
		_move(f,f.ready_at-f.elapsed+.43)
		_check(r.cursor==id and not f.line and f._cue.visible,"reading time after voice "+str(id))
	_check(r.visited==ORDER62,"all six in the selected order")
	_click_photo(f,r.spots[2].get_center())
	_check(f.line==624 and r.visited.size()==6,"replay without a seventh face")
	_step_photo(f)
	_check(f.part==F.MISSING and not r.visible,"return to the friends")
	_move(f,1.43)
	_check(f.line==628 and f._role.text=="НИКОЛАЙ","the photographer is missing")
	_move(f,4.17)
	_check(f.line==629 and f.plate.pair.reply==.0,"friend answers")
	_step_photo(f)
	_move(f,4.81)
	_check(f.sound.caption=="camera" and f._white.modulate.a>.1,"shutter and exposure")
	_step_photo(f)
	_move(f,1.)
	_check(r.last_print and r._photo.texture==Photo.Sheet.NEW,"new print, no automatic award")


func _back_photo(f: Photo) -> void:
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	f._input(back)


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var found := GameState.archive.duplicate()
	var held := Inventory.items().duplicate()
	var prior := GameState.has_reunion_photo()
	GameState.settings["reduce_motion"] = false
	var ep := _reader(KNOWN)
	var entry := ep._photo_button
	await get_tree().process_frame
	var original := ep.size
	for dims in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._apples_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y,"reader fits "+str(dims))
	ep.size = original
	entry.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	var f := ep._photo
	ep._open_apples()
	_check(f!=null and ep._apples==null and not entry.visible,"one scene open")
	_to_faces(f)
	_all_faces(f)
	_check(prior==GameState.has_reunion_photo(),"player chooses when to keep the picture")
	_back_photo(f)
	_check(f.sound.stopped and ep._photo==null and ep._advance.has_focus() and prior==GameState.has_reunion_photo(),
			"exit before placement with no new record")
	ep._next_page()
	_check(not entry.visible,"first page only")
	ep.free()
	await get_tree().process_frame
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	ep = _reader([])
	ep._last_plot = 1
	ep._last_postscript = 1
	ep._apples_button.pressed.emit()
	var meeting := ep._apples
	meeting.set_process(false)
	for i in 8:
		_move(meeting,meeting.ready_at+.16)
		_action(meeting)
	_move(meeting,meeting.ready_at+.16)
	_check(meeting._actions.visible and meeting.buttons[0].has_focus() and meeting.buttons[1].text.ends_with(Photo.story().entry),
			"optional chapter after two apples")
	_action(meeting,&"ui_down")
	_action(meeting,&"ui_accept")
	_check(meeting.ended and meeting.sound.stopped and ep._apples==null and ep._photo!=null,"stop the previous conversation")
	f = ep._photo
	_check(f.still and f.plot==1 and f.plate.tree.position.is_equal_approx(Vector3(-2.878,0.,4.131)),
			"under the other tree")
	_to_faces(f)
	_action(f,&"ui_left")
	_action(f,&"ui_accept")
	_check(f.part==F.MISSING and f.reader.visited.is_empty(),"can put down the photo without a quota")
	_step_photo(f)
	_move(f,4.82)
	_check(f._white.modulate.a==.0,"reduced motion has no flash")
	_step_photo(f)
	_step_photo(f)
	_check(f.part==F.ALBUM and GameState.has_reunion_photo() and f.added!=prior,"keep the photograph once")
	_step_photo(f)
	_check(f.ended and f.sound.stopped and ep._photo==null and ep._advance.has_focus(),"reader focus and silence")
	await get_tree().process_frame
	ep._photo_button.pressed.emit()
	f = ep._photo
	_to_faces(f)
	_action(f)
	_check(f.line==622,"start with Kolya by default")
	_back_photo(f)
	_check(f.sound.stopped and not f.sound.voice.playing and ep._last_plot==1 and ep._last_postscript==1,
			"cancel mid-sentence without changing the remembered choice")
	ep.free()
	_check(saved==GameState.last_epilogue and held==Inventory.items() and found==GameState.archive,
			"no change to ending, inventory or evidence")
	GameState.settings = settings

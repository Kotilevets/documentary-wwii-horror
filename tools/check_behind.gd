extends "res://tools/check_camp.gd"
const Memory := preload("res://src/scenes/epilogue/behind.gd")
const B := Memory.Beat
const FRAMES63 := [
	[B.FRONT,1.96,"title"],[B.FRONT,7.53,"front"],[B.TURN,.76,"tilt"],
	[B.TURN,1.18,"edge"],[B.TURN,1.64,"lift"],[B.TURN,2.52,"reverse"],
	[B.TURN,4.14,"writing"],[B.TURN,7.98,"compare"],[B.INK,4.94,"ink"],
	[B.PAVEL,1.38,"tripod"],[B.PAVEL,3.54,"pavel"],[B.PAVEL,5.46,"look"],
	[B.PAVEL,8.16,"portrait"],[B.WINGS,.967,"wings"],[B.WINGS,1.41,"bird"],
	[B.WINGS,7.11,"choice"],[B.WINGS,8.88,"release"],[B.WINGS,11.31,"lens"],
	[B.WINGS,13.16,"again"],[B.SHUTTER,.48,"smile"],[B.SHUTTER,3.04,"focus"],
	[B.SHUTTER,4.19,"glass"],[B.SHUTTER,4.44,"iris"],[B.SHUTTER,6.48,"paper"],
	[B.FRIENDS,2.16,"kolya"],[B.FRIENDS,6.26,"gift"],[B.SIGNATURE,4.18,"signature"],
	[B.SIGNATURE,5.08,"end"]]


func _test_name() -> String:
	return "BEHIND"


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
	ep._behind_button.pressed.emit()
	var f := ep._behind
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
		var steer := Vector2.ZERO
		var frame := roundi(f.elapsed*30.)
		if walk and f.part==B.TURN and frame==257:
			_mouse_button(f,MOUSE_BUTTON_RIGHT)
		elif walk and f.part==B.TURN and frame==364:
			_joy_button(f,JOY_BUTTON_X)
		elif walk and f.part==B.TURN and frame<433:
			if frame>70 and frame<190:
				steer = Vector2(.31,-.08)*cos(TAU*(frame-70)/120.)
		elif walk and f.part==B.WINGS and frame<462:
			if frame==223:
				_action(f,&"ui_left")
			if frame==294:
				_mouse_button(f,MOUSE_BUTTON_WHEEL_UP)
			if frame==379:
				_joy_button(f,JOY_BUTTON_X)
		elif f.elapsed>=f.ready_at+1.23:
			if f.part==B.SIGNATURE:
				break
			_action(f)
		f.advance(1./30.,steer)
		var tag := ""
		for pose: Array in FRAMES63:
			if f.part==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				tag = str(pose[2])
		if walk and f.part==B.TURN and roundi(f.elapsed*30.)==342:
			tag = "back_to_front"
		if tag!="":
			print("MARK ",tag," ",Engine.get_process_frames())
			if proof:
				await _hold(tag)
			elif images:
				_save = tag
		if not proof:
			await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(f.part==B.SIGNATURE and f._actions.visible and f.buttons[0].has_focus(),"finish at the signature")
	_check(f.sound.played==[631,632,633,634,635,636,637],"seven voices in order")
	_check(f.plot==int(walk) and old==GameState.has_reunion_photo(),"no change to the album")
	_action(f)
	_check(ep._behind==null and ep._advance.has_focus(),"return to the reader")
	ep.free()


func _next_memory(f: Memory) -> void:
	_move(f,maxf(.0,f.ready_at-f.elapsed)+.28)
	_check(not f.line and (f._cue.visible or (f.part==B.SIGNATURE and f._actions.visible)),"visible prompt "+str(f.part))
	_action(f)


func _front(f: Memory) -> void:
	f.set_process(false)
	var card := f.stage.plate.print_card
	var cam := f.stage.plate.camera
	_move(f,2.4)
	_action(f)
	_check(f.line==631 and f.part==B.FRONT,"wait for the friend before turning")
	_next_memory(f)
	_move(f,1.14)
	_check(f.part==B.TURN and not f._cue.visible and f.reverse,"start turning")
	_move(f,2.)
	_check(f.line==632 and f._role.text=="НИКОЛАЙ","the handwriting is familiar")
	_joy_button(f,JOY_BUTTON_X)
	_check(f.reverse and f._flip_at<1.,"finish speaking before a second flip")
	_move(f,5.)
	var paper := card.global_transform
	_check(paper.basis.z.dot(cam.global_transform.basis.z)<-.95,"reverse faces the camera")
	_check(f._role.text==f.words.message and f._hint.visible,"transcription and controls")
	var ink := (card.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("inscription") as Texture2D
	_check(ink and ink.get_width()==1536 and ink.get_height()==1024,"pencil marks loaded")
	for x in [-.075,.075]:
		for y in [-.05,.05]:
			var p := card.to_global(Vector3(x,y,.0))
			_check(not cam.is_position_behind(p) and cam.get_viewport().get_visible_rect().has_point(
					cam.unproject_position(p)),"paper within frame")
	_mouse_button(f,MOUSE_BUTTON_RIGHT)
	_move(f,2.19)
	_check(not f.reverse and card.global_basis.z.dot(cam.global_basis.z)>.95 and f._role.text=="","right click restores the print")
	_action(f)
	_move(f,2.21)
	_check(f.reverse and f.part==B.TURN,"accept returns to the inscription")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	f._input(key)
	_check(not f.reverse,"space turns the photograph")
	_move(f,2.1)
	_joy_button(f,JOY_BUTTON_X)
	_move(f,2.1)
	_check(f.reverse and f._cue.visible,"X brings back the writing")
	_action(f)
	_move(f,1.63)
	_check(f.line==633 and f.part==B.INK,"the little bird is in the corner")
	_next_memory(f)


func _inside(f: Memory) -> void:
	_move(f,5.25)
	var rig := f.stage
	var cam := rig.plate.camera
	_check(f.line==634 and rig.past.visible and not rig.plate.tree.visible,"only the photographer in the memory")
	_check(rig.man.eyes().x<-.10,"step out from behind the camera")
	_next_memory(f)
	_move(f,1.31)
	_check(f.line==635 and f.detail==1,"look at the carved bird")
	_action(f,&"ui_left")
	_check(f.detail==1,"do not interrupt the joke")
	_move(f,6.)
	_mouse_button(f,MOUSE_BUTTON_WHEEL_UP)
	_move(f,1.28)
	_check(f.detail==0,"look at the shutter release")
	_check(cam.unproject_position(rig.past.to_global(rig.man.release_tip())).distance_to(Vector2(960,540))<37.,
			"shutter release in the centre")
	_action(f,&"ui_left")
	_move(f,1.34)
	_check(f.detail==2,"wrap to the lens")
	var p := rig.past.to_global(Memory.SetPiece.Man.LENS)
	_check(cam.unproject_position(p).distance_to(Vector2(960,540))<37.,"lens in the centre")
	_joy_button(f,JOY_BUTTON_X)
	_move(f,.3)
	_check(f.detail==1 and f.sound.caption=="wood" and not f._cue.visible,"rewind the toy")
	_next_memory(f)
	_move(f,4.43)
	_check(f.part==B.SHUTTER and f.sound.caption=="camera","cable and sound")
	var iris := float(rig._filter.get_shader_parameter("iris"))
	_check(is_zero_approx(iris)==f.still,"omit the iris in reduced motion")
	_move(f,1.42)
	_check(not rig.past.visible and rig.plate.tree.visible and f._black.modulate.a==.0,"back on the old photograph")
	_next_memory(f)
	_move(f,1.57)
	_check(f.line==636 and f.stage.plate.pair.reply>.0,"Nikolai remembers")
	_move(f,4.52)
	_check(f.line==637 and f.stage.plate.pair.reply==.0,"friend tells where the bird went")
	_next_memory(f)
	_move(f,1.)
	_check(f.part==B.SIGNATURE and f._caption.text==f.words.message,"leave the signature legible")
	_next_memory(f)


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var found := GameState.archive.duplicate()
	var held := Inventory.items().duplicate()
	var prior := GameState.has_reunion_photo()
	var run := GameState.run.duplicate(true)
	GameState.settings["reduce_motion"] = false
	var ep := _reader(KNOWN)
	var entry := ep._behind_button
	await get_tree().process_frame
	var original := ep.size
	for dims in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._photo_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y,"fits "+str(dims))
	ep.size = original
	entry.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	var f := ep._behind
	ep._open_photo()
	_check(f!=null and ep._photo==null and not entry.visible and not f.from_photo,"exclusive direct entry")
	_front(f)
	_inside(f)
	_check(f.ended and f.sound.stopped and ep._behind==null and ep._advance.has_focus(),"return to the reader")
	_check(f.sound.played==[631,632,633,634,635,636,637],"all lines once")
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
			Memory.story().entry),"optional memory after naming the missing person")
	_action(photo,&"ui_down")
	_action(photo,&"ui_accept")
	f = ep._behind
	_check(f!=null and f.from_photo and photo.ended and photo.sound.stopped and ep._photo==null,"leave the group before the memory")
	_check(f.still and f.plot==1 and f._noise.visible,"other tree, reduced motion and captions")
	_front(f)
	_inside(f)
	photo = ep._photo
	_check(f.ended and f.sound.stopped and photo!=null and photo.resume_pose,"finish the memory to resume the portrait")
	photo.set_process(false)
	_move(photo,4.82)
	_check(photo.plot==1 and photo._white.modulate.a==.0 and photo.sound.caption=="camera" and
			photo.sound.played.is_empty(),"no flash, repeated voices or wrong plot")
	_action(photo,&"ui_cancel")
	_check(ep._photo==null and ep._advance.has_focus(),"cancel without placing a print")
	ep._behind_button.pressed.emit()
	f = ep._behind
	f.set_process(false)
	_move(f,2.)
	_joy_button(f,JOY_BUTTON_B)
	_check(f.ended and f.sound.stopped and not f.sound.voice.playing and ep._advance.has_focus()
			and ep._last_plot==1 and ep._last_postscript==1,"stop voice and keep choices")
	_check(saved==GameState.last_epilogue and held==Inventory.items() and found==GameState.archive
			and prior==GameState.has_reunion_photo() and run==GameState.run,"campaign, inventory and archive intact")
	ep.free()
	GameState.settings = settings

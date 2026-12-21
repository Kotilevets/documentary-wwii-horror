extends "res://tools/check_camp.gd"
const Seeds := preload("res://src/scenes/epilogue/seeds.gd")
const SendOff := preload("res://src/scenes/epilogue/farewell.gd")
const B := SendOff.Beat
const FRAMES56 := [[B.NEWS,2.1,"cart"],[B.NEWS,6.51,"mother"],[B.NEWS,11.86,"family"],
		[B.NEWS,15.46,"bag"],[B.SHAWL,1.66,"fold"],[B.SHAWL,2.36,"inside"],[B.SHAWL,4.2,"girl"],
		[B.CUP,1.54,"cup"],[B.CUP,2.4,"lower"],[B.TIE,1.39,"pull"],[B.TIE,2.83,"tie"],
		[B.TIE,3.54,"closed"],[B.TIE,4.32,"boy"],[B.OPEN,1.51,"pocket"],[B.OPEN,2.78,"lift"],
		[B.OPEN,4.97,"feather"],[B.CHOICE,1.76,"choice"],[B.GIVE,.62,"offer"],[B.GIVE,1.36,"give"],
		[B.GIVE,2.27,"hands"],[B.GIVE,4.18,"receive"],[B.KEEP,1.72,"keep"],[B.KEEP,5.63,"whistle"],
		[B.PROMISE,1.62,"seeds"],[B.PROMISE,5.62,"pledge"],[B.PROMISE,11.51,"rain"],
		[B.PROMISE,15.64,"thanks"],[B.LEAVE,.98,"rise"],[B.LEAVE,1.75,"up"],[B.LEAVE,2.76,"wave"],
		[B.LEAVE,4.87,"steps"],[B.LEAVE,6.09,"side"],[B.LEAVE,7.94,"back"],
		[B.LEAVE,10.22,"road"],[B.EMPTY,1.63,"bench"],[B.MARKER,2.6,"marker"]]


func _test_name() -> String:
	return "FAREWELL"


func _play(walk: bool) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--low"):
		GameState.settings["graphics_quality"] = 0
		GameState.settings["reduce_motion"] = true
		GameState.settings["sound_captions"] = true
	var ep := _reader(["Route"] if walk else KNOWN)
	var proof := args.has("--proof") and DisplayServer.get_name()!="headless"
	if proof:
		await _hold("reader")
	ep._farewell_button.pressed.emit()
	var f := ep._camp
	f.set_process(false)
	if proof:
		await _angles(f,walk)
		f.finish()
	else:
		await _farewell(f,walk)
	_check(ep._camp==null and ep._advance.has_focus(),"return to the reader")
	ep.free()


func _angles(f: Seeds, walk: bool) -> void:
	var a := f.goodbye
	for pose: Array in FRAMES56:
		if pose[0]==(B.GIVE if walk else B.KEEP):
			continue
		if a.beat!=pose[0]:
			match a.beat:
				B.CHOICE: f.answer(int(walk))
				B.OPEN: _move(f,f.ready_at-f.elapsed+.1)
				B.LEAVE: _move(f,11.5-f.elapsed)
				_:
					_move(f,maxf(0.,f.ready_at-f.elapsed)+.1)
					_action(f)
		_move(f,maxf(0.,pose[1]-f.elapsed))
		_check(a.beat==pose[0],"pose "+pose[2])
		await _hold(pose[2])


func _farewell(f: Seeds, walk: bool) -> void:
	var stills := OS.get_cmdline_user_args().has("--stills") and DisplayServer.get_name()!="headless"
	var a := f.goodbye
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var seen := 0
	var last := -1
	for i in 4020:
		if a.beat==B.CHOICE:
			if walk and f.elapsed>=.88 and f.buttons[0].has_focus():
				_action(f,&"ui_down")
			if f.elapsed>=2.61:
				_action(f)
		elif (f._cue.visible or f._actions.visible) and f.elapsed>=f.ready_at+1.12:
			if a.beat==B.MARKER:
				break
			_action(f)
		f.advance(1./30.,Vector2.ZERO)
		if a.beat!=last:
			last = a.beat
			print("PART ",last," ",Engine.get_process_frames())
		if f.line and f.line!=seen and f.speech>.64:
			seen = f.line
			print("LINE ",seen," ",Engine.get_process_frames())
		for pose: Array in FRAMES56:
			if a.beat==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				print("MARK ",pose[2]," ",Engine.get_process_frames())
				if stills:
					_save = pose[2]
		await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	var expected := range(301,313)+(range(316,318) if walk else range(313,316))+range(318,324)
	_check(f.sound.played==expected,"all lines in order for one path")
	_check(a.decision==int(walk) and a.beat==B.MARKER and f._actions.visible
			and f.buttons[0].text.ends_with(a.text.finish),"return when ready")
	_check(a.gift.satchel.count("feather_float")==int(walk) and a.delivered!=walk,"one owner of the quill")
	_check(not a.actor.child.visible and not a.pack.visible and a.bed.visible,"only the marked bed remains")
	_action(f)


func _wait_at(f: Seeds, beat: int) -> void:
	_move(f,maxf(0.,f.ready_at-f.elapsed)+.17)
	var prompt := f._actions.visible and f.buttons[0].has_focus() if beat==B.MARKER else (
			f._cue.visible and not f._cue.text.is_empty())
	_check(f.goodbye.beat==beat and prompt and f._caption.text.is_empty(),"hold until action "+str(beat))


func _finish_beat(f: Seeds, beat: int) -> void:
	_wait_at(f,beat)
	_action(f)


func _in_view(f: Seeds, p: Vector3) -> bool:
	var lens := f.world.camera
	return not lens.is_position_behind(p) and Rect2(Vector2.ZERO,Vector2(
			lens.get_viewport().size)).has_point(lens.unproject_position(p))


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var held := Inventory.items().duplicate()
	var ep := _reader(KNOWN)
	var link := ep._farewell_button
	var previous := ep._seeds_button
	await get_tree().process_frame
	var facts := ep.replay_facts.duplicate(true)
	_check(link.visible and link.position.y>previous.position.y+previous.get_minimum_size().y and (
			link.position.y+link.get_minimum_size().y<=1080),"departure fits under seeds")
	var original := ep.size
	for dims in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var notes := ep._line.get_global_rect()
		var next := ep._advance.get_global_rect()
		var last := link.get_global_rect()
		_check(notes.end.y<next.position.y and last.end.y<=dims.y and absf(
				notes.get_center().x-next.position.x-260.)<1.,"passage and controls at "+str(dims))
	ep.size = original
	ep._open_courier()
	ep._open_camp(false,false,true)
	_check(ep._camp==null and not link.visible,"no departure during another scene")
	ep._courier.finish()
	GameState.settings["sound_captions"] = true
	link.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	var f := ep._camp
	f.set_process(false)
	var a := f.goodbye
	var satchel := a.gift.satchel
	var boy := a.actor.child
	var mother := f.world.family.mother
	_check(f.send_off and f.planted and f.plot==0 and a.bed._stake.visible,"standalone entry at the lamp")
	_check(a.beat==B.NEWS and not f.bowl.visible and f._chapter.visible,"the family has finished eating")
	_check(satchel.count("feather_float")==1 and satchel.items().front().mesh==a.gift.quill.mesh,
			"the quill on screen belongs to this satchel")
	_check(a.cart or not SendOff.Yard.Studies.enabled() or not ResourceLoader.exists(
			"res://assets/models/dust/cart.glb"),"cart or stock view")
	for row: Dictionary in a.text.lines:
		var clip := Sfx.stream_for(row.clip)
		_check(clip!=null and absf(clip.get_length()-row.seconds)<.053
				and absf(row.levels.size()-row.seconds*20.)<=1.05,"speech envelope "+row.clip)
	_move(f,1.44)
	_action(f)
	_check(a.beat==B.NEWS and f.line==301 and f._caption.text==a.text.lines[0].text
			and f._noise.text==a.text.wheel,"hear the messenger and the wheels")
	_wait_at(f,B.NEWS)
	_check(f._cue.text==a.text.tasks[0] and a.pack._shawl.visible and a.pack._cup.visible,"things ready on bench")
	var scarf := a.pack._shawl.position
	_action(f)
	_move(f,1.59)
	_action(f)
	_check(a.beat==B.SHAWL and a.pack._shawl.position.y>scarf.y+.2 and a.pack._mirror.visible,
			"both hands lift the shawl, no skipped step")
	_finish_beat(f,B.SHAWL)
	_move(f,1.63)
	_check(a.pack._cup.position.y>.27 and _in_view(f,a.pack._cup.global_position),"cup in frame above bag")
	_finish_beat(f,B.CUP)
	_move(f,1.83)
	_check(a.pack._mirror.visible and a.pack._right.wrist.visible,"tug both cords")
	_wait_at(f,B.TIE)
	_check(not a.pack._shawl.visible and not a.pack._cup.visible and not a.pack._mirror.visible
			and a.pack._last_tie==1.,"packed once")
	_action(f)
	_move(f,1.62)
	_check(a.pack._on_back and a.pack.global_transform.is_equal_approx(
			boy._body.global_transform*SendOff.Pack.ON_BACK),"the boy wears the very same bag")
	_check(a.gift.pocket.visible and not a.gift.arm.visible and a.gift.quill.position.is_equal_approx(a.gift.rest()),
			"personal item starts inside another bag")
	_move(f,3.8)
	for tip in [-.201,.203]:
		_check(_in_view(f,a.gift.quill.to_global(Vector3.UP*tip)),"quill tip in frame")
	_move(f,14.,Vector2.UP)
	_check(a.beat==B.CHOICE and f._actions.visible and a.decision==-1 and f.buttons[0].has_focus(),
			"no timeout or inherited choice")
	_action(f,&"ui_down")
	_check(f.buttons[0].text==a.text.answers[0] and f.buttons[1].text.ends_with(a.text.answers[1]),
			"new labels survive focus")
	_action(f,&"ui_up")
	_action(f,&"ui_accept")
	f.answer(1)
	_move(f,.91)
	_check(a.beat==B.GIVE and a.decision==0 and satchel.count("feather_float")==1
			and not a.delivered,"keep the quill until the mittens meet")
	_move(f,.56)
	_check(a.delivered and satchel.count("feather_float")==0 and a.gift.arm.visible,"handover, one owner")
	_move(f,1.0)
	_check(not a.gift.arm.visible and a.gift.quill.visible and not boy.toy.visible,"only the child holds the float")
	for palm in boy._palms:
		_check(a.gift.quill.global_position.distance_to(palm.global_position)<.157,"near a mitten")
	_finish_beat(f,B.GIVE)
	_move(f,5.2)
	_check(f.line==319 and _in_view(f,f.bed.to_global(Vector3(.14,.29,-.12))),"the promise and the chosen site")
	_finish_beat(f,B.PROMISE)
	var home := mother._head.global_position
	_move(f,2.77)
	_check(f.line==323 and mother._wave.is_visible_in_tree() and mother._head.global_position.y>home.y+.32,
			"stand up with the little girl and wave")
	_move(f,6.3)
	_check(boy.position.z>6. and a.pack._on_back and a.foot>12,"walk away together")
	_check(a.gift.quill.global_position.distance_to(boy._body.global_position)<.45,"the present goes with him")
	_move(f,1.69)
	_check(boy.position.x< -1. and mother._travellers.rotation.y< -1.,"turn to the waiting cart")
	_move(f,4.31)
	_check(a.beat==B.EMPTY and not boy.visible and not mother._body.visible and not mother._skirt.visible
			and not a.gift.visible and not a.pack.visible and mother.visible,"an empty bench")
	_action(f)
	_move(f,1.24)
	_check(a.beat==B.MARKER and f._noise.text==a.text.river,"birds from the fishing memory")
	_finish_beat(f,B.MARKER)
	_check(f.ended and f.sound.stopped and ep._camp==null and ep._advance.has_focus(),"return through the last action")
	_check(facts==ep.replay_facts and saved==GameState.last_epilogue and held==Inventory.items(),
			"no change to evidence, global inventory or save")
	ep.free()
	await get_tree().process_frame
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	await _from_seeds()
	await _cancels()
	GameState.settings = settings


func _from_seeds() -> void:
	var ep := _reader([])
	ep._seeds_button.pressed.emit()
	var f := ep._camp
	f.set_process(false)
	_move(f,24.)
	f.buttons[1].pressed.emit()
	var patch := f.bed
	var child := f.world.family.boy
	for i in 6:
		_move(f,maxf(.1,f.ready_at-f.elapsed+.15))
		_action(f)
	_move(f,1.6)
	_check(f.planted and f.plot==1 and f._cue.text==f.invitation and f.goodbye==null,
			"offer a farewell after planting by the linen")
	_action(f)
	var a := f.goodbye
	_check(a!=null and a.bed==patch and child==a.actor.child and f.still,"same family and marked bed in low motion")
	if a==null:
		ep.free()
		return
	for stage in [B.NEWS,B.SHAWL,B.CUP,B.TIE]:
		_finish_beat(f,stage)
	_move(f,13.)
	f.buttons[1].pressed.emit()
	_move(f,2.71)
	_check(a.beat==B.KEEP and a.gift.quill.position.is_equal_approx(a.gift.rest())
			and not a.delivered and a.gift.satchel.count("feather_float")==1,"return the keepsake to its owner")
	_finish_beat(f,B.KEEP)
	_move(f,5.33)
	_check(_in_view(f,patch.to_global(Vector3(.14,.27,-.12))) and f.plot==1,"look at the same marker, not the lamp")
	_finish_beat(f,B.PROMISE)
	_move(f,4.12)
	_check(child.toy.visible and not a.gift.visible,"the boy has the whistle")
	_move(f,11.)
	_finish_beat(f,B.EMPTY)
	_move(f,1.17)
	_check(f._noise.text==f.words.flute and f.sound.played.slice(-20)==range(301,313)+range(316,324),
			"alternate ending with the whistle")
	_finish_beat(f,B.MARKER)
	ep._next_page()
	_check(not ep._farewell_button.visible,"only on the first page")
	ep.free()
	await get_tree().process_frame


func _cancels() -> void:
	var ep := _reader(["Route"])
	for stop in [B.NEWS,B.SHAWL,B.CHOICE,B.GIVE,B.LEAVE]:
		ep._farewell_button.pressed.emit()
		var f := ep._camp
		f.set_process(false)
		var a := f.goodbye
		_check(a.gift.satchel.count("feather_float")==1 and a.decision==-1,"fresh satchel")
		for stage in [B.NEWS,B.SHAWL,B.CUP,B.TIE]:
			if a.beat==stop:
				break
			_move(f,f.ready_at+.1)
			_action(f)
		if a.beat==B.OPEN:
			_move(f,12.)
			if stop!=B.CHOICE:
				_action(f)
		if stop==B.LEAVE:
			_finish_beat(f,B.GIVE)
			_finish_beat(f,B.PROMISE)
		_move(f,1.52)
		_check(a.beat==stop,"arrive before cancel "+str(stop))
		var back := InputEventJoypadButton.new()
		back.button_index = JOY_BUTTON_B
		back.pressed = true
		f._input(back)
		_check(f.ended and f.sound.stopped and not f.sound.voice.playing and ep._advance.has_focus()
				and ep._camp==null,"gamepad exit "+str(stop))
		await get_tree().process_frame
	ep.free()

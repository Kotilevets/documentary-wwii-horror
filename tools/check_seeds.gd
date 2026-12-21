extends "res://tools/check_camp.gd"
const Seeds := preload("res://src/scenes/epilogue/seeds.gd")
const P := Seeds.Part
const SCENES := [[P.POCKET,1.96,"boy"],[P.POCKET,5.75,"pips"],[P.POCKET,12.41,"pocket"],
		[P.PICK,1.65,"choose"],[P.PATH,.92,"first"],[P.PATH,2.13,"walk"],[P.PATH,4.78,"trail"],
		[P.PATH,6.31,"turn"],[P.PATH,8.52,"site"],[P.DIG,1.1,"dig"],[P.DIG,1.54,"chip"],
		[P.DIG,2.26,"dig2"],[P.DIG,4.68,"hole"],[P.SOW,1.16,"palm"],[P.SOW,1.85,"one"],
		[P.SOW,2.4,"two"],[P.SOW,3.04,"three"],[P.SOW,4.72,"sown"],[P.COVER,1.53,"cover"],
		[P.WATER,1.1,"cup"],[P.WATER,2.32,"stream"],[P.WATER,3.46,"wet"],[P.WATER,5.04,"boy2"],
		[P.MARK,1.48,"twig"],[P.MARK,2.22,"knot"],[P.MARK,3.65,"marked"],
		[P.MARK,5.31,"leave"],[P.MARK,10.97,"promise"]]


func _test_name() -> String:
	return "SEEDS"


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
	ep._seeds_button.pressed.emit()
	var f := ep._camp
	f.set_process(false)
	if proof:
		await _angles(f,walk)
	else:
		await _plant(f,walk)
	f.finish()
	_check(ep._camp==null and ep._advance.has_focus(),"return to the reader")
	ep.free()


func _angles(f: Seeds, walk: bool) -> void:
	for pose: Array in SCENES:
		if f.part!=pose[0]:
			if f.part==P.PICK:
				f.answer(int(walk))
			elif f.part!=P.POCKET:
				_move(f,maxf(0.,f.ready_at-f.elapsed)+.1)
				f.interact()
			else:
				_move(f,15.)
		_move(f,maxf(0.,pose[1]-f.elapsed))
		_check(f.part==pose[0],"pose "+pose[2])
		await _hold(pose[2])
	_wait_for_action(f,P.MARK)
	_action(f)
	_move(f,1.58)
	f.walking = Vector2(f.bed.position.x,f.bed.position.z-1.3)
	f.yaw = PI
	f.pitch = -.71
	_move(f,.46)
	await _hold("again")
	_action(f)
	_move(f,.92)
	await _hold("visit")


func _plant(f: Seeds, walk: bool) -> void:
	var stills := OS.get_cmdline_user_args().has("--stills") and DisplayServer.get_name()!="headless"
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var seen := 0
	var last := -1
	for i in 3200:
		if f.part==P.PICK:
			if walk and f.elapsed>=.88 and f.buttons[0].has_focus():
				_action(f,&"ui_down")
			if f.elapsed>=2.61:
				_action(f)
		elif f.part>=P.PATH and f.elapsed>=f.ready_at+1.24:
			if f.part==P.MARK:
				break
			_action(f)
		f.advance(1./30.,Vector2.ZERO)
		if f.part!=last:
			last = f.part
			print("PART ",last," ",Engine.get_process_frames())
		if f.line and f.line!=seen and f.speech>.64:
			seen = f.line
			print("LINE ",seen," ",Engine.get_process_frames())
		for pose: Array in SCENES:
			if f.part==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				print("MARK ",pose[2]," ",Engine.get_process_frames())
				if stills:
					_save = pose[2]
		await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	var expected := range(201,219)
	expected.erase(207 if walk else 208)
	_check(f.sound.played==expected,"all lines in order for one path")
	_check(f.plot==int(walk) and f._cue.text==f.tale.prompts[5],"return when ready")
	_action(f)
	_move(f,1.69)
	_check(f.planted and f.part==P.CAMP,"back by the bench")
	_check(f.bed.visible and not f.hands.visible and f.bundle.child.toy.visible,"only the marked bed remains")


func _wait_for_action(f: Seeds, stage: int) -> void:
	_move(f,maxf(0.,f.ready_at-f.elapsed)+.17)
	_check(f.part==stage and f._cue.visible and f._cue.text==f.tale.prompts[stage-P.PATH],
			"wait for a separate action "+str(stage))


func _on_screen(f: Seeds, p: Vector3) -> bool:
	var lens := f.world.camera
	return not lens.is_position_behind(p) and Rect2(Vector2.ZERO,Vector2(
			lens.get_viewport().size)).has_point(lens.unproject_position(p))


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var ep := _reader(KNOWN)
	var link := ep._seeds_button
	var facts := ep.replay_facts.duplicate(true)
	var prev := ep._porridge_button
	_check(link.visible and link.position.y>prev.position.y+prev.get_minimum_size().y and (
			link.position.y+link.get_minimum_size().y<=1080),"seeds fit under porridge")
	ep._open_courier()
	ep._open_camp(false,true)
	_check(ep._camp==null and not link.visible,"no planting under the courier")
	ep._courier.finish()
	GameState.settings["sound_captions"] = true
	link.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	var f := ep._camp
	f.set_process(false)
	var boy := f.world.family.boy
	var origin := boy.global_transform
	_check(f.part==P.POCKET and f.step==f.Step.DONE and f.world.family.served,
			"direct entry starts after breakfast")
	for row: Dictionary in f.tale.lines:
		var clip := Sfx.stream_for(row.clip)
		_check(clip!=null and absf(clip.get_length()-row.seconds)<.053
				and absf(row.levels.size()-row.seconds*20.)<=1.05,"speech envelope "+row.clip)
	_move(f,2.01)
	_action(f)
	_check(f.line==201 and f._caption.text==f.tale.lines[0].text
			and f.sound.voice.stream==Sfx.stream_for("seeds_01"),"button cannot interrupt introduction")
	_move(f,3.54)
	_check(f.bundle.visible and not boy.toy.visible and f.bundle.pips.get_child_count()==3,"three on cloth")
	for pip: Node3D in f.bundle.pips.get_children():
		_check(_on_screen(f,pip.global_position),"pip in frame")
	_move(f,19.)
	var old := f.walking
	_move(f,6.,Vector2.UP)
	_check(f.part==P.PICK and f._actions.visible and f.plot==-1 and f.walking==old,
			"no timeout or movement during choice")
	_check(f.buttons[0].has_focus() and f.buttons[0].text.ends_with(f.tale.places[0]),"lantern label on focus")
	_action(f,&"ui_down")
	_check(f.buttons[0].text==f.tale.places[0] and f.buttons[1].text.ends_with(f.tale.places[1]),
			"focus change keeps both new labels")
	_action(f,&"ui_accept")
	f.answer(0)
	_check(f.plot==1 and not f._actions.visible and f.bed.position==f.Clearing.BEDS[1],
			"linen choice locked")
	_move(f,3.19)
	_check(f.part==P.PATH and boy.global_position.distance_to(origin.origin)>2. and (
			absf(boy.knees[0].rotation.x)>.12),"walking in boots")
	_wait_for_action(f,P.PATH)
	_check(boy.global_position.distance_to(f.bundle.destination)<.001 and f.sound.played==[
			201,202,203,204,205,206,208,209],"arrival at the chosen wall")
	_action(f)
	_move(f,1.08)
	_action(f)
	_check(f.part==P.DIG and f.hands._chip.is_visible_in_tree() and f._noise.text==f.tale.dirt,
			"digging, caption and locked hands")
	_wait_for_action(f,P.DIG)
	var work: Vector3 = f.bed._soil.get_shader_parameter("work")
	_check(work.x>.99 and work.y>.99 and work.z<.01,"empty hole and soil beside it")
	_action(f)
	for count in 4:
		_move(f,maxf(0.,1.18+count*.618-f.elapsed))
		var in_hand := 0
		var falling := 0
		for i in 3:
			in_hand += int(f.hands._pips[i].is_visible_in_tree())
			falling += int(f.bed._seeds[i].is_visible_in_tree())
		_check(falling==count and in_hand+falling==3,"exactly three pips during count "+str(count))
	_wait_for_action(f,P.SOW)
	_action(f)
	_move(f,1.66)
	_check(f.hands._mirror.is_visible_in_tree() and f._noise.text==f.tale.cover,"left palm and loose earth")
	_wait_for_action(f,P.COVER)
	work = f.bed._soil.get_shader_parameter("work")
	_check(not f.bed._seeds[2].visible and work.x<.01 and work.z>.99,"soil covers the seeds")
	_action(f)
	_move(f,2.11)
	_check(f.hands._cup.is_visible_in_tree() and f.hands._jet.is_visible_in_tree() and
			f.bed._drops.visible and f._noise.text==f.tale.water,"cup, stream, drops and caption")
	_wait_for_action(f,P.WATER)
	_check(not f.hands.visible and float(f.bed._soil.get_shader_parameter("water"))>.99,"water soaked in")
	_action(f)
	_move(f,2.48)
	_check(f.bed._stake.visible and _on_screen(f,f.bed.to_global(Vector3(.14,.338,-.12))),
			"top of stake in shot")
	_wait_for_action(f,P.MARK)
	_check(f.sound.played.slice(-3)==[216,217,218],"last exchange")
	_action(f)
	_move(f,1.68)
	_check(f.part==P.CAMP and f.planted and boy.global_transform.is_equal_approx(origin)
			and boy.toy.visible and not f.bundle.visible,"family together again")
	_check(f.bowl.global_position.distance_to(f.world.family.serving_place())<.001,"breakfast stays with family")
	var p := f.bed.position
	f.walking = Vector2(p.x,p.z-1.)
	f.yaw = PI
	_move(f,.12)
	_check(f._cue.text==f.tale.visit,"find the marker")
	_check(f._limit(Vector2(p.x,p.z)).distance_to(Vector2(p.x,p.z))>.46,"no trampling the marked soil")
	var old_pos := f.walking
	_action(f)
	_move(f,1.1)
	_check(f.part==P.VISIT and f._cue.text==f.tale.stand and not f.hands.visible,"inspect without replanting")
	_action(f)
	_check(f.part==P.CAMP and f.walking==old_pos and f.planted,"stand in the same place")
	_action(f,&"ui_cancel")
	_check(f.sound.stopped and ep._camp==null and link.visible and ep._advance.has_focus(),
			"return to the reader")
	_check(ep.replay_facts==facts and GameState.last_epilogue==saved,"no new evidence")
	ep.free()
	await get_tree().process_frame
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	await _from_breakfast()
	await _cancel()
	GameState.settings = settings


func _from_breakfast() -> void:
	var ep := _reader([])
	ep._porridge_button.pressed.emit()
	var f := ep._camp
	f.set_process(false)
	for sec in [9.,3.,7.,16.,24.]:
		_move(f,sec)
		_action(f)
	_move(f,23.)
	_action(f)
	_move(f,1.32)
	_check(f.answered==0 and f._cue.visible and f._cue.text==f.tale.invite,"from apple memory to the invitation")
	var child := f.world.family.boy
	_action(f)
	_move(f,23.)
	_check(f.part==P.PICK and f.bundle.child==child and f.still,"same child and clearing with reduced motion")
	f.buttons[0].pressed.emit()
	_move(f,13.)
	_check(f.plot==0 and f.part==P.PATH and f.sound.played.slice(-2)==[207,209],"choose lantern by button")
	for i in 4:
		_action(f)
		if i<3:
			_move(f,9.)
	_move(f,2.14)
	_check(f.part==P.WATER and f._noise.visible and f._noise.text==f.tale.water
			and not f.bed._drops.visible,"caption and no splashes in low motion")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	f._input(back)
	_check(f.ended and f.sound.stopped and ep._line.visible,"exit mid-pour")
	ep._next_page()
	_check(not ep._seeds_button.visible,"only on the opening page")
	ep.free()
	await get_tree().process_frame


func _cancel() -> void:
	var ep := _reader(["Route"])
	for stop in [P.POCKET,P.PICK,P.PATH,P.MARK]:
		ep._seeds_button.pressed.emit()
		var f := ep._camp
		f.set_process(false)
		_check(not f.planted and f.plot<0 and f.bed==null,"clean replay")
		if stop!=P.POCKET:
			_move(f,23.)
		if stop>=P.PATH:
			_action(f)
			_move(f,1.87)
		if stop==P.MARK:
			for i in 5:
				_move(f,f.ready_at+.29)
				_action(f)
			_move(f,1.76)
		_check(f.part==stop,"arrive before cancel "+str(stop))
		_action(f,&"ui_cancel")
		_check(ep._camp==null and f.sound.stopped and not f.sound.voice.playing and ep._advance.has_focus(),
				"cancel in state "+str(stop))
		await get_tree().process_frame
	ep.free()

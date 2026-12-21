extends "res://tools/check_camp.gd"
const Seeds := preload("res://src/scenes/epilogue/seeds.gd")
const Rain := preload("res://src/scenes/epilogue/first_rain.gd")
const B := Rain.Beat
const RAIN_FRAMES := [[B.WAKE,1.88,"coat"],[B.WAKE,3.22,"rise"],[B.WAKE,4.49,"cup"],[B.WAKE,7.65,"lamp"],
	[B.LIFT,.76,"reach"],[B.LIFT,1.23,"grip"],[B.LIFT,2.82,"lift"],[B.PORCH,1.34,"sill"],
	[B.PORCH,2.28,"flash"],[B.PORCH,4.94,"puddle"],[B.PORCH,7.56,"clearing"],
	[B.PORCH,9.91,"path"],[B.PATH,1.27,"step"],[B.PATH,2.77,"turn"],[B.PATH,4.32,"walk"],
	[B.LOWER,.97,"crouch"],[B.LOWER,1.66,"side"],[B.LOWER,2.42,"set"],[B.LOWER,3.12,"wet"],[B.LOWER,4.74,"flood"],
	[B.DRAIN,1.46,"dig"],[B.DRAIN,2.86,"trench"],[B.DRAIN,4.56,"drain"],
	[B.BANK,1.81,"earth"],[B.BANK,2.91,"press"],[B.BANK,4.53,"bank"],
	[B.RIBBON,1.54,"stick"],[B.RIBBON,2.86,"ribbon"],[B.RIBBON,4.57,"knot"],
	[B.ECHO,2.91,"bench"],[B.ECHO,6.03,"promise"],[B.ECHO,10.6,"last"]]


func _test_name() -> String:
	return "RAIN"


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
	if walk:
		ep._last_plot = 1
	ep._rain_button.pressed.emit()
	var f := ep._camp
	f.set_process(false)
	var a := f.rain
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	var last := -1
	var count := 0
	for tick in 2970:
		if a.beat!=last:
			last = a.beat
			print("PART ",last," ",Engine.get_process_frames())
		if a.beat==B.PATH:
			if not a.directed and a.nearby():
				count += 1
				if count>=34:
					_action(f)
		elif f.elapsed>=f.ready_at+1.31:
			if a.beat==B.ECHO:
				break
			_action(f)
		f.advance(1./30.,Vector2.ZERO)
		for pose: Array in RAIN_FRAMES:
			if a.beat==pose[0] and roundi(f.elapsed*30.)==roundi(pose[1]*30.):
				print("MARK ",pose[2]," ",Engine.get_process_frames())
				if proof:
					await _hold(pose[2])
				elif images:
					_save = pose[2]
		if not proof:
			await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(a.beat==B.ECHO and f._actions.visible and f.buttons[0].has_focus(),"the night ends at the marker")
	_check(f.sound.played==[320,321],"the two voices are remembered")
	_check(f.plot==int(walk) and a.bed==f.bed,"same patch")
	_action(f)
	_check(ep._camp==null and ep._advance.has_focus(),"return to the reader")
	ep.free()


func _wait_prompt(f: Seeds, beat: int) -> void:
	_move(f,maxf(0.,f.ready_at-f.elapsed)+.23)
	var prompt: bool = f._actions.visible and f.buttons[0].text.ends_with(f.rain.text.prompts[beat]) if beat==B.ECHO else (
			f._cue.visible and f._cue.text==f.rain.text.prompts[beat])
	_check(f.rain.beat==beat and prompt and f._caption.text.is_empty(),"wait for action "+str(beat))


func _journey(f: Seeds, first: bool) -> void:
	f.set_process(false)
	var a := f.rain
	var n := a.night
	var lamp := n.lamp
	var soil := f.bed
	var knot := soil.get_node("Marker") as Node3D
	var low := f.still
	_check(a.beat==B.WAKE and n.inside.visible and not n.outside.visible and lamp.get_parent()==n.room,
			"wake in the shelter")
	_check(not f.sound.wind.playing and not f.sound.fire.playing and not f.world.family.boy.visible,
			"no daytime loops or child in the rain")
	_check(f._chapter.get_child(1).text==a.text.entry and f._chapter.get_child(0).text==a.text.where,
			"night heading in both entries")
	for player: AudioStreamPlayer in a.audio._tracks.values():
		_check(player.bus==Sfx.WORLD_BUS and player.stream!=null,"world audio "+str(player.stream.get_length()))
	_move(f,2.59)
	_action(f)
	_check(a.beat==B.WAKE and f._noise.text==a.text.thunder and f.sound.caption=="thunder","thunder over the roof")
	_move(f,1.87)
	_check(a.beat==B.WAKE and f._noise.text==a.text.drop and n.room.ripples[0].visible!=low,
			"drops reach the cup")
	_wait_prompt(f,B.WAKE)
	_action(f,&"ui_accept")
	_move(f,1.62)
	_check(lamp.handle.visible and lamp.position.y>Rain.Night.TABLE.y+.02,"take the lantern by its bail")
	_wait_prompt(f,B.LIFT)
	_action(f)
	_move(f,1.52)
	_check(n.outside.visible and not n.inside.visible and lamp.get_parent()==f.world,"carry the very same light outside")
	_check(n.air.fog_enabled and n.moon.light_energy<.8 and a.intensity>.8,"rain and moonlight")
	_check(n.storm.get_node("Rain").visible!=low and n.storm.get_node("Spray").visible!=low,
			"rain and spray follow motion setting")
	_check(not f.world.has_node("Cart") or not f.world.get_node("Cart").visible,"the cart is gone")
	_check(n.storm.lantern==lamp.source and not f.world.family.mother._body.visible,"no family, moving light")
	var start := f.walking
	_move(f,1.13,Vector2.UP)
	_check(f.walking==start and a.beat==B.PORCH,"no input leaks through door cut")
	_wait_prompt(f,B.PORCH)
	if first:
		_action(f)
		_move(f,.81)
		_check(a.directed and a.beat==B.PATH and start!=f.walking,"guided route")
		_action(f)
		_move(f,.38)
		_check(not a.directed and f._cue.text==a.text.seek[0],"stop walking by pressing the action")
		_move(f,1.13,Vector2.UP)
		_check(f.walking.y<3.4,"walk through the porch")
		f.look(Vector2(.48,.27))
		_check(f.yaw<-.47 and not a.directed,"look around")
		_action(f)
		_move(f,.47,Vector2.LEFT)
		_check(not a.directed,"manual input interrupts the guide")
	else:
		_move(f,.7,Vector2.UP)
		_check(a.beat==B.PATH and f.walking.y<4.4 and not a.directed,"manual start")
	_action(f)
	_move(f,9.)
	_check(not a.directed and a.nearby() and f._cue.text==a.text.prompts[B.PATH],
			"arrive at the chosen plot "+str(f.plot))
	_check(f.walking.distance_to(a.goal)<.01 and absf(angle_difference(f.yaw,PI))<.04,"stop facing the marker")
	_action(f)
	_move(f,1.18)
	_action(f)
	_check(a.beat==B.LOWER and lamp.handle.visible,"kneeling is not skippable")
	var edge := true
	for i in 49:
		var camera := f.world.camera
		var elbow := lamp.hand.sleeve.to_global(Vector3(0,0,.534))
		edge = edge and (camera.is_position_behind(elbow) or not Rect2(Vector2.ZERO,
				Vector2(camera.get_viewport().size)).grow(45.).has_point(camera.unproject_position(elbow)))
		f.advance(1./30.,Vector2.ZERO)
	_check(edge,"sleeve leaves the frame while placing the lamp")
	_wait_prompt(f,B.LOWER)
	_check(lamp.position.distance_to(soil.to_global(Rain.LAMP))<.001 and not lamp.handle.visible,
			"lantern resting by the bank")
	_check(absf(knot.rotation.z)>.38 and a.repair._stream.get_shader_parameter("drained")==0.,"flood and leaning stake")
	match first:
		true:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			f._input(click)
		false: _action(f)
	for part in [B.DRAIN,B.BANK,B.RIBBON]:
		_move(f,1.57)
		_action(f)
		_check(a.beat==part and a.repair._hands.visible and not f._cue.visible,"hands working "+str(part))
		_move(f,1.37)
		if part==B.DRAIN:
			_check(f._noise.text==a.text.drain and a.repair._stream.get_shader_parameter("drained")>0.,
					"the water runs into the trench")
		if part==B.RIBBON:
			_check(f._noise.text==a.text.ribbon,"cloth sound with the final pull")
		_wait_prompt(f,part)
		_check(not a.repair._hands.visible,"withdraw hands before the next action")
		var work: Vector3 = soil._soil.get_shader_parameter("repair")
		_check(work.is_equal_approx(Vector3(1.,float(part>=B.BANK),1.)),"drain first, bank second")
		_action(f)
	_move(f,2.66)
	_check(f.line==320 and f._role.text.contains("ПАМЯТИ") and f._caption.text==f._cast[19].text,
			"remember the boy at the empty bench")
	_move(f,3.52)
	_check(f.line==321 and f._caption.text==f._cast[20].text and a.intensity<.38,"his answer as rain abates")
	_wait_prompt(f,B.ECHO)
	_check(f.sound.played.slice(-2)==[320,321] and absf(knot.rotation.z)<.001 and f._noise.text==a.text.ebb,
			"a straight twig, rain almost over")
	_check(a.repair._stream.get_shader_parameter("drained")==1. and n.lamp.source.light_energy>0.,
			"the lantern is still lit")
	if low:
		_check(n.storm._ground.get_shader_parameter("seconds")==0. and a.repair._stream.get_shader_parameter("seconds")==0.,
				"calm surface with reduced motion")
	_action(f)
	_check(f.ended and a.audio.stopped and f.sound.stopped,"leave the scene")
	var muted := true
	for player: AudioStreamPlayer in a.audio._tracks.values():
		muted = muted and not player.playing
	_check(muted,"no lingering rain")


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var held := Inventory.items().duplicate()
	GameState.settings["sound_captions"] = true
	GameState.settings["reduce_motion"] = false
	var ep := _reader(KNOWN)
	var facts := ep.replay_facts.duplicate(true)
	var entry := ep._rain_button
	await get_tree().process_frame
	var original := ep.size
	for dims in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1920)]:
		ep.size = dims
		var last := entry.get_global_rect()
		_check(entry.visible and last.position.y>ep._farewell_button.get_global_rect().end.y and last.end.y<=dims.y
				and ep._line.get_global_rect().end.y<ep._advance.get_global_rect().position.y,"reader fits "+str(dims))
	ep.size = original
	entry.grab_focus()
	var key := InputEventAction.new()
	key.action = &"interact"
	key.pressed = true
	ep._unhandled_input(key)
	_check(ep._camp.night_plot==0 and not entry.visible,"start under the lantern")
	_journey(ep._camp,true)
	_check(ep._camp==null and ep._advance.has_focus() and ep.replay_facts==facts,"back to the same facts")
	ep._next_page()
	_check(not entry.visible,"first page only")
	ep.free()
	await get_tree().process_frame
	GameState.settings["graphics_quality"] = 0
	GameState.settings["reduce_motion"] = true
	ep = _reader([])
	ep._seeds_button.pressed.emit()
	var f := ep._camp
	f.set_process(false)
	_move(f,24.)
	f.buttons[1].pressed.emit()
	var plot := f.bed
	for i in 6:
		_move(f,maxf(.1,f.ready_at-f.elapsed+.15))
		_action(f)
	_move(f,1.6)
	_action(f)
	for i in 4:
		_move(f,f.ready_at-f.elapsed+.18)
		_action(f)
	_move(f,13.)
	f.buttons[1].pressed.emit()
	for i in 2:
		_move(f,f.ready_at-f.elapsed+.18)
		_action(f)
	_move(f,15.)
	_action(f)
	_move(f,4.8)
	_check(f._actions.visible and f.buttons[0].has_focus() and f.buttons[1].text.ends_with(Rain.copy().invite),
			"return or stay until night")
	_action(f,&"ui_down")
	_action(f,&"ui_accept")
	_check(f.rain!=null and f.goodbye==null and f.rain.bed==plot and f.plot==1 and not f._actions.visible,
			"same place from sowing through farewell")
	if f.rain!=null:
		_journey(f,false)
	await get_tree().process_frame
	for stop in [B.WAKE,B.PORCH,B.DRAIN,B.ECHO]:
		ep._rain_button.pressed.emit()
		f = ep._camp
		f.set_process(false)
		var a := f.rain
		_check(f.plot==1 and a.beat==B.WAKE,"remember the clothesline for this reading")
		for i in 9:
			if a.beat==stop:
				break
			_move(f,8.2 if a.beat==B.PATH else f.ready_at+.12)
			_action(f)
		_move(f,2.48)
		_check(a.beat==stop,"arrive before cancel "+str(stop))
		var back := InputEventJoypadButton.new()
		back.button_index = JOY_BUTTON_B
		back.pressed = true
		f._input(back)
		_check(f.ended and f.sound.stopped and a.audio.stopped and not f.sound.voice.playing
				and ep._advance.has_focus() and ep._camp==null,"gamepad exit "+str(stop))
		await get_tree().process_frame
	ep.free()
	_check(saved==GameState.last_epilogue and held==Inventory.items(),"unchanged evidence and inventory")
	GameState.settings = settings

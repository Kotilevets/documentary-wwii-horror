extends "res://tools/check_dugout.gd"
## Replays only the evidence that unlocks the crossing. Player input and
## river dynamics run in the same viewport as in the epilogue.
const Ferry := preload("res://src/scenes/epilogue/ferry.gd")
const Epilogue := preload("res://src/scenes/epilogue/epilogue.gd")
const BEATS := {47:"bridge",164:"ruin",253:"willow",352:"rope",406:"boat",482:"prow",566:"stroke",
		647:"river",712:"oar",814:"flag",887:"arrival",953:"pier",1018:"path",1090:"tackle",1164:"quill",1220:"father"}


func _test_name() -> String:
	return "FERRY"


func _reader(known: Array) -> Epilogue:
	var ep := preload("res://src/scenes/epilogue/epilogue.tscn").instantiate() as Epilogue
	ep.replay_facts = {"album":[],"memories":[],"scouted":known.duplicate()}
	add_child(ep)
	return ep


func _proof(f: Ferry) -> void:
	for tag in ["bridge","ruin","willow","rope","boat","prow","stroke","river","oar","flag","arrival","pier","path","tackle","quill"]:
		f.clock += 1.0
		f.elapsed = 4.6
		match tag:
			"bridge":
				f.clock = 2.2
				f.elapsed = 2.2
			"ruin":
				f.walking = Vector2(-4.8,2.89)
				f.yaw = 0.
			"willow":
				f.walking = Vector2(-2.95,3.74)
				f.yaw = -1.
			"rope":
				f.walking = Vector2(2.64,2.7)
				f.yaw = -.54
				f.pitch = -.22
			"boat":
				f.walking = Vector2(6,1.03)
				f.yaw = 0.
				f.pitch = -.32
			"prow":
				f.stage = Ferry.Stage.ROW
				f.pitch = -.24
			"stroke":
				f.hull = Vector2(7,-6)
				f.yaw = .87
				f.effort = 1.
				f.phase = .14
			"river":
				f.hull = Vector2(9,-12)
			"oar":
				f.hull = Vector2(9,-14)
				f.yaw = -1.25
				f.pitch = -.46
				f.phase = .38
			"flag":
				f.hull = Vector2(10,-17)
				f.yaw = -.1
				f.pitch = -.18
			"arrival":
				f.hull = Vector2(12,-22.85)
				f.effort = 0.
				f.yaw = 0.
			"pier":
				f.stage = Ferry.Stage.TRACK
				f.walking = Vector2(12,-25.85)
			"path": f.walking = Vector2(12,-29.3)
			"tackle":
				f.walking = Ferry.PATH
				f.pitch = -.61
			"quill":
				f.stage = Ferry.Stage.BOX
				f.elapsed = 2.6
		f._present()
		if tag=="river":
			f.world.frame(Vector3(3,2.44,-15),Vector3(8,.57,-11),48)
		for j in 3:
			await get_tree().process_frame
		_save = tag
		await get_tree().process_frame


func _hold(tag: String) -> void:
	for i in 4:
		await get_tree().process_frame
	_save = tag
	await get_tree().process_frame


func _entry(ep: Epilogue) -> void:
	await _hold("reader")
	ep._table_button.pressed.emit()
	var table := ep._table
	table.choose_route("Sawmill")
	for part in ["Дрозд","D","41"]:
		table.choose_intercept(part)
	table.take_cup()
	_press(table,&"interact")
	table.set_process(false)
	table._process(2.46)
	await _hold("cup")
	table._dream_button.pressed.emit()
	var f := ep._dream
	f.set_process(false)
	for i in 24:
		f.advance(.05,Vector2.ZERO)
	await _hold("bank")
	f.finish()
	await _hold("again")
	_check(ep._line.visible and ep._ferry_button.visible,"the page returns after the dream")


func _play(walk: bool) -> void:
	var ep := _reader(KNOWN)
	if OS.get_cmdline_user_args().has("--entry"):
		await _entry(ep)
		ep.free()
		return
	ep._ferry_button.pressed.emit()
	var f := ep._dream
	f.set_process(false)
	for i in 6:
		await get_tree().process_frame
	_check(f._stage.scale.x>.25,"visible frame")
	var args := OS.get_cmdline_user_args()
	if args.has("--proof"):
		await _proof(f)
		f.finish()
		ep.free()
		return
	var photos := args.has("--stills")
	var crossed := false
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	for tick in 1290:
		var t := tick/30.0
		match tick:
			72: Input.action_press("move_forward")
			135: Input.action_release("move_forward")
			242: _use(f)
			431:
				_check(f.stage==Ferry.Stage.BANK and f.near_boat(),"follow the bank to the willow")
				_use(f)
			500:
				_check(f.stage==Ferry.Stage.ROW,"step into the boat")
				if walk:
					Input.action_press("move_forward")
				else:
					_use(f)
			552,696:
				if walk:
					Input.action_press("move_right")
			575,718: Input.action_release("move_right")
			898: Input.action_release("move_forward")
			956:
				_check(f.stage==Ferry.Stage.TRACK,"reach the opposite bank")
				if walk:
					Input.action_press("move_forward")
				else:
					_use(f)
			1025: Input.action_release("move_forward")
			1095:
				_check(f.near_box(),"reach the fishing tackle")
				_use(f)
			1193:
				crossed = f.stage==Ferry.Stage.BOX and f._caption.text==f.words.keepsake
		if f.stage==Ferry.Stage.BANK and tick<242:
			var angle := lerpf(Ferry.DEFAULT_YAW,.32,smoothstep(1.4,3.2,t))
			angle = lerpf(angle,-1.23,smoothstep(5.7,8.0,t))
			_aim(f,angle,-.098-.117*smoothstep(3.5,5.,t)+.127*smoothstep(5.5,7.5,t))
		if walk and f.stage==Ferry.Stage.ROW:
			var aside := smoothstep(18.9,20.8,t)-smoothstep(21.8,23.8,t)
			var blade := smoothstep(23.9,24.9,t)-smoothstep(25.1,26.2,t)
			_aim(f,aside*1.17-blade*1.17,-.215-.23*blade)
		if walk and f.stage==Ferry.Stage.TRACK:
			_aim(f,-.05,-.16-.58*smoothstep(33.3,35.7,t))
		var old := f.stage
		f._process(1./30.)
		if old!=f.stage or tick==890:
			print("AT ",tick," state ",f.stage," boat ",f.hull," foot ",f.walking)
		if not walk:
			_cut(f,t)
		if photos and BEATS.has(tick):
			_save = BEATS[tick]
		await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(crossed and f._black.modulate.a>.89,"the quill and the fade")
	f.finish()
	_check(ep._dream==null and ep._line.visible,"back to the reader")
	ep.free()


func _use(f: Ferry) -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	f._input(event)


func _aim(f: Ferry, y: float, p: float) -> void:
	f.look(Vector2(f.yaw-y,f.pitch-p))


func _cut(f: Ferry, t: float) -> void:
	var w := f.world
	var p := w.boat.position
	if t < 4.6:
		w.frame(Vector3(-1.42+.47*t,2.38,.91+3.21-.28*t),Vector3(-6.86,.61,-10.36),53.)
	elif t < 7.4:
		w.frame(Vector3(-4.38,1.86,1.62-(t-4.6)*.43),Vector3(-5.26,.52,-9.48),45.)
	elif t < 10.85:
		w.frame(Vector3(-2.63+.46*(t-7.4),1.09,-3.74),Vector3(7.,1.56,-1.0),53.)
	elif t < 13.25:
		w.frame(Vector3(3.08,.81,-.26-.37*(t-10.85)),Vector3(6.2,.29,-2.28),52.)
	elif t < 15.56:
		w.frame(Vector3(6.38,1.35,.76),Vector3(6.03,.21,-1.53),61.)
	elif t < 19.56:
		w.frame(p+Vector3(0,1.26,.65),p+Vector3(0,.06,-4.03),59.)
	elif t < 22.75:
		w.frame(p+Vector3(-.59,1.03,.93),p+Vector3(-2.02,.129,-.39),51.)
	elif t < 25.93:
		w.frame(p+Vector3(-.17,1.25,.25),Vector3(-4.41,.46,-13.87),47.)
	elif t < 28.18:
		w.frame(p+Vector3(.76,.98,.44),Vector3(10.11,1.05,-26.77),46.)
	elif t < 30.34:
		w.frame(p+Vector3(0,1.25,.54),Vector3(12,.47,-26.44),60.)
	elif t < 34.04:
		w.frame(Vector3(12.15,1.87,-25.98-(t-30.34)*.92),Vector3(12.3,1.15,-34.5),52.)
	elif t < 36.5:
		w.frame(Vector3(11.64+.174*(t-34.),1.64,-30.77),Vector3(12.34,1.18,-32.28),47.)


func _routes() -> void:
	var old_settings := GameState.settings.duplicate(true)
	var before := GameState.last_epilogue.duplicate(true)
	var ep := _reader(["Route","MillRadio"])
	ep._open_ferry()
	_check(ep._dream==null and ep._ferry_button==null,"seeing a dial never unlocks the dream")
	ep.free()
	ep = _reader(["Intercept"])
	ep._open_ferry()
	_check(ep._dream==null and ep._ferry_button==null,"a missing route is not a crossing")
	ep.free()
	ep = _reader(KNOWN)
	var record := ep.replay_facts.duplicate(true)
	_check(ep._ferry_button.visible and ep._ferry_button.position.y>ep._table_button.position.y+ep._table_button.get_minimum_size().y,
			"direct access below the report, without overlap")
	ep._open_table()
	ep._open_ferry()
	_check(ep._dream==null and not ep._ferry_button.visible,"no interaction behind the report")
	ep._table.finish()
	_check(ep._dream==null and ep._ferry_button.visible,"skip report stays in reader")
	ep._open_table()
	var table := ep._table
	table.choose_route("Sawmill")
	for part in ["Дрозд","D","41"]:
		table.choose_intercept(part)
	table.take_cup()
	_press(table,&"interact")
	table._process(6.38)
	_check(ep._dream==null and table.drinking,"the cup still gets the whole scene")
	table._process(.03)
	var f := ep._dream
	_check(f!=null and ep._table==null and ep._page==0,"the report leads to the river")
	if f==null:
		ep.free()
		return
	f.set_process(false)
	_check(f.world.camera.current and f.world.get_viewport().own_world_3d and f._stage.scale.x>.25,
			"the river has a camera and a visible viewport")
	_check(f.sound._river.playing and f.sound._river.bus==Sfx.WORLD_BUS,"river follows world volume")
	ep._open_table()
	ep._open_ferry()
	_check(ep._table==null and ep._dream==f,"no nested crossing")
	f.walking = Vector2(-5,3.1)
	for i in 30:
		f.advance(.06,Vector2.UP)
	_check(f.walking.y>=2.85 and f._at_bridge>0.,"no shortcut through the broken span")
	_use(f)
	for i in 130:
		f.advance(.05,Vector2.ZERO)
	_check(f.stage==Ferry.Stage.BANK and f.near_boat(),"find the mooring without auto-boarding")
	_use(f)
	for i in 30:
		f.advance(.05,Vector2.ZERO)
	_check(f.stage==Ferry.Stage.ROW and f.hull==Vector2(6,-2.25),"wait for the first stroke")
	for i in 58:
		f.advance(.05,Vector2.UP)
	var u := f.hull
	for i in 34:
		f.advance(.05,Vector2.ZERO)
	_check(f.hull.y<u.y and f.hull.x>u.x and f.effort==0.,"glide and drift when the oars stop")
	var drift := f.hull.x
	for i in 195:
		f.advance(.05,Vector2.ZERO)
	_check(f.hull.x>drift+3. and f.stage==Ferry.Stage.ROW,"unattended boat drifts safely past the pier")
	_use(f)
	f.advance(.08,Vector2.LEFT)
	_check(not f.guided and f.course>0.,"manual heading interrupts assistance")
	for i in 300:
		f.advance(.05,Vector2(.72,-.69))
	_check(f.stage==Ferry.Stage.ROW and f.hull.x>=19. and f.hull.y>=Ferry.DOCK.y,
			"cannot land outside the pier or sail off the river")
	_use(f)
	for i in 280:
		f.advance(.05,Vector2.ZERO)
		if f.stage==Ferry.Stage.TRACK:
			break
	_check(f.stage==Ferry.Stage.TRACK and f.hull.is_equal_approx(Ferry.DOCK),"recover from a missed landing")
	_use(f)
	for i in 80:
		f.advance(.05,Vector2.ZERO)
	_check(f.near_box() and f.stage==Ferry.Stage.TRACK,"stop in front of the box")
	_use(f)
	for i in 48:
		f.advance(.05,Vector2.ZERO)
	_check(f.stage==Ferry.Stage.BOX and f._caption.text==f.words.keepsake,"the quill binds the two memories")
	for i in 100:
		f.advance(.05,Vector2.ZERO)
	_check(ep._dream==null and ep._fishing!=null and not f.sound._river.playing,
			"the feather brings back the day on the river")
	if ep._fishing:
		ep._fishing.finish()
	_check(ep._dream==null and ep._line.visible and ep._advance.has_focus() and not f.sound._river.playing,
			"natural end restores reader focus and silence")
	await get_tree().process_frame

	GameState.settings["reduce_motion"] = true
	GameState.settings["graphics_quality"] = 0
	GameState.settings["sound_captions"] = true
	ep._ferry_button.pressed.emit()
	f = ep._dream
	f.set_process(false)
	var eye := f.world.camera.transform
	var skiff := f.world.boat.transform
	for i in 42:
		f.advance(.05,Vector2.ZERO)
	_check(f.world.boat.transform==skiff and f.world.camera.transform==eye and f.world._mirror==null,
			"low quality without reflection viewport, no idle sway")
	_check(f._ambience.visible and not f._ambience.text.is_empty() and f._caption.text==f.words.dream,
			"caption and first line coexist")
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	f._input(click)
	_check(f.guided,"mouse starts walking")
	var back := InputEventJoypadButton.new()
	back.pressed = true
	back.button_index = JOY_BUTTON_B
	f._input(back)
	_check(ep._dream==null and ep._ferry_button.visible and not f.sound._wind.playing,
			"controller cancel restores the reader")
	ep._next_page()
	_check(not ep._ferry_button.visible and ep._page==1,"only offer the dream on the first page")
	_check(ep.replay_facts==record and GameState.last_epilogue==before,"no change to the recorded testimony")
	ep.free()
	GameState.settings = old_settings
	await get_tree().process_frame
	await _new_ending()


func _new_ending() -> void:
	# A finished run persists the evidence before either scene opens. Use
	# the suite's private profile, then read this result back from disk.
	GameState.last_scouted.assign(["Route","Intercept"])
	var ep := preload("res://src/scenes/epilogue/epilogue.tscn").instantiate() as Epilogue
	add_child(ep)
	var table := ep._table
	_check(ep._page==-1 and table!=null and GameState.finished,"ordinary ending after the mill")
	table.choose_route("Sawmill")
	for part in ["Дрозд","D","41"]:
		table.choose_intercept(part)
	table.take_cup()
	_press(table,&"interact")
	_check(table._dream_button!=null and table._dream_button.has_focus() and table._skip.visible,
			"the cup offers both the crossing and the original story")
	_press(table,&"interact")
	var f := ep._dream
	_check(f!=null and ep._table==null,"confirm opens the dream early")
	if f!=null:
		var cancel := InputEventAction.new()
		cancel.action = &"ui_cancel"
		cancel.pressed = true
		f._input(cancel)
		_check(ep._dream==null and ep._story!=null and ep._story.is_running(),"cancel resumes the timed story")
	ep.free()
	GameState.load_progress()
	_check(GameState.last_epilogue.get("scouted",[])==["Route","Intercept"],
			"hearing the message alone persists, without inventing a sighting of the radio")
	await get_tree().process_frame

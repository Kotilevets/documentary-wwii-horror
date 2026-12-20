extends "res://tools/check_ferry.gd"
const Camp := preload("res://src/scenes/epilogue/camp.gd")
const FULL := [8,9,10,11,12,13,14,15,16,1,2,3,4,5,6,7]
const BRIEF := [1,2,3,4,5,7]


func _test_name() -> String:
	return "CAMP"


func _viewpoints(f: Camp) -> void:
	f.clock = 1.8
	f._present()
	await _hold("entry")
	f.clock = 5.
	f.walking = Vector2(0,2.1)
	f._present()
	await _hold("clearing")
	for i in 5:
		f.walking = Camp.STOPS[i]
		f.yaw = -PI*.5-f._bearing(i)
		f.pitch = -.1
		f._present()
		await _hold("look%d"%i)
		if i<4:
			f._talk(i)
			f.elapsed = 2.
			f.line = Camp.ROUTES[i][0]
			f.speech = 1.1
			f._present()
			await _hold("talk%d"%i)
			f._face = 1.
			f.line = [17,10,13,16][i]
			f._present()
			await _hold("face%d"%i)
			f._leave()
			f._ease = 0.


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
	ep._camp_button.pressed.emit()
	var f := ep._camp
	f.set_process(false)
	if proof:
		await _viewpoints(f)
	else:
		await _tour(f,walk)
	f.finish()
	_check(ep._camp==null and ep._advance.has_focus(),"return to the reader")
	ep.free()


func _action(f: Camp, id := &"interact") -> void:
	var event := InputEventAction.new()
	event.action = id
	event.pressed = true
	f._input(event)


func _tour(f: Camp, walk: bool) -> void:
	var shots := OS.get_cmdline_user_args().has("--stills") and DisplayServer.get_name()!="headless"
	for i in 6:
		await get_tree().process_frame
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	for i in (236 if walk else 134):
		var pace := Vector2.UP if i>=94 and i<(213 if walk else 134) else Vector2.ZERO
		f.advance(1./30.,pace)
		if shots and i in [51,132]:
			_save = "title" if i==51 else "path"
		await get_tree().process_frame
	for i: int in ([0] if walk else [1,2,3,0]):
		var a := f.yaw
		var b := -PI*.5-f._bearing(i)
		var frames := 27+int(14.*absf(angle_difference(a,b)))
		for j in frames:
			var u := smoothstep(0.,frames-1.,j)
			var angle := lerp_angle(a,b,u)
			f.look(Vector2(angle_difference(angle,f.yaw),0.))
			f.advance(1./30.,Vector2.ZERO)
			await get_tree().process_frame
		_check(f.target()==i,"face place %d"%i)
		if not f.near(i):
			_action(f)
			for j in 290:
				if f.guided<0:
					break
				f.advance(1./30.,Vector2.ZERO)
				await get_tree().process_frame
		_check(f.near(i) and f.guided==-1,"walk to place %d"%i)
		for j in 26:
			f.advance(1./30.,Vector2.ZERO)
			if shots and j==12:
				_save = "stop%d"%i
			await get_tree().process_frame
		_action(f,&"ui_accept")
		_check(f.talking==i,"listen at place %d"%i)
		var seen := 0
		for j in 900:
			if f.talking<0:
				break
			f.advance(1./30.,Vector2.ZERO)
			if f.line and f.line!=seen and f.speech>=minf(1.05,f._length*.6):
				seen = f.line
				print("LINE ",seen," ",Engine.get_process_frames())
				if shots:
					_save = "line%02d"%seen
			await get_tree().process_frame
		if i!=0:
			for j in 28:
				f.advance(1./30.,Vector2.ZERO)
				await get_tree().process_frame
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(f.heard==([0] if walk else [1,2,3,0]),"chosen order")
	_check(f.sound.played==(BRIEF if walk else FULL),"all and only expected voices")


func _move(f: Camp, seconds: float, stick := Vector2.ZERO) -> void:
	for i in roundi(seconds*30.):
		f.advance(1./30.,stick)


func _walk_to(f: Camp, place: int) -> void:
	f.look(Vector2(f.yaw+PI*.5+f._bearing(place),0.))
	_check(f.target()==place,"look at "+str(place))
	_action(f)
	for i in 300:
		if f.guided==-1:
			break
		f.advance(1./30.,Vector2.ZERO)
	_check(f.guided==-1 and f.near(place) and f.target()==place,"reach "+str(place))


func _routes() -> void:
	var settings := GameState.settings.duplicate(true)
	var saved := GameState.last_epilogue.duplicate(true)
	var ep := _reader(KNOWN)
	var facts := ep.replay_facts.duplicate(true)
	var link := ep._camp_button
	_check(link.visible and link.position.y>ep._courier_button.position.y+ep._courier_button.get_minimum_size().y
			and link.position.y+link.get_minimum_size().y<=1080,"last link is clear of the previous link and the margin")
	ep._open_courier()
	ep._open_camp()
	_check(ep._camp==null and not link.visible,"do not interrupt the messenger")
	ep._courier.finish()
	_check(link.visible and ep._camp==null,"skip is still a skip")
	link.grab_focus()
	var key := InputEventAction.new()
	key.pressed = true
	key.action = &"interact"
	ep._unhandled_input(key)
	var f := ep._camp
	_check(f!=null and not link.visible and f.world.camera.current,"the reader opens the camp")
	if f==null:
		ep.free()
		return
	f.set_process(false)
	ep._open_morning()
	ep._open_table()
	ep._open_courier()
	_check(ep._morning==null and ep._table==null and ep._courier==null,"only one world at a time")
	_check(f.target()==0 and f.heard.is_empty(),"the family is in front")
	_check(f.sound.voice.bus==Sfx.WORLD_BUS and f.sound.wind.playing and f.sound.fire.playing,
			"local beds and dialogue share the world bus")
	for item: Dictionary in f.words.lines:
		var clip := Sfx.stream_for(item.clip)
		_check(clip!=null and absf(clip.get_length()-item.seconds)<.055,"clip duration "+item.clip)
	_action(f)
	_check(f.guided==0,"start walking to the family")
	_move(f,.46)
	_action(f)
	_check(f.guided==-1 and f.walking.y<5.5,"stop before reaching the family")
	_action(f)
	_move(f,.5,Vector2.UP)
	_check(f.guided==-1 and f.walking.y<4.2,"take over moving manually")
	GameState.settings["invert_y"] = true
	var pitch := f.pitch
	f.look(Vector2(0.,.11))
	_check(f.pitch>pitch,"vertical inversion")
	f.look(Vector2(0.,-9.))
	_check(f.pitch>=-1.13,"limit the neck angle")
	f.pitch = -.1
	# All 20 approaches, including the narrow passage by the door.
	for start in 5:
		for goal in 5:
			if start==goal:
				continue
			f.walking = Camp.STOPS[start]
			f.yaw = .7
			_walk_to(f,goal)
	f.walking = Vector2.ZERO
	f.yaw = 0.
	_move(f,3.,Vector2.UP)
	_check(f.walking.y>=-3.93 and f.walking.y< -3.88,"bench blocks a straight walk")
	_move(f,3.8,Vector2.RIGHT)
	_check(f.walking.x<=4.25 and f.walking.y>=.496*f.walking.x-5.221,"tent clearance")
	f.walking = Vector2(0,5.4)
	_move(f,2.,Vector2.LEFT)
	_check(f.walking.x>=-.671,"stay inside the doorposts")
	f.walking = Vector2.ZERO
	f.yaw = 0.
	for place: int in [0,1,2,3]:
		_walk_to(f,place)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		f._input(click)
		_move(f,1.22)
		var line := f.line
		_check(f.talking==place and f._caption.text==f.words.lines[line-1].text,"subtitle at "+str(place))
		_action(f)
		_move(f,.14,Vector2.LEFT)
		_check(f.line==line and f.talking==place,"ignore repeated confirm during speech")
		for i in 360:
			if f.talking<0:
				break
			f.advance(.083,Vector2.ZERO)
		_check(f.talking==-1 and f.heard.has(place),"release viewpoint "+str(place))
		_move(f,.77)
	_check(f.sound.played==[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16],"full account, one voice per turn")
	_walk_to(f,Camp.Place.DOOR)
	_action(f)
	_check(ep._camp==null and f.sound.stopped and ep._advance.has_focus(),"return through the door")
	_check(ep.replay_facts==facts and GameState.last_epilogue==saved,"no new evidence")
	ep._next_page()
	_check(ep._page==1 and not link.visible,"only on the first page")
	ep.free()
	await get_tree().process_frame
	GameState.settings["reduce_motion"] = true
	GameState.settings["graphics_quality"] = 0
	GameState.settings["sound_captions"] = true
	ep = _reader([])
	ep._camp_button.pressed.emit()
	f = ep._camp
	f.set_process(false)
	_check(f.heard.is_empty() and f.still and f._noise.visible,"replay without clues, low motion and captions")
	_walk_to(f,0)
	_action(f)
	_move(f,1.6)
	var still_view := f.world.camera.transform
	_move(f,4.)
	_check(f.world.camera.transform.is_equal_approx(still_view),"no close-up move in reduced motion")
	for i in 240:
		f.advance(.1,Vector2.ZERO)
		if f.line==17 and f.speech>.7:
			break
	_check(f.sound.played==BRIEF and f.line==17 and f._noise.text==f.words.flute,
			"no invented thanks for the boat, two notes for the little girl")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	f._input(back)
	_check(f.ended and f.sound.stopped and not f.sound.foley.playing and ep._line.visible,
			"gamepad cancel stops the whistle")
	ep.free()
	GameState.settings = settings
	await get_tree().process_frame
	await _ending()


func _ending() -> void:
	GameState.last_scouted.assign(["Route"])
	var ep := preload("res://src/scenes/epilogue/epilogue.tscn").instantiate() as Epilogue
	add_child(ep)
	ep._table.choose_route("Sawmill")
	ep._table.take_cup()
	ep._table._process(6.5)
	var news := ep._courier
	news._next(news.Stage.CALL)
	news.elapsed = news.FINISH-.04
	news.advance(.06)
	_check(ep._page==-1 and ep._camp!=null and ep._courier==null,"from a timed report through the messenger")
	if ep._camp:
		_action(ep._camp,&"ui_cancel")
	_check(ep._story!=null and ep._story.is_running(),"resume the timed story after cancel")
	ep.free()
	GameState.load_progress()
	_check(GameState.last_epilogue.get("scouted",[])==["Route"],"unchanged evidence on disk")
	await get_tree().process_frame

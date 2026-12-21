extends "res://src/scenes/epilogue/camp.gd"
## The meal lives for one walk only. Reaching the kitchen, carrying the
## dish and sitting down share one viewport and one set of people.
const Bowl := preload("res://src/rendering/porridge_bowl.gd")
const Foley := preload("res://src/rendering/porridge_audio.gd")
const SCRIPT := "res://assets/data/porridge.json"
enum Step { FREE, OFFER, TAKE, CARRY, GIVE, SIT, CHOICE, SHARE, SILENCE, DONE }
const SOUNDS := {
	Step.TAKE:[[.14,"tuck"],[1.13,"lifted"]],
	Step.GIVE:[[2.24,"tuck"],[5.46,"cool"],[8.51,"wood"]],
	Step.SIT:[[.31,"seat"]],
	Step.SHARE:[[1.29,"wood"]],
	Step.SILENCE:[[4.26,"wood"]]
}
var by_stove := false
var meal := copy()
var bowl := Bowl.new()
var step := Step.FREE
var ready_at := 0.
var answered := -1
var buttons: Array[Button] = []
var _question: Label
var _cast: Array = meal.lines
var _line_base := 100
var _queue: Array = []
var _from := Transform3D()
var _start_fov := 62.
var _carried := Transform3D()
var _shared := Transform3D()
var _lifted := 0.
var _next := 0
var _hold := 0.
var _taste := 0.
var _sharing := false


static func copy() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SCRIPT))


func _ready() -> void:
	if by_stove:
		walking = STOPS[Place.KITCHEN]
		yaw = -PI*.5-_bearing(Place.KITCHEN)
		words = words.duplicate()
		words.where = meal.where
		words.entry = meal.entry
	super()
	world.add_child(bowl)
	_shared = Transform3D(Basis.IDENTITY,world.family.serving_place())
	_menu()
	if by_stove:
		_start(Step.OFFER)
	_present()


func _menu() -> void:
	_question = _text(_actions,Vector2(160,792),30,Color("fff3dc"))
	_question.size.x = 1600
	_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_question.text = meal.lines[10].text
	for i in 2:
		var b := MenuStyle.button(meal.answers[i],34)
		b.size = Vector2(740,63)
		b.position = Vector2(590,854+i*71)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_color_override("font_color",Color("eee3cf"))
		b.add_theme_color_override("font_focus_color",Color("ffda9d"))
		b.add_theme_color_override("font_hover_color",Color("ffda9d"))
		b.add_theme_color_override("font_outline_color",Color("181410"))
		b.add_theme_constant_override("outline_size",6)
		b.pressed.connect(answer.bind(i))
		_actions.add_child(b)
		buttons.append(b)


func answer(i: int) -> void:
	if step!=Step.CHOICE or i not in [0,1] or ended:
		return
	answered = i
	_actions.hide()
	if _previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_start(Step.SHARE if i==0 else Step.SILENCE)


func _input(event: InputEvent) -> void:
	if ended or not is_visible_in_tree():
		return
	if _actions.visible:
		if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right") or (
				event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left")):
			buttons[1 if buttons[0].has_focus() else 0].grab_focus()
		elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			answer(1 if buttons[1].has_focus() else 0)
		elif event is InputEventMouse:
			# Godot routes the pointer to the actual hovered answer.
			return
		else:
			super(event)
			return
		get_viewport().set_input_as_handled()
		return
	super(event)


func look(turn: Vector2) -> void:
	if step in [Step.FREE,Step.CARRY,Step.DONE]:
		super(turn)
		if step==Step.CARRY:
			pitch = clampf(pitch,-.68,.37)


func target() -> int:
	if step==Step.CARRY:
		return Place.FAMILY
	return super()


func _leave() -> void:
	var offer := step==Step.FREE and talking==Place.KITCHEN
	super()
	if offer:
		_skip = -1


func _at_pot() -> bool:
	return step==Step.FREE and talking<0 and guided<0 and heard.has(Place.KITCHEN) and (
			near(Place.KITCHEN) and target()==Place.KITCHEN)


func interact() -> void:
	if ended:
		return
	if _at_pot():
		_start(Step.OFFER)
		return
	match step:
		Step.FREE,Step.DONE:
			super()
		Step.OFFER:
			if elapsed>=ready_at:
				_start(Step.TAKE)
		Step.CARRY:
			if guided<0 and near(Place.FAMILY):
				_start(Step.GIVE)
			else:
				super()
		Step.GIVE:
			if elapsed>=ready_at:
				_start(Step.SIT)
		Step.SHARE,Step.SILENCE:
			if elapsed>=ready_at:
				_start(Step.DONE)


func _say(index: int, pause := .44) -> void:
	var begin := ready_at+pause
	ready_at = begin+float(_cast[index-1].seconds)
	_queue.append([index,begin,ready_at])


func _reset_beat() -> void:
	_from = world.camera.transform
	_start_fov = world.camera.fov
	_carried = bowl.global_transform
	_skip = -1
	guided = -1
	_ease = 0.
	_sway = 0.
	_queue.clear()
	_next = 0
	line = 0
	speech = 0.
	_caption.text = ""
	_role.text = ""
	elapsed = 0.
	ready_at = 0.


func _start(to: Step) -> void:
	step = to
	_reset_beat()
	match step:
		Step.OFFER:
			_say(1,1.3 if by_stove else .8)
			_say(2,.57)
		Step.TAKE:
			ready_at = 2.64
			walking = STOPS[Place.KITCHEN]
			yaw = -PI*.5-_bearing(Place.KITCHEN)
			pitch = -.106
			_lifted = clock
		Step.CARRY:
			if not heard.has(Place.KITCHEN):
				heard.append(Place.KITCHEN)
		Step.GIVE:
			_say(3,.58)
			_say(4,.33)
			_say(5,.78)
			_say(6,2.95)
		Step.SIT:
			_say(7,1.48)
			_say(8)
			_say(9,.88)
			_say(10,.67)
			_say(11,.94)
		Step.CHOICE:
			_actions.show()
			if _previous_mouse>=0:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			buttons[0].grab_focus()
		Step.SHARE:
			_say(12,.81)
			_say(13)
			_say(14)
			_say(15,.65)
			_say(17,1.07)
			_say(18)
		Step.SILENCE:
			_say(16,1.12)
			_say(17,3.83)
			_say(18)
		Step.DONE:
			world.family.served = true
			walking = STOPS[Place.FAMILY]
			yaw = -PI*.5-_bearing(Place.FAMILY)
			pitch = -.109
			_last_place = Place.FAMILY
			_skip = Place.FAMILY
			_ease = 0. if still else .86
	if not _queue.is_empty():
		ready_at += .47


func advance(delta: float, movement: Vector2) -> void:
	if ended:
		return
	if step in [Step.FREE,Step.CARRY,Step.DONE]:
		if step==Step.CARRY:
			elapsed += clampf(delta,0.,.1)
		super(delta,movement)
		return
	var dt := clampf(delta,0.,.1)
	clock += dt
	var prev := elapsed
	elapsed += dt
	sound.sample(dt,walking.distance_to(Vector2(-6.,-.8)),smoothstep(0.,.62,clock))
	for cue: Array in SOUNDS.get(step,[]):
		if prev<cue[0] and elapsed>=cue[0]:
			Foley.cue(sound,cue[1])
	_dialogue()
	if step==Step.TAKE and elapsed>=ready_at:
		_start(Step.CARRY)
	elif step==Step.SIT and elapsed>=ready_at:
		_start(Step.CHOICE)
	_present()


func _dialogue() -> void:
	if _next>=_queue.size():
		return
	var item: Array = _queue[_next]
	if elapsed<item[1]:
		return
	if elapsed>=item[2]:
		line = 0
		_next += 1
		_role.text = ""
		_caption.text = ""
		return
	speech = elapsed-float(item[1])
	if line==0:
		line = _line_base+int(item[0])
		var row: Dictionary = _cast[line-_line_base-1]
		_role.text = row.speaker.to_upper()
		_caption.text = row.text
		sound.say(line,row.clip)


func _voice() -> float:
	if line<=_line_base or still:
		return 0.
	var levels: Array = _cast[line-_line_base-1].get("levels",[])
	var frame := maxf(0.,speech*20.-.5)
	var i := floori(frame)
	if i+1>=levels.size():
		return 0.
	return lerpf(levels[i],levels[i+1],frame-i)*.01


func _present() -> void:
	if step in [Step.FREE,Step.CARRY,Step.DONE]:
		super()
		if not bowl.is_inside_tree():
			return
		if _cue.visible and _at_pot():
			_cue.text = meal.offer
		if step==Step.CARRY:
			_role.text = meal.walked.to_upper() if guided>=0 else ""
			_cue.text = words.cancel if guided>=0 else (meal.give if near(Place.FAMILY) else meal.walk)
		if step==Step.DONE and _ease>0.:
			var u := smoothstep(0.,.86,_ease)
			world.camera.transform = world.camera.transform.interpolate_with(_from,u)
			world.camera.fov = lerpf(world.camera.fov,_start_fov,u)
			world.camera.reset_physics_interpolation()
		_dish()
		return
	world.stations._workers[0].invitation_voice = _voice()
	world.live(clock,line,speech)
	_chapter.modulate.a = 1.-smoothstep(2.6,3.8,clock)
	_black.modulate.a = 1.-smoothstep(0.,.61,clock)
	var cue := ""
	if elapsed>=ready_at:
		match step:
			Step.OFFER: cue = meal.lift
			Step.GIVE: cue = meal.sit
			Step.SHARE,Step.SILENCE: cue = meal.left
	_cue.visible = not cue.is_empty()
	_cue.text = cue
	if _noise.visible:
		_noise.text = words.fire if step in [Step.OFFER,Step.TAKE] else words.breeze
		if sound.left>0.:
			_noise.text = meal.get(sound.caption,words.get(sound.caption,""))
	_close()
	_dish()


func _carrying() -> Transform3D:
	var level := Basis(Vector3.UP,yaw)
	var bob := .0 if still else .006*_sway*sin(_stride*TAU/.716)
	var eye := world.camera.position
	var at := eye+world.camera.basis*Vector3(0.,-.223+bob,-.515)
	return Transform3D(level,at)


func _dish() -> void:
	var pose := world.stations.plate
	var grip := 0.
	_hold = 0.
	_taste = 0.
	_sharing = false
	var t := elapsed
	match step:
		Step.TAKE:
			grip = smoothstep(.16,1.04,t)
			var u := smoothstep(1.09,2.4,t)
			var hand := Transform3D(Basis(Vector3.UP,yaw),Vector3(-3.36,1.129,-.684))
			pose = pose.interpolate_with(hand,u)
			pose.origin.y += .082*sin(u*PI)
			if still:
				grip = 0.
				pose = world.stations.plate if t<1.13 else hand
		Step.CARRY:
			grip = 1.
			pose = _carrying()
		Step.GIVE:
			var u := smoothstep(.07,2.31,t)
			_hold = smoothstep(.88,2.04,t)
			grip = 1.-smoothstep(2.32,3.14,t)
			pose = _carried.interpolate_with(_shared,u)
			pose.origin.y += .038*sin(u*PI)
			_taste = clampf((t-7.64)/2.72,0.,1.)
			if still:
				grip = 0.
				pose = _shared
				_hold = 1.
		Step.SIT,Step.CHOICE,Step.SHARE,Step.SILENCE,Step.DONE:
			pose = _shared
			_hold = 1.
			if step==Step.SHARE:
				_taste = clampf((t-.42)/2.72,0.,1.)
			if step==Step.SILENCE:
				_taste = clampf((t-3.39)/2.72,0.,1.)
	if step in [Step.SHARE,Step.SILENCE]:
		var start := float(_queue[-2][1])
		if t>start-1.42:
			_sharing = true
			_taste = clampf((t-start+1.42)/5.18,0.,1.)
	if world.stations.contact:
		world.stations.contact.visible = pose.origin.distance_to(world.stations.plate.origin)<.02
	var heat := 1. if _lifted==0. else .27+.73*exp(-.027*(clock-_lifted))
	bowl.sample(pose,grip,heat,clock,still)
	if step>=Step.GIVE and step!=Step.DONE:
		var quiet := step==Step.CHOICE or (step==Step.SIT and _next>=2) or (step==Step.SILENCE and t<5.4)
		var who := "quiet" if quiet else ""
		if line>=101:
			var role: String = _cast[line-_line_base-1].role
			if role in ["mother","girl","boy"]:
				who = role+"_sad" if quiet else role
		world.family.serve(_hold,_taste,who,_voice(),still,_sharing)


func _lens(eye: Vector3, aim: Vector3, field: float, blend := 1.) -> void:
	var goal := Transform3D(Basis.looking_at(aim-eye,Vector3.UP),eye)
	var weight := 1. if still else blend
	world.camera.transform = _from.interpolate_with(goal,weight)
	world.camera.fov = lerpf(_start_fov,field,weight)
	world.camera.reset_physics_interpolation()


func _close() -> void:
	var t := elapsed
	match step:
		Step.OFFER:
			if t<3.87:
				_lens(Vector3(-3.21,1.375,.02),Vector3(-5.41,1.397,-.064),34.,smoothstep(0.,.76,t))
			else:
				_lens(Vector3(-4.364,1.166,.021),world.stations.plate.origin+Vector3.UP*.053,36.)
		Step.TAKE:
			var u := smoothstep(1.09,2.4,t)
			if still:
				u = 1. if t>=1.13 else 0.
			var end := Vector3(-2.87,EYE,-.68)
			var aim := end+Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Vector3.FORWARD
			if still and u==0.:
				_lens(Vector3(-4.364,1.166,.021),world.stations.plate.origin+Vector3.UP*.053,36.)
			else:
				_lens(end,aim,62.,u)
		Step.GIVE:
			if t<3.51:
				_lens(Vector3(.121,1.192,-3.874),Vector3(.054,.944,-4.732),48.,smoothstep(.0,2.28,t))
			elif t<10.6:
				_lens(Vector3(.367,1.065,-3.678),Vector3(.112,.959,-4.793),32.3)
			else:
				_lens(Vector3(.26,1.25,-3.22),Vector3(.02,1.042,-4.9),32.)
		_:
			_bench(t)


func _bench(t: float) -> void:
	var eye := Vector3(.685,1.064,-3.64)
	var point := Vector3(-.106,1.042,-4.943)
	var field := 29.
	if not still:
		match step:
			Step.SIT:
				if _next in [0,3]:
					eye = Vector3(.197,1.06,-3.47)
					point = Vector3(-.422,1.052,-4.78)
					field = 23.8
				elif _next in [2,4]:
					point = Vector3(-.036,1.126,-5.079)
					field = 20.6
			Step.CHOICE:
				point = Vector3(-.04,1.022,-5.06)
				field = 25.5
			Step.SHARE:
				if _next in [0,1]:
					point = Vector3(.021,.995,-4.745)
					field = 30.
				elif _next in [2,3]:
					eye = Vector3(.197,1.06,-3.47)
					point = Vector3(-.422,1.052,-4.78)
					field = 23.8
			Step.SILENCE:
				if t>3.86 and t<7.3:
					point = Vector3(.058,.907,-4.78)
					field = 25.
		if step in [Step.SHARE,Step.SILENCE] and t>float(_queue[-2][1])-1.34:
			eye = Vector3(.545,1.063,-3.821)
			point = Vector3(.157,1.01,-4.791)
			field = 28.6
	_lens(eye,point,field,smoothstep(0.,1.35,t))

extends "res://src/scenes/epilogue/camp.gd"
## Return to the same table. This visit reads the player's album without changing it.
const Room := preload("res://src/rendering/return_room.gd")
const PlayerTape := preload("res://src/rendering/tape_voice.gd")
const DeskSound := preload("res://src/rendering/return_sound.gd")
enum Beat { HOME, LIGHT, FAULT, REMOVE, FIT, RESEAT, THREAD, PLAY, AFTER, CHOICE, TOY, END, REWIND }
const WAIT := [6.,6.97,6.,6.94,.97,4.87,6.1,1.96,8.35,.26,9.21,6.4,4.72]
const VOICES := {Beat.HOME:[[1.87,0]], Beat.LIGHT:[[1.33,1],[4.37,2]], Beat.FAULT:[[1.7,3]],
		Beat.REMOVE:[[4.35,4]], Beat.THREAD:[[1.75,5]], Beat.AFTER:[[.8,6],[4.83,7]],
		Beat.TOY:[[4.77,8]], Beat.END:[[1.32,9]]}
const CUES := {Beat.HOME:[[1.12,"foot"]], Beat.LIGHT:[[.53,"light"]], Beat.FAULT:[[.89,"click"],[1.04,"motor"],[4.19,"click"]],
		Beat.REMOVE:[[1.23,"cloth"],[3.99,"clack"]], Beat.RESEAT:[[1.13,"cloth"],[3.98,"clack"]],
		Beat.THREAD:[[1.12,"turn"],[4.28,"turn"]], Beat.PLAY:[[.89,"click"]], Beat.AFTER:[[.02,"click"]],
		Beat.TOY:[[.84,"wind"],[1.48,"wind"],[2.26,"notes"]], Beat.REWIND:[[.89,"click"],[.97,"rewind"]]}
var part := Beat.HOME
var ready_at := .0
var from_photo := false
var resume_pose := false
var room := Room.new()
var monitor := PlayerTape.new()
var order: Array[int] = []
var thread := .0
var travel := .0
var lift := .0
var belt := .0
var buttons: Array[Button] = []
var _rows := 0
var _shade := ColorRect.new()
var _hint: Label
var _status: Label
var _read: Label
var _strip := ColorRect.new()
var _progress := ColorRect.new()
var _pulling := false
var _away := false
var _resume_tape := false
var _repeated := false
var _took := .0
var _voice: Dictionary
var _voice_at := .0
var _aim := Vector2.ZERO
var _offset := Vector2.ZERO


static func story() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/return_visit.json"))


func _ready() -> void:
	order = GameState.family_tape()
	words = story()
	var action_key := Controls.key_name(Controls.key_of("interact"))
	words.hold = words.hold % action_key
	words.skip = words.skip % action_key
	world = room
	sound = DeskSound.new()
	super()
	room.layout(GameState.graphics_quality())
	add_child(monitor)
	_strip.position = Vector2(716,885)
	_strip.size = Vector2(488,7)
	_strip.color = Color(.105,.077,.055,.83)
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_strip)
	_progress.color = Color("ffdfa2")
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(_progress)
	_status = _text(_stage,Vector2(92,88),27,Color("ffe2b6"))
	_stage.move_child(_status,_black.get_index())
	var badge := StyleBoxFlat.new()
	badge.bg_color = Color(.062,.046,.039,.84)
	badge.set_content_margin_all(12.)
	_status.add_theme_stylebox_override("normal",badge)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.position.y = 597
	_shade.size = Vector2(1920,483)
	var gradient := ShaderMaterial.new()
	gradient.shader = Shader.new()
	gradient.shader.code = """
shader_type canvas_item;
void fragment() {
	COLOR = vec4(.048,.031,.023,.70*smoothstep(.0,.47,UV.y));
}"""
	_shade.material = gradient
	_stage.add_child(_shade)
	_stage.move_child(_shade,_actions.get_index())
	_hint = _text(_stage,Vector2(70,1014),22,Color("eedabc"))
	_read = _text(_stage,Vector2(70,763),29,Color("fff5de"))
	for label in [_hint,_read]:
		_stage.move_child(label,_black.get_index())
		label.size.x = 1780
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in 3:
		var b := MenuStyle.button("",32)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_color_override("font_color",Color("e4dbcb"))
		b.add_theme_color_override("font_focus_color",Color("ffda9d"))
		b.add_theme_color_override("font_hover_color",Color("ffda9d"))
		b.add_theme_color_override("font_outline_color",Color("1e1914"))
		b.add_theme_constant_override("outline_size",6)
		b.pressed.connect(answer.bind(i))
		_actions.add_child(b)
		buttons.append(b)
	_enter(Beat.HOME)
	advance(.0,Vector2.ZERO)


func _enter(beat: Beat) -> void:
	part = beat
	elapsed = .0
	ready_at = WAIT[part]
	_actions.hide()
	_cue.hide()
	_read.hide()
	_hint.hide()
	_role.text = ""
	_caption.text = ""
	_aim = Vector2.ZERO
	_offset = Vector2.ZERO
	_pulling = false
	line = 0
	if _previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if part==Beat.REWIND:
		_took = travel
		_repeated = true


func _available() -> bool:
	return not ended and elapsed>=ready_at and not line and (part!=Beat.FIT or belt>=1.)


func _menu(labels: Array, focus := 0) -> void:
	_rows = labels.size()
	for i in buttons.size():
		var b := buttons[i]
		b.visible = i<_rows
		if b.visible:
			var wide := _rows==3
			MenuStyle.set_text(b,labels[i])
			b.size = Vector2(1140,60)
			b.position = Vector2(390,(795 if wide else 867)+i*65)
	_actions.show()
	if _previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	buttons[focus].grab_focus()


func answer(index: int) -> void:
	if not _available() or not _actions.visible or index<0 or index>=_rows:
		return
	if index==0:
		_enter(Beat.TOY)
	elif index==1:
		_enter(Beat.REWIND)
	else:
		_leave()


func _leave() -> void:
	resume_pose = from_photo
	finish()


func interact() -> void:
	if part==Beat.FIT and belt<1.:
		_pulling = true
		return
	if not _available():
		return
	if _actions.visible:
		for i in _rows:
			if buttons[i].has_focus():
				answer(i)
				return
		return
	match part:
		Beat.END:
			_leave()
		Beat.PLAY:
			_after_listening()
		Beat.HOME,Beat.LIGHT,Beat.FAULT,Beat.REMOVE,Beat.FIT,Beat.RESEAT,Beat.THREAD,Beat.TOY:
			_enter((part+1) as Beat)


func _after_listening() -> void:
	travel = monitor.duration
	monitor.stop()
	_enter(Beat.CHOICE if _repeated else Beat.AFTER)


func finish() -> void:
	monitor.stop()
	super()


func _notification(what: int) -> void:
	if what not in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_IN]:
		return
	if is_node_ready() and not ended and not Player.is_scripted_run():
		_set_away(what==NOTIFICATION_APPLICATION_FOCUS_OUT)


func _set_away(away: bool) -> void:
	if _away==away:
		return
	_away = away
	(sound as DeskSound).set_paused(away)
	if away:
		_pulling = false
		_resume_tape = monitor.playing and not monitor.paused
	if _resume_tape:
		monitor.pause(away)


func _input(event: InputEvent) -> void:
	if ended or _away or not is_visible_in_tree():
		return
	if part==Beat.FIT and belt<1. and (event.is_action("interact") or event.is_action("ui_accept")
			or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT)
			or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A)):
		if not event.is_echo() and (event.is_pressed() or not still):
			_pulling = event.is_pressed()
		get_viewport().set_input_as_handled()
		return
	var back := event.is_action_pressed("ui_left")
	var forward := event.is_action_pressed("ui_right")
	if event is InputEventJoypadButton and event.pressed:
		back = back or event.button_index==JOY_BUTTON_LEFT_SHOULDER
		forward = forward or event.button_index==JOY_BUTTON_RIGHT_SHOULDER
	if part==Beat.PLAY and monitor.playing and order.size()>1 and (back or forward):
		var paused := monitor.paused
		monitor.seek(posmod(monitor.index+(1 if forward else -1),order.size()))
		if paused:
			monitor.pause(true)
		travel = monitor.elapsed
		get_viewport().set_input_as_handled()
		return
	var special: bool = (event is InputEventKey and event.keycode==KEY_SPACE) or (
			event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT) or (
			event is InputEventJoypadButton and event.button_index==JOY_BUTTON_X)
	if special and part==Beat.PLAY:
		if monitor.playing and event.is_pressed() and not event.is_echo():
			monitor.pause(not monitor.paused)
	elif _actions.visible and (event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right")
			or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left")
			or (event is InputEventMouseButton and event.pressed and event.button_index in [
					MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN])):
		var down: bool = event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right") or (
				event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_WHEEL_DOWN)
		for i in _rows:
			if buttons[i].has_focus():
				buttons[posmod(i+(1 if down else -1),_rows)].grab_focus()
				break
	elif _actions.visible and event is InputEventMouse:
		return
	else:
		super(event)
		return
	get_viewport().set_input_as_handled()


func look(delta: Vector2) -> void:
	if _actions.visible or part not in [Beat.HOME,Beat.LIGHT,Beat.END] or ended:
		return
	if GameState.flag("invert_y"):
		delta.y *= -1.
	_aim = (_aim+delta).clamp(-Vector2.ONE,Vector2.ONE)


func advance(delta: float, movement: Vector2) -> void:
	if ended or _away:
		return
	var dt := clampf(delta,.0,.1)
	var before := elapsed
	elapsed += dt
	clock += dt
	sound.left = maxf(.0,sound.left-dt)
	look(movement.limit_length()*dt*.72)
	_offset = _offset.lerp(_aim,1.-exp(-dt*9.))
	if VOICES.has(part):
		_dialogue(before)
	for cue: Array in CUES.get(part,[]):
		if before<cue[0] and elapsed>=cue[0]:
			sound.cue(cue[1])
	match part:
		Beat.FIT:
			if _pulling and elapsed>=.9 and belt<1.:
				belt = minf(1.,belt+dt/1.76)
				if belt>=1.:
					_pulling = false
					ready_at = elapsed+1.18
					sound.cue("fit")
		Beat.REWIND:
			travel = _took*(1.-smoothstep(.97,4.35,elapsed))
			if _available():
				_enter(Beat.PLAY)
		Beat.PLAY:
			if before<.89 and elapsed>=.89:
				monitor.play(order)
			if elapsed>=.89:
				monitor.advance(dt)
				travel = monitor.elapsed
				if not monitor.playing:
					_after_listening()
		Beat.AFTER:
			if room.inscribed and before<3.07 and elapsed>=3.07:
				sound.cue("paper")
			if _available():
				_enter(Beat.CHOICE)
	_animate()
	_present()


func _dialogue(before: float) -> void:
	if line:
		speech = elapsed-_voice_at
		if speech>=float(_voice.seconds):
			_role.text = ""
			_caption.text = ""
			line = 0
	for cue: Array in VOICES[part]:
		if before<cue[0] and elapsed>=cue[0]:
			_voice_at = elapsed
			speech = .0
			line = 681+int(cue[1])
			_voice = words.lines[cue[1]]
			_role.text = str(_voice.speaker).to_upper()
			_caption.text = _voice.text
			ready_at = maxf(ready_at,elapsed+float(_voice.seconds)+.39)
			sound.say(line,_voice.clip)


func _animate() -> void:
	var t := elapsed
	var ease := .5 if still else smoothstep(.16,WAIT[part]-.22,t)
	var x := _offset.x*.084
	var y := _offset.y*.081
	var key := 2 if part==Beat.REWIND else 3
	var press := .0
	var reach := .0
	var mode := 0
	var action := 0
	var wind := .0
	var flap := .0
	var point := Vector3.ZERO
	room.sample(clock)
	room.warmth(.0 if part==Beat.HOME else clampf((t-.53)/.75,.0,1.) if part==Beat.LIGHT else 1.)
	match part:
		Beat.HOME:
			room.frame(Vector3(.38,1.48,2.3).lerp(Vector3(.16,1.36,1.91),ease),
					Vector3(-.05+x,1.04-y,-.29),37.,.066,.33)
		Beat.LIGHT:
			if t<4.04:
				room.frame(Vector3(.16,1.36,1.91-.33*ease),Vector3(-.05+x,1.04-y,-.29),37.,.066,.33)
			else:
				room.above(-.131+x,-.003-y,.941-.113*ease,.313,33.,-.083)
		Beat.REMOVE,Beat.RESEAT:
			var u := smoothstep(1.02,4.04,t)
			lift = u if part==Beat.REMOVE else 1.-u
			reach = smoothstep(.06,.97,t)*(1.-smoothstep(4.09,4.87,t))
			action = 2
			if part==Beat.REMOVE and t>4.99:
				room.above(.111,.038,.317,.087,32.,-.011,.091)
			else:
				room.above(.168,.036,.689,.146,31.,-.033,.089)
		Beat.FIT:
			reach = smoothstep(.0,.89,t)
			if belt>=1.:
				reach *= 1.-smoothstep(ready_at-1.11,ready_at-.21,t)
			action = 1
			room.above(.111,.038,.265,.06,31.,-.011,.091)
		Beat.THREAD:
			thread = smoothstep(1.11,4.48,t)
			reach = smoothstep(.08,1.06,t)*(1.-smoothstep(4.32,5.21,t))
			action = 1
			point = Room.Deck.tip_at(thread)+Vector3.BACK*.004
			room.above(-.04+.08*ease,-.013,.605,.155,32.,-.046)
		Beat.FAULT,Beat.PLAY,Beat.REWIND:
			# The hand leaves the key once, even if the tape is paused or seeks to zero.
			reach = smoothstep(.02,.825,t)*(1.-smoothstep(1.14,1.94,t))
			press = smoothstep(.81,.95,t)*(1.-.26*smoothstep(1.,1.24,t))
			if part==Beat.FAULT:
				press *= 1.-smoothstep(4.12,4.26,t)
			if part==Beat.REWIND:
				press *= 1.-smoothstep(4.35,4.47,t)
			mode = key if press>0. else 0
			point = Room.Deck.key_at(key)-Vector3.BACK*(.006*press)
			if t<1.97:
				room.above(.0,-.071,.488,.182,32.,.034)
			elif part==Beat.PLAY and monitor.playing:
				_listen_view()
			else:
				room.above(.0,.0,.68,.197,32.,-.044)
		Beat.AFTER:
			if room.photo:
				room.above(-.342,-.176,.464,.101,31.,-.018,.0)
				if room.inscribed:
					reach = smoothstep(2.16,3.04,t)*(1.-smoothstep(4.53,5.23,t))
					point = room.turn_card(smoothstep(3.09,4.47,t))
					action = 1
			else:
				room.above(-.337,.0,.446,.09,32.,-.04,.0)
		Beat.CHOICE:
			room.frame(Vector3(.047,1.29,1.39),Vector3(.138,.811,.22),31.,.092,.27)
		Beat.TOY:
			room.bird_view()
			reach = smoothstep(.06,.78,t)*(1.-smoothstep(2.13,2.82,t))
			action = 1
			wind = .5*(smoothstep(.82,1.41,t)+smoothstep(1.49,2.11,t))
			var spin := smoothstep(2.22,2.78,t)*(1.-smoothstep(7.46,9.21,t))
			flap = spin*(.5+.5*sin(17.*t-1.36*maxf(t-6.,.0)**2))
			point = room.base.to_local(room.toy.to_global(Room.Toy.KEY))
		Beat.END:
			room.frame(Vector3(.07,1.34,1.63).lerp(Vector3(-.174,1.388,1.31),ease),
					Vector3(-.329+x-.151*ease,1.044-y+.109*ease,-.641),34.,.083,.277)
	room.deck.sample(thread,travel,mode,.0 if monitor.paused else monitor.level,press)
	room.deck.repair(lift,belt)
	if action==2:
		point = room.deck.reel_grip()
	elif part==Beat.FIT:
		point = room.deck.belt_grip()
	room.hands.sample(point,reach,action)
	room.toy.sample(1.,1.,wind,flap)


func _listen_view() -> void:
	var u := monitor.topic_elapsed()
	var ease := .5 if still else smoothstep(2.95,7.44,u)
	if u<3.51:
		room.above(.0,.0,.68,.197,32.,-.044)
	elif u<7.47:
		if monitor.index==1:
			room.above(-.067,-.051,.382,.116,30.,.023)
		else:
			room.chair_view(ease)
	else:
		match order[monitor.index]:
			0:
				room.bird_view()
			1:
				room.above(-.337,.0,.446,.09,32.,-.04,.0)
			2:
				room.frame(Vector3(-.177,1.26,.37),Vector3(-.908,1.447,-1.47),30.,.08,.112)


func _present() -> void:
	preload("res://src/rendering/performance84.gd").mark(self,str(_voice.get("clip","")) if line and not still else "",speech,sound.voice)
	if not _hint:
		return
	var ready := _available()
	_black.modulate.a = 1.-smoothstep(.0,1.08,clock)
	_chapter.modulate.a = 1.-smoothstep(3.47,4.97,clock)
	_strip.visible = part==Beat.FIT and elapsed>=.88 and belt<1.
	_cue.visible = ready and part in [Beat.HOME,Beat.LIGHT,Beat.FAULT,Beat.REMOVE,Beat.FIT,Beat.RESEAT,Beat.THREAD,Beat.TOY,Beat.END]
	if _strip.visible:
		_progress.size = Vector2(belt*_strip.size.x,_strip.size.y)
		_cue.visible = true
		_cue.text = words.single if still else words.hold
	elif _cue.visible:
		_cue.text = words.pose if part==Beat.END and from_photo else words.prompts[part]
	_status.visible = part==Beat.PLAY and monitor.playing
	if _status.visible:
		var status: String = words.pause if monitor.paused else words.tape
		_status.text = "%s     %02d∶%02d     ·     %s"%[status,int(travel/60.),int(travel)%60,monitor.title]
		_role.text = monitor.speaker.to_upper()
		_caption.text = monitor.text
	_hint.visible = part==Beat.PLAY and ready
	if _hint.visible:
		var toggle: String = words.paused if monitor.paused else words.pause
		_hint.text = toggle+"   ·   "+words.controls+"         "+(words.change+"         " if order.size()>1 else "")+words.skip
	_read.visible = ready and part==Beat.CHOICE
	_shade.visible = _read.visible
	if _read.visible and not _actions.visible:
		_read.position.y = 721
		_read.text = words.choosing
		_menu([words.toy,words.again,words.pose if from_photo else words.leave])
	if _noise.visible:
		_noise.text = words.get(sound.caption,words.air) if sound.left>0. else (
				words.play if monitor.playing and not monitor.paused else words.air)

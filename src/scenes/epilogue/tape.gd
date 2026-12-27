extends "res://src/scenes/epilogue/camp.gd"
## Recording and audition are local. Only accepting a complete take writes the profile.
const Room := preload("res://src/rendering/tape_room.gd")
const PlayerTape := preload("res://src/rendering/tape_voice.gd")
const DeskSound := preload("res://src/rendering/lida_sound.gd")
enum Beat { HOME, PHOTO, THREAD, GUIDE, LOAD, ASK, LIVE, STOP, REWIND, PLAY, END, RESULT, PRIOR }
const WAIT := [7.03,6.83,2.77,3.55,3.72,2.12,0.,2.34,4.87,1.96,7.88,1.14,1.51]
const VOICES := {Beat.HOME:[[1.33,0],[4.98,1]],Beat.PHOTO:[[.68,2],[4.21,3]],Beat.END:[[.79,13],[4.,14]]}
var part := Beat.HOME
var ready_at := .0
var from_photo := false
var resume_pose := false
var for_visit := false
var next_visit := false
var room := Room.new()
var monitor := PlayerTape.new()
var order: Array[int] = []
var prior: Array[int] = []
var saved := false
var thread := .0
var travel := .0
var mode := 0
var buttons: Array[Button] = []
var _rows := 0
var _choices: Array[int] = []
var _shade := ColorRect.new()
var _hint: Label
var _status: Label
var _read: Label
var _issue := ""
var _took := .0
var _existing := false
var _repeated := false
var _voice: Dictionary
var _voice_at := .0
var _aim := Vector2.ZERO
var _offset := Vector2.ZERO
var _whirr := AudioStreamPlayer.new()


static func story() -> Dictionary:
	return PlayerTape.story()


func _ready() -> void:
	prior = GameState.family_tape()
	words = story()
	world = room
	sound = DeskSound.new()
	super()
	room.layout(GameState.graphics_quality())
	add_child(monitor)
	_whirr.bus = Sfx.WORLD_BUS
	add_child(_whirr)
	_whirr.stream = _rewinding()
	_whirr.volume_db = -11.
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
	for i in 4:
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
	_enter(Beat.HOME if prior.is_empty() else Beat.PRIOR)
	advance(.0,Vector2.ZERO)


func _enter(beat: Beat) -> void:
	part = beat
	elapsed = .0
	ready_at = WAIT[part]
	_issue = ""
	_actions.hide()
	_cue.hide()
	_read.hide()
	_hint.hide()
	_role.text = ""
	_caption.text = ""
	_aim = Vector2.ZERO
	_offset = Vector2.ZERO
	line = 0
	if _previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	match part:
		Beat.HOME:
			order.clear()
			_took = .0
			travel = .0
			_existing = false
			_repeated = false
			saved = false
		Beat.ASK:
			if not order.is_empty():
				ready_at = .48
		Beat.LIVE:
			var take: Array[int] = [order.back()]
			monitor.play(take,0,true)
		Beat.PRIOR:
			_existing = true
			order = prior.duplicate()
		Beat.PLAY:
			travel = .0
		Beat.STOP:
			monitor.stop()


func _available() -> bool:
	return not ended and elapsed>=ready_at and not line and part!=Beat.LIVE


func _menu(labels: Array, focus := 0) -> void:
	_rows = labels.size()
	for i in buttons.size():
		var b := buttons[i]
		b.visible = i<_rows
		if b.visible:
			var top := 742 if _rows==4 else 795 if _rows==3 else 867
			MenuStyle.set_text(b,labels[i])
			b.size = Vector2(1140,60)
			b.position = Vector2(390,top+i*63)
	_actions.show()
	if _previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	buttons[focus].grab_focus()


func answer(index: int) -> void:
	if not _available() or not _actions.visible or index<0 or index>=_rows:
		return
	match part:
		Beat.ASK:
			if index==_choices.size():
				_enter(Beat.STOP)
			else:
				order.append(_choices[index])
				_enter(Beat.LIVE)
		Beat.RESULT:
			if index==1:
				_repeated = true
				_enter(Beat.REWIND)
			elif index==2:
				_leave()
			elif GameState.keep_family_tape(order,not prior.is_empty()):
				saved = true
				prior = order.duplicate()
				_enter(Beat.PRIOR)
			else:
				_issue = words.error
				MenuStyle.set_text(buttons[0],words.retry)
		Beat.PRIOR:
			if index==0:
				_enter(Beat.PLAY)
			elif index==1:
				_enter(Beat.HOME)
			else:
				next_visit = index==2
				_leave()


func _leave() -> void:
	resume_pose = from_photo
	finish()


func interact() -> void:
	if not _available():
		return
	if _actions.visible:
		for i in _rows:
			if buttons[i].has_focus():
				answer(i)
				return
		return
	if part==Beat.PLAY:
		_after_listening()
	elif part in [Beat.HOME,Beat.PHOTO,Beat.THREAD,Beat.GUIDE,Beat.LOAD,Beat.STOP,Beat.REWIND]:
		_enter((part+1) as Beat)


func _after_listening() -> void:
	monitor.stop()
	if _existing:
		_enter(Beat.PRIOR)
	elif _repeated:
		_enter(Beat.RESULT)
	else:
		_enter(Beat.END)


func finish() -> void:
	_whirr.stop()
	monitor.stop()
	super()


func _input(event: InputEvent) -> void:
	if ended or not is_visible_in_tree():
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
	if _actions.visible or part not in [Beat.HOME,Beat.PHOTO,Beat.LOAD] or ended:
		return
	if GameState.flag("invert_y"):
		delta.y *= -1.
	_aim = (_aim+delta).clamp(-Vector2.ONE,Vector2.ONE)


func advance(delta: float, movement: Vector2) -> void:
	if ended:
		return
	var dt := clampf(delta,.0,.1)
	var before := elapsed
	elapsed += dt
	clock += dt
	sound.left = maxf(.0,sound.left-dt)
	look(movement.limit_length()*dt*.72)
	_offset = _offset.lerp(_aim,1.-exp(-dt*9.))
	if part in [Beat.HOME,Beat.PHOTO,Beat.END]:
		_dialogue(before)
		if part==Beat.END and _available():
			_enter(Beat.RESULT)
	if part==Beat.PHOTO and before<.35 and elapsed>=.35:
		sound.cue("cloth")
	if part in [Beat.THREAD,Beat.GUIDE,Beat.LOAD] and before<.71 and elapsed>=.71:
		sound.cue("touch")
		sound.caption = "turn"
	if part in [Beat.ASK,Beat.STOP,Beat.REWIND,Beat.PLAY] and before<.89 and elapsed>=.89:
		if part!=Beat.ASK or order.is_empty():
			sound.cue("click")
		if part==Beat.REWIND:
			_whirr.play()
		if part==Beat.PLAY:
			monitor.play(order)
	if part==Beat.LIVE:
		monitor.advance(dt)
		travel = _took+monitor.elapsed
		if not monitor.playing:
			_took = travel
			_enter(Beat.ASK if order.size()<3 else Beat.STOP)
	elif part==Beat.PLAY and elapsed>=.89:
		monitor.advance(dt)
		travel = monitor.elapsed
		if not monitor.playing:
			_after_listening()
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
			line = 671+int(cue[1])
			_voice = words.lines[cue[1]]
			_role.text = str(_voice.speaker).to_upper()
			_caption.text = _voice.text
			ready_at = maxf(ready_at,elapsed+float(_voice.seconds)+.39)
			sound.say(line,_voice.clip)


func _mouth() -> float:
	if not line:
		return .0
	var levels: Array = _voice.levels
	var frame := speech*20.
	var i := mini(levels.size()-1,int(frame))
	var strength := lerpf(levels[i],levels[mini(i+1,levels.size()-1)],frame-i)*.01
	return preload("res://src/rendering/performance84.gd").speaker_level(self,strength)


func _animate() -> void:
	if not line and part==Beat.LIVE and not still:
		monitor.mark_live(self)
	else:
		preload("res://src/rendering/performance84.gd").mark(self,str(_voice.get("clip","")) if line and not still else "",speech,sound.voice)
	var t := elapsed
	var key := 0
	var pinch := false
	var press := .0
	var reach := .0
	var level := .0 if monitor.paused else monitor.level
	var look_at_other := .0
	var smile := .51
	var mouth := Vector2.ZERO
	if line:
		if _voice.role=="lida":
			mouth.x = _mouth()
		else:
			mouth.y = _mouth()
	elif part==Beat.LIVE and monitor.line>=0:
		var live := preload("res://src/rendering/performance84.gd").speaker_level(self,level)
		if words.lines[monitor.line].role=="lida":
			mouth.x = live
		else:
			mouth.y = live
	var ease := .64 if still else smoothstep(.16,WAIT[part]-.22,t) if WAIT[part]>.8 else .5
	var x := _offset.x*.018
	var y := _offset.y*.019
	thread = float(part>Beat.LOAD)
	mode = 0
	match part:
		Beat.HOME:
			room.frame(Vector3(.433,1.51,2.38).lerp(Vector3(.105,1.329,1.659),ease),
					Vector3(3.*x,1.006-3.*y,.04),31.,.097,.35)
			look_at_other = smoothstep(.71,2.03,t)
		Beat.PHOTO:
			room.above(-.298-.051*ease+x,.0-y,.631-.186*ease,.142-.056*ease,32.,-.044)
		Beat.THREAD:
			pinch = true
			reach = smoothstep(.12,1.12,t)
			thread = .26*smoothstep(1.13,2.61,t)
			room.above(-.016-.054*ease,-.008,.763-.286*ease,.161,31.,-.051)
		Beat.GUIDE:
			pinch = true
			reach = 1.
			thread = .26+.48*smoothstep(.34,3.21,t)
			room.above(-.051+.098*ease,-.041,.411,.159,32.,-.028)
		Beat.LOAD:
			pinch = true
			thread = .74+.26*smoothstep(.21,2.75,t)
			reach = 1.-smoothstep(1.94,3.27,t)
			room.above(.081-.073*ease+x,.003+y,.459+.218*ease,.134,31.,-.027)
		Beat.LIVE:
			mode = 1
			press = .74
			var u := monitor.elapsed
			var choice := order.back() as int
			var boy := u<PlayerTape.LEADER+float(words.lines[4+3*choice].seconds)+.14
			look_at_other = .96 if boy else 1.-smoothstep(3.9,5.6,u)+smoothstep(7.5,9.1,u)
			if boy:
				room.frame(Vector3(-.311,1.235,.908),Vector3(.269,1.06,-.301),28.,.09,.31)
			elif u>monitor.duration-float(words.lines[6+3*choice].seconds)-PlayerTape.TAIL-.12 and choice!=2:
				if choice==0:
					room.above(.388,.151,.448,.266,28.,-.065)
				else:
					room.above(-.317,-.02,.332,.128,30.,.024)
			else:
				var p := .56 if still else smoothstep(2.4,10.6,u)
				room.frame(Vector3(.296,1.267,1.12).lerp(Vector3(.112,1.24,.81),p),
						Vector3(-.291,1.105,-.335),29.,.137,.19)
				smile = .18 if choice==1 else .91
		Beat.ASK,Beat.STOP,Beat.REWIND,Beat.PLAY:
			key = 1 if part==Beat.ASK else 2 if part==Beat.REWIND else 3 if part==Beat.PLAY else 0
			var holding := part==Beat.ASK and not order.is_empty()
			var active := holding or t>=.81
			if not holding:
				reach = smoothstep(.02,.825,t)*(1.-smoothstep(1.14,1.94,t))
				press = smoothstep(.81,.95,t)*(1.-.26*smoothstep(1.,1.24,t))
			else:
				press = .74
			if part==Beat.REWIND:
				travel = _took*(1.-smoothstep(.97,4.35,t))
				active = t>=.81 and t<4.39
			if part==Beat.STOP:
				press *= 1.-smoothstep(1.12,1.46,t)
			mode = key if active else 0
			if key!=0 and not active:
				press = .0
			if not holding and t<1.97:
				room.above(.0,-.071,.488,.182,32.,.034)
			elif part==Beat.ASK:
				look_at_other = .944
				room.frame(Vector3(.074,1.274,1.422),Vector3(-.029,1.018,.0),31.,.091,.29)
			elif part==Beat.PLAY and monitor.elapsed>4.22 and monitor.elapsed<8.88:
				look_at_other = smoothstep(4.28,7.23,monitor.elapsed)
				room.frame(Vector3(.266,1.238,1.391),Vector3(.011,1.023,-.01),30.,.11,.36)
			elif part==Beat.PLAY and monitor.index==1:
				var slide := .5 if still else smoothstep(13.,22.,monitor.elapsed)
				room.above(-.146-.144*slide,-.014,.823-.239*slide,.317-.182*slide,33.,-.077)
			elif part==Beat.PLAY and monitor.index==2 and monitor.elapsed>27.3:
				look_at_other = .71
				room.frame(Vector3(-.47,1.167,1.2),Vector3(-.071,.929,.028),30.,.106,.36)
			else:
				room.above(.0,.0,.68,.197,32.,-.044)
		Beat.END:
			room.frame(Vector3(.155,1.292,1.67-.23*ease),Vector3(-.024,1.053,.0),29.,.094,.33)
			look_at_other = smoothstep(.26,2.31,t)
			smile = .867
		Beat.RESULT,Beat.PRIOR:
			room.above(-.104,-.055,.925,.263,32.,-.039)
	room.pose(clock,thread,travel,mode,level,press,reach,pinch,key,mouth,look_at_other,smile)


func _present() -> void:
	if not _hint:
		return
	var ready := _available()
	_black.modulate.a = 1.-smoothstep(.0,1.08,clock)
	_chapter.modulate.a = 1.-smoothstep(3.47,4.97,clock)
	_cue.visible = ready and part in [Beat.HOME,Beat.PHOTO,Beat.THREAD,Beat.GUIDE,Beat.LOAD,Beat.STOP,Beat.REWIND]
	if _cue.visible:
		_cue.text = words.prompts[part]
	_status.visible = part in [Beat.LIVE,Beat.PLAY] and monitor.playing
	_status.modulate = Color("ffac8f") if part==Beat.LIVE else Color("fff3dc")
	if part in [Beat.LIVE,Beat.PLAY]:
		var status := "●   ЗАПИСЬ" if part==Beat.LIVE else "▶   ЛЕНТА"
		if monitor.paused:
			status = "Ⅱ   ПАУЗА"
		_status.text = "%s     %02d∶%02d     ·     %s"%[status,int(travel/60.),int(travel)%60,monitor.title]
		_role.text = monitor.speaker.to_upper()
		_caption.text = monitor.text
	_hint.visible = part==Beat.PLAY and ready
	if _hint.visible:
		_hint.text = (words.resume if monitor.paused else words.control)+"       ·       "+words.skip
	if for_visit and part==Beat.HOME and ready:
		_hint.text = words.need_tape
		_hint.show()
	_read.visible = ready and part in [Beat.ASK,Beat.RESULT,Beat.PRIOR]
	_shade.visible = _read.visible
	if _read.visible:
		_read.position.y = 680 if part==Beat.PRIOR else 721
		var note := words.done as String
		if part==Beat.ASK:
			note = words.prompts[part]
		elif part==Beat.RESULT:
			var topics := PackedStringArray()
			for q in order:
				topics.append(words.titles[q])
			note = "   ·   ".join(topics)
		_read.text = note if _issue.is_empty() else _issue
		if not _actions.visible:
			match part:
				Beat.ASK:
					var labels := []
					_choices.clear()
					for q in 3:
						if not q in order:
							_choices.append(q)
							labels.append(words.questions[q])
					if not order.is_empty():
						labels.append(words.end)
					_menu(labels)
				Beat.RESULT:
					_menu([words.save if prior.is_empty() else words.replace,words.again,
							words.leave if prior.is_empty() else words.keep])
				Beat.PRIOR:
					var focus := (2 if for_visit else 3) if saved else 0
					_menu([words.listen,words.fresh,words.visit,words.pose if from_photo else words.leave],focus)
	if _noise.visible:
		_noise.text = words.get(sound.caption,words.air) if sound.left>0. else (
				words.wind if mode==2 else words.song if monitor.playing and not monitor.paused else words.air)


static func _rewinding() -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(2*79380)
	var phase := .0
	for i in 79380:
		var t := i/22050.
		var speed := smoothstep(.0,.49,t)*(1.-smoothstep(2.89,3.56,t))
		phase += TAU*(56.+speed*(323.-t*32.+4.*sin(19.*t)))/22050.
		var value := (.092*sin(phase)+.043*sin(phase*2.)+.029*sin(.518*phase))*(1.+.14*cos(phase*.073))
		bytes.encode_s16(i*2,roundi(value*speed*32767.))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	clip.data = bytes
	return clip

extends "res://src/scenes/epilogue/camp.gd"
## Only the final decision on a completed inscription touches the profile.
const Room := preload("res://src/rendering/keepsake_table.gd")
const Ink := Room.Ink
const TableSound := preload("res://src/rendering/lida_sound.gd")
const Scratch := preload("res://src/rendering/reply_sound.gd")
enum Beat { HOME, PRINT, TURN, CHOOSE, WRITE, READ, MOUNT, BOTH }
const WAIT := [6.36,6.52,7.86,3.98,24.45,1.42,8.34,8.52]
const VOICES := {
	Beat.HOME:[[1.52,1]],Beat.PRINT:[[1.44,2]],Beat.TURN:[[4.57,3]],Beat.CHOOSE:[[.38,4]],
	Beat.WRITE:[[9.46,5],[13.17,6]],Beat.MOUNT:[[4.64,7]],Beat.BOTH:[[.92,8]]
}
const FOLEY := {
	Beat.PRINT:[[.45,"cloth"]],Beat.TURN:[[1.34,"paper"],[3.85,"touch"]],
	Beat.WRITE:[[.33,"cloth"],[22.85,"cloth"]],Beat.MOUNT:[[1.13,"paper"],[3.86,"touch"]],
	Beat.BOTH:[[5.08,"notes"]]
}
var part := Beat.HOME
var ready_at := .0
var from_photo := false
var resume_pose := false
var next_tape := false
var room := Room.new()
var scratch := Scratch.new()
var snapshot: Image
var previous := -1
var selected := 0
var progress := .0
var reverse := .0
var mounted := .0
var saved := false
var buttons: Array[Button] = []
var _voice: Dictionary
var _voice_at := .0
var _hint: Label
var _read: Label
var _issue := ""
var _forward := false
var _again := false
var _turn_start := -4.
var _back := false
var _aim := Vector2.ZERO
var _offset := Vector2.ZERO
var _rows := 0


static func story() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/keepsake.json"))


func _ready() -> void:
	snapshot = GameState.first_print()
	if snapshot==null:
		call_deferred("emit_signal","closed")
		return
	previous = GameState.first_inscription()
	words = story()
	world = room
	sound = TableSound.new()
	super()
	room.layout(snapshot,GameState.graphics_quality())
	scratch.mount(sound)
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
	if previous>=0:
		selected = previous
		_again = true
		_back = true
		room.set_note(selected)
		_enter(Beat.BOTH)
	else:
		_enter(Beat.HOME)
	advance(.0,Vector2.ZERO)


func _enter(beat: Beat) -> void:
	part = beat
	_turn_start = -4.
	elapsed = .0
	ready_at = WAIT[part]
	_issue = ""
	_actions.hide()
	_cue.hide()
	_read.hide()
	_hint.hide()
	_role.text = ""
	_caption.text = ""
	_forward = false
	_aim = Vector2.ZERO
	_offset = Vector2.ZERO
	if part==Beat.WRITE:
		progress = .0
		room.prepare_note(selected)
	if part==Beat.CHOOSE and _again:
		ready_at = .41
	if part==Beat.MOUNT:
		_back = false
	if part==Beat.BOTH and _again and not saved:
		ready_at = 2.26
	if _previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _available() -> bool:
	return not ended and elapsed>=ready_at and not line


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
	match part:
		Beat.CHOOSE:
			selected = index
			_enter(Beat.WRITE)
		Beat.READ:
			if index==1:
				_again = true
				room.set_note(previous)
				_enter(Beat.CHOOSE)
				return
			if not GameState.keep_first_inscription(selected,previous>=0,snapshot):
				_issue = words.error
				MenuStyle.set_text(buttons[0],words.retry)
				return
			saved = true
			previous = selected
			_enter(Beat.MOUNT)
		Beat.BOTH:
			if index==1:
				_again = true
				_back = false
				_enter(Beat.CHOOSE)
			else:
				next_tape = index==2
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
	if part in [Beat.HOME,Beat.PRINT,Beat.TURN,Beat.MOUNT]:
		_enter((part+1) as Beat)


func finish() -> void:
	scratch.player.stop()
	super()


func _input(event: InputEvent) -> void:
	if ended or not is_visible_in_tree():
		return
	var special: bool = (event is InputEventKey and event.keycode==KEY_SPACE) or (
			event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT) or (
			event is InputEventJoypadButton and event.button_index==JOY_BUTTON_X)
	if special and part in [Beat.WRITE,Beat.BOTH]:
		if part==Beat.WRITE:
			_forward = event.is_pressed()
		elif _available() and event.is_pressed() and not event.is_echo():
			_turn()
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


func _turn() -> void:
	_turn_start = elapsed
	_back = not _back
	ready_at = elapsed+2.03
	_actions.hide()
	_sound("paper")


func look(delta: Vector2) -> void:
	if _actions.visible or part not in [Beat.HOME,Beat.PRINT,Beat.TURN] or ended:
		return
	if GameState.flag("invert_y"):
		delta.y *= -1.
	_aim = (_aim+delta).clamp(-Vector2.ONE,Vector2.ONE)


func _sound(id: String) -> void:
	if id=="paper":
		sound.foley.stream = TableSound.Stove._clip(&"sheet")
		sound.foley.volume_db = -16.
		sound.foley.pitch_scale = .91
		sound.foley.play()
		sound.caption = id
		sound.left = 1.15
	else:
		sound.cue(id)


func _dialogue(before: float) -> void:
	if line:
		speech = elapsed-_voice_at
		if speech>=float(_voice.seconds):
			_role.text = ""
			_caption.text = ""
			line = 0
	if _again and (part==Beat.CHOOSE or (part==Beat.BOTH and not saved) or (part==Beat.WRITE and 666 in sound.played)):
		return
	for cue: Array in VOICES.get(part,[]):
		if before<cue[0] and elapsed>=cue[0] and (660+int(cue[1])) not in sound.played:
			_voice_at = elapsed
			speech = .0
			line = 660+int(cue[1])
			_voice = words.lines[cue[1]-1]
			_role.text = str(_voice.speaker).to_upper()
			_caption.text = _voice.text
			ready_at = maxf(ready_at,elapsed+float(_voice.seconds)+.53)
			sound.say(line,_voice.clip)


func _mouth() -> float:
	if not line:
		return .0
	var levels: Array = _voice.levels
	var frame := speech*20.
	var i := mini(levels.size()-1,int(frame))
	var strength := lerpf(levels[i],levels[mini(i+1,levels.size()-1)],frame-i)*.01
	return preload("res://src/rendering/performance84.gd").speaker_level(self,strength)


func advance(delta: float, movement: Vector2) -> void:
	if ended:
		return
	var dt := clampf(delta,.0,.1)
	var before := elapsed
	var hurry := _forward and part==Beat.WRITE and not line and (elapsed<8.9 or elapsed>16.9)
	elapsed += dt*(3.25 if hurry else 1.)
	clock += dt
	sound.left = maxf(.0,sound.left-dt)
	look(movement.limit_length()*dt*.72)
	_offset = _offset.lerp(_aim,1.-exp(-dt*9.))
	for cue: Array in FOLEY.get(part,[]):
		if before<cue[0] and elapsed>=cue[0]:
			_sound(cue[1])
	_dialogue(before)
	_animate()
	if part==Beat.WRITE and _available():
		room.set_note(selected)
		_enter(Beat.READ)
	_present()


func _animate() -> void:
	preload("res://src/rendering/performance84.gd").mark(self,str(_voice.get("clip","")) if line and not still else "",speech,sound.voice)
	var t := elapsed
	var gaze := .0
	var reach := .0
	var flap := .0
	var contact := .0
	var ease := .51 if still else smoothstep(.18,WAIT[part]-.43,t)
	var x := _offset.x*.016
	var y := _offset.y*.014
	reverse = float(part>=Beat.CHOOSE and part<Beat.MOUNT)
	mounted = .0
	match part:
		Beat.HOME:
			gaze = 1.-smoothstep(3.21,5.46,t)
			room.frame(Vector3(.534,1.534,2.24).lerp(Vector3(.169,1.306,1.559),ease),
					Vector3(-.03+3.*x,1.03-3.*y,0),31.,.097,.34)
		Beat.PRINT:
			room.above(.046+.092*ease+x,.001-y,.633-.168*ease,.173-.102*ease,32.,-.052)
		Beat.TURN:
			var u := clampf((t-.43)/4.21,.0,1.)
			reverse = smoothstep(.211,.83,u)
			reach = smoothstep(.0,.214,u)*(1.-smoothstep(.831,1.,u))
			room.above(.128+x,.008-y,.46+.069*sin(reverse*PI),.099,31.,-.064)
		Beat.CHOOSE:
			room.frame(Vector3(.122,1.287,1.389),Vector3(-.081,1.049,.0),31.,.09,.29)
			gaze = .97
		Beat.WRITE:
			var appear := smoothstep(.0,1.38,t)*(1.-smoothstep(22.69,24.07,t))
			progress = clampf((t-1.42)/21.17,.0,1.)
			room.write(progress,appear,clock)
			contact = float(progress>0. and progress<1.)*(1.-smoothstep(.025,.61,room.point.z))
			var close := .0 if still else smoothstep(1.3,4.35,t)*(1.-smoothstep(19.43,23.9,t))
			var drift := smoothstep(.03,.92,progress)
			room.above(.157-.012*close,-.011+(.033-.034*drift)*close,.465-.098*close,.081-.024*close,30.,-.013)
		Beat.READ:
			room.above(.157,-.032,.47,.049,30.)
		Beat.MOUNT:
			var u := clampf((t-.35)/4.46,.0,1.)
			reverse = 1.-smoothstep(.176,.776,u)
			reach = smoothstep(.0,.165,u)*(1.-smoothstep(.82,.99,u))
			mounted = smoothstep(.71,.81,u)
			var retreat := .84 if still else smoothstep(2.98,6.21,t)
			room.above(.143*(1.-retreat),-.012,lerpf(.5,.767,retreat),.14,31.,-.039)
		Beat.BOTH:
			var u := clampf((elapsed-_turn_start)/1.94,.0,1.)
			reverse = smoothstep(.19,.81,u)
			if not _back:
				reverse = 1.-reverse
			reach = smoothstep(.0,.179,u)*(1.-smoothstep(.823,1.,u))
			mounted = 1.-reverse
			if (not _again or saved) and t<5.53:
				room.frame(Vector3(.063,1.292,1.58),Vector3(-.038,1.051,0.),30.,.08,.38)
				gaze = 1.-smoothstep(2.92,5.04,t)
				flap = pow(sin(t*PI/.63),2.)*(1.-smoothstep(1.86,3.54,t))
			else:
				var nearer := reverse if not still else float(_back)
				var focus := .154*nearer
				room.above(focus,-.035-.011*(1.-nearer),.762-.268*nearer,.095,31.)
	scratch.rub(contact,clock)
	room.table(clock,line,_mouth(),gaze,reverse,mounted,reach,flap)


func _present() -> void:
	if not _hint:
		return
	var ready := _available()
	_black.modulate.a = 1.-smoothstep(.0,1.1,clock)
	_chapter.modulate.a = 1.-smoothstep(3.55,4.79,clock)
	_cue.visible = ready and part in [Beat.HOME,Beat.PRINT,Beat.TURN,Beat.MOUNT]
	_cue.text = words.prompts[part]
	_hint.visible = part==Beat.WRITE or (part==Beat.BOTH and ready)
	_hint.text = words.turn if part==Beat.BOTH else words.quicker
	_read.visible = false
	if not line:
		_role.text = ""
		if part==Beat.READ or (part==Beat.BOTH and _back and ready):
			_read.text = str(Ink.TEXT[selected]).replace("\n","   ")
			_read.visible = true
		if part==Beat.READ and _issue!="":
			_read.text = _issue
		if ready and not _actions.visible:
			match part:
				Beat.CHOOSE:
					var choices := []
					for s: String in Ink.TEXT:
						choices.append(s.get_slice("\n",0)+" "+s.get_slice("\n",1))
					_menu(choices,selected)
				Beat.READ:
					var keep: String = words.prompts[Beat.READ]
					if previous>=0:
						keep = words.same if selected==previous else words.replace
					_menu([keep,words.again])
				Beat.BOTH:
					_menu([words.pose if from_photo else words.prompts[part],words.edit,words.tape])
		if part==Beat.CHOOSE and ready:
			_read.text = words.choose
			_read.position.y = 727
			_read.visible = true
		else:
			_read.position.y = 727 if part==Beat.BOTH else 784
	if _noise.visible:
		_noise.text = words.lead if scratch.player.volume_linear>.03 else (
				words.get(sound.caption,words.air) if sound.left>0. else words.air)

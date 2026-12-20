extends Control
## Clocks for the different parts of breakfast are local to each part.
## A pause over a choice cannot truncate a line or affect the next gesture.
signal closed
const Room := preload("res://src/rendering/morning_room.gd")
const Man := preload("res://src/rendering/morning_commander.gd")
const Meal := preload("res://src/rendering/morning_breakfast.gd")
const Sound := preload("res://src/rendering/morning_audio.gd")
const FRAME := Vector2(1920,1080)
enum Stage { WAKE, ASK, TELL, QUIET, OFFER, SHARE, END }
const RISE := 8.05
const ANSWER := 12.21
const DIVIDE := 4.19
const FINISH := 8.68
# Start, zero-based index in morning.json, end of subtitle.
const LINES := {
	Stage.WAKE:[[.76,0,2.49],[2.71,1,5.81],[6.05,2,7.92]],
	Stage.ASK:[[4.78,3,6.62],[6.98,4,9.14],[9.53,5,12.03]],
	Stage.TELL:[[.49,6,2.74],[2.97,7,6.18],[6.59,8,8.62],[9.13,9,12.37]],
	Stage.QUIET:[[1.79,10,5.41]],
	Stage.OFFER:[[.34,11,2.01],[2.35,12,3.87]],
	Stage.SHARE:[[.34,13,2.99]]
}
const MARKS := {Stage.ASK:[[.07,&"cloth"],[3.32,&"bench"]],Stage.SHARE:[[1.14,&"bread"],[2.82,&"lay"]]}
var words: Dictionary
var room := Room.new()
var man := Man.new()
var meal := Meal.new()
var sound := Sound.new()
var still := false
var stage := Stage.WAKE
var elapsed := 0.
var clock := 0.
var told := false
var _stage := Control.new()
var _chapter := Control.new()
var _actions := Control.new()
var _talk: Button
var _silence: Button
var _caption: Label
var _role: Label
var _cue: Label
var _noise: Label
var _black := ColorRect.new()
var _current := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	still = GameState.flag("reduce_motion")
	add_child(_stage)
	_stage.size = FRAME
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit)
	_fit()
	var screen := SubViewportContainer.new()
	_viewport(screen,room)
	room.build(screen)
	room.add_child(man)
	room.add_child(meal)
	meal.build(GameState.graphics_quality())
	add_child(sound)
	_titles()
	_present()


func _viewport(screen: SubViewportContainer, body: Node3D) -> void:
	_stage.add_child(screen)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.size = Vector2i(FRAME)
	view.gui_disable_input = true
	view.own_world_3d = true
	if GameState.graphics_quality()>0:
		view.msaa_3d = Viewport.MSAA_2X
	else:
		view.scaling_3d_scale = .72
	screen.add_child(view)
	view.add_child(body)


func _fit() -> void:
	var ratio := minf(size.x/FRAME.x,size.y/FRAME.y)
	_stage.scale = Vector2.ONE*ratio
	_stage.position = (size-FRAME*ratio)*.5


func _text(parent: Control, at: Vector2, size_px: int, shade: Color) -> Label:
	var label := MenuStyle.label("",size_px,shade)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = at
	label.add_theme_color_override("font_shadow_color",Color(0,0,0,.95))
	label.add_theme_constant_override("shadow_offset_y",2)
	label.add_theme_constant_override("shadow_outline_size",3)
	parent.add_child(label)
	return label


func _titles() -> void:
	var white := Color("fff8e9")
	var tint := Color("e7c99b")
	var shade := ColorRect.new()
	shade.size = FRAME
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.material = room._shader("""
shader_type canvas_item;
void fragment(){
	float a=.79*smoothstep(.688,1.017,UV.y);
	a+=.34*(1.-smoothstep(0.,.26,UV.y));
	COLOR=vec4(.015,.014,.012,a);
}""")
	_stage.add_child(shade)
	_chapter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_chapter)
	_text(_chapter,Vector2(92,76),21,tint).text = words.where
	_text(_chapter,Vector2(88,112),55,white).text = words.entry
	_role = _text(_stage,Vector2(70,882),24,tint)
	_caption = _text(_stage,Vector2(70,927),36,white)
	_cue = _text(_stage,Vector2(70,934),36,white)
	for label in [_caption,_cue,_role]:
		label.size.x = 1780
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_noise = _text(_stage,Vector2(1230,74),24,white)
	_noise.size.x = 600
	_noise.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_noise.visible = GameState.flag("sound_captions")
	_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_actions)
	_talk = _choice(words.tell,450,570,true)
	_silence = _choice(words.quiet,1070,380,false)
	_actions.hide()
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.size = FRAME
	_black.color = Color.BLACK
	_stage.add_child(_black)


func _choice(title: String, x: float, w: float, speak: bool) -> Button:
	var button := MenuStyle.button(title,36)
	button.size = Vector2(w,84)
	button.position = Vector2(x,904)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_color_override("font_color",Color("d2cabc"))
	button.add_theme_color_override("font_focus_color",Color("ffdea0"))
	button.add_theme_color_override("font_hover_color",Color("ffdea0"))
	button.add_theme_color_override("font_outline_color",Color("251f18"))
	button.add_theme_constant_override("outline_size",5)
	button.pressed.connect(answer.bind(speak))
	_actions.add_child(button)
	return button


func finish() -> void:
	if stage==Stage.END:
		return
	stage = Stage.END
	set_process(false)
	set_process_input(false)
	sound.stop()
	hide()
	closed.emit()


func _input(event: InputEvent) -> void:
	if stage==Stage.END or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		finish()
		return
	if _actions.visible:
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
			_talk.grab_focus()
		elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
			_silence.grab_focus()
		elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			answer(not _silence.has_focus())
		else:
			# Pointer events go to the actual buttons.
			return
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (
			event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		if stage==Stage.WAKE and elapsed>=RISE:
			_next(Stage.ASK)
		elif stage==Stage.OFFER and elapsed>=DIVIDE:
			_next(Stage.SHARE)


func answer(speak: bool) -> void:
	if stage!=Stage.ASK or elapsed<ANSWER:
		return
	told = speak
	_actions.hide()
	_next(Stage.TELL if speak else Stage.QUIET)


func _next(to: Stage) -> void:
	stage = to
	elapsed = 0.
	_present()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if stage==Stage.END:
		return
	var dt := clampf(delta,0.,.15)
	var last := elapsed
	clock += dt
	elapsed += dt
	for mark: Array in MARKS.get(stage,[]):
		if last<mark[0] and elapsed>=mark[0]:
			sound.cue(mark[1])
	if (stage==Stage.TELL and elapsed>=13.14) or (stage==Stage.QUIET and elapsed>=6.23):
		_next(Stage.OFFER)
	elif stage==Stage.SHARE and elapsed>=FINISH:
		finish()
	else:
		_present()


func _dialogue() -> float:
	var line := -1
	var offset := 0.
	for row: Array in LINES.get(stage,[]):
		if elapsed>=row[0] and elapsed<row[2]:
			line = row[1]
			offset = elapsed-float(row[0])
			break
	if line!=_current:
		_current = line
		_role.text = ""
		_caption.text = ""
		if line>=0:
			var item: Dictionary = words.lines[line]
			_role.text = item.speaker.to_upper()
			_caption.text = item.text
			sound.say(line,item.clip,offset)
	return Sound.mouth(line,offset) if not still else 0.


func _present() -> void:
	var t := elapsed
	var speech := _dialogue()
	var fade := 1.-smoothstep(0.,.71,clock)
	var rise := 1.
	var seat := 1.
	var share := 0.
	var attention := 1.
	var nod := 0.
	var noise: String = words.stove
	var heat := .52
	var prompt := ""
	match stage:
		Stage.WAKE:
			heat = .06
			rise = 0.
			seat = 0.
			attention = 0.
			if t>=RISE:
				prompt = words.rise
		Stage.ASK:
			rise = smoothstep(0.,1.83,t)
			seat = clampf((t-1.37)/3.06,0.,1.)
			heat = .06+.46*smoothstep(0.,5.3,t)
			attention = smoothstep(3.48,4.58,t)
			if t<1.46:
				noise = words.cloth
			elif t>=3.24 and t<4.5:
				noise = words.board
			if t>=ANSWER and not _actions.visible:
				_actions.show()
				_talk.grab_focus()
		Stage.TELL:
			nod = _beat(t,2.67)+.71*_beat(t,12.48)
		Stage.QUIET:
			attention = 1.-.92*_beat(t,1.03,1.05)
			nod = .84*_beat(t,1.23)
		Stage.OFFER:
			nod = .75*_beat(t,2.84)
			attention = 1.-.94*smoothstep(3.11,4.1,t)
			if t>=DIVIDE:
				prompt = words.share
		Stage.SHARE:
			attention = .06+.94*smoothstep(3.32,4.58,t)
			nod = _beat(t,4.96)
			share = minf(t/3.5,1.)
			heat = .52+.27*smoothstep(1.52,5.67,t)
			if t>=.99 and t<1.95:
				noise = words.crust
			fade = smoothstep(7.27,8.55,t)
	_cue.text = prompt
	_noise.text = noise
	_chapter.modulate.a = 1.-smoothstep(2.61,4.,clock)
	_black.modulate.a = fade
	sound.hearth.volume_linear = (1.-fade)*db_to_linear(-26. if _current>=0 else -22.)
	if still:
		rise = 0. if stage==Stage.WAKE else 1.
	man.visible = stage!=Stage.WAKE and (stage!=Stage.ASK or t>=1.27)
	room.sample(clock,rise,heat,still)
	var accept := smoothstep(5.74,7.02,t) if stage==Stage.SHARE else 0.
	man.sample(clock,seat,speech,attention,nod,still,accept)
	meal.sample(clock,share,still)
	_camera(rise,share)


func _beat(t: float, peak: float, width := .47) -> float:
	return 1.-smoothstep(0.,width,absf(t-peak))


func _frame(eye: Vector3, aim: Vector3, field: float) -> void:
	room.camera.position = eye
	room.camera.look_at(aim,Vector3.UP)
	room.camera.fov = field
	room.camera.reset_physics_interpolation()


func _portrait(field: float) -> void:
	_frame(Vector3(-.11,.438,.29),man.face()+Vector3(-.012,.020,0.),field)


func _camera(rise: float, share: float) -> void:
	var t := elapsed
	var eye := Vector3(.09,.344,1.015)
	var lap := Vector3(-.066,.126,.719)
	var meal_eye := Vector3(.03,.42,.62)
	var bowl := Vector3(.012,.049,.219)
	match stage:
		Stage.WAKE:
			if t<4.05:
				_frame(eye,lap,34.)
			elif t<6.11:
				_frame(Vector3(.18,.29,.79),Vector3(.498,.073,.29),32.)
			else:
				_frame(eye,lap,44.)
		Stage.ASK:
			if t<1.88:
				_frame(eye.lerp(meal_eye,rise),lap.lerp(bowl,rise),44.)
			elif t<4.71:
				_frame(Vector3(-.172,.405,.871),Vector3(.16,.425,-.48),48.)
			elif t<6.82:
				_portrait(33.)
			elif t<9.41:
				_frame(Vector3(.281,.25,.598),Vector3(-.121,.067,.15),35.)
			else:
				_portrait(35.)
		Stage.TELL:
			if t<2.9:
				_frame(Vector3(-.30,.39,.645),Vector3(-.05,.31,-.51),43.)
			elif t<6.42:
				_frame(meal_eye,bowl,40.)
			elif t<8.94:
				_portrait(29.)
			else:
				_frame(Vector3(.073,.361,.722),Vector3(.02,.326,-.309),40.)
		Stage.QUIET:
			if t<2.05:
				_frame(Vector3(.276,.244,.616),Vector3(-.065,.077,.17),36.)
			else:
				_portrait(36.)
		Stage.OFFER:
			if t<1.95 or t>=4.02:
				_frame(meal_eye,bowl,40.)
			else:
				_portrait(34.)
		Stage.SHARE:
			if t<3.54:
				var forward := 0. if still else smoothstep(.38,.91,share)
				_frame(Vector3(-.12,.42,.55),Vector3(.125,.04,.16-.11*forward),43.)
			elif t<5.83:
				_portrait(31.)
			else:
				_frame(Vector3(-.089,.241,.304),Vector3(.067,.039,-.074),31.)

extends "res://src/scenes/epilogue/camp_choices.gd"
## First exposure. Only an explicit choice on the contact sheet writes
## anything to disk. Cancelling leaves the last accepted picture intact.
const Stage := preload("res://src/rendering/first_stage.gd")
const Finder := preload("res://src/rendering/first_finder.gd")
const Field := preload("res://src/rendering/orchard_audio.gd")
const ToyAudio := preload("res://src/rendering/lida_sound.gd")
enum Beat { ARRIVE, PRINT, ASK, SET, LESSON, AIM, PROOF, ALBUM }
const WAIT := [7.6,8.52,9.71,9.42,6.41,5.61,2.4,8.61]
const VOICES := {
	Beat.ARRIVE:[[1.91,1]],Beat.PRINT:[[1.74,2]],Beat.ASK:[[1.68,3],[5.48,4]],
	Beat.SET:[[5.91,5]],Beat.LESSON:[[1.66,6]],Beat.AIM:[[1.26,7]],Beat.ALBUM:[[1.14,8]]
}
const FOLEY := {
	Beat.ARRIVE:[[.21,"song"]],Beat.PRINT:[[.44,"fold"]],Beat.ASK:[[.28,"fold"]],
	Beat.SET:[[.64,"cloth"],[4.18,"touch"]],Beat.LESSON:[[.65,"cloth"]],
	Beat.PROOF:[[1.21,"fold"]],Beat.ALBUM:[[.19,"fold"],[5.24,"song"]]
}
var part := Beat.ARRIVE
var ready_at := .0
var from_photo := false
var resume_pose := false
var sign_after := false
var next_keepsake := false
var stage := Stage.new()
var finder := Finder.new()
var field := Field.new()
var frame_image: Image
var saved := false
var comparing := false
var exposures := 0
var put := .0
var zoom := .0
var turn := Vector2.ZERO
var _target_zoom := .0
var _target := Vector2.ZERO
var _voice: Dictionary
var _voice_at := .0
var _flutter := -22.
var _notice := ""
var _shade: Control
var _tag: Label
var _old: Label
var _new: Label


static func story() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/first.json"))


func _ready() -> void:
	words = story()
	world = stage
	sound = ToyAudio.new()
	super()
	field.begin(sound)
	_shade = _stage.get_child(1)
	_stage.add_child(finder)
	_stage.move_child(finder,_chapter.get_index())
	finder.build(words)
	_offer_pair(words.prompts[Beat.PROOF],words.again)
	_tag = _heading(960,782,27)
	_old = _heading(492,95,32)
	_new = _heading(1428,95,32)
	_old.text = words.old
	_new.text = words.new
	_enter(Beat.ARRIVE)
	advance(.0,Vector2.ZERO)


func _heading(x: int, y: int, px: int) -> Label:
	var label := _text(_stage,Vector2(x-650,y),px,Color("f7dfb0"))
	label.size.x = 1300
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.move_child(label,_black.get_index())
	return label


func _enter(beat: Beat) -> void:
	part = beat
	elapsed = .0
	ready_at = WAIT[part]
	_notice = ""
	_actions.hide()
	_cue.hide()
	_role.text = ""
	_caption.text = ""
	comparing = false
	if part==Beat.AIM:
		_flutter = -22.
		if exposures>0:
			ready_at = .53
		if _previous_mouse>=0:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if part==Beat.ALBUM:
		var leave: String = words.pose if from_photo else words.prompts[Beat.ALBUM]
		_choices(words.later if sign_after else leave,leave if sign_after else words.later)
	if part==Beat.PROOF:
		field.shutter()
		exposures += 1
		finder.fresh = ImageTexture.create_from_image(frame_image)
		_choices(words.prompts[Beat.PROOF],words.again)


func _choices(first: String, second: String) -> void:
	MenuStyle.set_text(buttons[0],first)
	MenuStyle.set_text(buttons[1],second)
	if _actions.visible:
		buttons[0].grab_focus()


func _available() -> bool:
	return not ended and elapsed>=ready_at and not line


func interact() -> void:
	if not _available():
		return
	match part:
		Beat.AIM:
			var shot := stage.expose()
			if shot==null:
				_notice = words.lost
				return
			_review(shot)
		Beat.PROOF:
			answer(0)
		Beat.ALBUM:
			answer(0)
		_:
			_enter((part+1) as Beat)


func _review(shot: Image) -> void:
	frame_image = shot
	_enter(Beat.PROOF)


func answer(index: int) -> void:
	if part==Beat.ALBUM and _actions.visible and _available():
		resume_pose = from_photo
		next_keepsake = (index==0)==sign_after
		finish()
		return
	if part!=Beat.PROOF or not _actions.visible or not _available():
		return
	if comparing:
		if index==0:
			finder.fresh = finder.previous
			frame_image = GameState.first_print()
			_enter(Beat.ALBUM)
			return
	elif index==1:
		frame_image = null
		finder.fresh = null
		_enter(Beat.AIM)
		return
	elif GameState.has_first_print():
		var old := GameState.first_print()
		if old!=null:
			comparing = true
			finder.previous = ImageTexture.create_from_image(old)
			_notice = words.signed if GameState.first_inscription()>=0 else words.compare
			_choices(words.keep,words.replace)
			return
	saved = GameState.keep_first_print(frame_image,comparing)
	if saved:
		_enter(Beat.ALBUM)
	else:
		_notice = words.error
		if comparing:
			_choices(words.keep,words.replace)
		else:
			_choices(words.retry,words.again)


func _input(event: InputEvent) -> void:
	if ended or not is_visible_in_tree():
		return
	if part==Beat.AIM:
		var step := 0
		var flutter := false
		if event is InputEventMouseButton and event.pressed:
			flutter = event.button_index==MOUSE_BUTTON_RIGHT
			step = int(event.button_index==MOUSE_BUTTON_WHEEL_UP)-int(event.button_index==MOUSE_BUTTON_WHEEL_DOWN)
		elif event is InputEventJoypadButton and event.pressed:
			flutter = event.button_index==JOY_BUTTON_X
			step = int(event.button_index==JOY_BUTTON_RIGHT_SHOULDER)-int(event.button_index==JOY_BUTTON_LEFT_SHOULDER)
		elif event is InputEventKey and event.pressed and not event.echo:
			flutter = event.keycode==KEY_SPACE
			step = int(event.keycode in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD])-int(event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT])
		if step or flutter:
			if flutter:
				_flutter = elapsed
			else:
				_target_zoom = clampf(_target_zoom+.1*step,.0,1.)
			get_viewport().set_input_as_handled()
			return
	super(event)


func look(delta: Vector2) -> void:
	if part==Beat.AIM and not ended:
		if GameState.flag("invert_y"):
			delta.y *= -1.
		_target = (_target+delta*1.52).clamp(-Vector2.ONE,Vector2.ONE)


func _dialogue(before: float) -> void:
	if line:
		speech = elapsed-_voice_at
		if speech>=float(_voice.seconds):
			_role.text = ""
			_caption.text = ""
			line = 0
	if part==Beat.AIM and exposures>0:
		return
	for cue: Array in VOICES.get(part,[]):
		if before<cue[0] and elapsed>=cue[0]:
			_voice_at = elapsed
			speech = .0
			line = 650+int(cue[1])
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
	elapsed += dt
	clock += dt
	field.advance(dt,clock)
	for cue: Array in FOLEY.get(part,[]):
		if before<cue[0] and elapsed>=cue[0]:
			if cue[1]=="touch":
				sound.cue("touch")
			else:
				field.cue(cue[1])
	_dialogue(before)
	if part==Beat.AIM:
		look(movement.limit_length()*dt*.96)
		var ease := 1. if still else 1.-exp(-dt*8.)
		turn = turn.lerp(_target,ease)
		zoom = lerpf(zoom,_target_zoom,ease)
		if exposures==0 and before<4.2 and elapsed>=4.2:
			_flutter = elapsed
	_animate(before)
	_present()


func _animate(before: float) -> void:
	preload("res://src/rendering/performance84.gd").mark(self,str(_voice.get("clip","")) if line and not still else "",speech,sound.voice)
	var move := .52 if still else smoothstep(.44,ready_at-.7,elapsed)
	var look_other := .0
	var smile := .51
	var flap := .0
	match part:
		Beat.ARRIVE:
			look_other = 1.
			stage.frame(Vector3(.49,1.58,2.77).lerp(Vector3(.36,1.447,1.49),move),
					Vector3(-.111,1.324,.0),lerpf(33.,30.,move))
		Beat.PRINT:
			look_other = 1.-smoothstep(.0,1.44,elapsed)
			stage.frame(Vector3(.36,1.447,1.49),Vector3(-.111,1.324,.0),30.)
		Beat.ASK:
			look_other = smoothstep(.48,1.96,elapsed)*(1.-smoothstep(6.39,8.29,elapsed))
			stage.frame(Vector3(.36,1.447,1.49).lerp(Vector3(.28,1.516,1.19),move),
					Vector3(-.111,1.324+move*.043,.0),30.)
		Beat.SET:
			put = clampf((elapsed-.56)/5.56,.0,1.)
			look_other = smoothstep(5.47,6.81,elapsed)
			var wide := 1. if still else smoothstep(4.41,6.01,elapsed)
			stage.frame(Vector3(.405,1.461,.832).lerp(Vector3(.19,1.447,1.554),wide),
					Vector3(.018,1.251,0).lerp(Vector3(-.112,1.337,0),wide),
					lerpf(29.,30.4,wide),lerpf(.093,.425,wide))
		Beat.LESSON:
			look_other = 1.-smoothstep(2.31,4.52,elapsed)
			stage.frame(Vector3(.19,1.447,1.554).lerp(Vector3(-.137,1.487,1.327),move),
					Vector3(-.112,1.337,0),30.4)
		Beat.AIM,Beat.PROOF:
			smile = .97
			stage.compose(turn,zoom)
			var since := elapsed-_flutter
			if part==Beat.AIM and since>=0. and since<3.12:
				if int(since/.39)!=floori((before-_flutter)/.39):
					sound.cue("wood")
				flap = pow(sin(since*PI/.78),2.)
		Beat.ALBUM:
			smile = 1.
			look_other = .94
			stage.frame(Vector3(.28,1.463,1.65),Vector3(-.109,1.323,0),31.)
	var mouth := _mouth()
	stage.pose(.0 if still else clock,put,mouth if line%2==0 else .0,mouth if line%2 else .0,
			look_other,smile,flap,part in [Beat.AIM,Beat.PROOF])


func _present() -> void:
	if not finder.is_inside_tree():
		return
	var ready := _available()
	_shade.visible = part!=Beat.AIM
	_chapter.modulate.a = 1.-smoothstep(3.62,4.87,clock)
	_cue.visible = ready and part not in [Beat.AIM,Beat.PROOF]
	_cue.text = words.pose if part==Beat.ALBUM and from_photo else words.prompts[part]
	_black.modulate.a = 1.-smoothstep(.0,1.23,clock)
	_tag.hide()
	_old.visible = comparing
	_new.visible = comparing
	var display := Finder.Mode.NONE
	var lift := 1.
	match part:
		Beat.ARRIVE:
			if sign_after and ready:
				_role.text = words.need_print
		Beat.PRINT,Beat.ASK:
			display = Finder.Mode.OLD_PRINT
			lift = smoothstep(.07,1.38,elapsed) if part==Beat.PRINT else 1.-smoothstep(.0,1.13,elapsed)
		Beat.AIM:
			display = Finder.Mode.FINDER
			_black.modulate.a = 1.-smoothstep(.0,.32 if exposures else .92,elapsed)
			if not _notice.is_empty():
				_role.text = _notice
		Beat.PROOF:
			display = Finder.Mode.COMPARE if comparing else Finder.Mode.PROOF
			_black.modulate.a = 1.-smoothstep(.13,.74,elapsed)
			lift = smoothstep(.27,1.96,elapsed)
			_tag.text = _notice
			_tag.visible = not _notice.is_empty()
		Beat.ALBUM:
			display = Finder.Mode.ALBUM
			_role.text = words.saved if saved else words.kept
			if line:
				_role.text = str(_voice.speaker).to_upper()
	if ready and part in [Beat.PROOF,Beat.ALBUM]:
		_cue.hide()
		if part==Beat.ALBUM:
			_role.text = ""
		if not _actions.visible:
			_actions.show()
			if _previous_mouse>=0:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			buttons[0].grab_focus()
	if lift<=.001 and display==Finder.Mode.OLD_PRINT:
		display = Finder.Mode.NONE
	if still:
		finder.modulate.a = lift
		lift = 1.
	finder.display(display,lift,zoom,ready)
	if _noise.visible:
		_noise.text = words.get(sound.caption,words.breeze) if sound.left>0. else words.breeze
		_noise.position.y = 11 if part==Beat.AIM else 74
		_noise.position.x = 660 if part==Beat.AIM else 1230
		_noise.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if part==Beat.AIM else HORIZONTAL_ALIGNMENT_RIGHT

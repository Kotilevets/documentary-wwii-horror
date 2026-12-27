extends "res://src/scenes/epilogue/camp_choices.gd"
## Leave the choice to keep a portrait in Photograph. This memory, even
## when entered directly from the reader, never writes to the profile.
const SetPiece := preload("res://src/rendering/behind_camera.gd")
const Field := preload("res://src/rendering/orchard_audio.gd")
enum Beat { FRONT, TURN, INK, PAVEL, WINGS, SHUTTER, FRIENDS, SIGNATURE }
const WAIT := [7.6,7.36,5.62,8.52,6.83,7.58,10.05,4.7]
const VOICES := {
	Beat.FRONT:[[1.68,1]],Beat.TURN:[[2.81,2]],Beat.INK:[[1.05,3]],
	Beat.PAVEL:[[4.04,4]],Beat.WINGS:[[.86,5]],Beat.FRIENDS:[[.92,6],[5.49,7]]
}
const FOLEY := {
	Beat.FRONT:[[.17,"song"],[5.65,"fold"]],Beat.TURN:[[.51,"fold"]],
	Beat.INK:[[.19,"fold"]],Beat.PAVEL:[[1.39,"cloth"]],Beat.WINGS:[[.48,"wood"],[4.13,"wood"]],
	Beat.SHUTTER:[[1.57,"wood"],[4.37,"camera"],[5.83,"fold"]],
	Beat.FRIENDS:[[.2,"cloth"]],Beat.SIGNATURE:[[.33,"fold"],[1.13,"song"]]
}
var part := Beat.FRONT
var plot := 0
var ready_at := .0
var next_lida := false
var from_photo := false
var resume_pose := false
var stage := SetPiece.new()
var field := Field.new()
var reverse := false
var detail := 1
var _flip_at := -5.
var _flutter := -5.
var _view := Vector2.ZERO
var _target := Vector2.ZERO
var _hint: Label
var _voice: Dictionary
var _voice_at := .0
var _knock: AudioStreamWAV


static func story() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/behind.json"))


func _ready() -> void:
	words = story()
	world = SetPiece.Plate.Clearing.new()
	super()
	stage.build(world,_stage.get_child(0),GameState.graphics_quality(),plot,still)
	field.begin(sound)
	_knock = _wings()
	_hint = _text(_stage,Vector2(70,1006),23,Color("eadbc2"))
	_hint.size.x = 1780
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.move_child(_hint,_black.get_index())
	_offer_pair(words.pose if from_photo else words.prompts[Beat.SIGNATURE],words.later)
	_enter(Beat.FRONT)
	advance(.0,Vector2.ZERO)


func _enter(beat: Beat) -> void:
	part = beat
	elapsed = .0
	ready_at = WAIT[part]
	_view = Vector2.ZERO
	_target = Vector2.ZERO
	_flutter = -5.
	_cue.hide()
	_hint.hide()
	_role.text = ""
	_caption.text = ""
	if part==Beat.TURN:
		reverse = true
		_flip_at = .26


func answer(index: int) -> void:
	if ended or not _actions.visible:
		return
	next_lida = index==1
	resume_pose = from_photo
	finish()


func interact() -> void:
	if ended or elapsed<ready_at or line:
		return
	if part==Beat.TURN and not reverse:
		_flip()
		return
	if part==Beat.SIGNATURE:
		answer(0)
		return
	_enter((part+1) as Beat)


func _input(event: InputEvent) -> void:
	if ended or not is_visible_in_tree():
		return
	var extra: bool = (event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE) or (
			event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT) or (
			event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_X)
	if extra and part in [Beat.TURN,Beat.WINGS]:
		if not line and elapsed>=ready_at:
			if part==Beat.TURN:
				_flip()
			else:
				_flutter = elapsed
				detail = 1
				ready_at = elapsed+1.93
				_wood()
	elif part==Beat.WINGS and (
			event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")
			or (event is InputEventMouseButton and event.pressed and event.button_index in [
					MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN])):
		if not line and elapsed>=ready_at:
			var prev: bool = event.is_action_pressed("ui_left") or (
					event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_WHEEL_UP)
			detail = posmod(detail+(-1 if prev else 1),3)
			_view = Vector2.ZERO
			_target = Vector2.ZERO
	else:
		super(event)
		return
	get_viewport().set_input_as_handled()


func _flip() -> void:
	reverse = not reverse
	_flip_at = elapsed
	ready_at = elapsed+(1.93 if not still else .28)
	field.cue("fold")


func look(turn: Vector2) -> void:
	if ended or turn.is_zero_approx():
		return
	if GameState.flag("invert_y"):
		turn.y *= -1.
	var lim := Vector2(.101,.069)
	if part in [Beat.TURN,Beat.INK,Beat.SIGNATURE]:
		lim = Vector2(.043,.023)
	_target = (_target+turn).clamp(-lim,lim)


func _dialogue(before: float) -> void:
	if line:
		speech = elapsed-_voice_at
		if speech>=float(_voice.seconds):
			_role.text = ""
			_caption.text = ""
			line = 0
	for cue: Array in VOICES.get(part,[]):
		if before<cue[0] and elapsed>=cue[0]:
			_voice_at = elapsed
			speech = .0
			line = 630+int(cue[1])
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
	if movement.length_squared()>.016 and part!=Beat.WINGS:
		look(movement.limit_length()*dt*.46)
	_view = _view.lerp(_target,1.-exp(-dt*9.))
	field.advance(dt,clock)
	for cue: Array in FOLEY.get(part,[]):
		if before<cue[0] and elapsed>=cue[0]:
			match cue[1]:
				"wood":
					_flutter = elapsed
					_wood()
				"camera":
					field.shutter()
				_:
					field.cue(cue[1])
	_dialogue(before)
	_shot(dt)
	_present()


func _present() -> void:
	if not stage.man.is_inside_tree():
		return
	_chapter.modulate.a = 1.-smoothstep(3.2,4.53,clock)
	_black.modulate.a = 1.-smoothstep(.0,1.08,clock)
	if part==Beat.PAVEL:
		_black.modulate.a = 1.-smoothstep(.0,1.07,elapsed)
	elif part==Beat.SHUTTER:
		_black.modulate.a = smoothstep(4.37,4.57,elapsed)*(1.-smoothstep(4.98,5.71,elapsed))
	_cue.visible = elapsed>=ready_at and not line
	_cue.text = words.prompts[part]
	_hint.visible = _cue.visible and part in [Beat.TURN,Beat.WINGS]
	if not line:
		_role.text = ""
		if part==Beat.TURN:
			_hint.text = words.compare
			if not reverse:
				_cue.text = words.again
			elif elapsed>=ready_at:
				_role.text = words.message
		if part==Beat.SIGNATURE:
			_caption.text = words.message if not _cue.visible else ""
			if _cue.visible:
				_cue.hide()
				if not _actions.visible:
					_actions.show()
					if _previous_mouse>=0:
						Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
					buttons[0].grab_focus()
		if part==Beat.WINGS:
			_hint.text = words.flap
			if _cue.visible:
				_role.text = words.parts[detail]+"     ·     "+words.detail
	if _noise.visible:
		_noise.text = words.get(sound.caption,words.breeze) if sound.left>0. else words.breeze


func _shot(dt: float) -> void:
	preload("res://src/rendering/performance84.gd").mark(self,str(_voice.get("clip","")) if line and not still else "",speech,sound.voice)
	var t := .0 if still else clock
	world.sample(t)
	var past := part in [Beat.PAVEL,Beat.WINGS] or (part==Beat.SHUTTER and elapsed<4.8)
	var iris := .0
	if part==Beat.SHUTTER:
		iris = 1.07*smoothstep(4.31,4.56,elapsed)*(1.-smoothstep(4.97,5.67,elapsed))
	stage.light(past,iris)
	if past:
		_memory(t,dt)
		return
	var tilt := Vector2(_view.x,-_view.y)
	match part:
		Beat.FRONT:
			if elapsed<5.38:
				stage.friends(t,_mouth(),.0,1.,_view)
			else:
				var near := 1. if still else smoothstep(5.38,7.48,elapsed)
				stage.print_at(t,.0,lerpf(.316,.228,near),Vector2.ZERO,tilt*.35)
		Beat.TURN:
			var flip := 1. if still else smoothstep(_flip_at,_flip_at+1.82,elapsed)
			if not reverse:
				flip = 1.-flip
			var distance := .227+sin(PI*flip)*.075
			stage.print_at(t,flip,distance,Vector2.ZERO,tilt)
		Beat.INK:
			var u := 1. if still else smoothstep(.16,4.86,elapsed)
			stage.print_at(t,1.,lerpf(.227,.094,u),Vector2(-.037,-.024)*u,tilt*.43)
		Beat.SHUTTER:
			stage.print_at(t,.0,.226,Vector2.ZERO,tilt*.37)
		Beat.FRIENDS:
			var ask := .5 if still else smoothstep(4.08,5.39,elapsed)
			stage.friends(t,_mouth() if line==637 else .0,_mouth() if line==636 else .0,ask,_view)
		Beat.SIGNATURE:
			var u := 1. if still else smoothstep(.0,4.42,elapsed)
			stage.print_at(t,1.,lerpf(.286,.218,u),Vector2.ZERO,tilt*.73)


func _memory(t: float, dt: float) -> void:
	var peek := smoothstep(1.47,3.8,elapsed) if part==Beat.PAVEL else 1.
	var press := smoothstep(4.08,4.4,elapsed) if part==Beat.SHUTTER else .0
	var wave := elapsed-_flutter
	var bird := pow(sin(TAU*wave/1.82),2.) if wave>=.0 and wave<=1.82 and part!=Beat.PAVEL else .0
	stage.man.sample(t,peek,bird,press,_mouth(),still)
	var turn := Vector3(_view.x,-_view.y,.0)
	match part:
		Beat.PAVEL:
			var zoom := .82 if still else smoothstep(.36,7.67,elapsed)
			var eye := Vector3(-.473,.98,3.63).lerp(Vector3(-.071,1.25,1.46),zoom)
			var aim := Vector3(-.04,.93,.0).lerp(Vector3(-.127,1.396,-.085),zoom)
			stage.camera_at(t,eye,aim+turn,lerpf(34.,24.,zoom))
		Beat.WINGS:
			stage.detail(t,detail,dt if elapsed>.12 else .0,_view)
		Beat.SHUTTER:
			var zoom := .46 if still else smoothstep(.73,4.37,elapsed)
			var eye := Vector3(-.169,1.409,1.237).lerp(Vector3(.125,1.315,.643),zoom)
			var aim := Vector3(-.129,1.451,-.129).lerp(SetPiece.Man.LENS,zoom)
			stage.camera_at(t,eye,aim+turn*(1.-zoom),lerpf(21.33,16.3,zoom))


func _wood() -> void:
	sound.foley.stream = _knock
	sound.foley.pitch_scale = 1.
	sound.foley.volume_db = -10.6
	sound.foley.play()
	sound.left = 1.79
	sound.caption = "wood"


# Four pairs of hard stops as the little wing pivots rock back and forth.
func _wings() -> AudioStreamWAV:
	const RATE := 22050
	var data := PackedByteArray()
	data.resize(int(1.96*RATE)*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6346
	for j in 4:
		var hz := 821. if j%2==0 else 677.
		for i in 3620:
			var s := float(i)/RATE
			var tap := exp(-48.*s)+.47*exp(-62.*absf(s-.024))
			var note := .31*sin(TAU*hz*s)+.15*sin(TAU*2.83*hz*s)
			var at := roundi((.411+j*.455)*RATE)+i
			data.encode_s16(at*2,roundi(tap*(note+.21*rng.randf_range(-1.,1.))*32767.))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = data
	return clip

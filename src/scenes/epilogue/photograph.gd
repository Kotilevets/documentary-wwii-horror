extends "res://src/scenes/epilogue/camp.gd"
## Only after choosing to keep the new print may this visit touch the album.
const Plate := preload("res://src/rendering/album_plate.gd")
const Sheet := preload("res://src/scenes/epilogue/photo_reader.gd")
const Field := preload("res://src/rendering/orchard_audio.gd")
enum Beat { LOG, POCKET, OLD, FACES, MISSING, POSE, NEW, ALBUM }
const WAIT := [5.82,6.45,4.87,.33,9.21,6.64,4.08,3.54]
const SOUNDS := {
	Beat.LOG:[[.22,"song"],[1.82,"cloth"]],
	Beat.POCKET:[[1.27,"cloth"],[2.62,"paper"]],Beat.OLD:[[.49,"paper"]],
	Beat.FACES:[[.19,"paper"]],Beat.MISSING:[[.42,"paper"]],
	Beat.POSE:[[.47,"cloth"],[4.73,"camera"]],Beat.NEW:[[.31,"paper"]],
	Beat.ALBUM:[[.19,"paper"],[1.01,"song"]]
}
var part := Beat.LOG
var ready_at := .0
var plot := 0
var plate := Plate.new()
var reader := Sheet.new()
var field := Field.new()
var added := false
var _voice: Dictionary
var _start_line := .0
var _white := ColorRect.new()
var _view_angle := Vector2.ZERO
var _aim := Vector2.ZERO
var _notice := ""
var _advance_story := false


static func story() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/photograph.json"))


func _ready() -> void:
	words = story()
	world = Plate.Clearing.new()
	super()
	plate.build(world,_stage.get_child(0),GameState.graphics_quality(),plot)
	reader.prepare(words)
	_stage.add_child(reader)
	_stage.move_child(reader,_chapter.get_index())
	_white.size = FRAME
	_white.color = Color("fff7e1")
	_white.mouse_filter = MOUSE_FILTER_IGNORE
	_stage.add_child(_white)
	field.begin(sound)
	_enter(Beat.LOG)
	advance(.0,Vector2.ZERO)


func _enter(to: Beat) -> void:
	part = to
	elapsed = .0
	ready_at = WAIT[part]
	_view_angle = Vector2.ZERO
	_aim = Vector2.ZERO
	_cue.hide()
	_role.text = ""
	reader.visible = part==Beat.FACES or part>=Beat.NEW
	if part==Beat.NEW:
		reader.show_new(plot)
	if _previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if part==Beat.FACES else Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if part!=Beat.FACES or ended or not is_visible_in_tree() or event.is_action_pressed("ui_cancel") or (
			event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B):
		super(event)
		return
	if event is InputEventMouse:
		var pos: Vector2 = reader.get_global_transform_with_canvas().affine_inverse()*event.position
		var id := reader.point(pos)
		if event is InputEventMouseMotion and not line:
			if id>=0 and id!=reader.cursor:
				_advance_story = false
			reader.select(id)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT and id>=0 and not line:
				_advance_story = false
				reader.select(id)
				interact()
			elif event.button_index==MOUSE_BUTTON_WHEEL_UP:
				_choose(-1)
			elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
				_choose(1)
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left"):
		_choose(-1)
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right"):
		_choose(1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		interact()
	else:
		return
	get_viewport().set_input_as_handled()


func _choose(direction: int) -> void:
	if not line:
		_advance_story = false
		reader.select(posmod(reader.cursor+direction,Sheet.NEXT+1))


func interact() -> void:
	if ended or elapsed<ready_at or line:
		return
	if part==Beat.FACES and _advance_story:
		reader.next_unheard()
		_advance_story = false
	if part==Beat.FACES and reader.cursor!=Sheet.NEXT:
		reader.open_person(reader.cursor)
		_say(2+reader.cursor)
		ready_at = elapsed+float(_voice.seconds)+.23
		return
	if part==Beat.ALBUM:
		finish()
		return
	if part==Beat.NEW:
		added = GameState.keep_reunion_photo(plot)
		_notice = GameState.save_warning()
		if _notice.is_empty():
			_notice = words.saved if added else words.kept
	_enter((part+1) as Beat)


func look(turn: Vector2) -> void:
	if ended or part not in [Beat.LOG,Beat.OLD,Beat.MISSING] or turn.is_zero_approx():
		return
	if GameState.flag("invert_y"):
		turn.y *= -1.
	var cap := Vector2(.065,.037) if part==Beat.OLD else Vector2(.16,.075)
	_aim = (_aim+turn).clamp(-cap,cap)


func _say(id: int) -> void:
	line = 620+id
	_start_line = elapsed
	_voice = words.lines[id-1]
	_role.text = str(_voice.speaker).to_upper()
	_caption.text = _voice.text
	sound.say(line,_voice.clip)


func _conversation(prev: float) -> void:
	if part==Beat.POCKET and prev<.82 and elapsed>=.82:
		_say(1)
	if part==Beat.MISSING:
		if prev<.93 and elapsed>=.93:
			_say(8)
		if prev<5.24 and elapsed>=5.24:
			_say(9)
	if line:
		speech = elapsed-_start_line
		if speech>=_voice.seconds:
			line = 0
			_caption.text = ""
			_role.text = ""
			if part==Beat.FACES:
				_advance_story = true


func advance(delta: float, movement: Vector2) -> void:
	if ended:
		return
	var dt := clampf(delta,.0,.1)
	var prev := elapsed
	elapsed += dt
	clock += dt
	field.advance(dt,clock)
	if movement.length_squared()>.016:
		look(movement.limit_length()*dt*.59)
	_view_angle = _view_angle.lerp(_aim,1.-exp(-dt*9.))
	for cue: Array in SOUNDS.get(part,[]):
		if prev<cue[0] and elapsed>=cue[0]:
			if cue[1]=="camera":
				_shutter()
			else:
				field.cue(cue[1])
	_conversation(prev)
	_present()


func _present() -> void:
	if not plate.pair.is_inside_tree():
		return
	var u := .0 if still else clock
	world.sample(u)
	_shot(u)
	_chapter.modulate.a = 1.-smoothstep(2.84,4.04,clock)
	_black.modulate.a = 1.-smoothstep(.0,1.14,clock)
	_white.modulate.a = .0
	if part==Beat.POSE:
		if not still:
			_white.modulate.a = .73*smoothstep(4.72,4.83,elapsed)*(1.-smoothstep(4.83,5.46,elapsed))
		_black.modulate.a = smoothstep(5.52,6.58,elapsed)*.54
	elif reader.visible:
		reader.modulate.a = 1. if still or part==Beat.ALBUM else smoothstep(.0,.47,elapsed)
	_cue.visible = elapsed>=ready_at and not line
	_cue.text = words.prompts[part]
	if part==Beat.FACES and _advance_story:
		_cue.text = words.another if reader.visited.size()<Sheet.NEXT else words.leave_print
	if part==Beat.NEW and GameState.has_reunion_photo():
		_cue.text = words.again
	if part==Beat.ALBUM:
		_caption.text = _notice if not _cue.visible else ""
	if _noise.visible:
		_noise.text = "" if reader.visible else words.get(sound.caption,words.breeze) if sound.left>0. else words.breeze


func _shot(t: float) -> void:
	var mouth := .0
	if line:
		var frame := speech*20.
		var levels: Array = _voice.levels
		var i := mini(levels.size()-1,int(frame))
		mouth = lerpf(levels[i],levels[mini(i+1,levels.size()-1)],frame-i)*.01
	plate.pair.reply = mouth if line==628 else .0
	var sit := smoothstep(.91,3.98,elapsed) if part==Beat.LOG else 1.
	var reach := smoothstep(1.21,5.25,elapsed) if part==Beat.POCKET else float(part>Beat.POCKET)
	var pose := smoothstep(.23,3.56,elapsed) if part==Beat.POSE else float(part>Beat.POSE)
	plate.pose(t,sit,reach,pose,mouth if line in [621,629] else .0,still)
	var turn := Vector3(_view_angle.x,-_view_angle.y,.0)
	match part:
		Beat.LOG:
			var start := 1. if still else smoothstep(.12,5.77,elapsed)
			var eye := Vector3(-1.25,1.76,4.51).lerp(Vector3(-.72,1.16,3.13),start)
			var aim := Vector3(.0,lerpf(1.33,.914,sit),.12)+turn
			plate.frame(eye,aim,lerpf(36.,33.,start),t,.043)
		Beat.POCKET:
			var move := .73 if still else smoothstep(1.,5.,elapsed)
			var eye := Vector3(-.76,1.487,1.933).lerp(Vector3(-.36,1.278,1.299),move)
			var aim := Vector3(.268,1.208,.249).lerp(Vector3(.118,1.054,.369),move)
			plate.frame(eye,aim,lerpf(22.,31.,move),t,.103)
		Beat.OLD, Beat.FACES:
			var paper := plate.pair.card_pose()
			var near := 1. if still or part==Beat.FACES else smoothstep(.13,4.4,elapsed)
			var toward := paper.basis.z*lerpf(.396,.236,near)
			var aim := paper.origin+paper.basis*turn*.19
			plate.frame(paper.origin+toward,aim,32.,t,.162,paper.basis.y)
		Beat.MISSING:
			var ask := .5 if still else smoothstep(3.2,5.2,elapsed)
			var eye := Vector3(lerpf(.27,-.23,ask),1.01,2.067)
			var aim := Vector3(lerpf(-.078,.081,ask),1.152,.254)+turn
			plate.frame(eye,aim,23.5,t,.121)
		_:
			plate.portrait(t)


func _shutter() -> void:
	# Two short curtain movements and the spring winding down.
	const RATE := 22050
	var data := PackedByteArray()
	data.resize(int(.49*RATE)*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 626
	var air := .0
	for i in data.size()/2:
		var s := float(i)/RATE
		var white := rng.randf_range(-1.,1.)
		air = lerpf(air,white,.47)
		var pulse := exp(-48.*s)+.72*exp(-86.*absf(s-.079))+.35*exp(-38.*absf(s-.153))
		var note := .4*air+.23*sin(3814.*s)+.097*sin(9821.*s)
		var wind := .061*air*(.56+.44*sin(436.*s))*(1.-smoothstep(.19,.42,s))
		data.encode_s16(i*2,roundi((pulse*note+wind)*32767.))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = data
	sound.foley.stream = clip
	sound.foley.pitch_scale = 1.
	sound.foley.volume_db = -6.5
	sound.foley.play()
	sound.left = .91
	sound.caption = "camera"

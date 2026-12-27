extends "res://src/scenes/epilogue/camp_choices.gd"
## A second visit, with two real apples, no quest items and no save writes.
const Former := preload("res://src/rendering/old_camp.gd")
const Orchard := preload("res://src/rendering/orchard_tree.gd")
const Bed := preload("res://src/rendering/seed_bed.gd")
const Summer := preload("res://src/rendering/orchard_light.gd")
const Field := preload("res://src/rendering/orchard_audio.gd")
const Visit := preload("res://src/rendering/orchard_visit.gd")
const Goodbye := preload("res://src/scenes/epilogue/farewell.gd")
const Beat := Visit.Beat
const WAIT := [4.57,7.53,6.12,5.87,6.83,4.27,7.39,6.47,8.48]
const CUES := {
	Beat.BRANCH:[[.21,"song"]],
	Beat.FIRST:[[1.13,"cloth"],[2.62,"snap"],[4.73,"foot"],[5.51,"foot"],[6.15,"foot"]],
	Beat.TURN:[[.57,"cloth"]],Beat.TOKEN:[[.58,"cloth"]],
	Beat.SECOND:[[.27,"cloth"],[3.74,"snap"]],Beat.PAIR:[[.15,"song"]],
	Beat.GIVE:[[.66,"cloth"],[4.095,"touch"]],Beat.END:[[.42,"cloth"],[3.08,"song"]]
}
var next_photo := false
var part := Beat.BRANCH
var plot := 0
var gift := 0
var ready_at := .0
var tree := Orchard.new()
var visit := Visit.new()
var field := Field.new()
var light := Summer.new()
var remembered := false
var _angle := Vector2.ZERO
var _target := Vector2.ZERO
var _from := .0
var _voice: Dictionary
var _hint: Label


static func story() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/apples.json"))


func _ready() -> void:
	words = story()
	world = Former.new()
	super()
	_hint = _text(_stage,Vector2(70,77),25,Color("fff6df"))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint.size.x = 1780
	var quality := GameState.graphics_quality()
	light.setup(world,_stage.get_child(0),quality)
	world.add_child(tree)
	plot = clampi(plot,0,1)
	gift = clampi(gift,0,1)
	var pip: Vector2 = Bed.LAND[1]
	tree.position = Clearing.BEDS[plot]-Vector3(pip.x,0.,pip.y)
	tree.build(quality)
	tree.add_child(visit)
	visit.build(tree,world.camera,quality,gift,still)
	field.begin(sound)
	_offer_pair(words.prompts[Beat.END],words.later)
	ready_at = WAIT[part]
	advance(.0,Vector2.ZERO)


func _input(event: InputEvent) -> void:
	if not ended and is_visible_in_tree() and part==Beat.TOKEN and (
			(event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE)
			or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT)
			or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_X)):
		remember()
		get_viewport().set_input_as_handled()
		return
	super(event)


func remember() -> void:
	if ended or part!=Beat.TOKEN or elapsed<2.8 or remembered:
		return
	remembered = true
	var which := 12 if gift==0 else 16
	var row: Dictionary = Goodbye.copy().lines[which]
	_say(613+gift,row,str(row.speaker)+" · "+str(words.echo))
	sound.voice.volume_db -= 4.
	ready_at = maxf(ready_at,elapsed+float(row.seconds)+.37)


func answer(index: int) -> void:
	if not ended and _actions.visible:
		next_photo = index==1
		finish()


func interact() -> void:
	if ended or elapsed<ready_at:
		return
	if part==Beat.END:
		finish()
		return
	part = (part+1) as Beat
	elapsed = .0
	ready_at = WAIT[part]
	_cue.hide()
	_angle = Vector2.ZERO
	_target = Vector2.ZERO


func look(turn: Vector2) -> void:
	if ended or turn.is_zero_approx() or part==Beat.GIVE or _actions.visible:
		return
	if GameState.flag("invert_y"):
		turn.y *= -1.
	var cap := Vector2(.39,.18) if part==Beat.TOKEN else Vector2(.105,.077)
	_target = (_target+turn).clamp(-cap,cap)


func _say(id: int, row: Dictionary, who: String) -> void:
	line = id
	_from = elapsed
	_voice = row
	_role.text = who.to_upper()
	_caption.text = row.text
	sound.say(id,row.clip)


func advance(delta: float, movement: Vector2) -> void:
	if ended:
		return
	var dt := clampf(delta,.0,.1)
	var prev := elapsed
	elapsed += dt
	clock += dt
	field.advance(dt,clock)
	if movement.length_squared()>.016:
		look(movement.limit_length()*dt*.72)
	_angle = _angle.lerp(_target,1.-exp(-dt*8.))
	for pair: Array in CUES.get(part,[]):
		if prev<pair[0] and elapsed>=pair[0]:
			if pair[1]=="foot":
				field.step(_steps)
				sound.foot.volume_db += 3.*_steps
				_steps += 1
			elif pair[1]=="snap":
				field.snap(part==Beat.FIRST)
			else:
				field.cue(pair[1])
	if part==Beat.TURN and prev<3.12 and elapsed>=3.12:
		_say(611,words.lines[0],words.lines[0].speaker)
	if part==Beat.GIVE and prev<1.38 and elapsed>=1.38:
		_say(612,words.lines[1],words.lines[1].speaker)
	if line:
		speech = elapsed-_from
		if speech>=_voice.seconds:
			line = 0
			_caption.text = ""
			_role.text = ""
	_present()


func _present() -> void:
	preload("res://src/rendering/performance84.gd").mark(self,str(_voice.get("clip","")) if line and not still else "",elapsed-_from,sound.voice)
	if not visit.is_inside_tree():
		return
	var u := .0 if still else clock
	world.sample(u)
	tree.sample(u,still)
	var mouth := .0
	if line==611:
		var frame := speech*20.
		var levels: Array = _voice.levels
		var i := mini(levels.size()-1,int(frame))
		mouth = lerpf(levels[i],levels[mini(i+1,levels.size()-1)],frame-i)*.01
		mouth = preload("res://src/rendering/performance84.gd").speaker_level(self,mouth)
	visit.sample(part,elapsed,u,mouth,_angle)
	light.sample(u,false,visit.distance,visit.blur)
	_chapter.modulate.a = 1.-smoothstep(2.36,3.54,clock)
	_black.modulate.a = 1.-smoothstep(.0,1.08,clock)
	if part==Beat.SECOND:
		_black.modulate.a = smoothstep(.64,1.1,elapsed)*(1.-smoothstep(1.13,1.56,elapsed))
	_cue.visible = elapsed>=ready_at
	_cue.text = words.prompts[part]
	if part==Beat.END and _cue.visible:
		_cue.hide()
		if not _actions.visible:
			_actions.show()
			if _previous_mouse>=0:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			buttons[0].grab_focus()
	var detail := part==Beat.TOKEN and elapsed>=2.8 and not line
	_hint.visible = detail and not remembered
	_hint.text = words.remember
	if not line:
		_role.text = (str(words.relic[gift])+"   ·   "+str(words.inspect)) if detail else ""
	if _noise.visible:
		_noise.text = words.get(sound.caption,words.breeze) if sound.left>0. else words.breeze

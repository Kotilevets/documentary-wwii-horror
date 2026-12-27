extends Control
## An interactive recollection. Stop the story clock at each choice. The
## river and the birds keep moving independently of the time taken to fish.
signal closed
const Lake := preload("res://src/rendering/fishing_lake.gd")
const Sounds := preload("res://src/rendering/fishing_audio.gd")
const Table := preload("res://src/scenes/epilogue/report_table.gd")
const FRAME := Vector2(1920,1080)
enum Stage { TALK, CAST, WATCH, AGAIN, PULL, LET_GO, END }
const CAST_READY := 7.55
const DIP := 2.44
const GONE := 4.24
const RELEASE_READY := 12.68
const END := 18.8
# Each set of lines has its own zero, so misses and pauses cannot shift speech.
const LINES := {
	Stage.TALK: [[.68,0,2.73],[3.06,1,7.39]],
	Stage.CAST: [[1.93,2,6.19]],
	Stage.PULL: [[1.61,3,3.92],[4.14,4,6.67],[6.90,5,9.66],[9.87,6,12.58]],
	Stage.LET_GO: [[2.66,7,5.05],[5.29,8,9.32],[13.42,9,14.96]]
}
var words: Dictionary
var world := Lake.new()
var sound := Sounds.new()
var stage := Stage.TALK
var clock := 0.
var elapsed := 0.
var misses := 0
var still := false
var waking := false
var _late := false
var _stage := Control.new()
var _water := SubViewportContainer.new()
var _room := SubViewportContainer.new()
var _table := Table.new()
var _chapter := Control.new()
var _time: Label
var _name: Label
var _caption: Label
var _role: Label
var _cue: Label
var _ambience: Label
var _black := ColorRect.new()
var _room_grade: ShaderMaterial
var _current := -1
var _speech_time := 0.
var _bite_played := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	still = GameState.flag("reduce_motion")
	add_child(_stage)
	_stage.size = FRAME
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit)
	_fit()
	_viewport(_water,world)
	world.build(_water,still,GameState.graphics_quality())
	_viewport(_room,_table)
	_table.build(_room)
	_table.cup.rotation.y = -PI*.5
	_table.focus_cup(1.)
	_room_grade = world._shader("""
shader_type canvas_item;
uniform float clock;
void fragment(){
	vec3 rgb=texture(TEXTURE, UV).rgb;
	vec2 d=(UV-vec2(.46,.45))*vec2(1.14,1.);
	float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy)+clock,vec2(.06711056,.00583715))))-.5;
	float grey=dot(rgb,vec3(.26,.61,.13));
	float v=clamp((grey*.97+.018)*(1.-.98*dot(d,d))+.039*grain,0.,1.);
	COLOR=vec4(v*vec3(.86,.91,.95),1.);
}""")
	_room.material = _room_grade
	_room.hide()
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
	var tint := Color("e9d1a8")
	var paper := Color("fff8e7")
	var shade := ColorRect.new()
	shade.size = FRAME
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.material = world._shader("""
shader_type canvas_item;
void fragment(){
	float band=.66*smoothstep(.702,1.005,UV.y);
	band+=.29*(1.-smoothstep(0.,.28,UV.y))*(1.-smoothstep(.18,.56,UV.x));
	COLOR=vec4(.017,.014,.01,band);
}""")
	_stage.add_child(shade)
	_chapter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_chapter)
	_time = _text(_chapter,Vector2(92,76),21,tint)
	_name = _text(_chapter,Vector2(88,112),55,paper)
	_role = _text(_stage,Vector2(70,884),24,tint)
	_caption = _text(_stage,Vector2(70,927),36,paper)
	_cue = _text(_stage,Vector2(70,946),35,tint)
	for l: Label in [_cue,_caption,_role]:
		l.size.x = 1780
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ambience = _text(_stage,Vector2(1260,69),24,paper)
	_ambience.size.x = 567
	_ambience.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ambience.visible = GameState.flag("sound_captions")
	_black.size = FRAME
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_black)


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
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (
			event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		act()


func ready_to_hook() -> bool:
	return stage==Stage.WATCH and elapsed>=DIP


func _next(to: Stage) -> void:
	stage = to
	elapsed = 0.
	_bite_played = false


func act() -> void:
	match stage:
		Stage.TALK:
			if elapsed>=CAST_READY:
				_next(Stage.CAST)
				sound.cue(&"line")
		Stage.WATCH:
			if ready_to_hook():
				_next(Stage.PULL)
				sound.cue(&"fish")
			else:
				_miss(false)
		Stage.PULL:
			if elapsed>=RELEASE_READY:
				_next(Stage.LET_GO)
		Stage.LET_GO:
			if elapsed>=15.4:
				waking = true
				finish()


func _miss(late: bool) -> void:
	misses += 1
	_late = late
	_next(Stage.AGAIN)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if stage==Stage.END:
		return
	var before := elapsed
	var dt := clampf(delta,0.,.15)
	elapsed += dt
	clock += dt
	match stage:
		Stage.CAST:
			if before<1.59 and elapsed>=1.59:
				sound.cue(&"float")
			if elapsed>=6.26:
				_next(Stage.WATCH)
		Stage.WATCH:
			if elapsed>=DIP and not _bite_played:
				sound.cue(&"bite")
				_bite_played = true
			# A patient player can always finish: the third bite waits.
			if elapsed>=GONE and not still and misses<2:
				_miss(true)
		Stage.AGAIN:
			if elapsed>=2.42:
				_next(Stage.WATCH)
		Stage.LET_GO:
			if before<.52 and elapsed>=.52:
				sound.cue(&"drop")
			if elapsed>=END:
				waking = true
				finish()
				return
	_present()


func _lines() -> float:
	var current := -1
	for item: Array in LINES.get(stage,[]):
		if elapsed>=item[0] and elapsed<item[2]:
			current = item[1]
			_speech_time = elapsed-float(item[0])
			break
	if current!=_current:
		_current = current
		_caption.text = ""
		_role.text = ""
		if current>=0:
			var row: Dictionary = words.lines[current]
			_role.text = row.speaker.to_upper()
			_caption.text = row.text
			sound.say(current,row.clip,_speech_time)
	return Sounds.mouth(current,_speech_time) if not still else 0.


func _labels(in_room: bool) -> void:
	var hint := ""
	var noise: String = words.birds
	var t := elapsed
	match stage:
		Stage.TALK:
			if t>=CAST_READY:
				hint = words.cast
		Stage.CAST:
			if t>1.57 and t<2.63:
				noise = words.float
		Stage.WATCH:
			if ready_to_hook():
				hint = words.strike
				noise = words.float
			elif GameState.flag("act1_hints"):
				hint = words.wait
		Stage.AGAIN: hint = words.missed if _late else words.early
		Stage.PULL:
			noise = words.float if t<3.5 else words.birds
			if t>=RELEASE_READY:
				hint = words.release
		Stage.LET_GO:
			if t<1.9:
				noise = words.float
			if in_room:
				noise = words.wake
				if t>=15.11:
					_caption.text = words.coat
	_cue.text = hint
	_cue.modulate = Color("9ee0d8") if ready_to_hook() else Color.WHITE
	_ambience.text = noise
	_chapter.modulate.a = 1.-smoothstep(2.43,3.5,clock) if not in_room else 1.-smoothstep(15.8,17.2,t)
	_time.text = words.dawn if in_room else words.time
	_name.text = "" if in_room else words.title


func _present() -> void:
	var t := elapsed
	var end := stage==Stage.LET_GO
	var inside := end and t>=11.86
	var fade := 1.-smoothstep(0.,.79,clock)
	if end:
		fade = smoothstep(10.7,11.78,t)*(1.-smoothstep(11.98,13.26,t))
		fade = maxf(fade,smoothstep(17.12,18.7,t))
	_black.modulate.a = fade
	var speech := _lines()
	preload("res://src/rendering/performance84.gd").mark(self,str(words.lines[_current].clip) if _current>=0 and not still else "",_speech_time,sound.voice)
	if not still and Sounds.ENVELOPE.has(_current):
		speech = preload("res://src/rendering/performance84.gd").speaker_level(self,speech)
	_labels(inside)
	var room := smoothstep(8.4,12.38,t) if end else 0.
	sound.sample(clock,room,fade,_current>=0)
	_room.visible = inside
	_water.visible = not inside
	if inside:
		if world._mirror:
			world._mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var pull_back := 0. if still else smoothstep(12.,17.4,t)
		_room_grade.set_shader_parameter("clock",0. if still else floorf(t*14.))
		_table.camera.size = .235+.122*pull_back
		_table.camera.position = Table.CUP+Vector3(.15,.44,.31+.15*pull_back)
		_table.camera.look_at(Table.CUP+Vector3(-.01-.021*pull_back,.042,.0))
		_table.camera.reset_physics_interpolation()
		return
	world.summer(clock,room)
	var casting := clampf(t/1.65,0.,1.) if stage==Stage.CAST else float(stage>Stage.TALK)
	var dip := 0.
	var pull := 0.
	var release := 0.
	var attention := 0.
	var gesture := 0.
	var smile := .2
	match stage:
		Stage.TALK:
			attention = smoothstep(.51,2.51,t)*(1.-smoothstep(4.76,6.09,t))
			gesture = smoothstep(4.6,5.64,t)*(1.-smoothstep(6.65,7.8,t))
			smile = .63*smoothstep(1.23,2.46,t)
		Stage.CAST:
			gesture = .69*smoothstep(2.31,3.55,t)*(1.-smoothstep(4.64,6.,t))
		Stage.WATCH:
			dip = .19*exp(-absf(t-.62)*8.)+.26*exp(-absf(t-1.2)*9.)
			dip += smoothstep(DIP-.38,DIP+.05,t)
		Stage.AGAIN:
			dip = (1. if _late else .19)*(1.-smoothstep(0.,.41,t))
		Stage.PULL:
			dip = 1.
			pull = minf(t/3.2,1.)
			attention = smoothstep(2.71,4.12,t)*(1.-smoothstep(9.72,11.43,t))
			smile = smoothstep(.76,3.,t)
		Stage.LET_GO:
			pull = 1.
			release = minf(t/2.2,1.)
			smile = 1.-.62*smoothstep(7.62,10.,t)
			attention = smoothstep(3.04,4.75,t)
	world.gear.sample(clock,casting,dip,pull,release,still)
	world.father.sample(clock,speech,attention,gesture,smile,still)
	_camera()


func _portrait(field: float) -> void:
	world.frame(Vector3(-.34,1.31,1.18),world.father.face()+Vector3(-.049,.037,0),field)


func _float_view() -> void:
	# Fixed aim. Following the sinking quill would hide the bite.
	world.frame(Vector3(-.09,.50,-2.42),Vector3(.46,.076,-3.95),27.)


func _camera() -> void:
	var t := elapsed
	var eye := Vector3(0,1.26,1.37)
	var fish := Vector3(.24,.077,-.58)
	match stage:
		Stage.TALK:
			if t<2.81:
				world.frame(Vector3(.86,.87,-1.37),Vector3(-1.44,1.03,.67),40.)
			elif t<5.04:
				_portrait(33.)
			elif t<7.26:
				world.frame(eye,Vector3(-1.3,1.11,.17),55.)
			else:
				world.frame(eye,Vector3(.24,.51,-2.2),57.)
		Stage.CAST:
			if t<1.48:
				world.frame(eye,Vector3(.24,.51,-2.2),57.)
			elif t<3.01 or t>=5.41:
				_float_view()
			else:
				world.frame(Vector3(.01,1.26,1.24),Vector3(-1.36,1.28,.41),40.)
		Stage.WATCH,Stage.AGAIN:
			_float_view()
		Stage.PULL:
			if t<.49:
				_float_view()
			elif t<3.14:
				var amount := smoothstep(.47,3.2,t) if not still else .44
				var p := Vector3(.46,.11,-3.68).lerp(fish,amount)
				world.frame(Vector3(-.71,1.02,.72),p,42. if not still else 74.)
			elif t<4.1 or (t>=6.78 and t<9.78) or t>=12.34:
				world.frame(Vector3(.04,.35,.02),fish,34.)
			else:
				_portrait(35.)
		Stage.LET_GO:
			if t<2.4:
				world.frame(Vector3(.04,.35,.02),fish,34.)
			elif t<5.17:
				world.frame(Vector3(-.18,1.03,1.08),Vector3(-1.36,1.08,.38),52.)
			elif t<9.47:
				_portrait(31.)
			else:
				world.frame(eye,Vector3(.06,.16,-3.1),47.)

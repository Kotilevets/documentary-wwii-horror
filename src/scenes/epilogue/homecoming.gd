extends Control
## A short playable coda. Frozen facts from the completed run come in,
## nothing is written back. An inscription is local to a single reading.
signal closed
const SetPiece := preload("res://src/rendering/homecoming_view.gd")
const PATH := "res://assets/data/homecoming.json"
const AUDIO := "res://assets/audio/sfx/"
const PAPER := Color("efe6d3")
const OCHRE := Color("dabb88")
const VEIL := """
shader_type canvas_item;
uniform float edge;
uniform float tone;
void fragment(){
	float h=smoothstep(.22,.96,UV.y);
	float top=1.-smoothstep(.0,.245,UV.y);
	float side=1.-smoothstep(.0,.88,UV.x);
	float t=clamp(.39*top+edge*h+tone*(.24+.69*side),0.,.87);
	COLOR=vec4(.019,.024,.026,t);
}
"""
# A still grain over the 3D image. Keep the text, source cards and controls clear.
const LENS := """
shader_type canvas_item;
uniform float recollection;
void fragment() {
	vec4 scene = texture(TEXTURE, UV);
	vec2 film = floor(UV / TEXTURE_PIXEL_SIZE);
	float grain = fract(52.982 * fract(dot(film, vec2(.06711, .005838)))) - .5;
	vec2 d = UV - .5;
	float edge = smoothstep(.038, .47, dot(d,d));
	float gray = dot(scene.rgb, vec3(.299, .587, .114));
	vec3 hue = mix(vec3(1.015, 1., .967), vec3(.85, .92, 1.04), recollection);
	vec3 rgb = mix(scene.rgb, vec3(gray), .11 + .52*recollection) * hue;
	COLOR = vec4(rgb * (1.-edge*(.16+.42*recollection)) + grain*.019, scene.a);
}
"""
# The heel turn follows the dream's rhythm. No soldier in the liberated village.
const BOOTS := [
	[8.26,"step_boot_board_01",-13.,6],[8.72,"step_boot_board_01",-16.],
	[9.17,"step_boot_board_01",-19.],[10.75,"enemy_pivot_01",-13.,7],
	[11.23,"step_boot_board_01",-16.],[11.7,"step_boot_board_01",-13.],
	[12.23,"home_drop",-10.,8],[12.79,"home_drop",-14.]
]
const CLOCK := [
	[8.26,"wall_clock_01",-12.,9],[9.26,"wall_clock_01",-11.],
	[10.26,"wall_clock_01",-12.],[11.26,"home_drop",-10.,8],
	[12.26,"home_drop",-11.],[12.79,"home_drop",-15.]
]
enum Part { DATE, FLIGHT, GATE, PATHWAY, CHOICE, SIGN, CELLAR, BOARDS, NIGHT, DESKS, ROLL, HERE, PAGE, WRITING, LIVES }
const ACTIONS := [0,1,2,3,4,6,7,-1,8,9,10,11,12,14,15,15,15,16]
const WAIT := [1.25,10.64,1.22,5.46,2.77,3.04,1.08,3.,3.85,1.3,1.1,1.6,2.78,3.04,1.,1.,1.,1.]
var memories: Array = []
var words: Dictionary
var world := SetPiece.new()
var part := 0
var age := 0.
var bird := false
var ended := false
var ready_at := 0.
var spoken := ""
var _events: Array = []
var _voice := AudioStreamPlayer.new()
var _noise := AudioStreamPlayer.new()
var _wind := AudioStreamPlayer.new()
var _rain := AudioStreamPlayer.new()
var _steps := AudioStreamPlayer.new()
var _until := 0.
var _listen := 0.
var _pan := Vector2.ZERO
var _target := Vector2.ZERO
var _held := false
var _sheet := Control.new()
var _shade := ShaderMaterial.new()
var _lens := ShaderMaterial.new()
var _echo: Array = []
var _beat := 0
var _title: Label
var _date: Label
var _words: Label
var _effect: Label
var _footer: Label
var _brief: Label
var _card: ColorRect
var _name: Label
var _time: Label
var _body: Label
var _stamp: Label
var _forward: Button
var _other: Button
var _back: Button
var _open: Button
var _fade := ColorRect.new()
var _journal: ArchiveUI


func _ready() -> void:
	if get_tree().current_scene==self:
		memories = GameState.last_epilogue.get("memories",[]).duplicate()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		closed.connect(func() -> void: get_tree().change_scene_to_file.call_deferred(GameState.MENU_SCENE))
	words = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(.026,.03,.032)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.size = Vector2(1920,1080)
	add_child(_sheet)
	_sheet.set_anchors_preset(Control.PRESET_CENTER)
	_sheet.position = (size-_sheet.size)*.5
	var screen := SubViewportContainer.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens.shader = Shader.new()
	_lens.shader.code = LENS
	screen.material = _lens
	_sheet.add_child(screen)
	var lens := SubViewport.new()
	lens.size = Vector2i(1920,1080)
	lens.gui_disable_input = true
	lens.own_world_3d = true
	if GameState.graphics_quality()>0:
		lens.msaa_3d = Viewport.MSAA_2X
	else:
		lens.scaling_3d_scale = .68
	screen.add_child(lens)
	lens.add_child(world)
	world.build()
	for channel in [_voice,_noise,_wind,_rain,_steps]:
		add_child(channel)
		channel.bus = Sfx.WORLD_BUS
	var wind := load(AUDIO+"wind_01.ogg").duplicate() as AudioStreamOggVorbis
	wind.loop = true
	_wind.stream = wind
	_wind.volume_db = -22.
	_wind.play()
	_interface()
	_begin(Part.DATE)


func _text(parent: Control, at: Vector2, dimensions: Vector2, font_size: int, color: Color, outline := false) -> Label:
	var label := MenuStyle.label("",font_size,color)
	label.position = at
	label.size = dimensions
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_constant_override("line_spacing",6)
	if outline:
		label.add_theme_color_override("font_outline_color",Color(.016,.017,.016,.9))
		label.add_theme_constant_override("outline_size",7)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _button(x: int, y: int, w: int, label: String, action: Callable, font_size := 26) -> Button:
	var b := Button.new()
	b.position = Vector2(x,y)
	b.size = Vector2(w,60)
	b.text = label
	b.add_theme_font_size_override("font_size",font_size)
	b.add_theme_color_override("font_color",PAPER)
	for key in ["normal","focus","hover","pressed","hover_pressed"]:
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color(.045,.054,.06,.86) if key=="normal" else Color(.088,.103,.112,.96)
		panel.border_color = Color(.73,.657,.499,.43) if key=="normal" else OCHRE
		panel.set_border_width_all(1 if key=="normal" else 2)
		if key=="focus":
			panel.draw_center = false
		b.add_theme_stylebox_override(key,panel)
	b.pressed.connect(action)
	_sheet.add_child(b)
	return b


func _interface() -> void:
	var veil := ColorRect.new()
	veil.size = _sheet.size
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.shader = Shader.new()
	_shade.shader.code = VEIL
	veil.material = _shade
	_sheet.add_child(veil)
	_title = _text(_sheet,Vector2(165,285),Vector2(1450,164),102,PAPER)
	_title.text = words.first
	_date = _text(_sheet,Vector2(62,41),Vector2(1400,56),26,PAPER,true)
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_brief = _text(_sheet,Vector2(208,658),Vector2(1504,157),40,PAPER,true)
	_words = _text(_sheet,Vector2(195,763),Vector2(1530,141),36,Color.WHITE,true)
	_effect = _text(_sheet,Vector2(295,693),Vector2(1330,54),25,PAPER,true)
	_footer = _text(_sheet,Vector2(110,821),Vector2(1700,75),25,PAPER,true)
	_card = ColorRect.new()
	_card.color = Color(.061,.074,.078,.953)
	_card.position = Vector2(870,80)
	_card.size = Vector2(950,806)
	_sheet.add_child(_card)
	_stamp = _text(_card,Vector2(63,49),Vector2(838,48),23,OCHRE)
	_name = _text(_card,Vector2(61,131),Vector2(840,80),49,PAPER)
	_time = _text(_card,Vector2(64,211),Vector2(827,58),26,OCHRE)
	_body = _text(_card,Vector2(64,307),Vector2(823,467),31,PAPER)
	_body.add_theme_constant_override("line_spacing",10)
	var line := ColorRect.new()
	line.position = Vector2(63,279)
	line.size = Vector2(816,1)
	line.color = Color(.76,.67,.53,.6)
	_card.add_child(line)
	_back = _button(1635,42,224,words.skip,finish,22)
	_open = _button(105,944,256,words.source,_references,24)
	_forward = _button(650,944,620,"",choose.bind(false))
	_other = _button(988,944,635,words.button[5],choose.bind(true))
	_fade.color = Color(.016,.014,.013)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.size = Vector2(1920,1080)
	_sheet.add_child(_fade)


func _references() -> void:
	if ended or (_journal and _journal.is_open):
		return
	if _journal==null:
		_journal = ArchiveUI.new()
		_journal.recapture_mouse = false
		_journal.closed.connect(_resume)
		add_child(_journal)
	_journal.open_journal()
	_journal._road_notes(true)


func _resume() -> void:
	if _forward.visible:
		_forward.grab_focus()
	else:
		_open.grab_focus()


func _sound(node: AudioStreamPlayer, key: String, gain: float, cue := -1) -> float:
	var clip := load(AUDIO+key+".ogg") as AudioStream
	node.stream = clip
	node.volume_db = gain
	node.play()
	if cue>=0 and GameState.flag("sound_captions"):
		_effect.text = "〔 "+str(words.sound[cue])+" 〕"
		_listen = age+minf(2.4,clip.get_length())
	return clip.get_length()


func _say(key: String) -> void:
	spoken = key
	var length := _sound(_voice,"home_"+key,-4.5)
	var phrase: Array = words.speech[key]
	_words.text = phrase[0]+"\n"+phrase[1]
	_until = age+maxf(length+.31,2.15)
	ready_at = maxf(ready_at,_until-.16)


func _memory(ids: Array, fallback: String) -> String:
	for match_key in ids:
		if memories.has(match_key[0]):
			return match_key[1]
	return fallback


func _begin(value: int) -> void:
	part = value
	age = 0.
	_until = 0.
	_listen = 0.
	_target = Vector2.ZERO
	_pan = Vector2.ZERO
	_held = false
	ready_at = WAIT[part]
	_events.clear()
	_beat = 0
	_steps.stop()
	_lens.set_shader_parameter("recollection",0.)
	spoken = ""
	_voice.stop()
	_noise.stop()
	_words.text = ""
	_effect.text = ""
	_title.visible = part==Part.DATE
	_shade.set_shader_parameter("tone",.83 if part==Part.DATE else .0)
	_shade.set_shader_parameter("edge",.71 if part<Part.GATE else .5 if part>=Part.LIVES else .36)
	_date.text = words.title if part<Part.GATE else words.heading
	_date.position = Vector2(171,225) if part==Part.DATE else Vector2(62,41)
	_date.add_theme_color_override("font_color",OCHRE if part==Part.DATE else PAPER)
	_brief.position = Vector2(169,436) if part==Part.DATE else Vector2(208,658)
	_footer.position = Vector2(171,577) if part==Part.DATE else Vector2(110,821)
	_footer.size = Vector2(1178,162) if part==Part.DATE else Vector2(1700,75)
	_footer.add_theme_font_size_override("font_size",32 if part==Part.DATE else 25)
	for title in [_date,_brief,_footer]:
		title.add_theme_constant_override("outline_size",0 if part==Part.DATE else 6)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if part==Part.DATE or title==_date else HORIZONTAL_ALIGNMENT_CENTER
	_brief.text = ""
	_footer.text = ""
	_open.visible = part>=Part.LIVES
	_card.visible = part>=Part.LIVES
	_back.visible = part<Part.LIVES
	_forward.hide()
	_other.hide()
	_forward.position.x = 317 if part==Part.CHOICE else 650
	var action: int = ACTIONS[part]
	if part==Part.PAGE and bird:
		action = 13
	if action>=0:
		_forward.text = words.button[action]
	match part:
		Part.DATE:
			_forward.position.x = 171
			_brief.text = words.city
			_footer.text = words.village
		Part.FLIGHT:
			_sound(_noise,"home_air",-12.,0)
			_footer.text = words.credit
		Part.GATE:
			_events = [[.82,_memory([[GameState.FIRE_SEEN,"fire"],[GameState.RETURN_SEEN,"hide"]],"here")]]
		Part.PATHWAY:
			_events = [[2.28,_memory([[GameState.FOREST_VOICES,"forest"],[GameState.BREAD_SHARED,"share"]],"mother")]]
		Part.SIGN:
			world.board.choose(bird)
			_sound(_noise,"home_scratch",-13.,2)
			_events = [[2.32,"nest" if bird else "name"]]
		Part.CELLAR:
			_events = [[.86,"roof"]]
		Part.BOARDS:
			_sound(_noise,"home_boards",-8.,3)
		Part.NIGHT:
			_sound(_rain,"home_rain",-13.,4)
			var came_back := memories.has(GameState.RETURN_SEEN)
			_echo = BOOTS if came_back else CLOCK
			_events = [[2.29,"salt" if memories.has("salt_cloth") else "warm"],[13.13,"boots" if came_back else "ticks"]]
		Part.DESKS:
			_rain.stop()
			_wind.volume_db = -34.
			_events = [[1.12,"school"]]
		Part.ROLL:
			_events = [[.46,_memory([["leaf_told","told"],["leaf_kept","boys"],["leaf_quiet","quiet"]],"bench")],[6.06,"call"]]
		Part.HERE:
			_events = [[.62,"answer"]]
		Part.WRITING:
			world.notebook.choose(bird)
			_sound(_noise,"home_nib",-15.,5)
			_events = [[2.16,"bird" if bird else "end"]]
	if part>=Part.LIVES:
		var i := part-Part.LIVES
		var record: Array = words.cards[i]
		_stamp.text = "%s     /     %02d    ·    %02d" % [words.record,i+1,words.cards.size()]
		_name.text = record[0]
		_time.text = record[1]
		_body.text = record[2]+"\n\n"+record[3]
		_date.text = ""
		_footer.position = Vector2(70,777)
		_footer.size = Vector2(688,153)
		_footer.text = words.footnote
		_forward.position.x = 1038
	advance(0.)


func choose(second := false) -> void:
	if ended or not _forward.visible or (_journal and _journal.is_open):
		return
	if part==Part.CHOICE:
		bird = second
	if part+1==Part.LIVES+words.cards.size():
		finish()
	else:
		_begin(part+1)


func _process(delta: float) -> void:
	advance(delta)


func _night_sound() -> void:
	var tension := smoothstep(7.7,9.3,age)*(1.-smoothstep(11.73,13.63,age))
	_wind.volume_db = -22.-tension*14.
	_rain.volume_db = -13.-tension*11.
	_lens.set_shader_parameter("recollection",tension)
	while _beat<_echo.size() and age>=_echo[_beat][0]:
		var beat: Array = _echo[_beat]
		_beat += 1
		if age-beat[0]>.45:
			continue
		_sound(_steps,beat[1],beat[2])
		if beat.size()>3 and GameState.flag("sound_captions"):
			_effect.text = "〔 "+str(words.sound[beat[3]])+" 〕"
			_listen = age+1.6


func advance(delta: float) -> void:
	if ended or (_journal and _journal.is_open):
		return
	var before := age
	age += delta
	if part==Part.BOARDS and age>=3.06:
		_begin(Part.NIGHT)
		return
	if part==Part.NIGHT:
		_night_sound()
	if part==Part.FLIGHT:
		_brief.text = words.wings if age>=4.37 else ""
	if part==Part.PATHWAY and age<5.26 and floori(age*1.63)!=floori(before*1.63):
		_sound(_steps,"step_player_01",-10.,1)
	while not _events.is_empty() and age>=_events[0][0]:
		_say(_events.pop_front()[1])
	if age>_until:
		_words.text = ""
	if age>_listen:
		_effect.text = ""
	if part!=Part.BOARDS and age>=ready_at and _events.is_empty() and not _forward.visible:
		_forward.show()
		_other.visible = part==Part.CHOICE
		_forward.grab_focus()
	var blend := part in [Part.DATE,Part.GATE,Part.CELLAR,Part.DESKS,Part.LIVES]
	_fade.modulate.a = 1.-smoothstep(.0,.78,age) if blend else .0
	if part>=Part.GATE and part<Part.LIVES:
		for id in Input.get_connected_joypads():
			var stick := Vector2(-Input.get_joy_axis(id,JOY_AXIS_RIGHT_X),-Input.get_joy_axis(id,JOY_AXIS_RIGHT_Y))
			if stick.length()>.23:
				_target += stick*delta*.62
		_target = _target.clamp(Vector2(-.37,-.24),Vector2(.37,.24))
		_pan = _pan.lerp(_target,1.-exp(-delta*7.))
	world.pose(part,age,_pan)


func _input(event: InputEvent) -> void:
	if ended or (_journal and _journal.is_open):
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		_held = event.pressed
	elif event is InputEventMouseMotion and _held:
		_target -= event.relative*.0023
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finish()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if _open.has_focus():
			_references()
		elif _back.has_focus():
			finish()
		else:
			choose(_other.has_focus())


func finish() -> void:
	if ended or (_journal and _journal.is_open):
		return
	ended = true
	set_process(false)
	set_process_input(false)
	for player in [_noise,_rain,_steps,_wind,_voice]:
		player.stop()
	closed.emit()

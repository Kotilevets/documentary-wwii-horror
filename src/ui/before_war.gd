extends CanvasLayer
## A continuous prologue on New Game and a reader when opened independently.
## Only the projection and narration advance. The caller may already be paused.
signal closed

const DATA := "res://assets/data/before_war.json"
const SETS := [
	preload("res://src/rendering/before_home.gd"),
	preload("res://src/rendering/before_school.gd"),
	preload("res://src/rendering/before_neighbors.gd")
]
const INK := Color("fbf6e8")
const TITLE := Color("efddbd")
const RULE := Color("938360")

var prologue := false
var enter_village := false
var skip_stories := false
var _next: Button
var _chapter: Label
var _narrator: Label
var _controls: Control
var _reveal_hint: Label
var _idle := 0.0
var _skip: Button
var _curtain: ColorRect
var _departing := false
var page := -1
var clock := 0.0
var still := false
var finished := false
var stories: Array
var voice := AudioStreamPlayer.new()
var projection := SubViewport.new()
var shot: Node3D
var _camera_start: Transform3D
var _fov: float
var _screen := Control.new()
var _film := ShaderMaterial.new()
var _strip := Control.new()
var _facts := Control.new()
var _title: Label
var _text: Label
var _credit: Label
var _place: Label
var _history: Label
var _fiction: Label
var _transcript: Label
var _link: Button
var _progress := ColorRect.new()
var _pause: Button
var _rewind: Button
var _source: Button
var _tabs: Array[Button] = []
var _held := false
var _cursor: Input.MouseMode
var _focus: Control
var _leaving := false
var _ready_for_input := false
var _sequence := false
var _starting := false
var _last_frame := 0


func open_on(parent: Node, first: int, sequence := false) -> void:
	name = "BeforeWar"
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 84
	_sequence = sequence
	parent.add_child(self)
	_held = get_tree().paused
	_cursor = Input.mouse_mode
	_focus = get_viewport().gui_get_focus_owner()
	if not Player.is_scripted_run():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	Perception.push_suppression()
	stories = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_build()
	select(first)
	_pause.grab_focus()
	_ready_for_input = true


func _exit_tree() -> void:
	voice.stop()
	if not _leaving and _ready_for_input:
		_restore()


func _restore() -> void:
	Perception.pop_suppression()
	get_tree().paused = _held
	if not Player.is_scripted_run():
		Input.mouse_mode = _cursor


func close() -> void:
	if _leaving:
		return
	_leaving = true
	voice.stop()
	hide()
	_restore()
	if is_instance_valid(_focus) and _focus.is_visible_in_tree():
		_focus.grab_focus()
	closed.emit()
	queue_free()


func select(index: int) -> void:
	voice.stop()
	if shot != null:
		projection.remove_child(shot)
		shot.queue_free()
	page = wrapi(index, 0, stories.size())
	var story: Dictionary = stories[page]
	shot = SETS[page].new()
	projection.add_child(shot)
	shot.build()
	shot.pose(0.0)
	var eye := projection.get_camera_3d()
	_camera_start = eye.transform
	_fov = eye.fov
	_title.text = story.title
	if prologue:
		_chapter.text = "П Р О Л О Г      /      Д О   В О Й Н Ы      ·      %02d  /  %02d" % [page+1,stories.size()]
		_next.text = "Во двор" if page == stories.size()-1 else "Дальше"
	_credit.text = story.name
	_place.text = story.place
	_history.text = story.history
	_fiction.text = story.fiction
	_transcript.text = " ".join(story.lines)
	for i in _tabs.size():
		var tab := _tabs[i]
		tab.add_theme_color_override("font_color", INK if i == page else Color("c2baab"))
		tab.text = ("•  " if i == page else "") + str(stories[i].chapter)
	voice.stream = load("res://assets/audio/sfx/before_%s.ogg" % story.key)
	restart()


func restart() -> void:
	clock = 0.0
	finished = false
	# Draw once before starting the audio, including the first time a
	# renderer compiles the shaders for this particular room.
	voice.stop()
	_starting = true
	_last_frame = Engine.get_process_frames()
	_rewind.show()
	_pause.text = "Пауза"
	still = false
	_pose()


func toggle_pause() -> void:
	_show_controls()
	if finished:
		restart()
		return
	still = not still
	_pause.text = "Продолжить" if still else "Пауза"
	voice.stream_paused = still


func sources() -> void:
	_show_controls()
	_facts.visible = not _facts.visible
	_strip.visible = not _facts.visible
	_film.set_shader_parameter("reading", _facts.visible)
	voice.stream_paused = still or _facts.visible
	if _facts.visible:
		_link.text = "Читать на сайте «Я помню»  ↗"
		_facts.get_node("Return").grab_focus()
	else:
		_source.grab_focus()


func _open_link() -> void:
	var url := str(stories[page].source)
	if not url.begins_with("https://iremember.ru/memoirs/") or OS.shell_open(url) != OK:
		_link.text = "Сайт не открылся"


func _enter() -> void:
	if not prologue or _departing or _leaving:
		return
	_departing = true
	_strip.hide()
	var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(_curtain,"color:a",1.,.54)
	fade.parallel().tween_property(voice,"volume_db",-72.,.48)
	fade.tween_callback(func() -> void:
		enter_village = true
		close())


func _turn(index: int) -> void:
	if not Flicker.allow_swap():
		return
	if prologue and index >= stories.size():
		_enter()
	else:
		select(maxi(0,index) if prologue else index)


func _read() -> void:
	if Flicker.allow_swap():
		sources()


func _back() -> void:
	if Flicker.allow_swap():
		close()


func _show_controls() -> void:
	_idle = 0.0
	_controls.modulate.a = 1.0
	if _reveal_hint != null:
		_reveal_hint.modulate.a = 0.0


func _fade_controls(delta: float) -> void:
	if not prologue or GameState.flag("reduce_motion"):
		return
	_idle += delta
	_controls.modulate.a = 1.0 - smoothstep(3.5,4.4,_idle)
	_reveal_hint.modulate.a = 0.88 * (1.0 - _controls.modulate.a)


func _input(event: InputEvent) -> void:
	if not _ready_for_input or _leaving or _departing:
		return
	var pad: bool = event is InputEventJoypadButton and event.pressed
	if prologue and (event is InputEventMouseMotion or event.is_pressed() or event is InputEventScreenDrag or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.25)):
		var dim := _controls.modulate.a < 0.45
		_show_controls()
		# A click on the film must never activate an invisible skip button.
		if dim and (event is InputEventMouseButton or event is InputEventScreenTouch or
				(pad and event.button_index == JOY_BUTTON_A) or
				(event.is_action_pressed("ui_accept") and not (event is InputEventKey and event.keycode == KEY_SPACE))):
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_cancel") or (pad and event.button_index == JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		if _facts.visible:
			_read()
		elif Flicker.allow_swap():
			close()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		if not _facts.visible:
			toggle_pause()
		return
	if pad and event.button_index == JOY_BUTTON_A:
		var focus := get_viewport().gui_get_focus_owner() as Button
		get_viewport().set_input_as_handled()
		if focus != null and is_ancestor_of(focus):
			focus.pressed.emit()
		return
	if not _facts.visible:
		if event.is_action_pressed("ui_page_up") or (pad and event.button_index == JOY_BUTTON_LEFT_SHOULDER):
			_turn(page - 1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_page_down") or (pad and event.button_index == JOY_BUTTON_RIGHT_SHOULDER):
			_turn(page + 1)
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _ready_for_input or still or _facts.visible or _leaving or finished or _departing:
		return
	_fade_controls(delta)
	var length := float(stories[page].duration)
	if _starting:
		if Engine.get_process_frames() <= _last_frame + 1:
			return
		_starting = false
		voice.play()
		voice.stream_paused = false
		return
	if not Player.is_scripted_run() and voice.playing:
		clock = clampf(voice.get_playback_position() + AudioServer.get_time_since_last_mix(), clock, length)
	else:
		clock = minf(clock + delta, length)
	_pose()
	if clock >= length:
		if _sequence and page + 1 < stories.size():
			select(page + 1)
			return
		if prologue:
			_enter()
			return
		if _rewind.has_focus():
			_pause.grab_focus()
		_rewind.hide()
		_pause.text = "Повторить"
		finished = true
		_text.text = ""


func _pose() -> void:
	shot.pose(clock)
	if GameState.flag("reduce_motion"):
		var eye := projection.get_camera_3d()
		eye.transform = _camera_start
		eye.fov = _fov
	var story: Dictionary = stories[page]
	_film.set_shader_parameter("time", clock)
	var alpha := smoothstep(0.0, 0.78, clock)
	if prologue or (_sequence and page < stories.size() - 1):
		alpha *= 1.0 - smoothstep(story.duration - 0.78, story.duration, clock)
	_film.set_shader_parameter("reveal", alpha)
	_progress.size.x = 1740.0 * ((page+clock/story.duration)/stories.size() if prologue else clock/story.duration)
	if prologue:
		var heading := alpha * maxf(_controls.modulate.a, 1.0 - smoothstep(3.5,4.4,clock))
		_title.modulate.a = heading
		_chapter.modulate.a = heading
		_narrator.modulate.a = heading
	var line := ""
	for i in story.start.size():
		if clock >= story.start[i] - 0.1 and clock < story.duration - 0.6:
			line = story.lines[i]
	if _text.text != line:
		_text.text = line


func _label(root: Control, copy: String, x: int, y: int, w: int, h: int, points: int, ink := INK) -> Label:
	var label := MenuStyle.label(copy, points, ink)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .9))
	label.add_theme_constant_override("shadow_outline_size", 4)
	label.add_theme_constant_override("line_spacing", 6)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = Vector2(x, y)
	label.size = Vector2(w, h)
	root.add_child(label)
	return label


func _button(root: Control, copy: String, x: int, y: int, width: int, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = copy
	btn.flat = true
	btn.position = Vector2(x, y)
	btn.size = Vector2(width, 58)
	btn.add_theme_font_size_override("font_size", 26)
	btn.add_theme_color_override("font_color", TITLE)
	btn.add_theme_color_override("font_focus_color", INK)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(.14, .12, .09, .83)
	focus.border_color = TITLE
	focus.border_width_bottom = 2
	btn.add_theme_stylebox_override("focus", focus)
	btn.add_theme_stylebox_override("hover", focus)
	btn.pressed.connect(action)
	root.add_child(btn)
	return btn


func _build() -> void:
	var black := ColorRect.new()
	black.color = Color("080706")
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	_screen.size = Vector2(1920, 1080)
	black.add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	projection.size = Vector2i(1280, 720) if GameState.graphics_quality() == 0 else Vector2i(1920, 1080)
	projection.own_world_3d = true
	projection.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	projection.msaa_3d = Viewport.MSAA_DISABLED if GameState.graphics_quality() == 0 else Viewport.MSAA_2X
	add_child(projection)
	# Match the ambience preference without inheriting the cellar's filter.
	voice.volume_linear = GameState.world_volume()
	add_child(voice)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = projection.get_texture()
	_film.shader = preload("res://src/ui/before_war.gdshader")
	_film.set_shader_parameter("exposure", GameState.brightness())
	image.material = _film
	image.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(image)
	_screen.add_child(_strip)
	_chapter = _label(_strip, "ДО ВОЙНЫ     /     ВОСПОМИНАНИЯ КОЛИ", 92, 48, 850, 40, 22, TITLE)
	_title = _label(_strip, "", 90, 83, 700, 68, 45)
	if prologue:
		_narrator = _label(_strip, "ВОСПОМИНАНИЯ КОЛИ", 1480, 48, 350, 40, 22, TITLE)
		_narrator.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_curtain = ColorRect.new()
		_curtain.color = Color(0,0,0,0)
		_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_curtain)
	for i in (0 if prologue else stories.size()):
		_tabs.append(_button(_strip, "", 1260 + 195 * i, 54, 180, _turn.bind(i)))
	_text = _label(_strip, "", 270, 790, 1380, 139, 38)
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls = _strip
	if prologue:
		_controls = Control.new()
		_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_strip.add_child(_controls)
		_reveal_hint = _label(_strip, "Движение мыши / кнопка — показать управление", 620, 982, 680, 42, 23)
		_reveal_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_reveal_hint.modulate.a = 0.0
	var line := ColorRect.new()
	line.color = Color(RULE, .5)
	line.position = Vector2(90, 941)
	line.size = Vector2(1740, 2)
	_controls.add_child(line)
	_progress.color = TITLE
	_progress.size.y = 2
	line.add_child(_progress)
	_pause = _button(_controls, "", 90, 967, 210, toggle_pause)
	_rewind = _button(_controls, "Сначала", 324, 967, 184, restart)
	_source = _button(_controls, "Свидетельство", 525, 967, 260, _read)
	if prologue:
		_next = _button(_controls, "Дальше", 831, 967, 195, func() -> void: _turn(page + 1))
		_button(_controls, "В меню", 1285, 967, 170, _back)
		_skip = _button(_controls, "Пропустить пролог", 1480, 967, 350, func() -> void:
			skip_stories = true
			_enter())
	else:
		_button(_controls, "Следующая история", 1220, 967, 348, func() -> void: _turn(page + 1))
		_button(_controls, "Закрыть", 1630, 967, 200, _back)
	_screen.add_child(_facts)
	_facts.hide()
	_label(_facts, "БРЯНЩИНА     /     СВИДЕТЕЛЬСТВО", 100, 64, 900, 45, 24, TITLE)
	_credit = _label(_facts, "", 98, 120, 1240, 73, 48)
	_place = _label(_facts, "", 100, 197, 1000, 51, 30, TITLE)
	_history = _label(_facts, "", 100, 270, 1090, 212, 30)
	_label(_facts, "ХУДОЖЕСТВЕННАЯ СЦЕНА", 100, 501, 940, 39, 23, TITLE)
	_fiction = _label(_facts, "", 100, 550, 1080, 130, 28)
	_label(_facts, "РАССКАЗ КОЛИ     /     ГОЛОС СИНТЕЗИРОВАН", 100, 694, 1080, 42, 23, TITLE)
	_transcript = _label(_facts, "", 100, 748, 1100, 180, 27)
	_link = _button(_facts, "", 100, 952, 496, _open_link)
	_button(_facts, "К воспоминанию", 654, 952, 325, _read).name = "Return"

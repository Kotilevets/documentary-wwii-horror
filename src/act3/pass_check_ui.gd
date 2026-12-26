class_name PassCheckUI
extends CanvasLayer
## The pass check at the dugout table: the genuine sample on the left, the
## detachment's forgeries on the right, one at a time. The boy compares the
## stamp, the date and the route and takes one. Clean scan: no distortion
## while looking (Perception suppression); the game is paused.

signal pass_chosen(id: String)
signal closed

var is_open := false
var index := 0
var data: Dictionary = {}

var _root: Control
var _sample: PassView
var _candidate: PassView
var _counter: Label
var _today: Label
var _help: Label
var _tabs: Array[Button] = []
var _stick := Vector2.ZERO
var _latched := false
const FIELDS := ["Весь лист", "Печать", "Дата", "Маршрут"]
## The key press that opened the view must not also pick a pass.
var _opened_frame := -1


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	data = PassRules.load_data()
	_build()
	_root.visible = false


func open() -> void:
	if is_open:
		return
	is_open = true
	_opened_frame = Engine.get_process_frames()
	index = 0
	_stick = Vector2.ZERO
	_latched = false
	_detail(PassView.Detail.WHOLE)
	_refresh()
	_root.visible = true
	Perception.push_suppression()
	get_tree().paused = true
	if not Player.is_scripted_run():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	Perception.pop_suppression()
	get_tree().paused = false
	if not Player.is_scripted_run():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func candidates() -> Array:
	return data.get("candidates", [])


func step(dir: int) -> void:
	var n := candidates().size()
	if n == 0:
		return
	index = posmod(index + dir, n)
	_refresh()


func choose() -> void:
	if not is_open or candidates().is_empty():
		return
	var c: Dictionary = candidates()[index]
	pass_chosen.emit(str(c.get("id", "")))
	close()


func _detail(field: int) -> void:
	var mode := posmod(field, FIELDS.size()) as PassView.Detail
	_sample.detail = mode
	_candidate.detail = mode
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == mode)


func _take() -> void:
	if Engine.get_process_frames() != _opened_frame and Flicker.allow_swap():
		choose()


func _back() -> void:
	if Engine.get_process_frames() != _opened_frame and Flicker.allow_swap():
		close()


func _stick_move(event: InputEventJoypadMotion) -> void:
	if event.axis == JOY_AXIS_LEFT_X:
		_stick.x = event.axis_value
	elif event.axis == JOY_AXIS_LEFT_Y:
		_stick.y = event.axis_value
	else:
		return
	if _stick.length() < 0.3:
		_latched = false
	elif not _latched and _stick.length() > 0.65:
		_latched = true
		if absf(_stick.x) > absf(_stick.y):
			step(int(signf(_stick.x)))
		else:
			_detail(_sample.detail + int(signf(_stick.y)))


func _unhandled_input(event: InputEvent) -> void:
	if not is_open or Engine.get_process_frames() == _opened_frame:
		return
	# Honour reassigned controls before the built-in UI shortcuts.
	if event is InputEventJoypadMotion:
		_stick_move(event)
	elif event.is_action_pressed("interact"):
		_take()
	elif event.is_action_pressed("move_left"):
		step(-1)
	elif event.is_action_pressed("move_right"):
		step(1)
	elif event.is_action_pressed("move_forward"):
		_detail(_sample.detail - 1)
	elif event.is_action_pressed("move_back"):
		_detail(_sample.detail + 1)
	elif event.is_action_pressed("ui_left"):
		step(-1)
	elif event.is_action_pressed("ui_right"):
		step(1)
	elif event.is_action_pressed("ui_up"):
		_detail(_sample.detail - 1)
	elif event.is_action_pressed("ui_down"):
		_detail(_sample.detail + 1)
	elif event.is_action_pressed("ui_accept"):
		_take()
	elif event.is_action_pressed("ui_cancel"):
		_back()
	else:
		return
	get_viewport().set_input_as_handled()


func _refresh() -> void:
	_sample.pass_data = data.get("sample", {})
	var c := candidates()
	_candidate.pass_data = c[index] if not c.is_empty() else {}
	_counter.text = "%d из %d" % [index + 1 if not c.is_empty() else 0, c.size()]
	_today.text = "Сегодня  %s       ·       Пункт назначения  %s" % [
			PassRules.human_date(str(data.get("today", ""))), str(data.get("destination", ""))]
	_help.visible = GameState.flag("act1_hints")
	if _help.visible:
		_help.text = ("%s / %s  или  ↑ ↓   ·   Сверить поле        %s / %s  или  ← →   ·   Листать\n"
				+ "На геймпаде — крестовина        %s / A   ·   Взять справа        Esc / B   ·   Назад") % [
					Controls.key_name(Controls.key_of("move_forward")), Controls.key_name(Controls.key_of("move_back")),
					Controls.key_name(Controls.key_of("move_left")), Controls.key_name(Controls.key_of("move_right")),
					Controls.key_name(Controls.key_of("interact"))]


func _place(node: Control, rect: Rect2) -> void:
	_root.add_child(node)
	node.set_anchors_preset(Control.PRESET_CENTER)
	node.offset_left = rect.position.x
	node.offset_top = rect.position.y
	node.offset_right = rect.end.x
	node.offset_bottom = rect.end.y


func _label(text: String, fs: int, rect: Rect2) -> Label:
	var label := MenuStyle.label(text, fs, MenuStyle.BRIGHT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(label, rect)
	return label


func _button(text: String, rect: Rect2, action: Callable, tab := false) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = tab
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 25)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var active: bool = state in ["pressed", "hover_pressed"]
		var box := StyleBoxFlat.new()
		box.bg_color = PassView.PAPER if active else Color(0.13, 0.13, 0.12, 0.87)
		box.border_width_bottom = 2
		box.border_color = MenuStyle.BRIGHT if state == "hover" else MenuStyle.DIM
		b.add_theme_stylebox_override(state, box)
		b.add_theme_color_override("font_" + state + "_color" if state != "normal" else "font_color",
				PassView.INK if active else MenuStyle.BRIGHT)
	b.pressed.connect(action)
	_place(b, rect)
	return b


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.84)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_label("Сверка пропусков   ·   Игровые бланки", 37, Rect2(-600, -464, 1200, 60))
	_today = _label("", 26, Rect2(-600, -400, 1200, 46))
	for i in FIELDS.size():
		_tabs.append(_button(FIELDS[i], Rect2(-416 + 210 * i, -316, 202, 56), _detail.bind(i), true))
	_label("Образец", 27, Rect2(-628, -232, 600, 40))
	_label("Из пачки отряда", 27, Rect2(28, -232, 600, 40))
	_sample = PassView.new()
	_candidate = PassView.new()
	_place(_sample, Rect2(-628, -180, 600, 416))
	_place(_candidate, Rect2(28, -180, 600, 416))
	_candidate.mouse_filter = Control.MOUSE_FILTER_STOP
	_candidate.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_candidate.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_take())
	_button("Назад", Rect2(-628, 262, 176, 54), _back)
	_button("‹", Rect2(28, 262, 76, 54), step.bind(-1))
	_counter = _label("", 24, Rect2(104, 262, 128, 54))
	_button("›", Rect2(232, 262, 76, 54), step.bind(1))
	_button("Взять пропуск", Rect2(366, 262, 262, 54), _take)
	_help = _label("", 24, Rect2(-800, 346, 1600, 116))
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.add_theme_color_override("font_color", Color(0.9, 0.87, 0.77))

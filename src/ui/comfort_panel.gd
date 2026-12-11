class_name ComfortPanel
extends VBoxContainer
## «Удобство» in the settings (docs/ARCHITECTURE.md, «Удобство»). By default
## the game as it was (the rumble on, the breath held, the text at the size
## the screens were built with, «Запись для автора» off). Stored in GameState
## (user://progress.json). The rows sit in a scroll so the screen still fits
## under the menu's title at 1080.

signal closed

## The switches in order: the setting's key, what its row says.
const SWITCHES := [
	["invert_y", "Инверсия по вертикали"],
	["crouch_toggle", "Присесть"],
	["breath_toggle", "Задержка дыхания"],
	["vibration", "Вибрация"],
	["reduce_motion", "Меньше движения кадра"],
	["heart_double", "Показывать удары сердца"],
	["strong_items", "Сильнее выделять предметы"],
	["subtitle_plate", "Подложка подписей"],
	["telemetry", "Запись для автора"],
	["no_flash", "Без вспышек"],
]
const TEXT_NAMES := ["обычный", "крупнее", "крупный"]
const ANSWER_NAMES := ["как есть", "подольше", "вдвое"]
const CONTENT_NAMES := ["как есть", "смягчить", "пропускать, где можно"]

var fov: HSlider
var world: HSlider
var voice: HSlider
var sfx: HSlider
## The setting's key -> its row.
var switches: Dictionary = {}
var text_size: Button
var answer_time: Button
var content_mode: Button
var _fov_label: Label
var _world_label: Label
var _voice_label: Label
var _sfx_label: Label
var _back: Button


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	add_child(MenuStyle.label("Удобство", 40, MenuStyle.BRIGHT))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 460)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	_fov_label = MenuStyle.label(fov_text(), 24)
	rows.add_child(_fov_label)
	fov = MenuStyle.slider(GameState.FOV_MIN, GameState.FOV_MAX, GameState.fov())
	# A degree a step: the d-pad gets across in 30 presses.
	fov.step = 1.0
	fov.value_changed.connect(func(v: float) -> void:
		GameState.set_setting("fov", v)
		_fov_label.text = fov_text())
	rows.add_child(fov)
	_world_label = MenuStyle.label(world_text(), 24)
	rows.add_child(_world_label)
	world = MenuStyle.slider(0.0, 1.0, GameState.world_volume())
	world.value_changed.connect(func(v: float) -> void:
		GameState.set_setting("world_volume", v)
		_world_label.text = world_text())
	rows.add_child(world)
	_voice_label = MenuStyle.label(voice_text(), 24)
	rows.add_child(_voice_label)
	voice = MenuStyle.slider(0.0, 1.0, GameState.voice_volume())
	voice.value_changed.connect(func(v: float) -> void:
		GameState.set_setting("voice_volume", v)
		_voice_label.text = voice_text())
	rows.add_child(voice)
	_sfx_label = MenuStyle.label(sfx_text(), 24)
	rows.add_child(_sfx_label)
	sfx = MenuStyle.slider(0.0, 1.0, GameState.sfx_volume())
	sfx.value_changed.connect(func(v: float) -> void:
		GameState.set_setting("sfx_volume", v)
		_sfx_label.text = sfx_text())
	rows.add_child(sfx)
	text_size = MenuStyle.button(text_size_text(), 24)
	text_size.pressed.connect(_cycle_text)
	rows.add_child(text_size)
	answer_time = MenuStyle.button(answer_time_text(), 24)
	answer_time.pressed.connect(_cycle_answer)
	rows.add_child(answer_time)
	content_mode = MenuStyle.button(content_text(), 24)
	content_mode.pressed.connect(_cycle_content)
	rows.add_child(content_mode)
	for row in SWITCHES:
		var key: String = row[0]
		var b := MenuStyle.button(switch_text(key), 24)
		b.pressed.connect(toggle.bind(key))
		switches[key] = b
		rows.add_child(b)
	var note := MenuStyle.label("Запись для автора лежит только на этом компьютере и никуда не отправляется. Имени в ней нет.", 18)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 640
	rows.add_child(note)
	_back = MenuStyle.button("Назад", 30)
	_back.pressed.connect(func() -> void: closed.emit())
	add_child(_back)


func toggle(key: String) -> void:
	GameState.set_setting(key, not GameState.flag(key))
	MenuStyle.set_text(switches[key] as Button, switch_text(key))


func focus() -> void:
	# The other menu may have changed them.
	fov.set_value_no_signal(GameState.fov())
	_fov_label.text = fov_text()
	world.set_value_no_signal(GameState.world_volume())
	_world_label.text = world_text()
	voice.set_value_no_signal(GameState.voice_volume())
	_voice_label.text = voice_text()
	sfx.set_value_no_signal(GameState.sfx_volume())
	_sfx_label.text = sfx_text()
	MenuStyle.set_text(text_size, text_size_text())
	MenuStyle.set_text(answer_time, answer_time_text())
	MenuStyle.set_text(content_mode, content_text())
	for key in switches:
		MenuStyle.set_text(switches[key] as Button, switch_text(key))
	fov.grab_focus()


func fov_text() -> String:
	return "Поле зрения по вертикали: %d°" % roundi(GameState.fov())


func world_text() -> String:
	return "Громкость окружения: %d %%" % roundi(GameState.world_volume() * 100.0)


func voice_text() -> String:
	return "Речь: %d %%" % roundi(GameState.voice_volume() * 100.0)


func sfx_text() -> String:
	return "Эффекты: %d %%" % roundi(GameState.sfx_volume() * 100.0)


func text_size_text() -> String:
	return "Размер текста: " + TEXT_NAMES[_scale_index(GameState.text_scale(), GameState.TEXT_SCALES)]


func answer_time_text() -> String:
	return "Время на ответ: " + ANSWER_NAMES[_scale_index(GameState.answer_time_scale(), GameState.ANSWER_SCALES)]


func content_text() -> String:
	var i := GameState.CONTENT_MODES.find(GameState.content_mode())
	if i < 0:
		i = 0
	return "Содержание: " + CONTENT_NAMES[i]


func switch_text(key: String) -> String:
	var on := GameState.flag(key)
	if key == "crouch_toggle":
		return "Присесть: " + ("нажатием" if on else "удерживая")
	if key == "breath_toggle":
		return "Задержка дыхания: " + ("нажатием" if on else "удерживая")
	for row in SWITCHES:
		if row[0] == key:
			return "%s: %s" % [row[1], "да" if on else "нет"]
	return key


func _cycle_text() -> void:
	var i := (_scale_index(GameState.text_scale(), GameState.TEXT_SCALES) + 1) % GameState.TEXT_SCALES.size()
	GameState.set_setting("text_scale", GameState.TEXT_SCALES[i])
	MenuStyle.set_text(text_size, text_size_text())


func _cycle_content() -> void:
	var i := GameState.CONTENT_MODES.find(GameState.content_mode())
	if i < 0:
		i = 0
	var next: String = GameState.CONTENT_MODES[(i + 1) % GameState.CONTENT_MODES.size()]
	GameState.set_setting("content", next)
	MenuStyle.set_text(content_mode, content_text())


func _cycle_answer() -> void:
	var i := (_scale_index(GameState.answer_time_scale(), GameState.ANSWER_SCALES) + 1) % GameState.ANSWER_SCALES.size()
	GameState.set_setting("answer_time_scale", GameState.ANSWER_SCALES[i])
	MenuStyle.set_text(answer_time, answer_time_text())


static func _scale_index(v: float, options: Array) -> int:
	for i in options.size():
		if is_equal_approx(v, float(options[i])):
			return i
	return 0

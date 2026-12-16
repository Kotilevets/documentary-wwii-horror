class_name SettingsPanel
extends VBoxContainer
## Settings shared by the main menu and the pause menu: mouse sensitivity,
## volume, «Задержка звука» (wireless headphones), full screen, brightness (BrightnessPanel),
## «Удобство» (ComfortPanel), the controls (ControlsPanel). Stored in GameState (user://progress.json).

signal closed

var _mouse: HSlider
var _volume: HSlider
var _music: HSlider
var _delay: HSlider
var _delay_label: Label
var _fullscreen: Button
var _quality: Button
var _back: Button
var _controls_button: Button
var _controls: ControlsPanel
var _brightness_button: Button
var _brightness: BrightnessPanel
var _comfort_button: Button
var _comfort: ComfortPanel
## The brightness screen was opened straight from the main menu (the first
## start): closing it closes the settings too.
var _brightness_only := false


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	add_child(MenuStyle.label("Настройки", 40, MenuStyle.BRIGHT))
	_mouse = _slider("Чувствительность мыши", 0.3, 2.5, GameState.mouse_factor(),
			func(v: float) -> void: GameState.set_setting("mouse_sensitivity", v))
	_volume = _slider("Громкость", 0.0, 1.0, float(GameState.settings.get("volume", 0.8)),
			func(v: float) -> void: GameState.set_setting("volume", v))
	_music = _slider("Музыка", 0.0, 1.0, float(GameState.settings.get("music_volume", 0.65)),
			func(v: float) -> void: GameState.set_setting("music_volume", v))
	# The heart is synthesized this much earlier (HeartbeatAudio.lead_time).
	_delay_label = MenuStyle.label(_delay_text(), 24)
	add_child(_delay_label)
	_delay = MenuStyle.slider(0.0, GameState.SOUND_DELAY_MAX_MS, GameState.sound_delay() * 1000.0)
	_delay.step = 10.0
	_delay.value_changed.connect(func(v: float) -> void:
		GameState.set_setting("sound_delay_ms", v)
		_delay_label.text = _delay_text())
	add_child(_delay)
	_fullscreen = MenuStyle.button(_fs_text(), 26)
	_fullscreen.pressed.connect(func() -> void:
		GameState.set_setting("fullscreen", not bool(GameState.settings.get("fullscreen", false)))
		MenuStyle.set_text(_fullscreen, _fs_text()))
	add_child(_fullscreen)
	_quality = MenuStyle.button(_quality_text(), 26)
	_quality.pressed.connect(func() -> void:
		GameState.set_setting("graphics_quality", (GameState.graphics_quality() + 1) % 3)
		MenuStyle.set_text(_quality, _quality_text()))
	add_child(_quality)
	_brightness_button = MenuStyle.button("Яркость", 26)
	_brightness_button.pressed.connect(show_brightness)
	add_child(_brightness_button)
	_comfort_button = MenuStyle.button("Удобство", 26)
	_comfort_button.pressed.connect(show_comfort)
	add_child(_comfort_button)
	_controls_button = MenuStyle.button("Управление", 26)
	_controls_button.pressed.connect(show_controls)
	add_child(_controls_button)
	_back = MenuStyle.button("Назад", 30)
	_back.pressed.connect(func() -> void: closed.emit())
	add_child(_back)
	_controls = ControlsPanel.new()
	_controls.visible = false
	_controls.closed.connect(_hide_sub)
	add_child(_controls)
	_brightness = BrightnessPanel.new()
	_brightness.visible = false
	_brightness.closed.connect(_close_brightness)
	add_child(_brightness)
	_comfort = ComfortPanel.new()
	_comfort.visible = false
	_comfort.closed.connect(_hide_sub)
	add_child(_comfort)


func show_controls() -> void:
	_show_sub(_controls)
	_controls.focus()


func is_showing_controls() -> bool:
	return _controls.visible


## `only`: opened straight from the main menu; closing it closes the settings.
func show_brightness(only: bool = false) -> void:
	_brightness_only = only
	_show_sub(_brightness)
	_brightness.focus()


func is_showing_brightness() -> bool:
	return _brightness.visible


func show_comfort() -> void:
	_show_sub(_comfort)
	_comfort.focus()


func is_showing_comfort() -> bool:
	return _comfort.visible


func _show_sub(panel: Control) -> void:
	for c in get_children():
		(c as CanvasItem).visible = c == panel


## Back from a screen of the settings to their list.
func _hide_sub() -> void:
	var was: Button = null
	if _controls.visible:
		was = _controls_button
	elif _brightness.visible:
		was = _brightness_button
	elif _comfort.visible:
		was = _comfort_button
	if was == null:
		return
	_controls.waiting = ""
	for c in get_children():
		(c as CanvasItem).visible = c != _controls and c != _brightness and c != _comfort
	was.grab_focus()


## Seen once, the brightness screen is not shown at the start again.
func _close_brightness() -> void:
	GameState.set_setting("brightness_checked", true)
	_hide_sub()
	if _brightness_only:
		_brightness_only = false
		closed.emit()


## Esc / B in the settings: from a screen back to the settings (true);
## otherwise nothing here to go back from (false: the menu closes them).
func back() -> bool:
	if _brightness.visible:
		_close_brightness()
		return true
	if _controls.visible or _comfort.visible:
		_hide_sub()
		return true
	return false


func focus() -> void:
	_hide_sub()
	# The other menu may have changed them.
	_mouse.set_value_no_signal(GameState.mouse_factor())
	_music.set_value_no_signal(float(GameState.settings.get("music_volume", 0.65)))
	_volume.set_value_no_signal(float(GameState.settings.get("volume", 0.8)))
	_delay.set_value_no_signal(GameState.sound_delay() * 1000.0)
	_delay_label.text = _delay_text()
	MenuStyle.set_text(_fullscreen, _fs_text())
	MenuStyle.set_text(_quality, _quality_text())
	_mouse.grab_focus()


func _slider(title: String, lo: float, hi: float, value: float, on_change: Callable) -> HSlider:
	add_child(MenuStyle.label(title, 24))
	var s := MenuStyle.slider(lo, hi, value)
	s.value_changed.connect(on_change)
	add_child(s)
	return s


func _delay_text() -> String:
	return "Задержка звука (беспроводные наушники): %d мс" % roundi(GameState.sound_delay() * 1000.0)


func _quality_text() -> String:
	var tiers := ["Экономный   ·   80 %", "Обычный   ·   100 %", "Высокий   ·   100 %"]
	return "Графика    ‹   %s   ›" % tiers[GameState.graphics_quality()]


func _fs_text() -> String:
	return "Во весь экран: " + ("да" if bool(GameState.settings.get("fullscreen", false)) else "нет")

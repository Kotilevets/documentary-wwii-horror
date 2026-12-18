class_name ComfortPanel
extends VBoxContainer
## «Удобство» in the settings (docs/ARCHITECTURE.md, «Удобство»): the field of
## view, the world's volume apart from the breath and the heart, the vertical
## look inverted, crouch by a press, the gamepad's rumble, less motion of the
## view, the heart shown and felt, interactive things told apart by those who
## do not tell red from green. By default the game as it was (the rumble on). Stored
## in GameState (user://progress.json).

signal closed

## The switches in order: the setting's key, what its row says.
const SWITCHES := [
	["act1_hints", "Подсказки в игре"],
	["scenery", "Детали окружения"],
	["invert_y", "Инверсия по вертикали"],
	["crouch_toggle", "Присесть"],
	["vibration", "Вибрация"],
	["reduce_motion", "Меньше движения кадра"],
	["heart_double", "Показывать удары сердца"],
	["sound_captions", "Подписи к звукам"],
	["strong_items", "Сильнее выделять предметы"],
	["untimed_interview", "Допрос без таймера"],
]

var fov: HSlider
var world: HSlider
## The setting's key -> its row.
var switches: Dictionary = {}
var _fov_label: Label
var _world_label: Label
var _back: Button


func _ready() -> void:
	# Both menus start the panel at y = 380. Keep full-size text and the
	# Back button within the remaining 700 pixels.
	add_theme_constant_override("separation", 3)
	add_child(MenuStyle.label("Удобство", 40, MenuStyle.BRIGHT))
	_fov_label = MenuStyle.label(fov_text(), 24)
	add_child(_fov_label)
	fov = MenuStyle.slider(GameState.FOV_MIN, GameState.FOV_MAX, GameState.fov())
	# A degree a step: the d-pad gets across in 30 presses.
	fov.step = 1.0
	fov.value_changed.connect(func(v: float) -> void:
		GameState.set_setting("fov", v)
		_fov_label.text = fov_text())
	add_child(fov)
	_world_label = MenuStyle.label(world_text(), 24)
	add_child(_world_label)
	world = MenuStyle.slider(0.0, 1.0, GameState.world_volume())
	world.value_changed.connect(func(v: float) -> void:
		GameState.set_setting("world_volume", v)
		_world_label.text = world_text())
	add_child(world)
	for row in SWITCHES:
		var key: String = row[0]
		var b := MenuStyle.button(switch_text(key), 24)
		b.pressed.connect(toggle.bind(key))
		switches[key] = b
		add_child(b)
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
	for key in switches:
		MenuStyle.set_text(switches[key] as Button, switch_text(key))
	fov.grab_focus()


func fov_text() -> String:
	return "Поле зрения по вертикали: %d°" % roundi(GameState.fov())


func world_text() -> String:
	return "Громкость окружения: %d %%" % roundi(GameState.world_volume() * 100.0)


func switch_text(key: String) -> String:
	var on := GameState.flag(key)
	if key == "crouch_toggle":
		return "Присесть: " + ("нажатием" if on else "удерживая")
	for row in SWITCHES:
		if row[0] == key:
			return "%s: %s" % [row[1], "да" if on else "нет"]
	return key

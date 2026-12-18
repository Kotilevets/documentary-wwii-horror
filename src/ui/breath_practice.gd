extends Control
## Optional exercise on the pause screen. No synthetic input, sounds, saves
## or references to the level. The live heartbeat stays frozen throughout.

signal closed

const Meter := preload("res://src/ui/breath_meter.gd")
const PERIOD := 60.0 / preload("res://src/core/panic_system.gd").REST_BPM
const GOAL := 3
var _back: Button
var _key := ""
var _clock := 0.0
var _hits := 0
var _last_hit := -1
var _held := false
var _wait_up := false
var _feedback := ""
var _focused := true


func _ready() -> void:
	# This hand-drawn Control has no intrinsic minimum size. Centre all
	# four edges explicitly, also when the user changes window size.
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -540.0
	offset_top = -310.0
	offset_right = 540.0
	offset_bottom = 310.0
	_back = MenuStyle.button("Назад к паузе", 30)
	_back.position = Vector2(92, 514)
	add_child(_back)
	_back.pressed.connect(closed.emit)
	hide()


func begin() -> void:
	_key = Controls.key_name(Controls.key_of("hold_breath"))
	_clock = 0.0
	_hits = 0
	_last_hit = -1
	_feedback = ""
	_held = false
	_wait_up = Input.is_action_pressed("hold_breath")
	show()
	_back.grab_focus()
	queue_redraw()


func _notification(what: int) -> void:
	# Movie Maker and headless tests drive the same exercise without a
	# foreground window, like PauseMenu. A real focus loss still freezes it.
	if what != NOTIFICATION_APPLICATION_FOCUS_OUT and what != NOTIFICATION_APPLICATION_FOCUS_IN:
		return
	if Player.is_scripted_run():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		_held = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		_wait_up = Input.is_action_pressed("hold_breath")


func _input(event: InputEvent) -> void:
	# Space also activates the focused Back button. Keep both edges here.
	if is_visible_in_tree() and event.is_action("hold_breath"):
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _focused:
		return
	step(delta, Input.is_action_pressed("hold_breath"))
	queue_redraw()


func step(delta: float, pressed: bool) -> void:
	_clock += delta / PERIOD
	if _wait_up:
		_wait_up = pressed
		return
	if _held and not pressed:
		_judge()
	_held = pressed


func _judge() -> void:
	var phase := fmod(_clock, 1.0)
	var beat := floori(_clock + 0.5)
	if not PanicSystem.on_beat_at(phase, PERIOD):
		_feedback = "Поздно. Отпустите чуть раньше." if phase <= 0.5 else "Рано. Подождите, пока точка войдёт в полосу."
	elif beat == _last_hit:
		_feedback = "Этот вдох уже засчитан. Дождитесь следующего удара."
	else:
		_last_hit = beat
		_hits = mini(GOAL, _hits + 1)
		_feedback = "Тихий вдох. Снова зажмите кнопку."


func _line(y: float, value: String, font_size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(96, y), value, HORIZONTAL_ALIGNMENT_LEFT,
			Meter.WIDTH, font_size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("10171a"))
	draw_rect(Rect2(0, 0, 3, size.y), Meter.ACCENT)
	_line(74, "Тренировка дыхания", 40, Meter.PAPER)
	_line(126, "Игра на паузе. Попробуйте сделать три тихих вдоха.", 26, Meter.PAPER)
	_line(190, "Зажмите %s на клавиатуре или RT на геймпаде." % _key, 25, Meter.PAPER)
	_line(230, "Отпустите в светлой полосе и сразу зажмите снова.", 25, Meter.PAPER)
	var side := 1.0 if floori(_clock) % 2 == 0 else -1.0
	Meter.draw_track(self, Vector2(540, 303), Meter.WIDTH - 56.0, fmod(_clock, 1.0), side, PERIOD)
	var prompt := "Дыхание задержано" if _held else "Зажмите кнопку"
	if _wait_up:
		prompt = "Сначала отпустите кнопку"
	_line(376, "%s     ·     Тихие вдохи   %d / %d" % [prompt, _hits, GOAL], 26, Meter.ACCENT)
	if _hits == GOAL:
		_line(436, "Получилось. В укрытии сердце может биться быстрее.", 26, Meter.PAPER)
		_line(474, _feedback, 24, Meter.PAPER)
	else:
		_line(436, _feedback, 26, Meter.PAPER)

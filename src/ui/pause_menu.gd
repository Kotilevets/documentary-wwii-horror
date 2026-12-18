extends CanvasLayer
## Pause (Esc) in any level: continue, settings, restart the act, main
## menu. An autoload: it gets Esc only after the level's own views (the
## archive, the pass check) have had their turn, and opens only when the
## game is not already paused by one of them. It also opens by itself when
## the game window loses focus, or when a level lands after it lost it
## (docs/ARCHITECTURE.md, «Пауза»).

const Practice := preload("res://src/ui/breath_practice.gd")
const Recall := preload("res://src/ui/act_recall.gd")
var _recall: Recall
var _recall_button: Button
var _practice: Practice
var _practice_button: Button
var _status: Label
var _notice: Label
var _retry: Label
var is_open := false
## False from the moment another window takes the focus until it comes back.
var _app_focused := true
var _root: Control
var _list: VBoxContainer
var _settings: SettingsPanel
var _confirm: VBoxContainer
var _question: Label
var _warning: Label
var _accept: Button
var _restart: Button
var _menu: Button
var _pending: Button


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false
	get_tree().scene_changed.connect(_on_scene_changed)


func can_open() -> bool:
	return not is_open and not get_tree().paused and get_tree().get_first_node_in_group("levels") != null


func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_FOCUS_IN and what != NOTIFICATION_APPLICATION_FOCUS_OUT:
		return
	if not Player.is_scripted_run():
		focus_changed(what == NOTIFICATION_APPLICATION_FOCUS_IN)


## Another window took the focus (Alt + Tab, Start on Ctrl + Esc, a system
## monitor) or gave it back. Losing it pauses the level: it must not go on
## behind that window and get the boy caught.
func focus_changed(focused: bool) -> void:
	_app_focused = focused
	if not focused:
		focus_lost()


## Opens the pause where Esc would: on a level, not over another open view.
func focus_lost() -> void:
	if can_open():
		open()


## A scene has landed. If the focus went while it was loading, there was no
## level to pause then (change_scene_to_file drops the old level at once and
## adds the new one a frame later), so the new one is paused now. Stays out
## of scripted runs: there _app_focused never changes.
func _on_scene_changed() -> void:
	if not _app_focused:
		focus_lost()


## One-shot callback after an automatic reload. The previous scene has
## already gone, and the next manual start gets a fresh LevelBase.
func retry_loaded(origin: String, reason: String) -> void:
	var level := get_tree().current_scene as LevelBase
	if level != null:
		level.accept_retry(origin, reason)
		# The focus-loss pause may already have opened on scene_changed.
		if is_open:
			_retry_line(level)


func _retry_line(level: LevelBase) -> void:
	_retry.text = ""
	if level != null and not level._ending and GameState.flag("act1_hints"):
		_retry.text = level.retry_note
	_retry.visible = not _retry.text.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if is_open:
		if _recall.visible:
			_back_from_recall()
		elif _practice.visible:
			_back_from_practice()
		elif _confirm.visible:
			_cancel_leave()
		elif _settings.visible:
			if not _settings.back():
				_show_list()
		elif Flicker.allow_swap():  # the pause comes and goes no faster than a flash can bear
			close()
	elif can_open():
		if Flicker.allow_swap():
			open()
	else:
		return
	get_viewport().set_input_as_handled()


func open() -> void:
	is_open = true
	get_tree().paused = true
	_root.visible = true
	_show_list()
	if not Player.is_scripted_run():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if not is_open:
		return
	_recall.clear()
	is_open = false
	_root.visible = false
	get_tree().paused = false
	if not Player.is_scripted_run():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func restart_act() -> void:
	_finish_transition(get_tree().reload_current_scene(), true)


func to_main_menu() -> void:
	_finish_transition(get_tree().change_scene_to_file(GameState.MENU_SCENE), false)


func _finish_transition(err: Error, restart: bool) -> void:
	# SceneTree detaches the previous scene on success and enters the next
	# one on the following frame. A failed request must leave the act intact.
	if err != OK:
		_show_list()
		_notice.text = "Не удалось начать акт заново." if restart else "Не удалось открыть главное меню."
		_notice.show()
		(_restart if restart else _menu).grab_focus()
		return
	if restart:
		GameState.clear_run()
		LevelBase._checkpoint = {}
		TraumaEcho.forget_all()
	_leave()


func _leave() -> void:
	_recall.clear()
	# Leaving on the black after a capture or a mine: that reload, which
	# would have gone back to the checkpoint (or started the opening again
	# from its turn), is not coming.
	LevelBase._retry_opening = false
	LevelBase._resume_after_intro = false
	is_open = false
	_root.visible = false
	get_tree().paused = false


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_list = VBoxContainer.new()
	_list.position = Vector2(160, 380)
	_list.add_theme_constant_override("separation", 10)
	_root.add_child(_list)
	_list.add_child(MenuStyle.label("Пауза", 40, MenuStyle.BRIGHT))
	_add_button(_list, "Продолжить", close)
	_recall_button = _add_button(_list, "Вспомнить задание", _open_recall)
	_practice_button = _add_button(_list, "Тренировка дыхания", _open_practice)
	_add_button(_list, "Настройки", _show_settings)
	_restart = _add_button(_list, "Начать акт заново", _ask_restart)
	_menu = _add_button(_list, "Главное меню", _ask_menu)
	_status = MenuStyle.label("", 24, MenuStyle.BRIGHT)
	_list.add_child(_status)
	_notice = MenuStyle.label("", 24, MenuStyle.BRIGHT)
	_list.add_child(_notice)
	_retry = MenuStyle.label("", 24, MenuStyle.BRIGHT)
	_retry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_retry.hide()
	_list.add_child(_retry)
	_practice = Practice.new()
	_root.add_child(_practice)
	_practice.closed.connect(_back_from_practice)
	_recall = Recall.new()
	_root.add_child(_recall)
	_recall.closed.connect(_back_from_recall)
	_confirm = VBoxContainer.new()
	# A second click at the previous button must never accept the prompt.
	_confirm.position = Vector2(160, 260)
	_confirm.add_theme_constant_override("separation", 14)
	_root.add_child(_confirm)
	_question = MenuStyle.label("", 40, MenuStyle.BRIGHT)
	_warning = MenuStyle.label("", 28, MenuStyle.BRIGHT)
	_confirm.add_child(_question)
	_confirm.add_child(_warning)
	_add_button(_confirm, "Отмена", _cancel_leave)
	_accept = _add_button(_confirm, "", _confirm_leave)
	_confirm.hide()
	_settings = SettingsPanel.new()
	_settings.position = Vector2(160, 380)
	_settings.closed.connect(_show_list)
	_root.add_child(_settings)


func _add_button(box: VBoxContainer, title: String, action: Callable) -> Button:
	var button := MenuStyle.button(title)
	button.pressed.connect(action)
	box.add_child(button)
	return button


func _ask_restart() -> void:
	_ask_leave(_restart)


func _ask_menu() -> void:
	_ask_leave(_menu)


func _ask_leave(choice: Button) -> void:
	if not is_open or not _list.visible:
		return
	_pending = choice
	var scene := get_tree().current_scene
	var dream := scene != null and scene.scene_file_path == "res://src/scenes/interlude_night/night_dream.tscn"
	if choice == _restart:
		_question.text = "Начать сон заново?" if dream else "Начать акт заново?"
		_warning.text = "Сон начнётся с первой комнаты." if dream else "Текущая контрольная точка будет потеряна."
		MenuStyle.set_text(_accept, "Начать заново")
	else:
		_question.text = "Выйти в главное меню?"
		_warning.text = "Прогресс после последней контрольной точки будет потерян." if GameState.has_resumable_run() else "Акт начнётся сначала."
		if dream:
			_warning.text = "Вернуться к этому сну из меню нельзя. «Продолжить» откроет Акт II."
		MenuStyle.set_text(_accept, "Выйти в меню")
	_list.hide()
	_confirm.show()
	MenuStyle.focus_first(_confirm)


func _cancel_leave() -> void:
	var previous := _pending
	_show_list()
	if previous != null:
		previous.grab_focus()


func _confirm_leave() -> void:
	if not is_open or not _confirm.visible or _pending == null:
		return
	var choice := _pending
	_pending = null
	if choice == _restart:
		restart_act()
	else:
		to_main_menu()


func _open_recall() -> void:
	if not is_open or not _list.visible or not _recall_button.visible:
		return
	var level := get_tree().get_first_node_in_group("levels") as LevelBase
	if not Recall.entry(level).is_empty():
		_list.hide()
		_recall.begin(level)


func _back_from_recall() -> void:
	_show_list()
	if _recall_button.visible:
		_recall_button.grab_focus()


func _open_practice() -> void:
	if is_open and _list.visible and _practice_button.visible:
		_list.hide()
		_practice.begin()


func _back_from_practice() -> void:
	_show_list()
	_practice_button.grab_focus()


func _show_list() -> void:
	_pending = null
	_practice.hide()
	_recall.clear()
	var level := get_tree().get_first_node_in_group("levels")
	var in_act := level != null and level.has_node("ActGuide/Hints")
	var recall_text := Recall.entry(level as LevelBase)
	_recall_button.visible = not recall_text.is_empty()
	MenuStyle.set_text(_recall_button, recall_text)
	_practice_button.visible = in_act
	_status.visible = in_act
	_status.text = "Контрольной точки пока нет."
	if GameState.has_resumable_run():
		_status.text = "Контрольная точка   ·   " + GameState.continue_title().trim_prefix("Продолжить: ")
	_notice.text = GameState.save_warning()
	_notice.visible = not _notice.text.is_empty()
	_retry_line(level as LevelBase)
	_confirm.hide()
	_settings.visible = false
	_list.visible = true
	MenuStyle.focus_first(_list)


func _show_settings() -> void:
	_list.visible = false
	_settings.visible = true
	_settings.focus()

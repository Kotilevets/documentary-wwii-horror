extends Control
## Main menu (the game's main scene): continue from the last act, a new
## game, all three acts, the Witness Archive of everything found,
## settings, exit. Black and white with archive film grain.
## Before the first game it opens on the brightness screen (BrightnessPanel).
## Renders: `-- --demo-progress` (GameState), `-- --show-controls`,
## `-- --show-brightness`, `-- --show-comfort`.

const MENU_DATA := "res://assets/data/ui/menu.json"
const ARCHIVE_UI := preload("res://src/ui/archive_ui.gd")

var _film: ShaderMaterial
var _main: VBoxContainer
var _acts: VBoxContainer
var _settings: SettingsPanel
var _music_button: Button
var _music_panel: MusicPanel
var _archive: ArchiveUI
var _new_game: Button
var _confirm: VBoxContainer
var _question: Label
var _saved_place: Label
var _cancel: Button
var _accept: Button
var _origin: Button
var _pending_act := -1
var _save_notice: Label
var continue_button: Button
var archive_button: Button
var epilogue_button: Button
var _replay: Control
const Memories := preload("res://src/ui/before_war.gd")
var _prologue: Memories
var act_buttons: Array[Button] = []
var checkpoint_buttons: Array[Button] = []
var entrance_buttons: Dictionary = {}


func _ready() -> void:
	GameState.log_scene(self)
	get_tree().paused = false
	PanicSystem.reset()
	Perception.reset()
	Stealth.reset_cover()
	Inventory.clear()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if not Player.is_scripted_run():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	_show(_main)
	SceneMusic.start(self, "menu")
	# Renders: `-- --show-controls` opens Настройки -> Управление.
	var args := OS.get_cmdline_user_args()
	if Player.is_scripted_run() and args.has("--show-controls"):
		_show(_settings)
		_settings.show_controls()
	elif Player.is_scripted_run() and args.has("--show-comfort"):
		_show(_settings)
		_settings.show_comfort()
	elif wants_brightness_check() or (Player.is_scripted_run() and args.has("--show-brightness")):
		_show(_settings)
		_settings.show_brightness(true)


## The first start (never in renders and headless runs: they leave the real
## progress alone).
func wants_brightness_check() -> bool:
	return GameState.needs_brightness_check() and not Player.is_scripted_run()


func _unhandled_input(event: InputEvent) -> void:
	if _replay != null:
		return
	if event.is_action_pressed("ui_cancel") and not _main.visible and not _archive.is_open:
		if _music_panel.visible:
			_music_panel._back()
		elif _confirm.visible:
			_cancel_start()
		elif not (_settings.visible and _settings.back()):
			_show(_main)
		get_viewport().set_input_as_handled()


## A fresh start only replaces the chosen act. When leaving another act
## through New Game, make it clear where its checkpoint will still be.
func _request_start(i: int, source: Button) -> void:
	if _prologue != null or not GameState.is_open(i) or _confirm.visible:
		return
	if (i!=0 or GameState.way.is_empty()) and (i!=1 or GameState.road.is_empty()) \
			and (i!=2 or GameState.approach.is_empty()) \
			and not GameState.has_checkpoint(i) and not GameState.has_entrance(i) \
			and (source != _new_game or not GameState.has_resumable_run()):
		_begin(i, source == _new_game)
		return
	_pending_act = i
	_origin = source
	_question.text = "Начать новую игру?" if source == _new_game else "Начать акт заново?"
	if i == 0 and not GameState.way.is_empty():
		_saved_place.text = "Прогресс в прологе и первом акте будет заменён."
	elif i == 1 and not GameState.road.is_empty():
		_saved_place.text = "Путь по лесу и ночная дорога начнутся заново.\nСохранение этого акта будет заменено."
	elif i == 2 and not GameState.approach.is_empty():
		_saved_place.text = "Дни в отряде и выход в гарнизон начнутся заново.\nСохранение этого акта будет заменено."
	elif GameState.has_entrance(i):
		_saved_place.text = "Начало акта с воспоминаниями будет заменено."
		if GameState.has_checkpoint(i):
			_saved_place.text += "\nТочка «%s» будет удалена." % GameState.checkpoint_title(i)
	elif GameState.has_checkpoint(i):
		_saved_place.text = "Точка «%s» будет удалена." % GameState.checkpoint_title(i)
	else:
		_saved_place.text = "Точка «%s» останется в меню «Акты»." % GameState.checkpoint_title(GameState.last_act)
	MenuStyle.set_text(_accept, "Начать заново  ·  " + str(GameState.ACTS[i].title))
	_show(_confirm)


func _cancel_start() -> void:
	if _pending_act < 0:
		return
	_pending_act = -1
	_show(_main if _origin == _new_game else _acts)
	_origin.grab_focus()
	_origin = null


func _accept_start() -> void:
	if _pending_act < 0:
		return
	var act := _pending_act
	var fresh := _origin == _new_game
	_pending_act = -1
	_origin = null
	_begin(act, fresh)


func _begin(act: int, fresh: bool) -> void:
	if not fresh:
		if act==0:
			_open_way(3)
		else:
			start_act(act)
		return
	# Do not touch any checkpoint until the player actually enters the village.
	_show(_main)
	_main.hide()
	_prologue = Memories.new()
	_prologue.prologue = true
	_prologue.closed.connect(_prologue_closed, CONNECT_ONE_SHOT)
	_prologue.open_on(self, 0, true)


func _prologue_closed() -> void:
	var enter: bool = _prologue.enter_village
	var start := 3 if _prologue.skip_stories else 0
	_prologue = null
	if enter:
		var loading := preload("res://src/ui/way_loading.gd").new()
		loading.name = "WayLoading"
		get_tree().root.add_child(loading)
		loading.open(GameState.LONG_WAY, _enter_loaded_way.bind(start), _cancel_way_loading)
	else:
		_show(_main)
		_new_game.grab_focus()


func _resume_chapters(act: int) -> void:
	start_act(act,GameState.has_entrance(act),true)


func start_act(i: int, continue_at_entrance := false, resume_chapters := false) -> void:
	if not GameState.is_open(i) or (continue_at_entrance and not GameState.has_entrance(i)):
		return
	# The scene enters the tree on the next frame. Keep the save on load failure.
	var tree := get_tree()
	var scene: String = GameState.ACTS[i].scene
	if i==1 and (not resume_chapters or GameState.road.get("leg",0)<8):
		scene = GameState.FOREST_ROAD
	elif i==2 and (not resume_chapters or GameState.approach.get("leg",0)<9):
		scene = GameState.APPROACH
	var err := tree.change_scene_to_file(scene)
	if err != OK:
		push_error("Could not open act %d: %s" % [i + 1, error_string(err)])
		_show(_main)
		return
	if continue_at_entrance:
		GameState.resume_entrance(i)
		if i==1 and not resume_chapters:
			GameState.road = {}
		elif i==2 and not resume_chapters:
			GameState.approach = {}
	else:
		var pending := GameState.approach if i==2 else GameState.road
		GameState.start_fresh(i)
		if i==1 and resume_chapters:
			GameState.road = pending
		elif i==2 and resume_chapters:
			GameState.approach = pending
	if i==1 and resume_chapters:
		GameState.remember_road()
	elif i==2 and resume_chapters:
		GameState.remember_approach()
	LevelBase._checkpoint = {}
	LevelBase._resume_after_intro = false
	LevelBase._retry_opening = false
	TraumaEcho.forget_all()


func _enter_loaded_way(packed: PackedScene, first: int) -> bool:
	return _open_way(first, packed)


func _cancel_way_loading() -> void:
	_show(_main)
	_new_game.grab_focus()


func _open_way(first := -1, packed: PackedScene = null) -> bool:
	var scene := GameState.LONG_WAY
	if first<0 and GameState.way.get("leg",0)==10:
		scene = GameState.ACTS[0].scene
	var err := get_tree().change_scene_to_packed(packed) if packed != null else get_tree().change_scene_to_file(scene)
	if err != OK:
		_show(_main)
		return false
	if first>=0:
		GameState.start_fresh(0)
		GameState.way = {"leg":first,"step":0,"seed":randi_range(1,2147483646),
				"choices":"----------","scraps":"----------"}
	GameState.act_started(GameState.ACTS[0].scene)
	LevelBase._checkpoint = {}
	LevelBase._resume_after_intro = false
	LevelBase._retry_opening = false
	TraumaEcho.forget_all()
	return true


func _continue_game() -> void:
	if GameState.last_act == 0 and not GameState.way.is_empty() and not GameState.has_checkpoint(0):
		_open_way()
	elif GameState.last_act==1 and not GameState.road.is_empty() and GameState.run.is_empty():
		_resume_chapters(1)
	elif GameState.last_act==2 and not GameState.approach.is_empty() and GameState.run.is_empty():
		_resume_chapters(2)
	elif GameState.at_entrance:
		start_act(GameState.last_act, true)
	elif GameState.has_checkpoint(GameState.last_act):
		_resume_act(GameState.last_act)
	else:
		start_act(clampi(GameState.last_act, 0, GameState.reached - 1))


func _resume_act(i: int) -> void:
	if GameState.resume_checkpoint(i) != OK:
		_save_notice.text = "Не удалось открыть контрольную точку. Сохранение осталось на месте."
		_save_notice.show()


## A modal reader keeps the same menu, profile and Continue target alive.
func _read_epilogue() -> void:
	if _replay != null or GameState.last_epilogue.is_empty() or not _main.visible:
		return
	_main.hide()
	_save_notice.hide()
	var reader := preload("res://src/scenes/epilogue/epilogue.tscn").instantiate()
	reader.replay_facts = GameState.last_epilogue
	reader.reading_closed.connect(_close_epilogue)
	_replay = reader
	add_child(reader)


func _close_epilogue() -> void:
	_replay.hide()
	_replay.queue_free()
	_replay = null
	_show(_main)
	epilogue_button.grab_focus()


func _build() -> void:
	var paper := MenuStyle.backdrop()
	_film = paper.material as ShaderMaterial
	_film.set_shader_parameter("title_still", load("res://assets/textures/ui/wall_clock.png"))
	add_child(paper)
	var data = JSON.parse_string(FileAccess.get_file_as_string(MENU_DATA))
	var d: Dictionary = data if typeof(data) == TYPE_DICTIONARY else {}
	# Keep the author's fields. Until the project has a name, lead with its period.
	var name_text := str(d.get("title", ""))
	var period := str(d.get("subtitle", ""))
	var provisional := name_text == "Рабочее название"
	var kicker := MenuStyle.label((name_text if provisional else period).to_upper(), 22)
	kicker.position = Vector2(164, 146)
	add_child(kicker)
	var title := MenuStyle.label(period if provisional else name_text, 68, MenuStyle.BRIGHT)
	title.position = Vector2(160, 188)
	add_child(title)
	var rule := ColorRect.new()
	rule.position = Vector2(164, 308)
	rule.size = Vector2(92, 2)
	rule.color = MenuStyle.DIM
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	if not version.is_empty():
		var stamp := MenuStyle.label("18+    /    " + version, 22)
		stamp.name = "BuildStamp"
		add_child(stamp)
		stamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		stamp.offset_left = -378.0
		stamp.offset_right = -104.0
		stamp.offset_top = -86.0
		stamp.offset_bottom = -46.0
		stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_save_notice = MenuStyle.label("", 24, MenuStyle.BRIGHT)
	_save_notice.position = Vector2(162, 902)
	_save_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_save_notice)

	_main = _column()
	continue_button = MenuStyle.button(GameState.continue_title())
	continue_button.pressed.connect(_continue_game)
	continue_button.visible = not GameState.way.is_empty() or not GameState.road.is_empty() or GameState.reached > 1 or GameState.last_act > 0 or GameState.has_checkpoint(GameState.last_act)
	_main.add_child(continue_button)
	_new_game = MenuStyle.button("Новая игра")
	_new_game.pressed.connect(_request_start.bind(0, _new_game))
	_main.add_child(_new_game)
	var acts := MenuStyle.button("Акты")
	acts.pressed.connect(func() -> void: _show(_acts))
	_main.add_child(acts)
	var before := MenuStyle.button("Пролог  ·  До войны")
	before.name = "BeforeButton"
	before.pressed.connect(func() -> void:
		if not get_tree().paused:
			preload("res://src/ui/before_war.gd").new().open_on(self, 0, true))
	_main.add_child(before)
	archive_button = MenuStyle.button("Архив свидетеля")
	archive_button.pressed.connect(func() -> void: _archive.open_journal())
	_main.add_child(archive_button)
	epilogue_button = MenuStyle.button("Перечитать эпилог")
	epilogue_button.visible = not GameState.last_epilogue.is_empty()
	epilogue_button.pressed.connect(_read_epilogue)
	_main.add_child(epilogue_button)
	_main.add_theme_constant_override("separation", 6)
	if epilogue_button.visible:
		_main.position.y = 338
	var settings := MenuStyle.button("Настройки")
	settings.pressed.connect(func() -> void: _show(_settings))
	_main.add_child(settings)
	_music_button = MenuStyle.button("Музыка")
	_music_button.pressed.connect(func() -> void: _show(_music_panel))
	_main.add_child(_music_button)
	var quit := MenuStyle.button("Выход")
	quit.pressed.connect(GameState.quit_game)
	_main.add_child(quit)

	_acts = _column()
	if not GameState.way.is_empty() and not GameState.has_checkpoint(0):
		var resume := MenuStyle.button(GameState.way_title(), 26)
		resume.pressed.connect(_open_way)
		_acts.add_child(resume)
		_acts.position.y -= 55
	if not GameState.road.is_empty() and (GameState.road.leg<8 or not GameState.has_checkpoint(1)):
		var journey := MenuStyle.button(GameState.road_title(), 26)
		journey.pressed.connect(_resume_chapters.bind(1))
		_acts.add_child(journey)
		_acts.position.y -= 55
	if not GameState.approach.is_empty() and (GameState.approach.leg<9 or not GameState.has_checkpoint(2)):
		var forest := MenuStyle.button(GameState.approach_title(), 26)
		forest.pressed.connect(_resume_chapters.bind(2))
		_acts.add_child(forest)
		_acts.position.y -= 55
	_acts.add_child(MenuStyle.label("С начала акта", 26, MenuStyle.BRIGHT))
	for i in GameState.ACTS.size():
		var b := MenuStyle.button(str(GameState.ACTS[i].title))
		b.disabled = not GameState.is_open(i)
		b.pressed.connect(_request_start.bind(i, b))
		_acts.add_child(b)
		act_buttons.append(b)
	var saved := MenuStyle.label("Продолжить", 26, MenuStyle.BRIGHT)
	saved.visible = false
	_acts.add_child(saved)
	for i in GameState.ACTS.size():
		if GameState.has_entrance(i):
			var start := MenuStyle.button(str(GameState.ACTS[i].title) + " · с начала, сохранив воспоминания", 30)
			start.pressed.connect(start_act.bind(i, true))
			entrance_buttons[i] = start
			_acts.add_child(start)
			saved.visible = true
		var resume := MenuStyle.button(GameState.checkpoint_title(i), 30)
		resume.visible = GameState.has_checkpoint(i)
		if resume.visible:
			saved.visible = true
		resume.pressed.connect(_resume_act.bind(i))
		_acts.add_child(resume)
		checkpoint_buttons.append(resume)
	var back := MenuStyle.button("Назад", 30)
	back.pressed.connect(func() -> void: _show(_main))
	_acts.add_child(back)

	# Place confirmation outside the row of the original buttons so a
	# double click cannot trigger a destructive action.
	_confirm = _column()
	_confirm.position = Vector2(160, 380)
	_question = MenuStyle.label("", 40, MenuStyle.BRIGHT)
	_confirm.add_child(_question)
	_saved_place = MenuStyle.label("", 26)
	_confirm.add_child(_saved_place)
	_confirm.add_child(MenuStyle.label("Точки других актов и документы в архиве сохранятся.", 24))
	_cancel = MenuStyle.button("Отмена", 32)
	_cancel.pressed.connect(_cancel_start)
	_confirm.add_child(_cancel)
	var gap := Control.new()
	gap.custom_minimum_size.y = 108
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm.add_child(gap)
	_accept = MenuStyle.button("", 26)
	_accept.pressed.connect(_accept_start)
	_confirm.add_child(_accept)

	_settings = SettingsPanel.new()
	_settings.position = Vector2(160, 380)
	_settings.closed.connect(func() -> void: _show(_main))
	add_child(_settings)

	_music_panel = MusicPanel.new()
	_music_panel.position = Vector2(160, 350)
	_music_panel.closed.connect(_close_music)
	add_child(_music_panel)

	_archive = ARCHIVE_UI.new()
	_archive.recapture_mouse = false
	_archive.closed.connect(archive_button.grab_focus)
	add_child(_archive)


func _close_music(changed: bool) -> void:
	if changed:
		var previous := get_node_or_null("SceneMusic") as SceneMusic
		if previous != null:
			previous.stop()
			remove_child(previous)
			previous.queue_free()
		SceneMusic.start(self, "menu")
	_show(_main)
	_music_button.grab_focus()


func _column() -> VBoxContainer:
	var c := VBoxContainer.new()
	c.position = Vector2(160, 380)
	c.add_theme_constant_override("separation", 10)
	add_child(c)
	return c


func _show(panel: Control) -> void:
	# Finishing a replay can add the first family photo without reloading the menu.
	archive_button.disabled = GameState.archive.is_empty() and not GameState.has_family_album()
	_save_notice.text = GameState.save_warning()
	_save_notice.visible = panel == _main and not _save_notice.text.is_empty()
	_film.set_shader_parameter("show_still", panel == _main or panel == _acts)
	for p in [_main, _acts, _settings, _confirm, _music_panel]:
		(p as Control).visible = p == panel
	if panel == _settings:
		_settings.focus()
	elif panel == _music_panel:
		_music_panel.enter()
	elif panel == _acts and GameState.at_entrance and entrance_buttons.has(GameState.last_act):
		entrance_buttons[GameState.last_act].grab_focus()
	elif panel == _acts and GameState.has_checkpoint(GameState.last_act):
		checkpoint_buttons[GameState.last_act].grab_focus()
	else:
		MenuStyle.focus_first(panel)

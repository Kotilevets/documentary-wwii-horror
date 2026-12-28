class_name MusicPanel
extends VBoxContainer
## Main menu only. The profile stores six well-known slots, never an OS path.
signal closed(menu_changed: bool)

const TITLES := {"menu": "Главная тема", "dream": "Сон между актами", "dugout": "Землянка"}
var _pick: Button
var _back_button: Button
var _clear: Button
var _dialog: FileDialog
var _status: Label
var _count: Label
var _rows := {}
var _body: VBoxContainer
var _confirm: VBoxContainer
var _cancel: Button
var _playing := ""
var _player: AudioStreamPlayer
var _paused: Array[AudioStreamPlayer] = []
var _target := ""
var _slot := ""
var _changed := false


func _ensure_built() -> void:
	if is_instance_valid(_body):
		return
	_body = VBoxContainer.new()
	_confirm = VBoxContainer.new()
	_player = AudioStreamPlayer.new()
	add_child(_body)
	_body.add_theme_constant_override("separation", 13)
	_body.add_child(MenuStyle.label("Личная музыка", 40, MenuStyle.BRIGHT))
	_body.add_child(MenuStyle.label("Перетащите MP3 сюда или нажмите «Выбрать MP3». Для файла с другим именем выберите свободное место.", 23))
	_body.add_child(MenuStyle.label("Копии остаются в профиле на этом устройстве. До 64 МиБ на запись. Повторный импорт заменит копию.", 22))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 44)
	_body.add_child(bar)
	_pick = MenuStyle.button("Выбрать MP3…", 30)
	_pick.pressed.connect(_open_files)
	bar.add_child(_pick)
	_count = MenuStyle.label("", 23, MenuStyle.BRIGHT)
	bar.add_child(_count)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("v_separation", 14)
	grid.add_theme_constant_override("h_separation", 25)
	_body.add_child(grid)
	for cue: String in TITLES:
		var title := MenuStyle.label(TITLES[cue], 27, MenuStyle.BRIGHT)
		title.custom_minimum_size.x = 340
		grid.add_child(title)
		var entries := {}
		for slot: String in PrivateScore.SLOTS:
			var option := MenuStyle.button("", 25)
			option.custom_minimum_size.x = 312
			option.pressed.connect(_choose.bind(cue, slot))
			grid.add_child(option)
			entries[slot] = option
		var listen := MenuStyle.button("Слушать", 25)
		listen.custom_minimum_size.x = 208
		listen.pressed.connect(_listen.bind(cue))
		grid.add_child(listen)
		entries["listen"] = listen
		var change := MenuStyle.button("Заменить…", 25)
		change.custom_minimum_size.x = 205
		change.pressed.connect(_replace.bind(cue))
		grid.add_child(change)
		entries["change"] = change
		_rows[cue] = entries
	_status = MenuStyle.label("", 23, MenuStyle.BRIGHT)
	_body.add_child(_status)
	_clear = MenuStyle.button("Удалить копии…", 24)
	_clear.pressed.connect(_ask_clear)
	_body.add_child(_clear)
	_back_button = MenuStyle.button("Назад", 30)
	_back_button.pressed.connect(_back)
	_body.add_child(_back_button)
	add_child(_confirm)
	_confirm.visible = false
	_confirm.add_theme_constant_override("separation", 20)
	_confirm.add_child(MenuStyle.label("Удалить все музыкальные копии из профиля?", 34, MenuStyle.BRIGHT))
	_confirm.add_child(MenuStyle.label("Оригиналы и сохранения останутся на месте.", 25))
	_cancel = MenuStyle.button("Отмена", 30)
	_cancel.pressed.connect(_cancel_clear)
	_confirm.add_child(_cancel)
	var remove := MenuStyle.button("Удалить копии", 26)
	remove.pressed.connect(_confirm_clear)
	_confirm.add_child(remove)
	_player.bus = Sfx.WORLD_BUS
	_player.finished.connect(_stop)
	add_child(_player)
	get_window().files_dropped.connect(_drop)


func _make_dialog() -> void:
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.use_native_dialog = true
	_dialog.filters = PackedStringArray(["*.mp3,*.MP3 ; MP3"])
	_dialog.title = "Музыка для игры"
	_dialog.files_selected.connect(import_files)
	_dialog.file_selected.connect(_single)
	_dialog.canceled.connect(_dismiss)
	add_child(_dialog)


func enter() -> void:
	_ensure_built()
	_status.text = "Отметка «Выбран» показывает, какой дубль прозвучит в игре."
	_refresh()
	_pick.grab_focus()


func _refresh() -> void:
	var count := 0
	for cue: String in TITLES:
		var selected := PrivateScore.selected(cue)
		if not selected.is_empty():
			count += 1
		for slot: String in PrivateScore.SLOTS:
			var label := "Основной" if slot == "main" else "Дубль 1"
			if selected == slot:
				label += "   ·   Выбран"
			elif not PrivateScore.available(cue, slot):
				label = "+   " + label
			MenuStyle.set_text(_rows[cue][slot], label)
		var listen := _rows[cue].listen as Button
		listen.disabled = selected.is_empty()
		(_rows[cue].change as Button).disabled = selected.is_empty()
		MenuStyle.set_text(listen, "Стоп" if _playing == cue else "Слушать")
	_count.text = "Сцены с записями   ·   %d из 3" % count
	_clear.disabled = count == 0 and not PrivateScore.has_copies()


func _replace(cue: String) -> void:
	var slot := PrivateScore.selected(cue)
	if not slot.is_empty():
		_open_files(cue, slot)


func _open_files(cue: String = "", slot: String = "") -> void:
	_stop()
	if _dialog == null:
		_make_dialog()
	_target = cue
	_slot = slot
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES if cue.is_empty() else FileDialog.FILE_MODE_OPEN_FILE
	_dialog.popup_centered_ratio(0.75)


func _dismiss() -> void:
	_target = ""
	_slot = ""
	if is_visible_in_tree() and _body.visible:
		_pick.grab_focus()


func _single(path: String) -> void:
	if _target.is_empty() or not is_visible_in_tree() or not _body.visible:
		return
	var cue := _target
	var slot := _slot
	_dismiss()
	_stop()
	if PrivateScore.import_file(path, cue, slot):
		_choose(cue, slot)
		_changed = _changed or cue == "menu"
	else:
		_status.text = "Не удалось добавить файл. Проверьте формат MP3, размер и свободное место."
	_refresh()


func _drop(paths: PackedStringArray) -> void:
	if is_visible_in_tree() and _body.visible and (_dialog == null or not _dialog.visible):
		import_files(paths)


func import_files(paths: PackedStringArray) -> void:
	if not is_visible_in_tree() or not _body.visible or not _target.is_empty():
		return
	_stop()
	var accepted := {}
	for path in paths:
		var pair := PrivateScore.identify(path)
		if pair.is_empty():
			continue
		var key := str(pair[0]) + "-" + str(pair[1])
		if not accepted.has(key) and PrivateScore.import_file(path, pair[0], pair[1]):
			accepted[key] = true
			_changed = _changed or pair[0] == "menu"
	_status.text = "Добавлено записей   ·   %d" % accepted.size()
	if accepted.size() < paths.size():
		_status.text += "     Пропущено   ·   %d     Проверьте имена, формат и размер файлов." % (paths.size() - accepted.size())
	_refresh()
	_pick.grab_focus()


func _choose(cue: String, slot: String) -> void:
	if not PrivateScore.available(cue, slot):
		_open_files(cue, slot)
		return
	_stop()
	if PrivateScore.choose(cue, slot):
		_changed = _changed or cue == "menu"
		_status.text = "%s   ·   %s" % [TITLES[cue], "Основной" if slot == "main" else "Дубль 1"]
	else:
		_status.text = "Не удалось сохранить выбор."
	_refresh()


func _listen(cue: String) -> void:
	var same := _playing == cue
	_stop()
	if same:
		return
	var stream := PrivateScore.load_track(cue)
	if stream == null:
		_status.text = "Не удалось прочитать запись. Выберите файл заново."
		return
	var volume := clampf(float(GameState.settings.get("music_volume", 0.65)), 0.0, 1.0)
	if volume == 0.0 or float(GameState.settings.get("volume", 0.8)) == 0.0 or GameState.world_volume() == 0.0:
		_status.text = "Звук выключен. Проверьте громкость в настройках."
		return
	for key in ["SceneMusic", "Undertone", "Tension"]:
		var source := get_parent().get_node_or_null(key) as AudioStreamPlayer
		if source != null and source.playing and not source.stream_paused:
			source.stream_paused = true
			_paused.append(source)
	_player.volume_db = linear_to_db(SceneMusic.mix_for(0.0, 1.0).x * volume)
	_player.stream = stream
	_playing = cue
	_player.play()
	var seconds := roundi(stream.get_length())
	_status.text = "%s   ·   %d:%02d" % [TITLES[cue], floori(seconds / 60.0), seconds % 60]
	_refresh()


func _stop() -> void:
	if _playing.is_empty():
		return
	_player.stop()
	_player.stream = null
	_playing = ""
	for source in _paused:
		if is_instance_valid(source):
			source.stream_paused = false
	_paused.clear()
	_status.text = "Прослушивание завершено."
	_refresh()


func _ask_clear() -> void:
	_stop()
	_body.visible = false
	_confirm.visible = true
	_cancel.grab_focus()


func _cancel_clear() -> void:
	_confirm.visible = false
	_body.visible = true
	_clear.grab_focus()


func _confirm_clear() -> void:
	if not _confirm.is_visible_in_tree():
		return
	_changed = _changed or not PrivateScore.selected("menu").is_empty()
	var ok := PrivateScore.clear_copies()
	_cancel_clear()
	_refresh()
	_pick.grab_focus()
	_status.text = "Копии удалены." if ok else "Не все копии удалось удалить."


func _back() -> void:
	if _dialog != null and _dialog.visible:
		_dialog.hide()
		_dismiss()
		return
	if _confirm.visible:
		_cancel_clear()
		return
	_stop()
	closed.emit(_changed)
	_changed = false

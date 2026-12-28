extends Node
## Exercise an isolated profile, the real menu and the archive under pause.
@onready var _guard = $RunGuard
var passes := 0
var failures := 0
var _offscreen := false


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures += 1
	print("PASS " if ok else "FAIL ", label)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_offscreen = OS.get_cmdline_user_args().has("--offscreen")
	if _guard.first_start():
		_run.call_deferred()


func _process(delta: float) -> void:
	if _offscreen:
		RenderingServer.force_draw(false, delta)


func _run() -> void:
	_guard.begin("family tape")
	var previous := GameState.save_path
	var path := "user://test_tape_album_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	_storage(path)
	GameState.save_path = path + ".ui"
	GameState.load_progress()
	await _archive()
	GameState.save_path = previous
	for slot in [path, path + ".ui", path + ".other"]:
		for suffix in ["", ".bak", ".tmp", ".tape", ".tape.bak", ".tape.tmp"]:
			if FileAccess.file_exists(slot + suffix):
				DirAccess.remove_absolute(slot + suffix)
	_guard.end("family tape")
	print("TAPE ALBUM failures ", failures + _guard.errors())
	_guard.finish(passes, failures)


func _write(path: String, data: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()


func _storage(path: String) -> void:
	GameState.save_path = path
	GameState.load_progress()
	var tape := path + ".tape"
	check(GameState.family_tape().is_empty() and not GameState.has_family_album(), "no unearned tape")
	check(not GameState.keep_family_tape([]) and not GameState.keep_family_tape([1, 1])
			and not GameState.keep_family_tape([-1]) and not GameState.keep_family_tape([3])
			and not GameState.keep_family_tape([0, 1, 2, 0]) and not FileAccess.file_exists(tape),
			"empty, repeated, out-of-range and oversized selections rejected")
	var first: Array[int] = [2, 0, 1]
	check(GameState.keep_family_tape(first) and not FileAccess.file_exists(path), "tape alone creates no progress")
	first.clear()
	GameState.family_tape().clear()
	check(GameState.family_tape() == [2, 0, 1], "the stored order owns its copy")
	GameState.save_path = path + ".other"
	check(GameState.family_tape().is_empty() and not GameState.keep_family_tape([0], true), "profile isolation")
	GameState.load_progress()
	check(GameState.keep_family_tape([1]), "second profile can keep its own tape")
	var newer := PackedByteArray([2, 1, 0])
	_write(GameState.save_path + ".tape", newer)
	GameState.load_progress()
	check(GameState.family_tape().is_empty() and not GameState.keep_family_tape([1], true)
			and FileAccess.get_file_as_bytes(GameState.save_path + ".tape") == newer, "newer tape format protected")
	GameState.save_path = path
	GameState.load_progress()
	GameState.start_fresh(0)
	check(GameState.family_tape() == [2, 0, 1] and not GameState.keep_family_tape([2]), "restart preserves recording")
	var saved := FileAccess.get_file_as_bytes(tape)
	DirAccess.make_dir_absolute(tape + ".tmp")
	check(not GameState.keep_family_tape([0], true) and GameState.family_tape() == [2, 0, 1]
			and FileAccess.get_file_as_bytes(tape) == saved, "failed staging leaves tape and cache intact")
	DirAccess.remove_absolute(tape + ".tmp")
	check(saved.size() == 5 and GameState.keep_family_tape([0, 2], true)
			and FileAccess.get_file_as_bytes(tape + ".bak") == saved, "replace only on request, keep original")
	GameState.load_progress()
	check(GameState.family_tape() == [0, 2], "two questions in their original order")
	_write(tape, saved.slice(0, 4))
	check(not GameState.keep_family_tape([0], true), "a stale confirmation cannot replace a different selection")
	GameState.load_progress()
	check(GameState.family_tape() == [2, 0, 1], "truncation restores the backup")
	check(GameState.keep_family_tape([2], true) and FileAccess.get_file_as_bytes(tape + ".bak") == saved,
			"do not rotate a broken file over the backup")
	var future := JSON.stringify({"version":GameState.FORMAT_VERSION + 1, "unknown":true}).to_utf8_buffer()
	_write(path, future)
	GameState.load_progress()
	check(GameState.family_tape() == [2] and not GameState.keep_family_tape([1], true)
			and FileAccess.get_file_as_bytes(path) == future, "a future profile is read-only")
	for bad in [PackedByteArray([1, 2, 0, 0]), PackedByteArray([1, 1, 3]), PackedByteArray([1, 0])]:
		_write(tape, bad)
		check(GameState._read_tape(tape).is_empty(), "invalid playlist rejected")


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	get_viewport().push_input(e, true)
	e.pressed = false
	get_viewport().push_input(e, true)


func _pad(button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	get_viewport().push_input(e, true)
	e.pressed = false
	get_viewport().push_input(e, true)


func _click(button: Button) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = button.get_global_rect().get_center()
	e.global_position = e.position
	e.pressed = true
	get_viewport().push_input(e, true)
	e.pressed = false
	get_viewport().push_input(e, true)


func _archive() -> void:
	GameState.settings["brightness_checked"] = true
	check(GameState.keep_family_tape([2, 0, 1]), "record without documents or photographs")
	var menu := preload("res://src/ui/main_menu.tscn").instantiate()
	add_child(menu)
	var book: ArchiveUI = menu._archive
	check(not menu.archive_button.disabled, "tape unlocks archive in main menu")
	menu.archive_button.pressed.emit()
	var tape := book._tape
	await get_tree().process_frame
	check(book.is_open and get_tree().paused and tape.is_visible_in_tree() and tape.playing
			and tape._play.has_focus() and not book._photo_button.visible and book._journal.item_count == 0,
			"tape-only profile goes straight to the player")
	tape._process(0.7)
	_key(KEY_P)
	var position := tape.voice.elapsed
	await get_tree().process_frame
	check(tape.paused and tape.voice.elapsed == position and tape.voice.line == 10
			and tape._speaker.text == "Внук" and tape._words.text == tape.voice.text, "pause retains the subtitle")
	check(tape._photo.texture != null and tape._photo.texture.resource_path.ends_with("/camp_print.png")
			and tape.size.x <= 822 and tape.size.y <= 836, "camp print and player fit the right page")
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(tape.index == 1 and not tape.paused and tape.voice.title == "Заводная синица", "RB seeks in player order")
	_key(KEY_PAGEDOWN)
	check(tape.index == 2 and tape.voice.title == "Рука брата", "PgDn seeks to the last question")
	_key(KEY_PAGEUP)
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	check(tape.index == 0, "PgUp and LB rewind to first")
	_pad(JOY_BUTTON_A)
	check(tape.paused and book.is_open, "A activates focused pause")
	_pad(JOY_BUTTON_B)
	check(not tape.visible and not tape.playing and book._tape_button.has_focus(), "B stops tape and returns focus")
	_key(KEY_T)
	check(tape.playing and tape.visible, "T opens from the index")
	tape._process(tape.voice.duration)
	check(not tape.playing and tape._play.text.contains("Сначала"), "natural end offers replay")
	await get_tree().process_frame
	_click(tape._play)
	check(tape.playing and tape.index == 0, "mouse replay")
	_click(tape._next)
	check(tape.index == 1, "mouse next")
	_click(tape._back)
	check(not tape.playing and not tape.visible, "mouse back")
	book.close()
	GameState.archive = GameState.collectible_documents()
	GameState.keep_reunion_photo()
	book.open_document(GameState.archive[0])
	var doc := book.current_document
	var before := FileAccess.get_file_as_bytes(GameState.save_path)
	await get_tree().process_frame
	_click(book._tape_button)
	await get_tree().process_frame
	check(tape.playing and not book._document_page.visible and book._photo_button.visible, "play beside the photo button")
	tape._process(0.75)
	if OS.get_cmdline_user_args().has("--stills") and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		var movie := Engine.get_write_movie_path()
		var folder := movie.get_base_dir() if not movie.is_empty() else "user://"
		check(get_viewport().get_texture().get_image().save_png(folder.path_join("tape_album.png")) == OK, "saved tape_album")
	_pad(JOY_BUTTON_X)
	check(not tape.playing and book._photo_page.visible, "photo stops the tape")
	_pad(JOY_BUTTON_RIGHT_STICK)
	check(tape.playing and not book._photo_page.visible, "RS switches from photographs")
	_key(KEY_ESCAPE)
	check(not tape.playing and book._document_page.visible and book.current_document == doc, "return to the same document")
	_key(KEY_T)
	book.close()
	check(not tape.playing and not get_tree().paused and menu.archive_button.has_focus()
			and FileAccess.get_file_as_bytes(GameState.save_path) == before, "closing stops audio without touching progress")
	GameState.keep_family_tape([1], true)
	book.open_journal()
	_key(KEY_T)
	check(tape.playing and not tape._prev.visible and not tape._next.visible, "one exchange hides redundant navigation")
	book._order.pressed.emit()
	check(tape.playing and tape.visible and not book._ribbon.visible, "sorting the index preserves audio")
	book.open_document(doc)
	check(not tape.playing and not tape.visible, "choosing a document releases the player")
	book.close()
	menu.queue_free()
	await get_tree().create_timer(0.25, true).timeout

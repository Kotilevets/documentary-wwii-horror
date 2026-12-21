extends Node
## A disposable save and the real main menu. With -- --offscreen --stills
## screenshots are written beside --write-movie, as in check_photograph.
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
		RenderingServer.force_draw(false,delta)


func _still(tag: String) -> void:
	if not OS.get_cmdline_user_args().has("--stills") or DisplayServer.get_name()=="headless":
		return
	for i in 4:
		await get_tree().process_frame
	var movie := Engine.get_write_movie_path()
	var folder := movie.get_base_dir() if not movie.is_empty() else "user://"
	var image := get_viewport().get_texture().get_image()
	check(image.save_png(folder.path_join(tag+".png"))==OK, "saved "+tag)


func _joy(book: ArchiveUI, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	book._unhandled_input(event)


func _run() -> void:
	_guard.begin("family photo")
	var previous := GameState.save_path
	var path := "user://test_photo_album_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	GameState.save_path = path
	GameState.load_progress()
	await _test_book()
	await _test_first()
	GameState.save_path = previous
	for suffix in ["", ".bak", ".tmp", ".first.png", ".first.png.bak", ".first.png.tmp",
			".solo", ".solo.first.png", ".solo.first.png.bak", ".solo.first.png.tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	_guard.end("family photo")
	print("PHOTO ALBUM failures ",failures+_guard.errors())
	_guard.finish(passes,failures)


func _test_book() -> void:
	var legacy := GameState.sanitize({"album":{"by_date":true}},[])
	var broken := GameState.sanitize({"album":{"reunion_photo":"true"}},[])
	check(legacy.album.by_date and not legacy.album.reunion_photo and not broken.album.reunion_photo,
			"older files and non-boolean values keep the picture locked")
	GameState.settings["brightness_checked"] = true
	GameState.game_finished([])
	var ending := GameState.last_epilogue.duplicate(true)
	# A replay can take place while a different act is in progress.
	GameState.save_run(GameState.ACTS[0].scene,1,{"index":-1,"marker":""},{"beat":"ESCAPE"},{})
	var slot := GameState.run.duplicate(true)
	var menu := preload("res://src/ui/main_menu.tscn").instantiate()
	add_child(menu)
	var book: ArchiveUI = menu._archive
	check(not ending.is_empty() and menu.archive_button.disabled and not book._photo_button.is_visible_in_tree(),
			"no early reveal and an empty journal stays disabled")
	menu.epilogue_button.pressed.emit()
	check(menu._replay!=null, "read the saved ending")
	check(GameState.keep_reunion_photo(1) and GameState.has_reunion_photo(), "add the print once")
	var first := FileAccess.get_file_as_string(GameState.save_path)
	check(not GameState.keep_reunion_photo() and FileAccess.get_file_as_string(GameState.save_path)==first,
			"duplicate awards do not alter the save")
	check(GameState.archive.is_empty() and GameState.last_epilogue==ending and GameState.run==slot,
			"no evidence, ending or checkpoint mutation")
	menu._close_epilogue()
	check(not menu.archive_button.disabled,"a photo alone enables the menu after replay")
	menu.archive_button.pressed.emit()
	await get_tree().process_frame
	check(book.is_open and book._photo_page.is_visible_in_tree() and book._photo_back.has_focus()
			and book._total.text.contains("0 из") and book._journal.item_count==0, "no fictitious document")
	check(book._print.texture!=null and book._print.texture.resource_path==ArchiveUI.MEADOW,"the saved tree after restarting")
	check(book._print.texture!=null and book._print.texture.get_width()>book._print.texture.get_height(),
			"load the landscape print")
	_joy(book,JOY_BUTTON_B)
	check(book.is_open and get_tree().paused and not book._photo_page.visible and book._photo_button.has_focus(),
			"B returns to the empty archive without leaving it")
	book.close()
	check(menu.archive_button.has_focus() and not get_tree().paused,"return to main menu")
	GameState.reset()
	check(not GameState.has_reunion_photo(),"a clean profile starts locked")
	GameState.load_progress()
	check(GameState.has_reunion_photo() and GameState.reunion_in_meadow() and GameState.last_epilogue==ending and not GameState.run.is_empty()
			and GameState.run.scene==slot.scene, "reopen photo with the earlier run intact")
	var order := "act1_kommandantur_order"
	GameState.archive.assign([order,"act1_registration_notice","act2_arbeitsamt_summons"])
	GameState.save_archive_view(order,true,1)
	GameState.load_progress()
	menu.archive_button.pressed.emit()
	await _still("album_index")
	book._jump.pressed.emit()
	var rows := book._journal_ids.duplicate()
	_joy(book,JOY_BUTTON_X)
	for i in 3:
		await get_tree().process_frame
	check(book._photo_page.visible and not book._document_page.visible and not book._ribbon.visible
			and book._photo_button.is_visible_in_tree() and book._photo_back.has_focus(),
			"the family print occupies its own page")
	check(book._spread.get_global_rect().encloses(book._photo_page.get_global_rect())
			and not book._photo_page.get_global_rect().intersects(book._journal.get_global_rect())
			and book._photo_button.size.x<=632 and book._print.size.x>=780, "print and controls fit both leaves")
	check(book._total.text.contains("3 из 3") and rows.size()==3 and book._journal_ids==rows,
			"the photo does not count towards historical sources")
	await _still("album")
	_joy(book,JOY_BUTTON_B)
	check(book._tabs.is_visible_in_tree() and book._tabs.current_tab==1 and book._tabs.get_tab_bar().has_focus()
			and book._ribbon.visible and book.current_document==order, "B restores the marked source tab")
	book._photo_button.pressed.emit()
	book._photo_back.pressed.emit()
	check(book.current_document==order and GameState.archive_bookmark==order and GameState.archive_by_date
			and GameState.archive_tab==1 and GameState.has_reunion_photo(),"mouse path preserves the bookmark")
	book.close()
	menu.free()
	# Allow the audio server to release the menu playbacks before a headless exit.
	if DisplayServer.get_name()=="headless":
		var until := Time.get_ticks_msec()+220
		while Time.get_ticks_msec()<until:
			await get_tree().process_frame
	GameState.start_fresh(0)
	GameState.save()
	GameState.load_progress()
	check(GameState.has_reunion_photo() and GameState.archive.size()==3,"another playthrough keeps the picture")


func _test_first() -> void:
	var profile := GameState.save_path
	var path := profile + GameState.PRINT_SUFFIX
	var document := GameState.archive_bookmark
	var before := FileAccess.get_file_as_bytes(profile)
	check(not GameState.has_first_print() and GameState.first_print() == null, "older profiles have no player image")
	var plate := Image.create_empty(1200, 800, false, Image.FORMAT_RGB8)
	plate.fill(Color("41504a"))
	plate.fill_rect(Rect2i(12, 21, 95, 120), Color("f5c032"))
	plate.fill_rect(Rect2i(1137, 690, 47, 91), Color("975c42"))
	var pixels := plate.get_data()
	check(not GameState.keep_first_print(null) and not GameState.keep_first_print(Image.new()) and not GameState.keep_first_print(
			Image.create_empty(16, 16, false, Image.FORMAT_RGB8)) and not FileAccess.file_exists(path),
			"no miniature or missing picture is accepted")
	check(GameState.keep_first_print(plate) and GameState.has_first_print(), "store the player's print")
	plate.fill(Color.RED)
	var preview := GameState.first_print()
	if preview == null:
		check(false, "an image was saved")
		return
	preview.fill(Color.BLUE)
	check(GameState.first_print().get_data() == pixels, "previews and source images cannot alter the print")
	check(not GameState.keep_first_print(plate) and not FileAccess.file_exists(path + ".bak"),
			"replay never replaces without consent")
	GameState.reset()
	check(not GameState.has_family_album(), "clear only the in-memory album")
	GameState.load_progress()
	check(GameState.has_first_print() and GameState.first_print().get_data() == pixels and
			FileAccess.get_file_as_bytes(profile) == before, "identical pixels and untouched progress after restart")
	GameState.save_path = profile + ".solo"
	check(not GameState.has_first_print(), "changing profiles hides the last print immediately")
	GameState.load_progress()
	check(not GameState.has_family_album() and GameState.keep_first_print(plate), "independent second album")
	GameState.load_progress()
	check(GameState.has_first_print() and not GameState.has_reunion_photo() and
			not FileAccess.file_exists(GameState.save_path), "a print can exist before a checkpoint")
	var menu := preload("res://src/ui/main_menu.tscn").instantiate()
	add_child(menu)
	var book: ArchiveUI = menu._archive
	check(not menu.archive_button.disabled, "a single first print enables the archive")
	menu.archive_button.pressed.emit()
	for i in 3:
		await get_tree().process_frame
	check(book._photo_page.visible and book._showing_first and not book._photo_switch.visible
			and not book._photo_keys.visible and book._photo_back.has_focus() and
			book._print.texture.get_size() == Vector2(1200, 800) and book._journal_ids.is_empty(),
			"single page with no unreachable photograph")
	_joy(book, JOY_BUTTON_X)
	check(not book._photo_page.visible and book._photo_button.has_focus(), "X returns to the empty index")
	book.close()
	var future := FileAccess.open(GameState.save_path, FileAccess.WRITE)
	future.store_string(JSON.stringify({"version":GameState.FORMAT_VERSION + 1}))
	future.close()
	GameState.load_progress()
	check(GameState.has_first_print() and not GameState.keep_first_print(preview, true) and
			GameState.first_print().get_data() == plate.get_data(), "a newer profile stays read-only")
	GameState.save_path = profile
	GameState.load_progress()
	check(GameState.has_first_print() and GameState.has_reunion_photo() and GameState.first_print().get_data() == pixels,
			"both pages in the original profile")
	menu.archive_button.pressed.emit()
	book._jump.pressed.emit()
	book._photo_button.pressed.emit()
	for i in 3:
		await get_tree().process_frame
	check(book._showing_first and book._photo_switch.is_visible_in_tree() and book._photo_keys.visible
			and book._photo_title.text.contains("2 / 2") and book._print.size == Vector2(792, 528)
			and book._spread.get_global_rect().encloses(book._photo_page.get_global_rect())
			and book._photo_button.size.x <= 632, "both 3:2 prints and their page controls fit")
	if DisplayServer.get_name() != "headless":
		var shown := book._print.texture.get_image()
		if shown != null:
			shown.clear_mipmaps()
			shown.convert(Image.FORMAT_RGB8)
		check(shown != null and shown.get_data() == pixels, "GPU texture matches the stored image")
	_joy(book, JOY_BUTTON_LEFT_SHOULDER)
	check(not book._showing_first and book._print.texture.resource_path == ArchiveUI.MEADOW, "LB opens the earlier print")
	_joy(book, JOY_BUTTON_RIGHT_SHOULDER)
	check(book._showing_first and book._photo_back.has_focus(), "RB restores the new image and leaves focus intact")
	book._photo_switch.pressed.emit()
	check(not book._showing_first and book._photo_title.text.contains("1 / 2"), "mouse opens the reunion")
	var key := InputEventKey.new()
	key.keycode = KEY_PAGEDOWN
	key.pressed = true
	book._unhandled_input(key)
	check(book._showing_first, "Page Down opens the player picture")
	book._order.pressed.emit()
	check(book._photo_page.visible and book._showing_first and book._journal_ids.size() == 3,
			"sorting the sources leaves the same picture open")
	_joy(book, JOY_BUTTON_B)
	check(book._tabs.get_tab_bar().has_focus() and book.current_document == document and
			GameState.archive_bookmark == document and book._tabs.current_tab == 1 and
			GameState.archive.size() == 3, "the reader returns to the bookmarked tab")
	book.close()
	menu.free()
	plate.convert(Image.FORMAT_RGBA8)
	check(GameState.keep_first_print(plate, true), "explicit replacement")
	GameState.start_fresh(0)
	GameState.save()
	GameState.load_progress()
	check(GameState.has_first_print() and GameState.first_print().get_data() == plate.get_data()
			and GameState.has_reunion_photo(), "replacement survives a fresh playthrough")
	var damaged := FileAccess.open(path, FileAccess.WRITE)
	damaged.store_string("incomplete")
	damaged.close()
	GameState.load_progress()
	check(GameState.has_first_print() and GameState.first_print().get_data() == pixels,
			"a broken print leaves the last good exposure readable")
	var restored := GameState.keep_first_print(plate, true)
	var backup := GameState._read_print(path + ".bak")
	check(restored and backup != null and backup.get_data() == pixels,
			"repair never rotates a broken file over a valid one")
	var replaced := GameState.keep_first_print(preview, true)
	backup = GameState._read_print(path + ".bak")
	check(replaced and backup != null and backup.get_data() == plate.get_data() and
			not FileAccess.file_exists(path + ".tmp"), "multiple replacements retain the preceding print")
	GameState.save_path = profile + "/missing"
	GameState.load_progress()
	check(not GameState.keep_first_print(plate) and not GameState.has_first_print(), "denied write never awards a photo")
	GameState.save_path = profile
	GameState.load_progress()
	check(GameState.has_first_print() and GameState.has_reunion_photo(), "both prints remain available")
	if DisplayServer.get_name() == "headless":
		var until := Time.get_ticks_msec() + 220
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame

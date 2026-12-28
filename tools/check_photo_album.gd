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
	_test_note_storage()
	GameState.save_path = previous
	for slot in [path, path + ".solo", path + ".notes"]:
		for suffix in ["", ".bak", ".tmp", ".first.png", ".first.png.bak", ".first.png.tmp",
				".first.png.note", ".first.png.note.tmp", ".first.png.bak.note", ".first.png.bak.note.tmp"]:
			if FileAccess.file_exists(slot + suffix):
				DirAccess.remove_absolute(slot + suffix)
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
	check(not ending.is_empty() and menu.archive_button.disabled and book._root == null,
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
	check(not book._photo_flip.visible, "the reunion print has no inscription")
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
	check(book._jump.get_parent().get_combined_minimum_size().x <= 632 and book._journal.size.x <= 632,
			"bookmark footer and index fit the original left leaf without clipping")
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
	check(GameState.keep_first_inscription(2, false, plate) and GameState.first_inscription() == 2 and
			not FileAccess.file_exists(GameState.save_path), "a single signed photo needs no progress file")
	GameState.load_progress()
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
	_joy(book, JOY_BUTTON_Y)
	check(book._showing_back and not book._photo_switch.visible and book._photo_flip.visible and
			book._photo_caption.text == ArchiveUI.KeepsakeInk.TEXT[2], "Y shows the note and transcription")
	_joy(book, JOY_BUTTON_Y)
	check(not book._showing_back and book._photo_back.has_focus(), "Y returns to the front without moving focus")
	_joy(book, JOY_BUTTON_X)
	check(not book._photo_page.visible and book._photo_button.has_focus(), "X returns to the empty index")
	book.close()
	var future := FileAccess.open(GameState.save_path, FileAccess.WRITE)
	future.store_string(JSON.stringify({"version":GameState.FORMAT_VERSION + 1}))
	future.close()
	GameState.load_progress()
	check(GameState.has_first_print() and not GameState.keep_first_print(preview, true) and
			not GameState.keep_first_inscription(1, true) and GameState.first_inscription() == 2 and
			GameState.first_print().get_data() == plate.get_data(), "a newer profile stays read-only")
	GameState.save_path = profile
	check(GameState.first_inscription() == -1, "profile changes immediately hide the previous note")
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
	_joy(book, JOY_BUTTON_Y)
	check(not book._showing_back and not book._photo_flip.visible, "v65 prints have no phantom signature")
	book._photo_back.pressed.emit()
	check(GameState.keep_first_inscription(0) and FileAccess.get_file_as_bytes(profile) == before,
			"signing does not change the progress file")
	book._photo_button.pressed.emit()
	await _test_turns(book)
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
			and GameState.first_inscription() == -1 and GameState.has_reunion_photo(),
			"replacement blank on the back survives a fresh playthrough")
	var damaged := FileAccess.open(path, FileAccess.WRITE)
	damaged.store_string("incomplete")
	damaged.close()
	GameState.load_progress()
	check(GameState.has_first_print() and GameState.first_print().get_data() == pixels,
			"a broken print leaves the last good exposure readable")
	check(GameState.first_inscription() == 0 and GameState.keep_first_inscription(1, true),
			"recovered backup has its own inscription and can be signed again")
	var restored := GameState.keep_first_print(plate, true)
	var backup := GameState._read_print(path + ".bak")
	check(restored and backup != null and backup.get_data() == pixels,
			"repair never rotates a broken file over a valid one")
	check(GameState.first_inscription() == -1 and GameState._read_inscription(path + ".bak") == 1,
			"repair preserves the inscription on the backup only")
	var replaced := GameState.keep_first_print(preview, true)
	backup = GameState._read_print(path + ".bak")
	check(replaced and backup != null and backup.get_data() == plate.get_data() and
			not FileAccess.file_exists(path + ".tmp"), "multiple replacements retain the preceding print")
	check(not FileAccess.file_exists(path + ".bak.note"), "the backup of an unsigned exposure has no old note")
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


func _test_turns(book: ArchiveUI) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	book._unhandled_input(key)
	for i in 3:
		await get_tree().process_frame
	check(book._showing_back and book._photo_flip.is_visible_in_tree() and
			book._photo_caption.text == ArchiveUI.KeepsakeInk.TEXT[0] and
			book._print.texture == ArchiveUI.KeepsakeInk.texture(0), "R reveals the matching hand and text")
	check(book._spread.get_global_rect().encloses(book._photo_page.get_global_rect())
			and book._print.size == Vector2(792, 528) and book._photo_page.size.x <= 822 and
			book._photo_page.size.y <= 836, "the transcription and four buttons fit the right leaf")
	await _still("album_back")
	key.echo = true
	book._unhandled_input(key)
	check(book._showing_back, "holding R does not repeatedly flip")
	book._order.pressed.emit()
	check(book._showing_back, "sorting the journal keeps the back open")
	book._order.pressed.emit()
	book._photo_flip.pressed.emit()
	check(not book._showing_back and book._showing_first, "button turns the same photograph over")
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	book._print.gui_input.emit(click)
	check(book._showing_back, "clicking the photograph turns it over")
	book._photo_flip.grab_focus()
	_joy(book, JOY_BUTTON_RIGHT_SHOULDER)
	check(not book._showing_first and not book._showing_back and not book._photo_flip.visible and
			book._photo_switch.has_focus(), "turning a leaf cannot strand focus on the flip button")
	_joy(book, JOY_BUTTON_LEFT_SHOULDER)
	check(book._showing_first and not book._showing_back and book._photo_flip.visible,
			"the player print reopens on its front")
	_joy(book, JOY_BUTTON_Y)
	_joy(book, JOY_BUTTON_B)
	check(not book._photo_page.visible and book.current_document == GameState.archive_bookmark and
			book._tabs.get_tab_bar().has_focus(), "B from the back restores the original document")
	book._photo_button.pressed.emit()


func _test_note_storage() -> void:
	var profile := GameState.save_path
	GameState.save_path = profile + ".notes"
	GameState.load_progress()
	var photo := GameState.save_path + GameState.PRINT_SUFFIX
	var note := photo + GameState.INSCRIPTION_SUFFIX
	check(ArchiveUI.KeepsakeInk.TEXT.size() == GameState.INSCRIPTION_COUNT,
			"every inscription id has a printable caption")
	check(not GameState.keep_first_inscription(0) and not FileAccess.file_exists(note), "no orphan signature")
	var a := Image.create_empty(1200, 800, false, Image.FORMAT_RGB8)
	a.fill(Color.CORAL)
	var b := a.duplicate() as Image
	b.set_pixel(50, 42, Color.WHITE)
	check(GameState.keep_first_print(a) and not GameState.keep_first_inscription(-1)
			and not GameState.keep_first_inscription(3) and not GameState.keep_first_inscription(0, false, b)
			and not FileAccess.file_exists(note), "reject unknown choices and a stale image")
	var png := FileAccess.get_file_as_bytes(photo)
	check(GameState.keep_first_inscription(1, false, a) and not GameState.keep_first_inscription(2)
			and GameState.first_inscription() == 1, "replay cannot replace a note without confirmation")
	var text := FileAccess.get_file_as_string(note)
	var preview := GameState.first_print()
	preview.generate_mipmaps()
	check(GameState.keep_first_inscription(1, true, preview) and preview.has_mipmaps(),
			"mipmaps on the displayed print are not a change of exposure")
	var blocked := note + ".tmp"
	if DirAccess.make_dir_absolute(blocked) == OK:
		check(not GameState.keep_first_inscription(0, true, a) and GameState.first_inscription() == 1
				and FileAccess.get_file_as_string(note) == text, "failed writes keep the previous inscription")
		DirAccess.remove_absolute(blocked)
	else:
		check(false, "temporary directory for a refused write")
	GameState.start_fresh(0)
	GameState.save()
	GameState.load_progress()
	check(GameState.first_inscription() == 1 and FileAccess.get_file_as_bytes(photo) == png,
			"a new playthrough preserves both ink and unmodified pixels")
	check(GameState.keep_first_inscription(2, true, a) and GameState.first_inscription() == 2
			and not FileAccess.file_exists(note + ".tmp"), "confirmed change commits a whole note")
	GameState.load_progress()
	check(GameState.first_inscription() == 2, "confirmed replacement survives restart")
	check(GameState.keep_first_print(a, true) and GameState.first_inscription() == -1,
			"even a pixel-identical retake starts unsigned")
	GameState.load_progress()
	check(GameState.first_inscription() == -1 and GameState._read_inscription(photo + ".bak") == 2,
			"identical backup and retake do not share writing")
	check(GameState.keep_first_print(b, true) and not GameState.keep_first_inscription(2, true, a),
			"a late confirmation cannot sign the replacement")
	for damaged in [text, "bad", text.left(65) + "9", "x".repeat(900)]:
		var file := FileAccess.open(note, FileAccess.WRITE)
		file.store_string(damaged)
		file.close()
		GameState.load_progress()
		check(GameState.has_first_print() and GameState.first_inscription() == -1,
				"mismatched or damaged inscription hidden independently of the photo")
	check(GameState.keep_first_inscription(0, false, b), "an unreadable note can be repaired")
	check(a.save_png(photo) == OK and not GameState.keep_first_inscription(1, true, b),
			"reject a signature if the on-disk photograph changed under the viewer")
	GameState.save_path = profile
	GameState.load_progress()

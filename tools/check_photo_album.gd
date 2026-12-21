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
	GameState.save_path = previous
	for suffix in ["", ".bak", ".tmp"]:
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

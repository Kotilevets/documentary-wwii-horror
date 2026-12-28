extends SceneTree

var passed := 0
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)

func _run() -> void:
	var game := root.get_node("GameState")
	game.settings["brightness_checked"] = true
	game.archive.assign(["act1_registration_notice"])
	var scene := load("res://src/ui/main_menu.tscn") as PackedScene
	var menu := scene.instantiate()
	root.add_child(menu)
	var book: Node = menu._archive
	var music: Node = menu._music_panel
	_check(book._root == null and not book.is_processing_input() and not book.is_processing_unhandled_input(), "archive has no hidden content/input listeners before first open")
	_check(music._body == null and music._player == null and music.get_child_count() == 0,"music has no hidden nodes/player before first open")
	book.open_document("act1_registration_notice")
	var page: Node = book._root
	var count := book.find_children("*","",true,false).size()
	_check(book.is_open and page.visible and paused and book.is_processing_input() and count > 10,"archive constructs on first document and pauses")
	book.close()
	_check(not paused and not page.visible and not book.is_processing_input(),"archive close disables idle input and unpauses")
	book.open_journal()
	_check(book._root == page and book.find_children("*","",true,false).size() == count,"archive second open reuses all nodes")
	book.close()
	menu._music_button.pressed.emit()
	var body: Node = music._body
	var nodes := music.find_children("*","",true,false).size()
	_check(body != null and music._player != null and music.visible and nodes>10,"music builds on first use")
	music._back()
	_check(menu._main.visible and not music.visible,"music returns to main menu")
	menu._music_button.pressed.emit()
	_check(music._body == body and music.find_children("*","",true,false).size() == nodes,"music second open reuses controls and player")
	music._back()
	menu.free()
	await process_frame
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

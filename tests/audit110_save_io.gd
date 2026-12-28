extends SceneTree
## Only the isolated profile created by verify.py is used.
const TEST_PATH := "user://audit110_progress.json"
var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		printerr("FAIL ", label)


func _put(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return true


func _run() -> void:
	var state := root.get_node("GameState")
	state.save_path = TEST_PATH
	var legacy := {"leg":3,"step":0,"seed":93,"choices":"----------","scraps":"----------"}
	var profile := {"version":3,"way":legacy,"reached":1,"last_act":0,"archive":[],"settings":{}}
	_check(_put(TEST_PATH, profile), "legacy fixture created in temporary profile")
	state.load_progress()
	_check(state.way == legacy and state.save_warning().is_empty(), "legacy route resumed")
	state.save()
	var saved: Dictionary = state.read_progress(TEST_PATH)
	_check(saved.get("version") == 3 and saved.get("way", {}).get("route_layout") == "hamlet-v109",
			"on-disk route stamp keeps save version 3")
	state.load_progress()
	_check(state.way == legacy, "marked route resumes same position")

	var lost_profile := saved.duplicate(true)
	lost_profile.way.checkpoint_id = "lost-step"
	_check(_put(TEST_PATH, lost_profile), "removed checkpoint fixture created")
	var lost_bytes := FileAccess.get_file_as_string(TEST_PATH)
	state.load_progress()
	state.save()
	_check(state.way.is_empty() and not state.save_warning().is_empty() and FileAccess.get_file_as_string(TEST_PATH) == lost_bytes,
			"missing stable checkpoint protects original profile")

	var future := profile.duplicate(true)
	future.way.route_layout = "hamlet-future"
	_check(_put(TEST_PATH, future), "future route fixture created")
	var first := FileAccess.get_file_as_string(TEST_PATH)
	var backup := FileAccess.get_file_as_string(TEST_PATH+".bak")
	state.load_progress()
	_check(state.way.is_empty() and not state.save_warning().is_empty(), "future layout enters protected mode")
	state.reached = 3
	state.save()
	_check(FileAccess.get_file_as_string(TEST_PATH) == first and FileAccess.get_file_as_string(TEST_PATH+".bak") == backup,
			"incompatible main file and backup survive a write attempt")

	_check(_put(TEST_PATH, profile), "restore synthetic compatible fixture")
	state.load_progress()
	var mark := load("res://src/scenes/epilogue/bookmark80.gd") as GDScript
	if not mark or not mark.can_instantiate():
		_check(false, "bookmark script did not load")
		quit(1)
		return
	var memories: Array = ["test_synthetic"]
	var old_bookmark: Dictionary = mark.fresh(93)
	_check(_put(mark.path(), {"memories":memories,"state":old_bookmark}), "legacy bookmark fixture created")
	_check(mark.read(memories) == old_bookmark, "legacy bookmark resumed")
	_check(mark.write(memories, old_bookmark), "legacy bookmark updated in new format")
	var marked: Variant = JSON.parse_string(FileAccess.get_file_as_string(mark.path()))
	_check(marked is Dictionary and marked.state.get("route_layout") == "return80-v109",
			"bookmark carries route identity")
	_check(mark.read(memories) == old_bookmark, "marked bookmark resumes same position")
	var lost: Dictionary = marked.state.duplicate(true)
	lost.checkpoint_id = "removed-step"
	_check(_put(mark.path(), {"memories":memories,"state":lost}), "removed bookmark fixture created")
	var old_bytes := FileAccess.get_file_as_string(mark.path())
	_check(mark.read(memories).is_empty() and not mark.write(memories, old_bookmark) and FileAccess.get_file_as_string(mark.path()) == old_bytes,
			"missing stable bookmark protects original bytes")
	var future_bookmark := old_bookmark.duplicate(true)
	future_bookmark.route_layout = "return80-future"
	_check(_put(mark.path(), {"memories":memories,"state":future_bookmark}), "future bookmark fixture created")
	var original := FileAccess.get_file_as_string(mark.path())
	_check(mark.read(memories).is_empty() and not mark.write(memories, old_bookmark),
			"unknown bookmark cannot be overwritten")
	_check(FileAccess.get_file_as_string(mark.path()) == original, "unknown bookmark remains byte-for-byte unchanged")
	state.save_path = state.SAVE_PATH
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

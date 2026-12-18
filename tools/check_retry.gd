extends RefCounted
## Exercise the receiving end without reloading the presentation runner.

static func check(level: LevelBase, verify: Callable) -> void:
	var scene := level.scene_file_path
	var act := GameState.act_index(scene)
	var enabled := GameState.flag("act1_hints")
	verify.call(level.retry_note.is_empty(), "a fresh act has no previous failure to explain")
	GameState.settings["act1_hints"] = true
	level.accept_retry(GameState.MENU_SCENE, "seen")
	verify.call(level.retry_note.is_empty(), "a different scene cannot supply the retry hint")
	if act == 2:
		level.accept_retry(scene, "seen")
		verify.call(level.retry_note.is_empty(), "the interrogation keeps its own guidance")
	else:
		var reason := "heard_hidden" if act == 0 else "mine"
		var word := "вдох" if act == 0 else "растяжка"
		level.accept_retry(scene, reason)
		PauseMenu.open()
		var line := PauseMenu._retry
		verify.call(line.is_visible_in_tree() and line.text.contains(word)
				and line.mouse_filter == Control.MOUSE_FILTER_IGNORE and line.focus_mode == Control.FOCUS_NONE,
				"the pause menu explains the recorded setback without capturing controls")
		var fits := true
		for cause in ["seen", "heard", "heard_hidden", "noise", "dog", "scent", "trail", "searched", "searchlight", "mine"]:
			level.accept_retry(scene, cause)
			PauseMenu._retry_line(level)
			if line.text.is_empty() or line.get_combined_minimum_size().x > 1600.0:
				fits = false
		verify.call(fits, "retry help fits the menu at the reference resolution")
		GameState.settings["act1_hints"] = false
		PauseMenu._show_list()
		verify.call(not line.visible and line.text.is_empty(), "disabling hints clears the retry line")
		GameState.settings["act1_hints"] = true
		level.accept_retry(scene, "-")
		PauseMenu._show_list()
		verify.call(not line.visible and level.retry_note.is_empty(), "unknown causes get no invented explanation")
		PauseMenu.close()
	GameState.settings["act1_hints"] = enabled

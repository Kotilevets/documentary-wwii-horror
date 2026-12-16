extends Node
## End-to-end run through the game with real scene changes:
## menu -> Act I -> the dream -> Act II (+ pause: restart the act) -> Act III ->
## epilogue -> menu (+ pause: back to the menu). The unit tests set
## next_level = "" and never change scenes; this catches what they skip.
## Run:  godot --headless --path . res://tests/flow_runner.tscn
## Exit code = failures + errors (tests/run_guard.gd). Game time runs x6.
##
## The driver moves itself under the root so that it outlives the scene
## changes it causes.

const MENU := "res://src/ui/main_menu.tscn"
const EPILOGUE := "res://src/scenes/epilogue/epilogue.tscn"
const DREAM := "res://src/scenes/interlude_night/night_dream.tscn"

var failures := 0
var passes := 0
## tests/run_guard.gd: errors are failures, a hung run ends. Untyped, so that
## this script still loads when that one does not (and then says so: _guarded).
@onready var _guard = $RunGuard


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not _guarded():
		return
	_adopt.call_deferred()


## Whether the run may start: not without the guard (tests/run_guard.gd did
## not load - this runner then quits at once, or it would hang at its end),
## not when the guard found this scene loaded a second time (it quits).
func _guarded() -> bool:
	if _guard == null or not _guard.has_method(&"finish"):
		print("FAIL  tests/run_guard.gd did not load: no run without the guard (a parse error above)")
		print("\n0 passed, 1 failed")
		get_tree().quit(1)
		return false
	return _guard.first_start()


func _adopt() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	await _run()
	Engine.time_scale = 1.0
	# Release the last menu and its preview stream before quitting the audio server.
	tree.unload_current_scene()
	await tree.create_timer(0.15, true, false, true).timeout
	_guard.finish(passes, failures)


func check(cond: bool, name: String, detail: Variant = "") -> void:
	if cond:
		passes += 1
		print("PASS  ", name)
	else:
		failures += 1
		print("FAIL  ", name, "  ", detail)


func current_path() -> String:
	var s := get_tree().current_scene
	return s.scene_file_path if s != null else ""


## Wait (real time) until the current scene is `path` (and, if given, a
## different instance than `old_id`: a reload).
func wait_scene(path: String, timeout: float = 20.0, old_id: int = 0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < timeout * 1000.0:
		var s := get_tree().current_scene
		if current_path() == path and s.is_node_ready() and s.get_instance_id() != old_id:
			for i in 3:
				await get_tree().process_frame
			return true
		await get_tree().process_frame
	return false


func _run() -> void:
	GameState.save_path = "user://test_flow.json"
	GameState.reset()
	Engine.time_scale = 6.0
	get_tree().change_scene_to_file(MENU)
	check(await wait_scene(MENU), "the main menu opens")
	var menu := get_tree().current_scene
	check(not menu.continue_button.visible, "a first start offers no «Продолжить»")
	for button in menu.act_buttons:
		check(not button.disabled, "all acts are accessible before the first playthrough")
	var stamp := menu.get_node_or_null("BuildStamp") as Label
	check(stamp != null and stamp.text.contains(str(ProjectSettings.get_setting("application/config/version")))
			and menu.get_rect().encloses(stamp.get_rect()), "version and content rating fit the main menu")
	check(menu._film.get_shader_parameter("show_still") and menu._film.get_shader_parameter("title_still") != null,
			"the title uses the in-game clock still")
	menu._show(menu._settings)
	check(not menu._film.get_shader_parameter("show_still"), "settings keep the dark calibration background")
	menu._show(menu._main)
	menu.start_act(0)

	for i in GameState.ACTS.size():
		var path: String = GameState.ACTS[i].scene
		check(await wait_scene(path), "%s loads" % GameState.ACTS[i].title, current_path())
		var level := get_tree().current_scene as LevelBase
		check(level != null and level.is_in_group("levels"), "%s is a level" % GameState.ACTS[i].title)
		check(GameState.reached == i + 1 and GameState.last_act == i, "progress marks act %d" % (i + 1),
				[GameState.reached, GameState.last_act])
		check(not get_tree().paused, "the act starts unpaused")
		if i == 2:
			check(GameState.run.is_empty(), "Act III retires the road checkpoint after arriving")
		var guide := level.get_node_or_null("ActGuide/Hints") as Control
		check(guide != null and guide.mouse_filter == Control.MOUSE_FILTER_IGNORE, "guide never captures the mouse")
		check(level.has_node("FieldScenery") and level.player.camera.has_node("ReachGesture"), "visual detail attached")
		var score := level.get_node_or_null("Undertone") as AudioStreamPlayer
		check(score != null and score.bus == Sfx.WORLD_BUS and score.stream is AudioStreamWAV,
				"music does not require the optional MP3 directory")
		if guide != null:
			GameState.settings["act1_hints"] = false
			guide.call("_process", 0.0)
			check(not guide.visible, "disabled guide stays hidden")
			GameState.settings["act1_hints"] = true
		if i == 1:
			# Pause, restart the act: the same act again, unpaused.
			PauseMenu.open()
			check(get_tree().paused and PauseMenu.is_open, "Esc-pause opens in the act")
			var old_id := level.get_instance_id()
			PauseMenu._restart.pressed.emit()
			await get_tree().process_frame
			await get_tree().process_frame
			check(not PauseMenu._accept.get_global_rect().intersects(PauseMenu._restart.get_global_rect())
					and not PauseMenu._accept.get_global_rect().intersects(PauseMenu._menu.get_global_rect()),
					"a double click cannot confirm leaving in place")
			var cancel := get_viewport().gui_get_focus_owner() as Button
			check(PauseMenu._confirm.visible and cancel != null and cancel.get_meta("label", "") == "Отмена",
					"restart needs confirmation with cancel selected")
			if cancel != null:
				cancel.pressed.emit()
			check(PauseMenu._list.visible and PauseMenu._restart.has_focus() and get_tree().paused
					and get_tree().current_scene == level, "cancel stays in the same paused act")
			PauseMenu._restart.pressed.emit()
			PauseMenu._accept.pressed.emit()
			check(await wait_scene(path, 20.0, old_id), "«Начать акт заново» reloads the act")
			check(not get_tree().paused and not PauseMenu.is_open, "and the game runs again")
			level = get_tree().current_scene as LevelBase
			# A quit in the middle of the act comes back to the field, from the file.
			var field := level.get_node_or_null("Spawns/Field") as Node3D
			check(field != null, "Act II has the field to come back to")
			if field != null:
				var field_at := field.global_position
				level.save_checkpoint(1)
				LevelBase._checkpoint = {}
				LevelBase._resume_after_intro = false
				TraumaEcho.forget_all()
				GameState.load_progress()
				check(str((GameState.run.get("checkpoint", {}) as Dictionary).get("marker", "")) == "Field",
						"the field checkpoint is in the file", GameState.run.get("checkpoint", {}))
				get_tree().change_scene_to_file(MENU)
				check(await wait_scene(MENU), "the menu opens over a mid-act save")
				menu = get_tree().current_scene
				check(menu.continue_button.text.contains("поле"),
						"«Продолжить» names the field", menu.continue_button.text)
				menu.continue_button.pressed.emit()
				check(await wait_scene(path), "«Продолжить» returns to Act II", current_path())
				level = get_tree().current_scene as LevelBase
				var back := level.player.global_position.distance_to(field_at)
				check(back < 1.5 and level.checkpoint_index == 1, "the boy is back at the field", back)
				var bad := GameState.run.duplicate(true)
				bad.checkpoint.items = [["res://assets/data/items/../fake.tres", 1]]
				check(GameState.sanitize({"run": bad}, []).run.is_empty(), "a path outside items is rejected")
				bad = GameState.run.duplicate(true)
				bad.checkpoint.marker = "../Player"
				check(GameState.sanitize({"run": bad}, []).run.is_empty(), "a forged spawn is rejected")
				PauseMenu.open()
				PauseMenu.to_main_menu()
				check(await wait_scene(MENU), "back to the menu after resume")
				menu = get_tree().current_scene
				var previous := GameState.run.duplicate(true)
				menu._new_game.pressed.emit()
				await get_tree().process_frame
				check(menu._confirm.visible and menu._cancel.has_focus()
						and menu._saved_place.text.contains("поле"), "new game names the checkpoint with Cancel focused")
				var cancel_start := InputEventAction.new()
				cancel_start.action = &"ui_cancel"
				cancel_start.pressed = true
				menu._unhandled_input(cancel_start)
				check(menu._new_game.has_focus() and GameState.run == previous,
						"back keeps the checkpoint and restores the new game button")
				menu._show(menu._acts)
				await get_tree().process_frame
				var button := menu.act_buttons[i] as Button
				var button_rect := button.get_global_rect()
				button.pressed.emit()
				await get_tree().process_frame
				await get_tree().process_frame
				check(menu._confirm.visible and menu._cancel.has_focus()
						and not button_rect.intersects(menu._accept.get_global_rect()), "double click cannot replace a save")
				menu._cancel.pressed.emit()
				check(menu._acts.visible and button.has_focus() and GameState.run == previous,
						"Cancel returns to the selected act without discarding a save")
				button.pressed.emit()
				menu._accept.pressed.emit()
				check(await wait_scene(path), "confirming the same act starts it afresh")
				level = get_tree().current_scene as LevelBase
				check(not level.resumed and level.checkpoint_index == -1 and GameState.run.is_empty(),
						"choosing an act clears the checkpoint")
		# The act's ending leads to the next scene by itself.
		if i == 1:
			# Paused on the end card, the next scene waits for the game to go on
			# (until 20.11.2026 its 5 s ran under the pause menu).
			level.save_checkpoint(1)
			var card := [false]
			level.slice_finished.connect(func() -> void: card[0] = true)
			level._on_reached_forest()
			var t0 := Time.get_ticks_msec()
			while not card[0] and Time.get_ticks_msec() - t0 < 20000:
				await get_tree().process_frame
			PauseMenu.open()
			var t1 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t1 < 2500:  # 15 s of game time at x6
				await get_tree().process_frame
			check(card[0] and current_path() == path and PauseMenu.is_open and get_tree().paused,
					"paused on the end card, the next act waits", current_path())
			var on_disk: Dictionary = GameState.read_progress(GameState.save_path)
			check(GameState.has_resumable_run() and on_disk.get("run", {}).get("checkpoint", {}).get("marker") == "Field",
					"the checkpoint stays on disk while the end card is paused")
			check(level.caption.text.begins_with("Конец Акта II. Дорога"),
					"the end card of Act II reads like the others", level.caption.text)
			PauseMenu.close()
		else:
			level._on_reached_forest()
		if i == 0:
			check(await wait_scene(DREAM), "after the village comes the night (the dream)", current_path())
			var dream := get_tree().current_scene as LevelBase
			check(dream.is_in_group("levels") and GameState.reached == 2 and GameState.last_act == 1,
					"the dream opens Act II for «Продолжить»", [GameState.reached, GameState.last_act])
			PauseMenu.open()
			PauseMenu._menu.pressed.emit()
			check(PauseMenu._warning.text.contains("Акт II") and get_tree().paused,
					"leaving the dream explains that Continue skips it")
			var back := InputEventAction.new()
			back.action = &"ui_cancel"
			back.pressed = true
			PauseMenu._unhandled_input(back)
			check(get_tree().paused and PauseMenu._menu.has_focus() and current_path() == DREAM,
					"back cancels leaving the dream without resuming play")
			PauseMenu.close()
			dream._on_reached_forest()

	check(await wait_scene(EPILOGUE), "after Act III comes the epilogue", current_path())
	check(GameState.finished and GameState.reached == GameState.ACTS.size(), "the game is marked finished")
	var ep := get_tree().current_scene
	ep.show_summary()
	ep._to_menu.pressed.emit()
	check(await wait_scene(MENU), "the epilogue returns to the menu")
	menu = get_tree().current_scene
	check(menu.continue_button.visible and menu.continue_button.text.contains("Акт III"),
			"«Продолжить» now leads to Act III", menu.continue_button.text)
	var open := true
	for b in menu.act_buttons:
		open = open and not b.disabled
	check(open, "every act can be chosen after the game")

	# From an act back to the menu through the pause.
	menu.start_act(1)
	check(await wait_scene(GameState.ACTS[1].scene), "an act chosen from the menu loads")
	PauseMenu.open()
	PauseMenu._menu.pressed.emit()
	check(PauseMenu._confirm.visible and get_tree().paused and not PauseMenu._accept.has_focus()
			and not PauseMenu._warning.text.contains("Акт II"), "menu warns about lost progress before leaving")
	PauseMenu._accept.pressed.emit()
	check(await wait_scene(MENU), "«Главное меню» from the pause")
	check(not get_tree().paused and not PauseMenu.is_open, "the menu is not paused")
	GameState.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_flow.json"))

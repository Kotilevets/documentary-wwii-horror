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
const EPILOGUE_SCRIPT := preload("res://src/scenes/epilogue/epilogue.gd")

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


func _practice_check(level: LevelBase) -> void:
	var practice := PauseMenu._practice
	var air := level.player.breath.air
	var phase := PanicSystem.beat_phase
	var previous := GameState.run.duplicate(true)
	var saved := FileAccess.get_file_as_string(GameState.save_path)
	GameState.settings["act1_hints"] = false
	PauseMenu.open()
	PauseMenu._practice_button.pressed.emit()
	check(practice.is_visible_in_tree() and get_tree().paused and practice._back.has_focus(),
			"practice is optional even with the HUD off")
	var period := 60.0 / PanicSystem.REST_BPM
	practice._wait_up = true
	practice.step(0.0, true)
	practice.step(0.0, false)
	check(practice._hits == 0 and practice._feedback.is_empty(), "opening with the key down cannot earn a breath")
	practice.step(0.0, true)
	practice.step(period * 0.3, false)
	check(practice._hits == 0 and practice._feedback.contains("Поздно"), "late release gets a specific cue")
	practice.step(0.0, true)
	practice.step(period * 0.4, false)
	check(practice._hits == 0 and practice._feedback.contains("Рано"), "early release gets a different cue")
	practice.step(0.0, true)
	practice.step(period * 0.25, false)
	practice.step(0.0, true)
	practice.step(period * 0.1, false)
	check(practice._hits == 1, "two releases around one beat count once")
	for i in 2:
		practice.step(period * 0.5, true)
		practice.step(period * 0.5, false)
	check(practice._hits == 3, "three separate quiet breaths complete the exercise")
	var back := InputEventAction.new()
	back.action = "ui_cancel"
	back.pressed = true
	PauseMenu._unhandled_input(back)
	check(PauseMenu._practice_button.has_focus() and not practice.visible and get_tree().paused,
			"back returns to the paused list with focus")
	PauseMenu._practice_button.pressed.emit()
	check(practice._hits == 0 and not practice._held, "fresh practice has no previous attempt")
	practice._back.pressed.emit()
	check(GameState.run == previous and FileAccess.get_file_as_string(GameState.save_path) == saved
			and phase == PanicSystem.beat_phase and air == level.player.breath.air,
			"rehearsal leaves the real heartbeat, air, checkpoint and progress file alone")
	PauseMenu.close()
	GameState.settings["act1_hints"] = true


func _profile_checks() -> void:
	var house := str(GameState.ACTS[0].scene)
	var road := str(GameState.ACTS[1].scene)
	var post := str(GameState.ACTS[2].scene)
	var order := "act1_kommandantur_order"
	var doc := "act2_arbeitsamt_summons"
	var old := {"version": 2, "reached": 2, "last_act": 1, "archive": [order, doc],
			"run": {"scene": road, "schema": 1, "checkpoint": {"index": 1, "marker": "Field",
					"hunger": 0.6, "bleeding": true, "bled_for": 7.0, "documents": [doc]}}}
	var f := FileAccess.open(GameState.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	GameState.load_progress()
	check(GameState.has_resumable_run() and GameState.continue_title().contains("поле")
			and not GameState.has_checkpoint(0) and not GameState.has_checkpoint(2)
			and GameState.archive_bookmark.is_empty() and not GameState.archive_by_date,
			"an existing v2 save retains its exact checkpoint and starts with an unmarked album")
	GameState.save_archive_view(doc, true, 1)
	GameState.act_reached(post)
	GameState.save_run(post, 1, {"index": -1, "marker": "Garrison"},
			{"stage": "GARRISON", "pass": "pass_c", "scouted": ["Trucks"]}, {"keys": ["probe"]})
	GameState.act_reached(house)
	GameState.save_run(house, 1, {"index": -1, "marker": ""}, {"beat": "ESCAPE"}, {})
	GameState.load_progress()
	check(GameState.archive == [order, doc] and GameState.archive_bookmark == doc
			and GameState.archive_by_date and GameState.archive_tab == 1, "bookmark, source tab and order survive a restart")
	check(GameState.has_resumable_run() and GameState.last_act == 0
			and GameState.checkpoint_title(0).contains("после обыска")
			and GameState.checkpoint_title(1).contains("поле")
			and GameState.checkpoint_title(2).contains("гарнизон"), "three independent act checkpoints survive a restart")
	var restored := GameState._checkpoint_for(1)
	var scout := GameState._checkpoint_for(2)
	check(restored.checkpoint.bleeding and restored.checkpoint.documents == [doc]
			and is_equal_approx(restored.checkpoint.hunger, 0.6) and is_equal_approx(restored.checkpoint.bled_for, 7.0)
			and scout.story.scouted == ["Trucks"] and scout.echo["keys"] == ["probe"]
			and not scout.checkpoint.bleeding, "wounds, documents, scouting and echoes stay in their own act")
	var damaged: Dictionary = GameState.read_progress(GameState.save_path)
	damaged.other_runs[road].checkpoint.marker = "Released"
	damaged.other_runs[house] = scout
	damaged.other_runs["../invalid"] = scout
	damaged.album = {"bookmark": "ref_chgk", "by_date": 17, "tab": 2}
	damaged.archive.append("ref_chgk")
	var clean := GameState.sanitize(damaged, [])
	check(clean.run.scene == house and clean.other_runs.keys() == [post] and clean.album.bookmark == ""
			and not clean.album.by_date and clean.album.tab == 0, "one bad slot or reference cannot corrupt the rest")
	damaged.other_runs[road] = scout
	damaged.album = {"bookmark": order, "by_date": true, "tab": -1}
	clean = GameState.sanitize(damaged, [])
	check(not clean.other_runs.has(road) and clean.album.bookmark == order and clean.album.tab == 0,
			"reject a mismatched scene and never select a negative tab")
	var unchanged := FileAccess.get_file_as_string(GameState.save_path)
	check(GameState.resume_checkpoint(-1) == ERR_DOES_NOT_EXIST and GameState.has_resumable_run()
			and FileAccess.get_file_as_string(GameState.save_path) == unchanged, "invalid resume cannot drop the active slot")
	GameState.start_fresh(2)
	GameState.act_started(post)
	GameState.load_progress()
	check(GameState.has_checkpoint(0) and GameState.has_checkpoint(1) and not GameState.has_checkpoint(2)
			and not GameState.has_resumable_run() and GameState.archive_bookmark == doc,
			"a fresh start only replaces the selected act and keeps the reader's place")
	GameState.start_fresh(0)
	GameState.act_started(house)
	GameState.save_run(house, 1, {"index": -1, "marker": ""}, {"beat": "ESCAPE", "saw_return": true}, {})
	GameState.carry_forward(0, [order], {"saw_return": true})
	GameState.act_reached(road)
	GameState.load_progress()
	check(GameState.at_entrance and GameState.has_checkpoint(1) and GameState.memories.has(order)
			and GameState.memories.has(GameState.RETURN_SEEN) and not GameState.memories.has(doc)
			and not GameState.continue_title().contains("поле"),
			"Continue from the dream keeps the village account apart from an older field save")
	GameState.start_fresh(2)
	GameState.act_started(post)
	GameState.load_progress()
	check(GameState.has_entrance(1) and GameState.memories.is_empty() and not GameState.at_entrance,
			"a detour cannot erase the start of the road or borrow its memories")
	GameState.resume_entrance(1)
	GameState.act_started(road)
	GameState.save_run(road, 1, {"index": 1, "marker": "Field"}, {}, {})
	GameState.carry_forward(1, [doc], {"saw_crossroads": true, "saw_toy": true})
	GameState.act_reached(post)
	GameState.save_run(post, 1, {"index": -1, "marker": "Garrison"},
			{"stage": "GARRISON", "pass": "pass_c", "scouted": ["Trucks"]}, {})
	GameState.load_progress()
	check(GameState.memories.size() == 5 and GameState.memories.has(GameState.CROSSROADS_SEEN)
			and GameState.memories.has(GameState.TOY_SEEN)
			and GameState.memories.has(doc) and GameState._checkpoint_for(0).story.saw_return
			and GameState._checkpoint_for(1).memories.size() == 2 and not GameState.has_entrance(1)
			and not GameState.has_entrance(2), "each completed act carries only its own prior memories")
	var broken := GameState.run.duplicate(true)
	broken.story["pass"] = "pass_d"
	check(GameState.sanitize({"run": broken}, []).run.is_empty(), "a rejected pass cannot restore a garrison checkpoint")
	check(GameState._clean_memories([order, order, "bad", 1, doc, GameState.CROSSROADS_SEEN, GameState.TOY_SEEN], 1) == [order],
			"road saves reject duplicates, bad ids and memories of later events")
	var legacy := GameState.read_progress(GameState.save_path) as Dictionary
	legacy.finished = true
	legacy.erase("epilogue")
	check(GameState.sanitize(legacy, []).epilogue.is_empty(), "a legacy completion has no guessed ending")
	_interview_checks(legacy.duplicate(true))
	for malformed in [null, 1, [], {"album": [], "memories": [], "scouted": "bad"},
			{"album": [], "memories": [order], "scouted": []},
			{"album": [], "memories": [], "scouted": ["Trucks", "Trucks"]},
			{"album": [], "memories": [], "scouted": ["unknown"]}]:
		legacy.epilogue = malformed
		clean = GameState.sanitize(legacy, [])
		check(clean.epilogue.is_empty() and clean.finished and clean.run.scene == post,
				"an invalid ending cannot replace a checkpoint or introduce false memories")
	GameState.memories.clear()
	GameState.game_finished([])
	GameState._on_document_collected("act1_registration_notice")
	GameState.load_progress()
	check(not GameState.last_epilogue.is_empty() and GameState.last_epilogue.album.is_empty(),
			"a later discovery cannot turn the original empty ending into a different page")
	GameState.reset()
	GameState.save()


func _interview_checks(profile: Dictionary) -> void:
	var original := {"memories": [], "scouted": ["Trucks"], "album": []}
	profile.epilogue = original.duplicate(true)
	profile.run.story.interview = "portrait"
	var clean := GameState.sanitize(profile, [])
	check(not clean.run.story.has("interview") and clean.epilogue == original,
			"neither the garrison nor a legacy ending can invent an interview")
	profile.run.story.stage = "RELEASED"
	profile.run.checkpoint.marker = "Released"
	profile.run.story.erase("interview")
	clean = GameState.sanitize(profile, [])
	check(clean.run.story.stage == "RELEASED" and not clean.run.story.has("interview"),
			"an old release checkpoint still opens without an office memory")
	for malformed in [1, null, ["kettle"], "unwritten"]:
		profile.run.story.interview = malformed
		profile.epilogue.interview = malformed
		clean = GameState.sanitize(profile, [])
		check(clean.run.story.stage == "RELEASED" and not clean.run.story.has("interview")
				and clean.epilogue == original, "a bad optional detail leaves the original account intact")
	var pages := {}
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EPILOGUE_SCRIPT.DATA_PATH))
	for note in ["corrected", "quiet", "typewriter", "portrait", "kettle"]:
		profile.run.story.interview = note
		profile.epilogue.interview = note
		clean = GameState.sanitize(profile, [])
		var lines := EPILOGUE_SCRIPT.testimony(source, [], [], [], note)
		check(clean.run.story.get("interview") == note and clean.epilogue.get("interview") == note
				and lines.size() == 4 and lines[1] == source.interview.get(note) and not lines[1].is_empty(),
				"the release and saved ending retain a single office detail: " + note)
		pages[lines[1]] = true
	check(pages.size() == 5, "five distinct memories of the office")


func _run() -> void:
	GameState.save_path = "user://test_flow.json"
	GameState.reset()
	_profile_checks()
	Engine.time_scale = 6.0
	get_tree().change_scene_to_file(MENU)
	check(await wait_scene(MENU), "the main menu opens")
	var menu := get_tree().current_scene
	check(not menu.continue_button.visible, "a first start offers no «Продолжить»")
	check(not menu.epilogue_button.visible, "a new profile has no epilogue to reread")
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
			check(GameState.run.is_empty() and GameState.has_checkpoint(1),
					"Act III starts fresh while the road checkpoint remains available")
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
		if i == 0:
			_practice_check(level)
			Inventory.documents.append("act1_kommandantur_order")
			GameState._on_document_collected("act1_kommandantur_order")
			level.set("saw_return", true)
		if i == 1:
			check(GameState.memories.has(GameState.RETURN_SEEN), "the village memory survives the dream")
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
				var current := GameState.run.duplicate(true)
				var checkpoint := LevelBase._checkpoint.duplicate(true)
				PauseMenu.open()
				check(PauseMenu._status.is_visible_in_tree() and PauseMenu._status.text.contains("поле"),
						"pause names the current checkpoint")
				for restart in [true, false]:
					var choice := PauseMenu._restart if restart else PauseMenu._menu
					choice.pressed.emit()
					PauseMenu._finish_transition(ERR_CANT_OPEN, restart)
					check(get_tree().paused and choice.has_focus() and PauseMenu._notice.is_visible_in_tree()
							and GameState.run == current and LevelBase._checkpoint == checkpoint,
							"failed transition preserves the pause and both copies of the checkpoint (%s)" % restart)
				PauseMenu.close()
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
				check(GameState.memories.has(GameState.RETURN_SEEN) and GameState.memories.size() == 2,
						"pause restart and disk resume retain the preceding act")
				check(level._ground_last.distance_to(field_at) < 1.5 and (level._ground_prev == Vector3.INF
						or level._ground_prev.distance_to(field_at) < 1.5), "fall recovery follows the restored checkpoint")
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
				await _skip_forest()
				check(await wait_scene(path), "confirming the same act starts it afresh")
				level = get_tree().current_scene as LevelBase
				check(not level.resumed and level.checkpoint_index == -1 and GameState.run.is_empty(),
						"choosing an act clears the checkpoint")
				check(GameState.memories.is_empty() and GameState.archive.has("act1_kommandantur_order"),
						"choosing an act keeps only the permanent album")
		# The act's ending leads to the next scene by itself.
		if i == 1:
			# Paused on the end card, the next scene waits for the game to go on
			# (until 20.11.2026 its 5 s ran under the pause menu).
			level.save_checkpoint(1)
			var card := [false]
			level.slice_finished.connect(func() -> void: card[0] = true)
			var sight := level.get_node("Layout/Gallows/Sight") as DreadSight
			sight.seen = true
			level.set("saw_toy", true)
			level._on_reached_forest()
			sight.seen = false  # only the state at the instant of finishing counts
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
			check(await wait_scene(GameState.APPROACH),"the guard leads to the forest camp")
			var arrival := get_tree().current_scene
			arrival._activate(0)
			arrival._back()
			arrival._activate(4)
			check(arrival.mode=="confirm" and arrival.card_text().contains("гарнизон"),"confirm handoff to 14 October")
			arrival._activate(1)
		else:
			if i == 2:
				level._debug_arg("garrison", "")
				level.call("_on_scouted", level.get_node("Scout/Trucks"))
				level.call("_begin_interrogation", 0.15, true)
				var it := level.get_node("Interrogation") as Interrogation
				var kettle := level.get_node("OfficeScene/Details/Kettle") as GazeTarget
				kettle.done = true
				kettle.fixed.emit(kettle)
				for choice in [0, 1, 2, 0, 1]:
					it._next_question()
					it.answer(choice)
				check(not level._story_state().has("interview") and not GameState.run.story.has("interview"),
						"a live interrogation cannot commit testimony early")
				it._release()
				var previous_id := level.get_instance_id()
				GameState.load_progress()
				check(GameState.run.story.get("interview") == "kettle" and GameState.last_interview.is_empty(),
						"only the release checkpoint owns the interview before the act ends")
				check(GameState.resume_checkpoint(2) == OK, "the release checkpoint opens")
				check(await wait_scene(path, 20.0, previous_id), "reloading at the gate after release")
				level = get_tree().current_scene as LevelBase
				check(level.resumed and level.get("interview_note") == "kettle" and not level.player.is_seated,
						"the gate restores the office detail without replaying the interview")
			level._on_reached_forest()
		if i == 0:
			check(await wait_scene(DREAM), "after the village comes the night (the dream)", current_path())
			var dream := get_tree().current_scene as LevelBase
			check(dream.is_in_group("levels") and GameState.reached == 2 and GameState.last_act == 1,
					"the dream opens Act II for «Продолжить»", [GameState.reached, GameState.last_act])
			PauseMenu.open()
			check(not PauseMenu._practice_button.visible and not PauseMenu._status.visible,
					"the interlude does not pretend to have a checkpoint or a practice round")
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
			await _skip_forest()

	check(await wait_scene(EPILOGUE), "after Act III comes the epilogue", current_path())
	check(GameState.finished and GameState.reached == GameState.ACTS.size(), "the game is marked finished")
	var ep := get_tree().current_scene
	var completed_pages: Array = ep._pages.duplicate()
	check(ep.lines.size() > 3 and ep.lines[3] == ep.data.interview.kettle and ep.lines.count(ep.data.interview.kettle) == 1
			and GameState.last_epilogue.get("interview") == "kettle" and GameState.last_interview.is_empty(),
			"after the road, one detail from the office is filed with the ending")
	check(ep.lines.has(ep.data.crossroads) and ep.lines.has(ep.data.window_toy) and not ep.lines.has(ep.data.cellar)
			and ep.lines.front() == ep.data.reports.Trucks and ep.lines.back() == ep.data.past_archive,
			"the live ending remembers only this road, this report and the old album notice")
	check(ep._table != null and ep._table.current() == "Trucks" and ep._table.remaining.size() == 1
			and not ep._table.place("Drums") and ep._table.place("Trucks"),
			"the table sees only the real report even after the completed run is cleared")
	ep._table.take_cup()
	ep._table.finish()
	check(ep._table == null and ep._story.is_running(), "the cup leads to the written memories")
	ep.show_summary()
	var last_save := FileAccess.get_file_as_string(GameState.save_path)
	ep._reread.pressed.emit()
	for page in ep._pages.size():
		check(ep._advance.has_focus() and ep._line.text == ep._pages[page] and ep._line.visible
				and not ep._summary.visible, "the ending can be read one page at a time (%d)" % page)
		ep._advance.pressed.emit()
	check(ep._summary.visible and ep._reread.has_focus() and not ep._line.visible
			and last_save == FileAccess.get_file_as_string(GameState.save_path),
			"closing the last page returns to the summary without a new save")
	ep._to_menu.pressed.emit()
	check(await wait_scene(MENU), "the epilogue returns to the menu")
	menu = get_tree().current_scene
	check(menu.continue_button.visible and menu.continue_button.text.contains("Акт III"),
			"«Продолжить» now leads to Act III", menu.continue_button.text)
	var open := true
	for b in menu.act_buttons:
		open = open and not b.disabled
	check(open, "every act can be chosen after the game")

	# Come back from the final act without replacing its progress or replaying the road.
	menu._show(menu._acts)
	var field_button := menu.checkpoint_buttons[1] as Button
	check(field_button.is_visible_in_tree() and field_button.text.contains("поле"),
			"the Acts menu still offers the checkpoint from the road")
	field_button.pressed.emit()
	check(await wait_scene(GameState.ACTS[1].scene), "an earlier checkpoint opens across acts")
	var returned := get_tree().current_scene as LevelBase
	check(returned.resumed and returned.checkpoint_index == 1 and GameState.last_act == 1
			and GameState.has_resumable_run() and GameState.finished, "returning to the field preserves the ending")
	GameState._on_document_collected("act1_registration_notice")
	GameState.load_progress()
	PauseMenu.open()
	PauseMenu.to_main_menu()
	check(await wait_scene(MENU), "back to the menu from a different act's checkpoint")
	menu = get_tree().current_scene
	var before_read := FileAccess.get_file_as_string(GameState.save_path)
	var active := GameState.run.duplicate(true)
	var prior := GameState.memories.duplicate()
	check(menu.epilogue_button.is_visible_in_tree() and menu.get_global_rect().encloses(menu._main.get_global_rect())
			and not menu._main.get_global_rect().intersects(menu._save_notice.get_global_rect()),
			"the replay button fits the completed menu above save warnings")
	menu.epilogue_button.pressed.emit()
	var reader := menu._replay as Control
	check(reader != null and not menu._main.visible and reader._pages == completed_pages,
			"reopening after a restart uses the completed account and its original album")
	if reader != null:
		reader._table_button.pressed.emit()
		check(reader._table != null and reader._table.current() == "Trucks" and not reader._advance.visible,
				"the saved report is available from the reader after resuming another act")
		reader._table.finish()
		check(reader._page == 0 and reader._advance.has_focus() and reader._table == null
				and before_read == FileAccess.get_file_as_string(GameState.save_path),
				"returning from the table restores the page, focus and original file")
		for i in completed_pages.size():
			check(reader._line.text == completed_pages[i] and reader._advance.has_focus(),
					"the saved ending keeps page %d and the controller focus" % i)
			reader._advance.pressed.emit()
		await get_tree().process_frame
		menu.epilogue_button.pressed.emit()
		var leave := InputEventAction.new()
		leave.action = &"ui_cancel"
		leave.pressed = true
		menu._replay._unhandled_input(leave)
		check(menu._replay == null and menu.epilogue_button.has_focus() and menu._main.visible
				and GameState.run == active and GameState.memories == prior and GameState.last_act == 1
				and before_read == FileAccess.get_file_as_string(GameState.save_path),
				"finishing or cancelling the reader keeps the active field save unchanged")

	# From an act back to the menu through the pause.
	menu.start_act(1)
	await _skip_forest()
	check(await wait_scene(GameState.ACTS[1].scene), "an act chosen from the menu loads")
	var road := get_tree().current_scene as LevelBase
	check(road.retry_note.is_empty(), "a manual start has no message from an earlier attempt")
	var old_road := road.get_instance_id()
	road.save_checkpoint(1)
	var saved_road := GameState.run.duplicate(true)
	road._on_mine(null)
	check(await wait_scene(GameState.ACTS[1].scene, 20.0, old_road),
			"the mine cut returns to a new instance of the road")
	road = get_tree().current_scene as LevelBase
	PauseMenu.open()
	check(road.resumed and road.checkpoint_index == 1 and PauseMenu._retry.is_visible_in_tree()
			and PauseMenu._retry.text.contains("растяжка") and GameState.run == saved_road,
			"the retry advice arrives on the restored road without changing the saved field")
	PauseMenu._restart.pressed.emit()
	PauseMenu._accept.pressed.emit()
	check(await wait_scene(GameState.ACTS[1].scene, 20.0, road.get_instance_id()),
			"the player may still restart after a mine")
	check(get_tree().current_scene.retry_note.is_empty(), "a restart never carries over the previous retry advice")
	PauseMenu.open()
	PauseMenu._menu.pressed.emit()
	check(PauseMenu._confirm.visible and get_tree().paused and not PauseMenu._accept.has_focus()
			and not PauseMenu._warning.text.contains("Акт II"), "menu warns about lost progress before leaving")
	PauseMenu._accept.pressed.emit()
	check(await wait_scene(MENU), "«Главное меню» from the pause")
	check(not get_tree().paused and not PauseMenu.is_open, "the menu is not paused")
	GameState.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_flow.json"))


func _skip_forest() -> void:
	var arrived := await wait_scene(GameState.FOREST_ROAD)
	check(arrived, "new Act II opens at the burnt school",current_path())
	if not arrived:
		return
	var h := get_tree().current_scene
	h._activate(0)
	h._back()
	h._activate(4)
	check(h.mode=="confirm" and h.card_text().contains("минному"),"skip requires a second action")
	h._activate(1)

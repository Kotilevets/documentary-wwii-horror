extends Node
## Exercise disk resume and the separate in-memory capture/retry path.
## Run with godot --headless --path . res://tools/check_release.tscn
const ACT := preload("res://src/scenes/act3_garrison/act3_garrison.tscn")
var failures := 0
var passes := 0


func _ready() -> void:
	GameState.save_path = "user://test-release.json"
	GameState.reset()
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures += 1
	print("PASS " if ok else "FAIL ", label)


func _enter() -> Node3D:
	var level := ACT.instantiate()
	level.play_intro = false
	add_child(level)
	return level


func _resume_disk() -> Node3D:
	LevelBase._checkpoint = {}
	LevelBase._resume_after_intro = false
	GameState.load_progress()
	_check(GameState.prepare_resume() == ACT.resource_path, "release checkpoint survives disk round trip")
	return _enter()


func _at_gate(level: Node3D, context: String) -> void:
	var boy := level.get_node("Player") as Player
	var gate := level.get_node("Spawns/Released") as Node3D
	_check(level.resumed and level.stage == level.Stage.RELEASED and not level.interrogation.running
			and not boy.is_seated and not boy.seized and not boy.collision.disabled
			and boy.global_transform.is_equal_approx(gate.global_transform), context + ": standing outside the gate")
	_check(level.fade.modulate.a > 0.99 and Stealth.cover and not Stealth.exposed()
			and not Stealth.staring, context + ": fade from black under cover")
	_check(level.scouted == ["Trucks"] and GameState.memories == [GameState.RETURN_SEEN]
			and Inventory.has_item("forged_pass") and level.layout.barrier_open, context + ": evidence and pass intact")
	PanicSystem.level = 1.0
	var guard := level.get_node("ExitGuard") as Enemy
	_check(level.interrogation.is_revealed and is_zero_approx(Perception.illusion_factor)
			and guard.visual.get_node("Helmet").visible, context + ": full panic cannot undo the reveal")


## Drive a seated player through the actual question queue without waiting for
## scene timers. Each run starts in its own office, as on a real retry.
func _route(pass_id: String, choices: Array, extra: String, note: String) -> void:
	GameState.start_fresh(2)
	var level := _enter()
	if not pass_id.is_empty():
		level._on_pass_chosen(pass_id)
	level._begin_interrogation(0.1, false)
	var it := level.get_node("Interrogation") as Interrogation
	var base := it.data.duplicate(true)
	var ids: Array[String] = []
	for pick in choices:
		it._next_question()
		if not it.accepting_answers():
			break
		var question: Dictionary = it.questions()[it.q_index]
		ids.append(question.id)
		if question.id == "q_pass":
			var flaw: String = {"pass_a": "stamp", "pass_b": "date", "pass_d": "route"}.get(pass_id, "")
			_check(question.text == question.flaws.get(flaw, base.questions[2].text), "the question names the actual flaw")
		if question.id == "q_again" and choices.front() != 0:
			_check(question.text == (it.data.variants.village.text if choices.front() == 1 else question.unanswered_text),
					"the return question quotes only a village that was spoken")
		var before := it.suspicion
		it.answer(3)
		_check(it.accepting_answers(), "an out of range choice cannot spend the question")
		if pick == -1:
			it._process(it.time_left + 0.1)
		else:
			it.answer(pick)
		it.answer(0)
		_check(it.outcomes.size() == ids.size(), "a second press cannot submit the next answer")
		if it.outcomes.back() == "amended":
			_check(is_equal_approx(before, it.suspicion), "correcting the record neither erases nor repeats the penalty")
		if question.id == "q_missing" or (question.id == "q_pass" and not it.pass_valid):
			var penalty := 0.1 if question.id == "q_pass" else -0.05
			_check(is_equal_approx(it.suspicion, clampf(before + penalty, 0, 1)), "no forged-paper penalty for a missing pass")
	_check(ids.size() == choices.size() and ids.size() <= 6 and ids.back() == "q_again"
			and (extra.is_empty() or ids.has(extra)) and it.data == base, "branch stays local to the interview " + str(ids))
	_check(it.testimony_id() == note and it.suspicion < 1.0, "testimony matches " + str(it.outcomes))
	if note == "corrected":
		_check(it.outcomes.count("amended") == 1, "only an explicit correction repairs the statement")
	if pass_id == "":
		_check(not ids.has("q_pass") and not it.claims.has("pass_from"), "no paper was produced or discussed")
	it._release()
	_check(level.interview_note == note, "release hands the interview to the act")
	level.free()


func _run() -> void:
	_route("pass_c", [0, 0, 2, 2, 0, 1], "q_work", "corrected")
	_route("pass_c", [0, 2, 0, 1, 0, 1], "q_walk", "corrected")
	_route("pass_c", [0, 1, 1, 1, 0, 1], "q_paper", "corrected")
	_route("pass_a", [1, 1, 2, 0, 1], "", "corrected")
	_route("pass_b", [0, 1, 2, 0, 1], "", "")
	_route("pass_d", [0, 1, 2, 0, 1], "", "")
	_route("", [2, 1, 0, 0, 1], "q_missing", "quiet")
	_route("pass_c", [-1, 1, 2, 0, 1], "", "quiet")
	_route("pass_c", [1, 1, 2, 0, 0], "", "")
	GameState.start_fresh(2)
	GameState.memories.assign([GameState.RETURN_SEEN])
	var level := _enter()
	level._on_pass_chosen("pass_c")
	level._checkpoint_verdict()
	level._on_scouted(level.get_node("Scout/Trucks"))
	level._detain(0.15)
	level._on_scouted(level.get_node("Scout/Drums"))
	_check(level.scouted == ["Trucks"], "the detention fade cannot add a sighting")
	level._begin_interrogation(0.15, true)
	# Save at the release signal, before the live scene's stand-up tween.
	level.interrogation.is_revealed = true
	level.interrogation._release()
	_check(level.interview_note.is_empty(), "a skipped interview cannot invent a memory")
	level.free()
	level = _resume_disk()
	_at_gate(level, "disk")
	level._on_caught(level.get_node("ExitGuard"))
	_check(LevelBase._resume_after_intro, "a second arrest requests the released checkpoint")
	# Replace the level as reload_current_scene would when the cut ends.
	level.free()
	level = _enter()
	_at_gate(level, "retry")
	await get_tree().create_timer(1.8).timeout
	_check(level.fade.modulate.a < 0.01 and not level.player.is_seated, "the release fade ends once")
	level.free()

	GameState.start_fresh(2)
	level = _enter()
	level._begin_interrogation(0.6, true)
	level.interrogation._fail()
	level.free()
	level = _enter()
	_check(level.interrogation.running and level.player.is_seated and not level.interrogation.pass_valid
			and is_equal_approx(level.interrogation.suspicion, 0.6), "failed interview without a pass retries in the office")
	level.interrogation._release()
	level.free()
	GameState.run.story.scouted = ["Drums"]
	GameState.run.story.revealed = "true"
	GameState.save()
	level = _resume_disk()
	_check(level.stage == level.Stage.RELEASED and level.scouted.is_empty() and not level.layout.barrier_open
			and not Inventory.has_item("forged_pass"), "release without papers cannot invent a visit inside")
	_check(not level.interrogation.is_revealed and is_equal_approx(Perception.illusion_factor, 0.5),
			"an invalid reveal flag cannot uncover the investigator")
	level.free()
	await _retry_checks()
	# One-shots belong to the current scene. Wait for deferred additions
	# from the last physics tick before releasing their playback.
	await get_tree().physics_frame
	for source in find_children("*", "AudioStreamPlayer3D", true, false):
		source.stop()
		source.queue_free()
	await get_tree().create_timer(0.8, true, false, true).timeout
	print(passes, " passed, ", failures, " failed")
	get_tree().quit(1 if failures else 0)


## Stay under the root across real automatic reloads, like flow_runner.
## Replacing the level by hand would skip SceneTree.scene_changed entirely.
func _retry_checks() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	GameState.start_fresh(2)
	if tree.change_scene_to_packed(ACT) != OK:
		_check(false, "load an office for the automatic retry")
		return
	await tree.scene_changed
	var level := tree.current_scene as Node3D
	level._on_pass_chosen("pass_a")
	level._begin_interrogation(0.45, true)
	var saved := GameState.run.duplicate(true)
	var speed := Engine.time_scale
	Engine.time_scale = 6.0
	for route in [
			[[1, 2], "contradiction", ""],
			[[1, 2], "contradiction", "Вспомнить разговор"],
			[[1, 1, -1], "timeout", "Время вышло"],
			[[1, 1, 0], "silence", "Молчание"],
			[[1, 1, 1], "suspicious", "насторожил"]]:
		var enabled: bool = route[2] != ""
		GameState.settings["act1_hints"] = enabled
		var it := level.get_node("Interrogation") as Interrogation
		for pick in route[0]:
			if not it.accepting_answers():
				it._next_question()
			if pick == -1:
				it._process(it.time_left + 0.1)
			else:
				it.answer(pick)
		_check(it.suspicion >= 1.0 and it.outcomes.back() == route[1], "final answer is " + route[1])
		var previous := level.get_instance_id()
		it._fail()
		_check(level.retry_note.is_empty(), "a failure clears any earlier note during the cut")
		var start := Time.get_ticks_msec()
		while Time.get_ticks_msec() - start < 12000:
			await tree.process_frame
			level = tree.current_scene as Node3D
			if level != null and level.get_instance_id() != previous and level.is_node_ready():
				break
		if level == null or level.get_instance_id() == previous:
			_check(false, "retry reaches another instance of the office")
			break
		PauseMenu.open()
		var label := PauseMenu._retry
		_check(level.resumed and level.interrogation.running and level.chosen_pass == "pass_a"
				and is_equal_approx(level.interrogation.suspicion, 0.45) and GameState.run == saved,
				"the retry restores the original suspicion and leaves the checkpoint intact")
		if enabled:
			_check(label.is_visible_in_tree() and label.text.contains(route[2])
					and label.get_combined_minimum_size().x <= 1600.0, "pause explains " + route[1])
			GameState.settings["act1_hints"] = false
			PauseMenu._show_list()
			_check(not label.visible and label.text.is_empty(), "disabled hints hide the office note")
			GameState.settings["act1_hints"] = true
		else:
			_check(level.retry_note.is_empty() and not label.visible, "disabled hints cannot queue a retry note")
		PauseMenu.close()
	Engine.time_scale = speed
	GameState.settings["act1_hints"] = true
	if level != null and level.interrogation.running:
		var office := level.get_node("Interrogation") as Interrogation
		for pick in [0, 1, 2, 0, 1]:
			if not office.accepting_answers():
				office._next_question()
			office.answer(pick)
		office._next_question()
		_check(level.stage == level.Stage.RELEASED and level.retry_note.is_empty(),
				"a successful interview clears the note before leaving the office")
	tree.unload_current_scene()
	await tree.process_frame
	tree.current_scene = self
	level = _resume_disk()
	_check(level.retry_note.is_empty(), "Continue has no previous retry note")
	level.free()
	GameState.start_fresh(2)
	level = _enter()
	_check(level.stage == level.Stage.DUGOUT and level.retry_note.is_empty(), "a new game starts without an office note")
	level.free()

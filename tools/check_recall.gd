extends Node
## Exercise visibility, timer changes and recall with an actual Act III player.
## godot --headless --path . res://tools/check_recall.tscn
const ACT := preload("res://src/scenes/act3_garrison/act3_garrison.tscn")
var passed := 0
var failed := 0


func _ready() -> void:
	GameState.save_path = "user://recall-check.json"
	GameState.reset()
	GameState.apply_settings()
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("PASS " if ok else "FAIL ", what)


func _aim(camera: Camera3D, eye: Vector3, target: GazeTarget, offset := Vector3.ZERO) -> bool:
	camera.global_position = eye
	camera.look_at(target.global_position + offset)
	return Gaze.looks_at(camera, target.global_position, target.radius, target.max_distance, target.surface_group)


func _sight(level: LevelBase) -> void:
	var probe := Camera3D.new()
	level.add_child(probe)
	var trucks := level.get_node("Scout/Trucks") as GazeTarget
	var drums := level.get_node("Scout/Drums") as GazeTarget
	var eye := Vector3(0, 1.55, -78)
	_check(_aim(probe, eye, trucks) and not Gaze.looks_at(probe, trucks.global_position, trucks.radius, trucks.max_distance),
			"a truck cab is part of the target even when it hides the centre")
	_check(_aim(probe, Vector3(3, 1.55, -72.5), trucks), "the previous clear line of sight still works")
	_check(not _aim(probe, eye, trucks, Vector3(0, 3, 0)), "looking above the cab is not looking at it")
	_check(not _aim(probe, Vector3(10, 1.55, -87), trucks), "a shed blocks the trucks")
	_check(not _aim(probe, Vector3(0, 1.55, -75.9231), trucks), "a post in front of the cab still blocks it")
	_check(not _aim(probe, Vector3(-12, 1.55, -78), trucks), "a distant cab grants no extra reach")
	_check(_aim(probe, Vector3(9.6, 1.55, -70.8), drums), "a visible first drum counts from outside the gate")
	_check(not _aim(probe, Vector3(10, 1.55, -79.0), drums), "the shed blocks the drums")
	probe.free()


func _texts() -> Array[String]:
	var result: Array[String] = []
	for label in PauseMenu._recall._content.get_children():
		result.append(label.text)
	return result


func _fits(rows: int) -> bool:
	var edge := 200.0
	var lines := 0
	for label: Label in PauseMenu._recall._content.get_children():
		if label.position.x<1100 or label.position.y<=200:
			continue
		if label.position.y<edge:
			return false
		edge = label.position.y + label.get_minimum_size().y + 3.0
		lines += 1
	return lines == 2 * rows and edge < 756.0


func _run() -> void:
	var level := ACT.instantiate() as LevelBase
	level.play_intro = false
	add_child(level)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	_sight(level)
	var it := level.get_node("Interrogation") as Interrogation
	var command: Array = level.get("briefing").briefing
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	_check(_texts().has(command[2]) and _texts().count("Пока не разглядел") == 3,
			"before departure all three tasks remain and the spoken briefing can be recalled")
	var notes: Dictionary = level.get("briefing").observations
	_check(not _texts().has(notes.Trucks) and not _texts().has(notes.Drums) and not _texts().has(notes.GunNest)
			and not _texts().has(notes.Radio) and not _texts().has(notes.Seven) and not _texts().has(notes.Dispatch),
			"the bare mission never gives the report away")
	PauseMenu._recall._back.pressed.emit()
	_check(PauseMenu._recall_button.has_focus() and get_tree().paused, "return leaves pause in control")
	PauseMenu.close()
	level.call("_on_pass_chosen", "pass_c")
	it.opening_pause = 30.0
	it.pause_between = 30.0
	level.call("_begin_interrogation", 0.1, true)
	var before := GameState.run.duplicate(true)
	_check(it.recall().is_empty(), "the opening contains no future lines")
	it._next_question()
	it._process(2.0)
	var left := it.time_left
	it.selected = 2
	PauseMenu.open()
	PauseMenu._show_settings()
	PauseMenu._settings.show_comfort()
	var toggle := PauseMenu._settings._comfort.switches.untimed_interview as Button
	toggle.pressed.emit()
	PauseMenu._settings.back()
	PauseMenu._show_list()
	PauseMenu.close()
	it._process(60.0)
	it.answer(-1)
	_check(it.time_left == left and it.accepting_answers() and it.selected == 2 and not it._bar.visible
			and it.outcomes.is_empty(), "untimed mode holds time, input and selection without a timeout")
	GameState.set_setting("act1_hints", false)
	_check(not (it._answers.get_child(0) as Label).text.begins_with("1"), "hints change on the current question")
	GameState.set_setting("act1_hints", true)
	_check((it._answers.get_child(0) as Label).text.begins_with("1"), "the hint returns without advancing")
	it.answer(2)
	_check(it.outcomes == ["silence"] and it.recall()[0].reply == "Я промолчал." and it.suspicion > 0.1,
			"deliberate silence still counts without a timer")
	it._next_question()
	it._process(40.0)
	_check(it.time_left == float(it.questions()[1].time) and not it._bar.visible, "next question stays untimed")
	GameState.set_setting("untimed_interview", false)
	it._process(2.0)
	var saved := it.time_left
	GameState.set_setting("untimed_interview", true)
	it._process(20.0)
	GameState.set_setting("untimed_interview", false)
	_check(it._bar.visible and it.time_left == saved and it.outcomes.size() == 1, "switch back resumes the old clock")
	it._process(saved + 0.1)
	_check(it.outcomes == ["silence", "timeout"] and it.recall()[1].reply == "Я не успел ответить.",
			"running out of time is distinct from choosing silence")
	it._next_question()
	var rows := it.recall()
	_check(rows.size() == 3 and rows.back().reply == "" and rows.back().size() == 2, "pending question has no answer")
	rows[0].reply = "edited"
	_check(it.recall()[0].reply != "edited", "recall is a detached copy")
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	left = it.time_left
	await get_tree().create_timer(0.2, true).timeout
	_check(it.time_left == left and _texts().has(it.questions()[2].text) and not _texts().has(command[2])
			and not _texts().has(it.questions()[2].answers[2].text) and not _texts().has(it.questions()[3].text),
			"pause freezes the question and reveals neither the cover nor any future choice")
	PauseMenu.close()
	_check(GameState.run == before and not PauseMenu._recall.visible and _texts().is_empty(),
			"nothing is written to the checkpoint or left in the menu")
	it.start(0.15, [])
	_check(it.recall().is_empty() and it.outcomes.is_empty(), "a fresh attempt forgets the first interview")
	for pick in [0, 0, 2, 2, 0, 1]:
		it._next_question()
		it.answer(pick)
	rows = it.recall()
	_check(rows.size() == 6 and rows[1].reply == "Работу ищу." and rows[2].question == it.data.variants.work.text
			and rows[2].reply == it.data.variants.work.answers[2].text, "a correction leaves both answers visible")
	it._release()
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	_check(_texts().count("Не разглядел") == 3 and not _texts().has(rows[1].reply), "the gate remembers only scouting")
	PauseMenu.close()
	var after: Dictionary = level._story_state()
	after.scouted = ["Radio", "Radio", "other"]
	level._apply_story_state(after)
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	_check(_texts().count(notes.Radio) == 1 and _texts().count("Не разглядел") == 3
			and level._end_card_text().contains("0 из 3"), "one separate note, still three orders")
	PauseMenu.close()
	after.scouted = ["Seven"]
	level._apply_story_state(after)
	_check(level.scouted.is_empty(), "the number alone cannot restore the link")
	after.heard_seven = true
	after.scouted = ["Radio"]
	var restored := GameState._clean_story(after, [])
	level._apply_story_state(restored)
	var guide := level.get_node("ActGuide/Hints")
	var seven := level.get_node("Seven") as GazeTarget
	var label: String = level.get("briefing").scout_names.Seven
	seven.active = true
	guide._scouting(false)
	_check(level.heard_seven and not seven.done and not guide._detail.contains(label),
			"hearing survives a save without revealing the truck")
	seven.looking = true
	seven.held = 0.5 * seven.dwell
	guide._scouting(false)
	_check(guide._heading.contains("0 из 3") and guide._detail.contains(label)
			and guide._detail.contains("50 %"), "glance at number seven has its own progress")
	seven.looking = false
	after.scouted = ["Seven", "Seven"]
	level._apply_story_state(after)
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	_check(_texts().count(notes.Seven)==1 and not _texts().has(notes.Radio) and seven.done
			and level._end_card_text().contains("0 из 3"), "truck remembered independently of the radio")
	PauseMenu.close()
	after.scouted = ["Seven", "Trucks", "GunNest", "Radio", "Drums"]
	level._apply_story_state(after)
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	await get_tree().process_frame
	_check(_texts().has(notes.Radio) and _texts().has(notes.Seven) and _fits(5)
			and level._end_card_text().contains("3 из 3"), "five clear rows, three orders")
	PauseMenu.close()
	var dispatch := level.get_node("Dispatch") as GazeTarget
	var bag: String = level.get("briefing").scout_names.Dispatch
	after.erase("heard_seven")
	after.scouted = []
	level._apply_story_state(after)
	dispatch.active = true
	guide._scouting(false)
	_check(not guide._detail.contains(bag), "no clue before watching the messenger")
	dispatch.looking = true
	dispatch.held = dispatch.dwell * 0.5
	guide._scouting(false)
	_check(guide._detail.contains(bag) and guide._detail.contains("50 %")
			and not guide._detail.contains("передача"), "the first glance reveals only the bag")
	level.saw_courier = true
	dispatch.active = false
	guide._scouting(false)
	_check(not guide._detail.contains("передача") and not guide._detail.contains(bag),
			"no early handoff prompt outside the observation")
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	_check(not _texts().has(notes.Dispatch) and not level._story_state().scouted.has("Dispatch"),
			"a glimpse of the runner does not identify the recipient")
	PauseMenu.close()
	dispatch.active = true
	dispatch.looking = true
	dispatch.held = dispatch.dwell * 0.75
	guide._scouting(false)
	_check(guide._heading.contains("0 из 3") and guide._detail.contains("передача сумки")
			and guide._detail.contains("75 %"), "second glance has its own progress")
	after.scouted = ["Dispatch", "Dispatch"]
	level._apply_story_state(GameState._clean_story(after, []))
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	_check(_texts().count(notes.Dispatch) == 1 and not _texts().has(notes.Seven)
			and not _texts().has(notes.Radio) and dispatch.done and not level.heard_seven
			and level._end_card_text().contains("0 из 3"), "the handoff alone is a separate observation")
	PauseMenu.close()
	after.heard_seven = true
	after.scouted = ["Dispatch", "Trucks", "Seven", "GunNest", "Radio", "Drums"]
	level._apply_story_state(after)
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	await get_tree().process_frame
	_check(_texts().has(notes.Radio) and _texts().has(notes.Seven) and _texts().has(notes.Dispatch)
			and _fits(6) and level._end_card_text().contains("3 из 3"), "six clear rows, three orders")
	PauseMenu.close()
	after["pass"] = ""
	level._apply_story_state(after)
	_check(level.scouted.is_empty() and not level.radio.done and not seven.done and not level.heard_seven
			and not dispatch.done and not level.saw_courier,
			"missing pass cannot unlock optional observations")
	level.queue_free()
	await get_tree().process_frame
	# Allow spatial sounds from the closing scene to finish before shutdown.
	await get_tree().create_timer(3.2,true,false,true).timeout
	print(passed, " passed, ", failed, " failed")
	get_tree().quit(1 if failed else 0)

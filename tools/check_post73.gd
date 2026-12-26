extends Node
## A short deterministic passage with the normal satchel, street, archive,
## office, route and disk resume. AI is exercised by playthrough_runner.
const Garrison := preload("res://src/scenes/act3_garrison/act3_garrison.tscn")
const Epilogue := preload("res://src/scenes/epilogue/epilogue.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0
var level
var boy: Player
var link
var desk: Interrogation


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if ok:
		passes += 1
	else:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _spawn() -> void:
	level = Garrison.instantiate()
	level.play_intro = false
	level.next_level = ""
	level.checkpoint_wait = .2
	desk = level.get_node("Interrogation")
	desk.opening_pause = .16
	desk.pause_between = .16
	# Keep the keystrokes inside the shortened pause between questions.
	desk.typing_delay = .05
	add_child(level)
	link = level.connection
	boy = level.player
	boy.set_physics_process(false)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(9)


func _resume() -> void:
	level.queue_free()
	await frames(7)
	GameState.load_progress()
	check(GameState.prepare_resume() == GameState.ACTS[2].scene, "third act resumes from disk")
	await _spawn()


func _answer(question: String, option: int) -> bool:
	for i in 45:
		if desk.accepting_answers():
			break
		await frames(1)
	var match_id := desk.accepting_answers() and str(desk.questions()[desk.q_index].id) == question
	if not match_id:
		return false
	desk.answer(option)
	return true


func _branch(options: Array, witness := false) -> Dictionary:
	# Advance these short branches synchronously. Each start invalidates
	# the previous session's pending timers before another frame runs.
	desk.start(.05, [])
	desk.post_questions(false, witness)
	desk._next_question()
	for option in options:
		desk.answer(option)
		desk._next_question()
	return desk.questions()[desk.q_index]


func _check_destinations() -> void:
	var original: Dictionary = desk.data.questions[3]
	for path in [
		[[0,0,0,2], "station_text", "job at the station"],
		[[0,2,2,2], "station_text", "walk to the station"],
		[[0,-1,2], "unmentioned_text", "no destination given"],
		[[0,0,2,2], "text", "corrected destination is the aunt"],
	]:
		var q := _branch(path[0])
		check(q.id == "q_name" and q.text == original[path[1]]
				and desk.recall().back().question == q.text, "question and transcript follow " + path[2])


func _check_thought(reply: String, label: String) -> void:
	var spoken := desk.recall()
	await frames(3)
	check(desk._thought_left > 0. and desk._thought.text == desk.data.leaf_thoughts[reply]
			and desk._breath == 0. and desk.recall() == spoken, "private thought at the typewriter, " + label)


func _run() -> void:
	guard.begin("Connection")
	var profile := "user://post73_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var saved := GameState.save_path
	GameState.save_path = profile
	GameState.load_progress()
	LevelBase._checkpoint = {}
	LevelBase._resume_after_intro = false
	LevelBase._retry_opening = false
	await _spawn()
	check(level.scout_targets().size()==3 and level.scouted.is_empty(), "three objectives on arrival")
	check(not link.saw_leaf and not link.took_cloth, "no invented memories on a fresh passage")
	var book := boy.archive_ui
	book.open_journal()
	book._road_button.pressed.emit()
	await frames(3)
	check(book._post_notes and book._road_ids.size()==7, "chapter III opens directly")
	var dossier := ArchiveDB.get_document("act3_pass_bundle")
	check(not ArchiveUI._verified(dossier) and not GameState.collectible_documents().has(dossier.id),
			"the bundle is a prop, not an extra collectible")
	for id in [dossier.id] + dossier.related:
		check(book._road_copy.get_parsed_text().contains(ArchiveDB.get_document(id).title.ru)
				and book._road_copy.get_content_height() <= book._road_copy.size.y + 2., "archive page fits " + id)
		book._road_step(1)
		await frames(2)
	book._chapter_switch.pressed.emit()
	check(not book._post_notes and book._road_ids.size()==4, "Act II still available")
	book.close()
	boy.look_towards(link.cloth.ON_TABLE + Vector3.UP*.03)
	await frames(5)
	boy.interact_ray.force_raycast_update()
	check(boy.interact_ray.get_collider()==link.cloth.item, "the table cloth is reachable")
	link.cloth.item.interact(boy)
	await frames(3)
	check(link.took_cloth and link.cloth.item.collision_layer==0 and link.cloth.desk.visible, "one cloth in the office")
	level.bundle.interact(boy)
	await frames(4)
	check(level.pass_ui.is_open, "bundle remains selectable")
	level.pass_ui.index = 2
	level.pass_ui.choose()
	await frames(3)
	check(level.chosen_pass=="pass_c" and GameState.run.story.took_cloth, "paper and cloth at Start")
	level._on_checkpoint(boy)
	await frames(11)
	boy.set_physics_process(false)
	check(level.guide_stage()=="GARRISON", "passed the post")
	boy.global_position = Vector3(-2.2,0.,-60.3)
	boy.look_towards(Vector3(12.,1.,-60.))
	await frames(26)
	check(not link.saw_leaf and link.action < 0., "hearing the warning is not seeing the boys")
	boy.look_towards(link.leaf.FOCUS)
	await frames(35)
	check(link.action > .6 and not link.saw_leaf, "boys begin, no credit for a glance")
	book.open_journal()
	var at: float = link.action
	await frames(7)
	check(at==link.action,"archive pauses the action")
	book.close()
	boy.look_towards(Vector3(12.,1.,-60.))
	await frames(45)
	boy.look_towards(link.leaf.FOCUS)
	await frames(24)
	check(link.action > 3. and not link.saw_leaf and not GameState.run.story.get("saw_leaf",false),
			"looking back at the folded order cannot create a witness")
	# Replay from the same post with the cloth and no memory of the tear.
	link.restore(GameState.run.story, true)
	await frames(85)
	check(link.saw_leaf and GameState.run.story.saw_leaf and level.scouted.is_empty(), "saw the tear without a fourth objective")
	await _resume()
	check(link.saw_leaf and link.action>=5. and link.took_cloth, "paper stays torn after resume")
	level._begin_interrogation(.15,true)
	await frames(9)
	check(desk.questions().size()==6, "additional question for a witness")
	await _resume()
	check(desk.running and desk.questions().size()==6 and desk.questions()[3].id=="q_leaf", "one extra question after office resume")
	check(desk.questions()[1].text==desk.data.cloth_question, "empty cloth changes the question")
	check(await _answer("q_from",0), "village answer")
	check(await _answer("q_why",1), "salt answer")
	check(await _answer("q_pass",2), "issuer")
	check(await _answer("q_leaf",0) and desk.leaf_answer().is_empty(), "kept quiet, interview unfinished")
	await _check_thought("kept", "denial")
	check(await _answer("q_name",0), "house by the well")
	check(await _answer("q_again",1), "account remains consistent")
	await frames(11)
	check(level.guide_stage()=="RELEASED" and link.answer=="kept", "only successful testimony counts")
	await _resume()
	check(link.saw_leaf and link.answer=="kept" and link.took_cloth and not desk.running, "released memory survives a reload")
	level.next_level = "res://src/scenes/epilogue/epilogue.tscn"
	level._on_reached_forest()
	check(GameState.memories.has("leaf_kept") and GameState.memories.has("salt_cloth"), "return to the detachment")
	var lines = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/epilogue.json"))
	var words := Epilogue.testimony(lines, GameState.memories, [], [])
	check(words.has(lines.salt_cloth) and words.has(lines.leaf_kept) and not words.has(lines.leaf_told), "only his own words in the ending")
	var raw := {"memories":GameState.memories.duplicate(),"scouted":[],"album":[]}
	check(not GameState._clean_epilogue(raw, []).is_empty(), "replay keeps the story")
	raw.memories.append("leaf_told")
	check(GameState._clean_epilogue(raw, []).is_empty(), "reject mutually exclusive answers")
	level.queue_free()
	await frames(6)
	LevelBase._checkpoint = {}
	GameState.start_fresh(2)
	await _spawn()
	level._begin_interrogation(.45, true)
	await frames(8)
	check(not desk.pass_valid and desk.questions().size()==5 and not link.saw_leaf, "no pass, no street question")
	link.restore({"saw_leaf":true,"leaf_reply":"told","stage":"RELEASED"},false)
	check(not link.saw_leaf and link.answer.is_empty(), "arrested before the street cannot report the boys")
	desk.start(.15, [])
	desk.post_questions(false, false)
	check(desk.questions().size()==5 and desk.questions()[1].text!=desk.data.cloth_question, "old path with no cloth")
	_check_destinations()
	var leaf := _branch([0,1,2], true)
	desk.answer(2)
	desk._thought.text = desk.data.anchors.Kettle.ordinary
	desk._thought_left = 1.
	await frames(3)
	check(leaf.id == "q_leaf" and desk._thought.text == desk.data.anchors.Kettle.ordinary,
			"the typewriter leaves a recent detail on screen")
	for option in [1,2,-1]:
		desk.start(.15, [])
		desk.post_questions(false, true)
		var good := true
		for row in [["q_from",0],["q_why",1],["q_pass",2],["q_leaf",option],["q_name",0],["q_again",1]]:
			if not await _answer(row[0], row[1]):
				good = false
				break
			if row[0] == "q_leaf":
				await _check_thought("told" if option==1 else "quiet", "reply %d" % option)
		check(good and desk.leaf_answer()==("told" if option==1 else "quiet"), "alternative reply %d" % option)
	level.queue_free()
	await frames(6)
	for source in find_children("*","AudioStreamPlayer3D",true,false):
		source.stop()
		source.queue_free()
	for i in 26:
		await frames(1)
		OS.delay_msec(12)
	GameState.save_path = saved
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(profile+suffix):
			DirAccess.remove_absolute(profile+suffix)
	guard.end("Connection")
	guard.finish(passes, failures)

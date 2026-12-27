extends Node
## Act II, both decisions at the fence and the independent forest story.
const Road := preload("res://src/scenes/act2_road/act2_road.tscn")
const Epilogue := preload("res://src/scenes/epilogue/epilogue.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if ok:
		passes += 1
	else:
		failures += 1


func _run() -> void:
	guard.begin("October")
	var profile := "user://october72_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var saved := GameState.save_path
	GameState.save_path = profile
	GameState.load_progress()
	LevelBase._checkpoint = {}
	LevelBase._resume_after_intro = false
	LevelBase._retry_opening = false
	var level := _load_level()
	var boy: Player = level.player
	var road: Node = level.road
	var logbook := boy.archive_ui
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/epilogue.json"))
	await frames(5)
	check(level._document_ids.size() == 1 and level._document_ids[0] == GameState.ROAD_FIND, "only the summons can be collected")
	check(level.get_node("Layout/Camp").get_node("Tower") != null and level.has_node("RoadBarracks"), "original searchlight, new barracks")
	check(level.get_node("Layout/Minefield").get_child_count() >= 11, "field hazards remain")
	check(not road.saw_captives and not road.gave_bread and not road.heard_family, "empty account on arrival")
	check(not road.has_node("FamilyRibbon") and not road.has_node("FamilyBoard"), "no sign without a choice")
	logbook.open_journal()
	logbook._road_notes()
	await frames(2)
	for id in road.data.notes:
		check(logbook._road_copy.get_parsed_text().contains(ArchiveDB.get_document(id).title.ru)
				and logbook._road_copy.get_content_height() <= logbook._road_copy.size.y + 2., "archive page fits " + id)
		logbook._road_step(1)
		await frames(2)
	logbook._return_from_photo()
	check(logbook.is_open and logbook._document_page.visible and get_tree().paused, "return to open book")
	logbook.close()
	boy.global_position = Vector3(0.,0.,-6.)
	await frames(5)
	check(road.ash.spent and road.ash.time > 0., "signal over the cold chimneys")
	level.get_node("Layout/Pickup_bread").interact(boy)
	await frames(2)
	check(Inventory.count("bread")==1, "bread from the oven")
	boy.global_position = Vector3(1.,0.,-111.75)
	boy.look_towards(Vector3(15.,1.,-112.))
	await frames(23)
	check(level.checkpoint_index==2 and not road.saw_captives and not road.available, "crossing the line without looking")
	var marker: String = LevelBase._checkpoint.marker
	boy.look_towards(road.FACE)
	await frames(24)
	check(road.saw_captives and road.available, "watching the woman from the road")
	_key(true)
	await frames(8)
	check(road.holding > 0. and not road.gave_bread, "a press starts a deliberate choice")
	_key(false)
	await frames(4)
	check(Inventory.count("bread")==1 and road.holding==0., "release cancels without losing bread")
	_key(true)
	await frames(6)
	logbook.open_journal()
	var time: float = road.elapsed
	await frames(9)
	_key(false)
	logbook.close()
	check(road.elapsed==time and road.holding==0. and not road.gave_bread, "opening archive cancels the offer")
	GameState.carry_forward(1, [], level._story_state())
	check(GameState.memories.has(GameState.CAPTIVES) and not GameState.memories.has(GameState.BREAD_GIVEN),
			"witness only, no gift in testimony")
	GameState.memories.clear()
	_key(true)
	await frames(26)
	_key(false)
	check(road.gave_bread and not Inventory.has_item("bread") and not road.available, "one crust leaves the bag")
	check(LevelBase._checkpoint.marker==marker and LevelBase._checkpoint.items.is_empty() and
			LevelBase._checkpoint.taken.has("Layout/Pickup_bread"), "old marker, no duplicate bread")
	var cleared := true
	var crossed := false
	for i in 115:
		if road._bread.visible:
			var p: Vector3 = road._bread.global_position
			if p.x < -5.:
				crossed = true
			if p.x >= -5.66 and p.x <= -4.98 and p.y < 2.48:
				cleared = false
		await get_tree().process_frame
	check(cleared and crossed and road._since >= .0, "arc clears both fences and lands")
	check(not road.saw_share, "throwing alone does not witness the handoff")
	GameState.carry_forward(1, [], level._story_state())
	check(GameState.memories.has(GameState.BREAD_GIVEN) and not GameState.memories.has(GameState.BREAD_SHARED),
			"throw only, no claim of seeing the handoff")
	GameState.memories.clear()
	await frames(142)
	check(road.saw_share and road._since>4., "child receives bread in sight")
	boy.global_position = Vector3(13.5,0.,-136.9)
	boy.look_towards(Vector3(17.68,1.01,-137.92))
	await frames(78)
	check(not road.heard_family, "the question alone does not count")
	await frames(242)
	check(road.heard_family, "stayed to hear the answer")
	check(GameState.run.story.gave_bread and GameState.run.story.saw_share and GameState.run.story.heard_family, "checkpoint facts persisted")
	level.queue_free()
	await frames(5)
	GameState.load_progress()
	check(GameState.run.has("story") and GameState.run.story.get("saw_share", false), "disk reload keeps the handoff")
	check(GameState.prepare_resume() == GameState.ACTS[1].scene, "prepared disk resume")
	level = _load_level()
	await frames(9)
	road = level.road
	check(level.checkpoint_index==2 and road.saw_share and road.gave_bread and road._since>6., "resume after the one-time handoff")
	check(not Inventory.has_item("bread") and not level.has_node("Layout/Pickup_bread"), "no duplicate after reload")
	check(road.heard_family and not road.available and road.ash.spent, "no repeated signal or arm")
	var state: Dictionary = level._story_state()
	GameState.carry_forward(1, [], state)
	var words := Epilogue.testimony(data, GameState.memories, [], [])
	check(words.has(data.road_share) and words.has(data.road_family) and not words.has(data.road_bread),
			"epilogue has both stories without doubling")
	check(GameState._clean_memories(GameState.memories, 2).has(GameState.BREAD_SHARED), "entrance into act III keeps the choice")
	GameState.carry_forward(1, [], {})
	check(GameState.memories.is_empty(), "a fresh passage clears facts")
	road.restore({})
	check(not road.gave_bread and not road.saw_captives and not road.heard_family, "legacy story without new flags")
	level.queue_free()
	for i in 6:
		await get_tree().process_frame
	await _live_guard()
	await _late_look()
	await _family_signs()
	# Release one-shot players still parented to the runner and allow a
	# real audio callback even when 30 simulation frames take a few ms.
	for source in find_children("*","AudioStreamPlayer3D",true,false):
		source.stop()
		source.queue_free()
	var until := Time.get_ticks_msec()+380
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		OS.delay_msec(8)
	GameState.save_path = saved
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(profile + suffix):
			DirAccess.remove_absolute(profile + suffix)
	guard.end("October")
	guard.finish(passes, failures)


func _family_signs() -> void:
	for key in ["ribbon", "height"]:
		GameState.start_fresh(1)
		GameState.memories.append("path_" + key)
		var level := _load_level()
		var road = level.road
		var boy: Player = level.player
		await frames(5)
		check(road.has_node("FamilyRibbon") == (key == "ribbon") and road.has_node("FamilyBoard") == (key == "height"),
				"only the chosen object is on the stove: " + key)
		boy.global_position = Vector3(6.25, 0., -33.4)
		boy.look_towards(Vector3(0., 2., -33.4))
		await frames(17)
		check(road.voice.line_id == "", "passing with back turned stays silent: " + key)
		boy.look_towards(road.SIGN_TARGET)
		await frames(18)
		check(road.voice.line_id == key and road.voice._inner.stream == load("res://assets/audio/sfx/road_" + key + ".ogg"),
				"recognising the sign plays its own line: " + key)
		road.voice._remaining = 0.
		await frames(18)
		check(road.voice.idle(), "the sign is recognised only once: " + key)
		level.queue_free()
		await frames(6)


## At the start of the guard's beat. Only the starting position and
## the bread pickup are staged. The dog, light and controls stay live.
func _live_guard() -> void:
	GameState.start_fresh(1)
	var level := Road.instantiate()
	level.play_intro = false
	level.next_level = ""
	add_child(level)
	await frames(6)
	var boy: Player = level.player
	level.get_node("Layout/Pickup_bread").interact(boy)
	boy.global_position = Vector3(1., 0., -109.6)
	boy.look_towards(level.road.FACE)
	Input.action_press("crouch")
	await frames(35)
	check(boy.is_crouching and level.road.available, "a position for the gift with the patrol active")
	for down in [true, false]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_A
		pad.pressed = down
		Input.parse_input_event(pad)
		if down:
			await frames(28)
	await frames(270)
	Input.action_release("crouch")
	check(level.road.saw_share and not level._ending, "gamepad throw and handoff with the dog and searchlight active")
	boy.look_towards(Vector3(12., 1., -116.))
	Input.action_press("move_forward")
	await frames(132)
	Input.action_release("move_forward")
	check(boy.global_position.x > 6. and not level._ending, "return to the field after the gift")
	level.queue_free()
	await frames(6)


func _late_look() -> void:
	GameState.start_fresh(1)
	var level := _load_level()
	var fire := level.get_node("Layout/Gunfire") as GunfireAmbience
	fire.active = false  # only the explicit burst below
	await frames(6)
	var road = level.road
	var boy: Player = level.player
	boy.global_position = Vector3(1.,0.,-111.75)
	boy.look_towards(Vector3(15.,1.,-112.))
	await frames(12)
	# Stage just before the handoff. Turn back only once the child has it.
	road.gave_bread = true
	road._offered = true
	road._since = 3.1
	while road._since < 4.7:
		await get_tree().process_frame
	boy.look_towards(road.FACE)
	while road._since < 5.9:
		await get_tree().process_frame
	check(road.saw_captives and not road.saw_share, "returning late cannot witness the handoff")
	boy.global_position = Vector3(4.5,0.,-120.)
	boy.look_towards(level.get_node("Layout/Gallows/Sight").global_position)
	await frames(5)
	check(GameState.run.story.saw_crossroads, "crossroads persists immediately")
	boy.global_position = Vector3(13.5,0.,-136.9)
	var height: float = road.refuge._pair._little.position.y
	fire.fire(true)
	var shot: float = road.elapsed
	while road.elapsed - shot < .4:
		await get_tree().process_frame
	check(road.refuge._pair._little.position.y < height - .01, "girl ducks on burst")
	while road.elapsed - shot < 2.5:
		await get_tree().process_frame
	check(is_equal_approx(road.refuge._pair._little.position.y,height), "girl recovers")
	level.queue_free()
	await frames(6)


func _load_level() -> Node:
	var root := Road.instantiate()
	root.next_level = ""
	root.play_intro = false
	add_child(root)
	root.player.set_physics_process(false)
	root.player.set_process(false)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	return root


func _key(down: bool) -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = down
	if down:
		Input.action_press("interact")
	else:
		Input.action_release("interact")
	get_viewport().push_input(event)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

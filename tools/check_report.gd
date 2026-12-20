extends Node
## Exercise the report itself without finishing a game or writing a profile.
## godot --headless --path . res://tools/check_report.tscn

const REPORT := preload("res://src/scenes/epilogue/report.gd")
const EPILOGUE := preload("res://src/scenes/epilogue/epilogue.gd")
const SITES := ["Trucks", "Drums", "GunNest"]
const SEAL_ANSWERS := ["seal_kept", "seal_admitted"]
var passed := 0
var failed := 0


func _ready() -> void:
	GameState.save_path = "user://report-check.json"
	GameState.reset()
	GameState.apply_settings()
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("PASS " if ok else "FAIL ", what)


func _optional(words: Dictionary, observations: Array) -> String:
	var first := ""
	if observations.has("Seven") and observations.has("Radio"):
		first = words.radio_seven
	elif observations.has("Seven"):
		first = words.seven
	elif observations.has("Radio"):
		first = words.radio
	var lines := PackedStringArray()
	if not first.is_empty():
		lines.append(first)
	if observations.has("Dispatch"):
		lines.append(words.dispatch)
	if observations.has("Waybill"):
		lines.append(words.waybill)
	if observations.has("Route"):
		lines.append(words.route)
	return "\n".join(lines)


func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/epilogue.json"))
	var words: Dictionary = data.table
	_dispatch_checkpoints()
	# None of these other sightings may leak into the report being played.
	GameState.last_scouted.assign(SITES)
	var seen := GameState.last_scouted.duplicate()
	var variants := [[], ["Radio"], ["Seven"], ["Seven", "Radio"], ["Dispatch"],
			["Radio", "Dispatch"], ["Dispatch", "Seven"], ["Dispatch", "Seven", "Radio"]]
	for original: Array in variants.duplicate():
		variants.append(original + ["Waybill"])
		variants.append(original + ["Route"])
	for pair in [["Route", "Waybill"], ["Dispatch", "Waybill", "Route"]]:
		_check(GameState._clean_epilogue({"scouted":pair, "memories":[], "album":[]}, []).is_empty(),
				"the same waybill cannot be both identified and unidentified")
	for mask in 8:
		var observations := []
		for i in SITES.size():
			if (mask & (1 << i)) != 0:
				observations.append(SITES[i])
		GameState.settings["reduce_motion"] = mask % 2 == 0
		var base: String = EPILOGUE.testimony(data, [], observations, [])[0]
		for variant in variants:
			var route: Array = observations + variant
			var label := "route %d %s" % [mask, str(variant)]
			_exercise(words, route, observations, label)
			_dispatch_memories(data, route, label)
			var line: String = EPILOGUE.testimony(data, [], route, [])[0]
			var extra := _optional(words, variant)
			var expected := base if extra.is_empty() else (extra if observations.is_empty() else base + "\n" + extra)
			_check(line == expected and not base.contains(words.seven) and not base.contains(words.radio)
					and not base.contains(words.radio_seven) and not base.contains(words.dispatch)
					and not base.contains(words.waybill) and not base.contains(words.route),
					label + ": only the details he observed")
			var replay := EPILOGUE.new()
			replay.replay_facts = GameState._clean_epilogue({"scouted":route,"memories":[],"album":[]}, [])
			_check(replay.replay_facts.get("scouted") == route, label + ": the save can be read back")
			if not replay.replay_facts.is_empty():
				add_child(replay)
				await get_tree().process_frame
				_check(replay._line.text == expected and replay._line.get_minimum_size().y <= 200
						and replay._line.size.x == replay._fiction_note.size.x,
						label + ": the whole first page fits above the controls")
				replay._next_page()
				_check(replay._line.size.x == 1200 and replay._fiction_note.size.x == 1200,
						label + ": normal page and attribution restored")
			replay.free()
			await get_tree().process_frame
	for answer in SEAL_ANSWERS:
		var reader := EPILOGUE.new()
		reader.replay_facts = GameState._clean_epilogue({"scouted":["Dispatch"], "memories":[],
				"album":[], "interview":answer}, [])
		add_child(reader)
		_check(reader._line.text == words.dispatch, answer + ": the report describes only the handoff")
		reader._next_page()
		await get_tree().process_frame
		_check(reader._line.text == data.interview[answer] and reader._fiction_note.visible
				and reader._line.get_minimum_size().y <= 200 and not reader._table_button.visible,
				answer + ": the office memory fits on its own page in the reader")
		reader.free()
	_exercise(words, ["GunNest", "other", "Trucks", "GunNest", ""], ["GunNest", "Trucks"], "repeated or unknown")
	await get_tree().process_frame
	_exercise(words, ["unknown"], [], "no known sights")
	await get_tree().process_frame
	await _route_replay(data)
	# Skipping before the first placement must not fabricate a completed map.
	var table := REPORT.new()
	table.copy = words
	table.observations = ["Drums"]
	var closed := [0]
	table.closed.connect(func() -> void: closed[0] += 1)
	add_child(table)
	table.finish()
	table.finish()
	_check(closed[0] == 1 and not table.drinking and table.placed.is_empty(), "skip closes once without playing")
	table.queue_free()
	await get_tree().process_frame
	_check(GameState.last_scouted == seen and GameState.last_epilogue.is_empty() and not GameState.finished,
			"the table does not commit or change the player's ending")
	await get_tree().create_timer(0.35).timeout
	print(passed, " passed, ", failed, " failed")
	get_tree().quit(1 if failed else 0)


func _dispatch_checkpoints() -> void:
	var run := {"schema":1, "scene":GameState.ACTS[2].scene, "checkpoint":{"marker":"Checkpoint", "index":-1},
			"story":{"stage":"INTERROGATION", "pass":"pass_c", "scouted":["Dispatch"],
					"dispatch_delivered":true, "interview":"seal_kept"}}
	var clean := GameState._clean_run(run, [])
	_check(clean.story.get("dispatch_delivered") == true and not clean.story.has("interview"),
			"the desk can be restored before questioning without inventing an answer")
	run.story.dispatch_delivered = "yes"
	_check(not GameState._clean_run(run, []).story.has("dispatch_delivered"), "delivery must be a boolean")
	run.story.dispatch_delivered = true
	run.checkpoint.marker = "Released"
	run.story.stage = "RELEASED"
	for route in [[], ["Dispatch"]]:
		run.story.scouted = route
		for answer in SEAL_ANSWERS + ["quiet"]:
			run.story.interview = answer
			clean = GameState._clean_run(run, [])
			var allowed: bool = route.has("Dispatch") or answer == "quiet"
			_check(clean.story.get("interview", "") == (answer if allowed else "")
					and clean.story.get("dispatch_delivered") == true and clean.story.scouted == route,
					"delivery alone cannot establish what he saw: %s %s" % [answer, str(route)])
	# Unrelated sights survive a damaged route record. A recognition is not
	# carried into a fresh interview after capture.
	for order in ["Waybill", "Route"]:
		var report := ["Drums", order]
		var heard: bool = order == "Route"
		run.story = {"stage":"RELEASED", "pass":"pass_c", "scouted":report,
				"dispatch_delivered":true, "heard_seven":heard}
		_check(GameState._clean_run(run, []).story.scouted == report, order + ": a valid release is restorable")
		for change in [{"heard_seven":not heard}, {"dispatch_delivered":false}, {"pass":"pass_b"},
				{"pass":""}, {"scouted":["Drums","Route","Waybill"]}]:
			var altered := run.duplicate(true)
			altered.story.merge(change, true)
			_check(GameState._clean_run(altered, []).story.scouted == ["Drums"],
					order + ": discard the claim only " + str(change))
		run.story.stage = "INTERROGATION"
		run.checkpoint.marker = "Checkpoint"
		_check(GameState._clean_run(run, []).story.scouted == ["Drums"], order + ": retry forgets the waybill")
		run.checkpoint.marker = "Released"


func _dispatch_memories(data: Dictionary, route: Array, context: String) -> void:
	var original := EPILOGUE.testimony(data, [], route, [])
	for answer in SEAL_ANSWERS:
		var facts := GameState._clean_epilogue({"scouted":route, "memories":[], "album":[], "interview":answer}, [])
		var expected := original.duplicate()
		if route.has("Dispatch"):
			expected.insert(1, data.interview[answer])
		var live := EPILOGUE.testimony(data, [], route, [], answer)
		var replay := EPILOGUE.testimony(data, facts.memories, facts.scouted, facts.album, facts.get("interview"))
		_check(facts.get("interview", "") == (answer if route.has("Dispatch") else "")
				and live == expected and replay == expected,
				context + ": only a witness remembers the answer " + answer)


func _exercise(words: Dictionary, observations: Array, expected: Array, context: String) -> void:
	var original := observations.duplicate()
	var copy_before := words.duplicate(true)
	var table := REPORT.new()
	table.observations = observations
	table.copy = words
	var closed := [0]
	table.closed.connect(func() -> void: closed[0] += 1)
	add_child(table)
	var initial := table.remaining.duplicate()
	var exact := initial.size() == expected.size()
	for site in expected:
		exact = exact and initial.count(site) == 1
	_check(exact and table.placed.is_empty() and not table.drinking, context + ": only the observed sites")
	if not initial.is_empty():
		_check(not table.route_pending() and not table.choose_route("Sawmill"),
				context + ": the route cannot replace a miniature")
	# Never wait for animations between placements. A second press on a
	# previous site cannot spend or replace the next piece.
	for i in initial.size():
		var current := table.current()
		var pending := table.remaining.duplicate()
		var placed := table.placed.duplicate()
		var detail: Dictionary = words.pieces[current]
		_check(table._subject.visible and table._subject.text == detail.name and table._voice.text == detail.voice
				and not table._cup.visible and table._piece != null and table._piece.name == current,
				context + ": the spoken detail belongs to " + current)
		table.take_cup()
		var rejected := not table.drinking and not table.place("unknown")
		for site in SITES:
			if site != current:
				rejected = not table.place(site) and rejected
		_check(rejected and closed[0] == 0 and table.remaining == pending and table.placed == placed
				and current == initial[i] and table.current() == current,
				context + ": no early cup or wrong placement for " + current)
		_check(table._voice.text == detail.recall and table._subject.text == detail.name,
				context + ": a misplaced piece recalls only " + current)
		var accepted := table.place(current)
		_check(accepted and table.placed == initial.slice(0, i + 1) and table.remaining == initial.slice(i + 1)
				and not table.place(current), context + ": one placement advances one piece " + current)
	_check(table.current().is_empty() and table.remaining.is_empty() and table.placed == initial
			and not table.place("") and not table.place("Trucks") and closed[0] == 0,
			context + ": no more pieces and no automatic exit")
	if observations.has("Route"):
		_route_choice(table, context)
	else:
		_check(not table.route_pending() and not table.choose_route("Sawmill") and not table.route_solved,
				context + ": no route without both the order and the transmission")
	var accurate := true
	for site in SITES:
		if table._table.has_node(NodePath(site)) != expected.has(site):
			accurate = false
	var last_line: String = words.empty if expected.is_empty() else words.done
	if not _optional(words, observations).is_empty():
		last_line = _optional(words, observations)
	_check(accurate and table._piece == null and not table._subject.visible and table._cup.visible
			and table._voice.text == last_line
			and table._voice.position.y > table._lead.position.y + table._lead.get_minimum_size().y
			and table._voice.position.y + table._voice.get_minimum_size().y < table._cup.position.y,
			context + ": the final map and line match the account, even with no observations")
	table.take_cup()
	_check(table.drinking and closed[0] == 0 and not table._cup.visible and table._voice.text == words.quiet,
			context + ": the cup starts the ending")
	_cup_sequence(table, closed, context)
	table.finish()
	table.finish()
	_check(closed[0] == 1, context + ": the story can start only once")
	_check(observations == original and words == copy_before, context + ": observations and copy are intact")
	table.queue_free()


func _route_choice(table: REPORT, context: String) -> void:
	var placed := table.placed.duplicate()
	var question := table._voice.text
	var sites := table._sites()
	_check(table.route_pending() and not table.route_solved and not table._cup.visible
			and sites.size() == 3 and sites.has("Sawmill") and sites.has("Bridge") and sites.has("Station")
			and table._voice.position.y + table._voice.get_minimum_size().y < table._help.position.y,
			context + ": three destinations after the observed sites")
	table.take_cup()
	for wrong in ["Bridge", "Station"]:
		_check(not table.choose_route(wrong) and table.route_pending() and not table.route_solved
				and not table.drinking and not table._cup.visible and table.placed == placed
				and table._voice.text != question and not table._voice.text.is_empty()
				and table._voice.position.y + table._voice.get_minimum_size().y < table._help.position.y,
				context + ": a wrong destination gives a clue and keeps the map open " + wrong)
	_check(not table.choose_route("unknown") and table.choose_route("Sawmill")
			and table.route_solved and not table.route_pending() and not table.choose_route("Sawmill")
			and table.placed == placed and not table.drinking,
			context + ": the route is solved once without adding a mission site")


func _tap(event: InputEvent) -> void:
	for down in [true, false]:
		event.set("pressed", down)
		get_viewport().push_input(event, true)


func _arrow() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_RIGHT
	key.keycode = KEY_RIGHT
	_tap(key)


func _pad(button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	_tap(press)


func _route_replay(data: Dictionary) -> void:
	# Return to the same saved report after skipping and after solving it.
	var reader := preload("res://src/scenes/epilogue/epilogue.tscn").instantiate() as EPILOGUE
	reader.replay_facts = GameState._clean_epilogue({"scouted":["Route","Dispatch"], "memories":[],
			"album":[], "interview":"seal_kept"}, [])
	if reader.replay_facts.is_empty():
		_check(false,"cannot reopen the saved route")
		reader.free()
		return
	var saved := reader.replay_facts.duplicate(true)
	add_child(reader)
	var words := reader._line.text
	for attempt in 3:
		reader._table_button.pressed.emit()
		await get_tree().process_frame
		var table := reader._table
		if table == null:
			_check(false, "the table opens from the first page")
			reader.free()
			return
		_check(table.route_pending() and not table.route_solved and not reader._line.visible,
				"reopening the table starts at the route without the radio or plate sights")
		if attempt == 0:
			_pad(JOY_BUTTON_B)
		elif attempt == 1:
			_arrow()
			_check(table._selected == "Bridge", "keyboard selects the first destination")
			_pad(JOY_BUTTON_A)
			_check(table.route_pending() and not table.drinking, "gamepad can retry a wrong destination")
			_pad(JOY_BUTTON_DPAD_RIGHT)
			_pad(JOY_BUTTON_A)
			_check(table.route_solved and table._cup.visible and not table.drinking,
					"D-pad and A resolve the route without taking the cup")
			_pad(JOY_BUTTON_A)
			_check(table.drinking, "another press reaches for the cup")
			_pad(JOY_BUTTON_B)
		else:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.position = table._stage.get_global_transform() * table._project(REPORT.Map.SITES.Sawmill)
			_tap(mouse)
			_check(table.route_solved and not table.drinking, "a mouse click reaches the sawmill on the map")
			table.finish()
		_check(reader._table == null and reader._line.visible and reader._line.text == words
				and reader.replay_facts == saved and reader._table_button.visible,
				"return restores the written report without changing the saved route")
		await get_tree().process_frame
	reader._next_page()
	_check(reader._line.text == data.interview.seal_kept and not reader._table_button.visible,
			"the interview follows the route on its own page")
	reader.free()


func _cup_sequence(table: REPORT, closed: Array, context: String) -> void:
	var props := table._table
	var camera := props.camera.transform
	var hand := props.hand.transform
	var cup := props.cup.transform
	table._process(2.2)
	var stationary := camera.is_equal_approx(props.camera.transform) and hand.is_equal_approx(props.hand.transform) \
			and cup.is_equal_approx(props.cup.transform) and is_zero_approx(props.water.rotation.z)
	var rippling := props.ripples.any(func(ring: Node3D) -> bool: return ring.visible)
	var still := GameState.flag("reduce_motion")
	_check(stationary == still and rippling != still and props.hand.visible and table._voice.modulate.a > 0.99,
			context + ": reduced motion removes the camera move and tremor but keeps the closing line")
	# A second press cannot restart the clock or finish the scene early.
	table.take_cup()
	table._process(3.0)
	_check(table.is_processing() and closed[0] == 0, context + ": enough time to read before the fade")
	table._process(1.3)
	_check(not table.is_processing() and closed[0] == 1, context + ": the cup closes the scene automatically")

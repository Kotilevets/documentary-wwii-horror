extends Node
## Exercise real shortcuts, the three memory worlds and nested pause.
const Viewer := preload("res://src/ui/before_war.gd")
const Village := preload("res://src/scenes/act1_village/act1_village.tscn")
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
	guard.begin("Before the war")
	var profile := "user://before71_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var saved := GameState.save_path
	GameState.save_path = profile
	GameState.load_progress()
	LevelBase._checkpoint = {}
	LevelBase._resume_after_intro = false
	LevelBase._retry_opening = false
	var level := Village.instantiate()
	level.next_level = ""
	level.play_intro = true
	add_child(level)
	await get_tree().process_frame
	var places: Node = level.get_node("BeforePlaces")
	var papers := GameState.archive.duplicate()
	var checkpoint := LevelBase._checkpoint.duplicate(true)
	var seq := level.get_node("Invasion") as InvasionSequence
	var timer := seq._timer
	var stamp: Dictionary = level._story_state()
	check(places.nearby() == 0, "table available when Kolya starts")
	var pad_move := InputEventJoypadMotion.new()
	pad_move.axis_value = .54
	places._input(pad_move)
	places._process(.01)
	check(places.hint.text.begins_with("RS"), "stick motion switches the displayed shortcut")
	var keys: Dictionary = GameState.settings["keys"]
	Controls.apply_keys({"interact": KEY_M})
	check(places._free_key() == KEY_V, "leave a rebound M alone")
	Controls.apply_keys(keys)
	Flicker.forget_swaps()
	_press(KEY_M)
	await get_tree().process_frame
	var viewer := places.get_node_or_null("BeforeWar") as Viewer
	if viewer == null:
		check(false, "real input opens the memory at the start")
		guard.finish(passes, failures)
		return
	check(viewer.page == 0 and viewer.visible and get_tree().paused, "M opens the family scene")
	for i in 3:
		if i != 0:
			Flicker.forget_swaps()
			_press(KEY_PAGEDOWN)
		for frame in 6:
			await get_tree().process_frame
		check(viewer.voice.playing and not viewer._starting, "sound starts after preparing the view %d" % i)
		check(viewer.page == i and viewer.projection.get_camera_3d() != null
				and viewer.projection.world_3d != level.get_world_3d(), "own world and camera %d" % i)
		var data: Dictionary = viewer.stories[i]
		check(absf(viewer.voice.stream.get_length() - data.duration) < .05, "OGG duration %d" % i)
		var ordered: bool = data.start.size() == data.lines.size()
		var last := -1.
		for j in data.lines.size():
			ordered = ordered and data.start[j] > last and data.start[j] < data.duration
			last = data.start[j]
			viewer.clock = last
			viewer._pose()
			ordered = ordered and viewer._text.text == data.lines[j]
		check(ordered, "all captions in order %d" % i)
		viewer.sources()
		var at := viewer.clock
		await get_tree().process_frame
		check(viewer.voice.stream_paused and viewer.clock == at and viewer._facts.visible
				and viewer._credit.text == data.name and data.source.begins_with("https://iremember.ru/memoirs/")
				and viewer._transcript.text == " ".join(data.lines), "source, author, transcript and hold %d" % i)
		check(viewer._history.get_line_count() <= 5 and viewer._transcript.get_line_count() <= 5,
				"no history or transcript overflow %d" % i)
		Flicker.forget_swaps()
		_press(KEY_ESCAPE)
		check(not viewer._facts.visible and get_tree().paused, "Esc returns to memory %d" % i)
	check(level._story_state() == stamp and seq._timer == timer, "the story and patrol clock stand still")
	_press(KEY_SPACE)
	var frozen := viewer.clock
	await get_tree().process_frame
	check(viewer.clock == frozen and viewer.still, "space pauses narration and movement")
	viewer.sources()
	viewer.sources()
	check(viewer.still and viewer.voice.stream_paused, "original hold survives reading")
	viewer.restart()
	await get_tree().process_frame
	check(viewer.clock < .1 and not viewer.still and not viewer.finished, "restart from beginning")
	GameState.settings.reduce_motion = true
	viewer.clock = 13.3
	viewer._pose()
	check(viewer.projection.get_camera_3d().transform == viewer._camera_start, "reduced motion holds the camera")
	GameState.settings.reduce_motion = false
	Flicker.forget_swaps()
	_press(KEY_ESCAPE)
	await get_tree().process_frame
	check(not get_tree().paused and not Perception.is_suppressed() and not PauseMenu.is_open, "return to play")
	check(level._story_state() == stamp and seq._timer < timer and checkpoint == LevelBase._checkpoint,
			"same run resumes without replacing its checkpoint")
	seq.skip()
	level.player.global_position = Vector3(1.47, 0., 3.21)
	check(places.nearby() == 1, "notebook from the outside step")
	level.player.global_position = Vector3(-2.41, 0., 4.12)
	check(places.nearby() == -1, "no well through house wall")
	level.player.global_position = Vector3(-1.4, 0., 9.1)
	check(places.nearby() == -1, "no bread memory through the rear wall")
	level.player.global_position = Vector3(-4.81, 0., 2.4)
	check(places.nearby() == 2, "well in the lane")
	var stick := InputEventJoypadButton.new()
	stick.button_index = JOY_BUTTON_RIGHT_STICK
	stick.pressed = true
	Flicker.forget_swaps()
	get_viewport().push_input(stick)
	viewer = places.get_node_or_null("BeforeWar") as Viewer
	check(viewer != null and viewer.page == 2, "right stick opens neighbours")
	if viewer != null:
		viewer.close()
	await get_tree().process_frame
	var archive := level.player.archive_ui as ArchiveUI
	archive.open_journal()
	archive._before.grab_focus()
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	accept.pressed = true
	get_viewport().push_input(accept)
	check(archive.is_open and archive.has_node("BeforeWar"), "pad A enters memory without closing archive")
	viewer = archive.get_node("BeforeWar")
	viewer._starting = false
	viewer.clock = 21.99
	viewer._process(.05)
	check(viewer.page == 1 and viewer.clock == 0., "archive continuous playback")
	viewer.close()
	check(get_tree().paused and Perception.is_suppressed() and archive.is_open and archive._root.visible,
			"archive stays paused when the memory closes")
	archive.close()
	check(not Perception.is_suppressed() and not get_tree().paused and GameState.archive == papers,
			"no new documents or suppression")
	level.queue_free()
	for i in 6:
		await get_tree().process_frame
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
	guard.end("Before the war")
	guard.finish(passes, failures)


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	get_viewport().push_input(event)
	event.pressed = false
	get_viewport().push_input(event)

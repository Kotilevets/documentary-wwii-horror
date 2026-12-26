extends Node
## A controlled sight-line and save round trip, separate from the real-input
## walk in check_village69. Works with a temporary profile even in the editor.
const Village := preload("res://src/scenes/act1_village/act1_village.tscn")
const Epilogue := preload("res://src/scenes/epilogue/epilogue.gd")
const HERE := Vector3(-1.96, 0.0, 6.19)
const FIRE := GameState.FIRE_SEEN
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
	guard.begin("Glinnoye")
	var profile := "user://bryansk_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var saved := GameState.save_path
	GameState.save_path = profile
	GameState.load_progress()
	LevelBase._checkpoint = {}
	LevelBase._resume_after_intro = false
	LevelBase._retry_opening = false
	var level := Village.instantiate()
	level.next_level = ""
	add_child(level)
	level.invasion.set_process(false)
	level.set_physics_process(false)
	var player: Player = level.player
	for i in 5:
		await get_tree().physics_frame
	var title := level.get_node("Bryansk/Opening") as Control
	check(title.position.x > 960 and title.position.y > 44, "the heading clears the field guide")
	player.global_position = HERE
	var roof: Vector3 = level.fire.fire_points()[0]
	player.look_towards(roof)
	level._watch_fire(1.0)
	check(not level.saw_fire and level.fire.intensity == Vector2.ZERO, "the quiet roof is not a memory")
	level.invasion._timer = 5.0
	level.fire._sync()
	check(level.fire.intensity.x > .95 and level.fire.intensity.y == 0.0, "the far roof catches first")
	player.global_position = Vector3(-1.93, 0, 7.01)
	player.look_towards(roof)
	level._watch_fire(1.0)
	check(not level.saw_fire, "the wall blocks the view")
	player.global_position = Vector3(-4.3, 0, 6.19)
	player.look_towards(roof)
	level._watch_fire(1.0)
	check(not level.saw_fire, "a view from outside is not the memory")
	player.global_position = HERE
	player.look_towards(roof)
	level._watch_fire(0.6)
	check(not level.saw_fire and level._fire_watch > .5, "a passing glance is too short")
	player.look_towards(Vector3(1.5, 1.2, 3.5))
	level._watch_fire(0.1)
	check(level._fire_watch == 0, "turning away interrupts the look")
	player.look_towards(roof)
	level._watch_fire(0.33)
	level._watch_fire(0.33)
	check(level.saw_fire and GameState.run.is_empty(), "a sustained look, no early checkpoint")
	level.invasion.skip()
	level._on_invasion_beat(InvasionSequence.Beat.ESCAPE)
	GameState.load_progress()
	var state: Dictionary = GameState.run.get("story", {})
	check(state.get("saw_fire", false) and state.get("beat") == "ESCAPE", "save file keeps the window")
	level._apply_story_state({"beat":"ESCAPE"})
	check(not level.saw_fire, "older saves have no fire")
	level._apply_story_state(state)
	check(level.saw_fire, "resuming restores the look")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Epilogue.DATA_PATH))
	GameState.carry_forward(0, [], state)
	GameState.carry_forward(1, [], {})
	var memories := GameState._clean_memories(GameState.memories, 2)
	check(memories.count(FIRE) == 1, "the road keeps a single memory, even without papers")
	var story := Epilogue.testimony(data, memories, [], [])
	check(story.count(data.village_fire) == 1, "the boy remembers the roof in his own words")
	var final := GameState._clean_epilogue({"album":[], "memories":memories, "scouted":[]}, [])
	check(final.get("memories", []).has(FIRE), "reopening the epilogue keeps the memory")
	GameState.carry_forward(0, GameState.VILLAGE_FINDS, {"saw_return":true})
	var skipped := Epilogue.testimony(data, GameState.memories, [], GameState.VILLAGE_FINDS)
	check(not skipped.has(data.village_fire), "documents and seeing the soldier cannot create the memory")
	level._on_reached_forest()
	await level.slice_finished
	for i in 3:
		await get_tree().process_frame
	var note := level.get_node("Overlay/Glinnoye") as Label
	check(note.text.contains("234") and note.text.contains("9 октября") and note.text.contains("25 сентября"),
			"the date of the event differs from the date of the report")
	check(note.position.y > level.caption.position.y + level.caption.size.y and note.position.x > 0,
			"the reference clears the end card")
	level.queue_free()
	for i in 6:
		await get_tree().process_frame
	GameState.save_path = saved
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(profile + suffix):
			DirAccess.remove_absolute(profile + suffix)
	guard.end("Glinnoye")
	guard.finish(passes, failures)

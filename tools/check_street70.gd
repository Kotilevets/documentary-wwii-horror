extends Node
## Exercise the threshold, two independent groups, obstruction, safe stop,
## pause and persistent testimony on an isolated profile.
const Crossing := preload("res://src/scenes/act1_village/street.gd")
const Village := preload("res://src/scenes/act1_village/act1_village.tscn")
const Epilogue := preload("res://src/scenes/epilogue/epilogue.gd")
const STEP := Vector3(1.47, 0., 3.21)
const COLUMN := GameState.COLUMN_SEEN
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
	guard.begin("Village street")
	var profile := "user://glinnoye70_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var saved := GameState.save_path
	GameState.save_path = profile
	GameState.load_progress()
	LevelBase._checkpoint = {}
	LevelBase._resume_after_intro = false
	LevelBase._retry_opening = false
	var level := Village.instantiate()
	level.next_level = ""
	level.play_intro = false
	add_child(level)
	level.set_physics_process(false)
	var player: Player = level.player
	var street := level.get_node("Crossing") as Crossing
	for i in 5:
		await get_tree().physics_frame
	for label in ["School", "MilkFarm", "Stable", "Bathhouse"]:
		check(level.has_node("VillageBuildings/" + label), "village site " + label)
	var body := level.get_node("VillageLane/Sheaves") as StaticBody3D
	check(body.collision_layer == 1 and body.get_child_count() >= 5, "real cover beside the ruined house")
	check(level.get_node("VillageLane/LintelBounce").has_meta(&"visual_bounce"), "porch light is visual only")
	street.advance(10., false)
	check(street.elapsed < 0 and street.people.witnesses().is_empty(), "street waits for the threshold")
	player.global_position = STEP
	player.look_towards(Vector3(-20.,1.,.4))
	level._physics_process(.2)
	check(street.elapsed > .0 and not level.saw_column, "the first step starts the scene once")
	level._physics_process(5.8)
	var group := street.people.witnesses()
	check(group.size() == 5 and street.people.runners().size() == 3, "families on the lane, others heading north")
	check(street.sound._feet.playing and street.sound._run.playing and street.sound._engine.playing,
			"distinct moving sources")
	check(not level.saw_column, "looking at the tank does not count")
	var motor := street.tracks.motor_position()
	check(absf(motor.x + 23.) < .1 and absf(motor.z - 2.5) < .1, "the tank passes the gap in the west")
	player.global_position = Vector3(motor.x, .0, motor.z-5.)
	var before := street.tank_time
	street.advance(.1, false)
	check(street.tank_time == before and street.elapsed > before, "the vehicle yields, civilians continue")
	player.global_position = STEP
	street.advance(3.9, false)
	var clock := street.elapsed
	var frozen := street.people.witnesses()
	get_tree().paused = true
	for i in 5:
		await get_tree().process_frame
	get_tree().paused = false
	check(street.elapsed == clock and street.people.witnesses() == frozen, "pause keeps the whole formation")
	player.global_position = Vector3(-.2,.0,6.6)
	player.look_towards(Vector3(0.,1.3,-14.5))
	check(not street.sees_column(frozen), "the log wall masks the column")
	player.global_position = STEP
	player.look_towards(Vector3(0.,1.3,-14.5))
	check(street.sees_column(frozen), "the view from the threshold reaches the crossing")
	var lone: Array[Vector3] = [frozen[0]]
	check(not street.sees_column(lone), "one person is not a column")
	level._physics_process(.46)
	check(not level.saw_column and street._attention > .4, "glance is not enough")
	player.look_towards(Vector3(-23.,1.,.1))
	level._physics_process(.2)
	check(street._attention == .0, "looking away resets attention")
	player.look_towards(Vector3(1.5,1.3,-14.5))
	for i in 41:
		level._physics_process(1./60.)
	check(level.saw_column, "watching the group leaves a memory")
	GameState.load_progress()
	var story: Dictionary = GameState.run.get("story", {})
	check(story.get("saw_column",false), "checkpoint round trip")
	level._apply_story_state({"beat":"ESCAPE"})
	check(not level.saw_column, "a previous version cannot have seen this")
	level._apply_story_state(story)
	check(level.saw_column, "a street memory resumes")
	GameState.carry_forward(0, [], story)
	GameState.carry_forward(1, [], {})
	var memories := GameState._clean_memories(GameState.memories, 2)
	var final := GameState._clean_epilogue({"album":[], "memories":memories, "scouted":[]}, [])
	check(final.get("memories", []).count(COLUMN)==1, "one street memory across both acts")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Epilogue.DATA_PATH))
	check(Epilogue.testimony(data, memories, [], []).count(data.village_column)==1, "the boy remembers the crossing")
	check(not Epilogue.testimony(data,[GameState.FIRE_SEEN],[],[]).has(data.village_column),
			"seeing just the burning roofs is different")
	street.advance(48.,true)
	check(street.people.witnesses().is_empty() and street.people.runners().is_empty()
			and not street.tracks.get_node("PassingTank").visible, "the road empties")
	street.advance(1.,true)
	check(not street.sound._feet and not street.sound._run and not street.sound._engine,
			"the crossing does not repeat")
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
	guard.end("Village street")
	guard.finish(passes, failures)

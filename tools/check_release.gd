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


func _run() -> void:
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
	# One-shots belong to the current scene. Wait for deferred additions
	# from the last physics tick before releasing their playback.
	await get_tree().physics_frame
	for source in find_children("*", "AudioStreamPlayer3D", true, false):
		source.stop()
		source.queue_free()
	await get_tree().create_timer(0.8, true, false, true).timeout
	print(passes, " passed, ", failures, " failed")
	get_tree().quit(1 if failures else 0)

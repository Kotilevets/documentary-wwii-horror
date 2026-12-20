extends Node

const POSTS := ["SentryLeft", "SentryRight", "StreetPatrol", "YardGuard", "GunCrew", "ExitGuard"]
const TRAITS := [&"physique", &"features", &"grooming", &"scar"]
var failures := 0


func _ready() -> void:
	GameState.save_path = "user://portraits-resume-check.json"
	GameState.reset()
	GameState.settings["reduce_motion"] = false
	GameState.settings["act1_hints"] = false
	GameState.apply_settings()
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", label)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


# Copy immutable values only. Neither materials nor live actors are retained.
func _snapshot(act: Node, label: String, monster: bool) -> Dictionary:
	var snapshot := {}
	var appearance := []
	var styles := []
	var valid := true
	var visible := true
	for post: String in POSTS:
		var guard := act.get_node(post) as Enemy
		var head := guard.get_node("Visual/Head") as MeshInstance3D
		var skin := guard.get_node("Chthonic") as Node3D
		visible = visible and skin.is_visible_in_tree() == monster and head.is_visible_in_tree() != monster
		var mat := head.material_override as ShaderMaterial
		if mat == null or guard.gait._patrol == null:
			valid = false
			continue
		var face := []
		for parameter: StringName in TRAITS:
			var value: Variant = mat.get_shader_parameter(parameter)
			valid = valid and value is Vector4 and value.is_finite()
			face.append(value)
		var manner: Vector4 = guard.gait._patrol.manner
		valid = valid and manner.is_finite() and str(guard.portrait_id) == post.to_snake_case()
		if not appearance.has(face):
			appearance.append(face)
		if not styles.has(manner):
			styles.append(manner)
		snapshot[post] = [guard.portrait_id, face, manner]
	_check(valid and snapshot.size() == POSTS.size(), label + " identity, material vectors and manner")
	_check(visible, label + " expected form on all six patrols")
	_check(appearance.size() == POSTS.size() and styles.size() == POSTS.size(), label + " distinct faces and motions")
	print("ROSTER ", label, " faces ", appearance.size(), " styles ", styles.size())
	return snapshot


func _run() -> void:
	var path := str(GameState.ACTS[2].scene)
	var act = load(path).instantiate()
	act.play_intro = false
	add_child(act)
	await _frames(12)
	act._debug_arg("garrison", "")
	PanicSystem.level = 0.0
	await _frames(4)
	_check(act.chosen_pass == "pass_c" and act.guide_stage() == "GARRISON", "holding the valid pass")
	var initial := _snapshot(act, "street", false)
	PanicSystem.level = 0.95
	await _frames(5)
	_check(_snapshot(act, "panic", true) == initial, "panic keeps the hidden portraits intact")
	PanicSystem.level = 0.0
	await _frames(9)
	_check(_snapshot(act, "calm", false) == initial, "uniform returns with the same portrait")

	# Stage the office outcome using the level's own debug hooks. The real
	# release signal then writes a checkpoint via remember_place("Released").
	act._debug_arg("interrogate", "0.15")
	act._debug_arg("reveal", "")
	await get_tree().create_timer(2.85, true, false, true).timeout
	act.interrogation._release()
	await _frames(4)
	_check(act.guide_stage() == "RELEASED" and act.interrogation.is_revealed, "real release signal after reveal")
	_check(GameState.save_warning().is_empty() and FileAccess.file_exists(GameState.save_path), "isolated checkpoint written")
	_check(_snapshot(act, "release", false) == initial, "reveal keeps the same six people")
	var first_id: int = act.get_instance_id()
	act.queue_free()
	await _frames(6)
	_check(not is_instance_valid(act), "previous garrison destroyed")

	LevelBase._checkpoint = {}
	LevelBase._resume_after_intro = false
	GameState.load_progress()
	var restored := GameState.prepare_resume()
	_check(GameState.loaded_from == GameState.save_path.get_file() and restored == path, "reloaded from the new save file")
	if restored == path:
		var again = load(restored).instantiate()
		again.play_intro = false
		add_child(again)
		await _frames(15)
		_check(again.get_instance_id() != first_id and again.resumed, "fresh instance resumed")
		_check(again.guide_stage() == "RELEASED" and again.chosen_pass == "pass_c" and Inventory.has_item(again.PASS_ITEM.id),
				"restored pass and release stage")
		_check(again.player.global_position.distance_to(again.get_node("Spawns/Released").global_position) < 0.5,
				"continued outside the gate")
		_check(again.interrogation.is_revealed and is_zero_approx(Perception.illusion_factor), "reveal persisted")
		_check(_snapshot(again, "resume", false) == initial, "all six identities, materials and movement parameters survived reload")
		PanicSystem.level = 0.95
		await _frames(7)
		_check(_snapshot(again, "after reveal", false) == initial, "panic after revelation keeps each person visible")
		again.queue_free()
	await get_tree().create_timer(3.2, true, false, true).timeout
	print("PORTRAIT RESUME failures ", failures)
	get_tree().quit(1 if failures else 0)

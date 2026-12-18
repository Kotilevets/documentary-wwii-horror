extends RefCounted
## After the remembered house has cleared, before the close view of the
## opposite stove. Exercise separate instances and leave the real shot unused.

const Kettle := preload("res://src/story/kettle_memory.gd")


static func check(level: LevelBase, verify: Callable) -> void:
	if GameState.act_index(level.scene_file_path) != 1:
		return
	var camera := level.player.camera
	var before := camera.global_transform
	var saw_toy: bool = level.get("saw_toy")
	var quiet := GameState.flag("reduce_motion")
	var panic := PanicSystem.level
	var heard: Array[String] = []
	var noises: Array[Vector3] = []
	var hear := func(id: String, _source: AudioStreamPlayer3D) -> void: heard.append(id)
	var noise := func(at: Vector3, _volume: float, _source: Node) -> void: noises.append(at)
	Sfx.played.connect(hear)
	Stealth.noise_emitted.connect(noise)
	GameState.settings["reduce_motion"] = false
	level.set("saw_toy", false)
	var memory := Kettle.new()
	level.add_child(memory)
	camera.global_position = Vector3(6.74, 1.52, -25.88)
	camera.look_at(Vector3(7.85, 1.22, -25.39))
	PanicSystem.level = 0.8
	memory._physics_process(1.0)
	PanicSystem.level = 0.2
	memory._physics_process(0.35)
	camera.look_at(Vector3(3.0, 1.2, -26))
	memory._physics_process(0.05)
	camera.look_at(Vector3(7.85, 1.22, -25.39))
	memory._physics_process(0.35)
	verify.call(heard.is_empty() and memory._steam == null,
			"neither panic nor two interrupted glances can warm the cold stove")
	memory._physics_process(0.35)
	verify.call(heard == ["kettle_lid"] and memory._steam != null and memory._steam.emitting
			and memory._steam.global_position.distance_to(Vector3(7.9, 1.374, -25.87)) < 0.01,
			"even without the horse the kettle steams from its spout")
	memory._physics_process(3.1)
	verify.call(not memory.is_physics_processing() and heard.size() == 1, "the one-off memory ends on its own")
	memory.free()
	heard.clear()
	level.set("saw_toy", true)
	GameState.settings["reduce_motion"] = true
	memory = Kettle.new()
	level.add_child(memory)
	memory._physics_process(0.35)
	verify.call(heard == ["kettle_lid", "kettle_simmer"] and memory._steam == null
			and is_equal_approx(PanicSystem.level, 0.2) and noises.is_empty(),
			"recognition is faster after the horse, with no motion, alarm or change of panic")
	PanicSystem.level = 0.8
	memory._physics_process(0.05)
	verify.call(not memory.is_physics_processing() and is_instance_valid(memory._simmer)
			and not memory._simmer.playing, "danger ends the remembered sound immediately")
	memory.free()
	Sfx.played.disconnect(hear)
	Stealth.noise_emitted.disconnect(noise)
	camera.global_transform = before
	level.set("saw_toy", saw_toy)
	GameState.settings["reduce_motion"] = quiet
	PanicSystem.level = panic

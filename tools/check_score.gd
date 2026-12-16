extends RefCounted
## Run once per newly attached story level in a disposable profile.

static func check(level: LevelBase, verify: Callable) -> void:
	var act := GameState.act_index(level.scene_file_path)
	var bed := level.get_node_or_null("Undertone") as SceneMusic
	var tension := level.get_node_or_null("Tension") as SceneMusic
	var wind := level.get_node_or_null("Wind") as AmbienceBed
	var title := "act %d audio — " % (act + 1)
	verify.call(bed != null and tension != null and bed.bus == Sfx.WORLD_BUS and tension.bus == Sfx.WORLD_BUS
			and bed.process_mode == Node.PROCESS_MODE_PAUSABLE and tension.process_mode == Node.PROCESS_MODE_PAUSABLE,
			title + "both score layers belong to the pausable world")
	verify.call(wind != null and wind._act == act, title + "the ambience knows the scene")
	if wind != null:
		_check_steps(wind, level.player.global_position, verify, title)
	if act != 0:
		return
	var config := ConfigFile.new()
	verify.call(config.load(SceneMusic.PREVIEW) == OK, "the local track map can be read")
	for key: String in ["menu", "dream", "dugout"]:
		var named := str(config.get_value("tracks", key, ""))
		verify.call(not named.is_empty() and SceneMusic.take_name(ConfigFile.new(), key) == named,
				"the portable " + key + " slot matches the project")
	config.set_value("tracks", "dream", "../escape.mp3")
	verify.call(SceneMusic.take_name(config, "dream").is_empty(), "a track cannot leave its own directory")
	config.set_value("tracks", "dream", "other.mp3")
	verify.call(SceneMusic.take_name(config, "dream") == "other.mp3"
			and SceneMusic.take_name(config, "unknown").is_empty(), "local name overrides apply only to known cues")
	var calm := SceneMusic.mix_for(0.0, 1.0)
	var fear := SceneMusic.mix_for(1.0, 1.0)
	verify.call(calm.x > fear.x and fear.x > 0.0 and calm.y == 0.0 and fear.z > calm.z,
			"panic brings out tension under an actual cue")
	var midway := SceneMusic.mix_for(0.0, SceneMusic.tail_weight(45.0, 43.5))
	var end := SceneMusic.mix_for(0.0, SceneMusic.tail_weight(45.0, 45.0))
	verify.call(midway.x > 0.0 and midway.y > 0.0 and end.x == 0.0 and end.y > midway.y,
			"a cue hands the music back to the built-in bed before it ends")
	verify.call(SceneMusic.mix_for(1.0, 0.0).z > 0.0 and SceneMusic.mix_for(0.0, 0.0).y > 0.0,
			"the score works at either extreme without any MP3s")
	for id: String in Sfx.VOICE_IDS:
		verify.call(Sfx.bank_ids().has(id) and Sfx.bus_of(id) == Sfx.WORLD_BUS and not Sfx.is_loop(id),
				id + " remains a spatial one-shot")


static func _check_steps(wind: AmbienceBed, start: Vector3, verify: Callable, title: String) -> void:
	var sources: Array[AudioStreamPlayer3D] = []
	var noises: Array[float] = []
	var hear := func(id: String, p: AudioStreamPlayer3D) -> void:
		if p.get_parent() == wind and id == "step_boot":
			sources.append(p)
	var noise := func(_at: Vector3, loud: float, _owner: Node) -> void: noises.append(loud)
	Sfx.played.connect(hear)
	Stealth.noise_emitted.connect(noise)
	var wait_before := wind._event_wait
	var state_before := wind._random.state
	wind._begin_steps(start, Vector3.RIGHT)
	var expected := wind._remaining_steps
	for i in expected:
		wind._footfall()
	Sfx.played.disconnect(hear)
	Stealth.noise_emitted.disconnect(noise)
	var receding := sources.size() == expected and expected in [2, 3]
	var last := 10.0
	for p in sources:
		var distance := start.distance_to(p.global_position)
		receding = receding and Sfx.is_world_bus(p.bus) and distance > last and distance < p.max_distance
		last = distance
		p.stop()
		p.queue_free()
	verify.call(receding and noises.is_empty(), title + "distant steps recede in 3D without triggering game events")
	verify.call(wind._remaining_steps == 0 and wind._event_wait >= 23.0,
			title + "a short episode is followed by silence")
	wind._event_wait = wait_before
	wind._random.state = state_before

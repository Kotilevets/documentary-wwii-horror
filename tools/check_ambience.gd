extends RefCounted
## Run in a live scene. No waiting for a random episode or changing an act's clock.

static func check(level: LevelBase, verify: Callable) -> void:
	var boy := level.player
	var probe := PhantomSounds.new()
	boy.add_child(probe)
	probe.set_process(false)
	var heard: Array[String] = []
	var stimuli: Array[Vector3] = []
	var collect := func(at: Vector3, _volume: float, _source: Node) -> void: stimuli.append(at)
	Stealth.noise_emitted.connect(collect)
	probe.phantom_played.connect(func(id: String, _at: Vector3) -> void: heard.append(id))
	var sources := Sfx._world_players.size()
	var behind := boy.head.global_transform.basis.z
	behind.y = 0.0
	behind = behind.normalized()
	var first := boy.global_position + behind * 3.0
	probe._start_steps(first, behind, true)
	var source: AudioStreamPlayer3D = probe.get_child(0) as AudioStreamPlayer3D if probe.get_child_count() > 0 else null
	verify.call(source != null and Sfx.is_world_bus(source.bus) and Sfx._world_players.has(source)
			and Sfx.bus_of("step_player") == Sfx.BODY_BUS,
			"phantom footsteps follow world gain and walls, real footsteps retain the body bus")
	var next := probe._next_foot
	verify.call(probe._follow_in > 0.4 and probe._follow_in < 0.8 and probe._still_behind(boy)
			and first.distance_to(next) < 0.6 and next.distance_to(boy.global_position) < 2.6,
			"one short stride approaches from behind")
	var old_head := boy.head.transform
	var panic := PanicSystem.level
	PanicSystem.level = 0.95
	boy.head.rotate_y(PI)
	probe._process(0.1)
	verify.call(probe._follow_in < 0.0 and probe._next_foot == next
			and source != null and source.global_position.is_equal_approx(first),
			"turning back cancels the second step without swivelling the first")
	boy.head.transform = old_head
	probe._start_steps(first, behind, true)
	var holding := boy.breath.holding
	boy.breath.holding = true
	probe._process(0.9)
	boy.breath.holding = holding
	PanicSystem.level = panic
	verify.call(probe._follow_in < 0.0 and heard.size() == 2, "no delayed step during a held breath")
	var boards := level.get_node_or_null("IzbaBoards") as BoardFloor
	if boards != null:
		probe._footfall(boards.global_position, 0.1)
		probe._footfall(boards.global_position + Vector3.RIGHT * 5.0, 0.1)
		verify.call(heard.slice(2) == ["step_player_board", "step_player"],
				"the phantom's own position selects the floor sample")
	Stealth.noise_emitted.disconnect(collect)
	probe.free()
	verify.call(stimuli.is_empty() and Sfx._world_players.size() == sources,
			"no stimulus for AI and no source retained after the episode owner exits")

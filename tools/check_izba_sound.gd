extends "res://tools/check_draft.gd"
## With --write-movie and --listen at 30 Hz, capture the in-engine stereo
## mix. Without it, exercise the same signals in a real opening and a reload.
const Foley := preload("res://src/audio/izba_foley.gd")
const CAPTIONS := preload("res://src/ui/sound_captions.gd")
const BOARD := "res://assets/audio/sfx/floor_creak_02.ogg"
var _house_sounds: Foley
var _heard: Array[String] = []
var _times: Array[float] = []
var _noise := 0
var _frame := -1
var _listening := false


func _run() -> void:
	GunfireAmbience.muted = true
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	_listening = OS.get_cmdline_user_args().has("--listen") and not Engine.get_write_movie_path().is_empty()
	Sfx.played.connect(_record)
	Stealth.noise_emitted.connect(_on_noise)
	var level := _load_house(true)
	await _settle(8)
	if _listening:
		await _listen(level)
	else:
		await _exercise(level)
	level.queue_free()
	await _settle(4)
	if not _listening:
		_check(not is_instance_valid(_house_sounds), "house releases even the last echo on exit")
		_heard.clear()
		GameState.settings["scenery"] = true
		level = _load_house(false)
		await _settle(8)
		_check(_heard.is_empty() and _draft.age == Draft.SETTLED, "a checkpoint joins a silent, damaged house")
		_door.close()
		_door.open(true)
		_house_sounds._physics_process(3.0)
		_check(_heard.has("cup_clink") and not _heard.has("lime_fall"), "a restored stove cannot shed the same lime again")
		level.queue_free()
		await _settle(3)
	for sound in find_children("*", "AudioStreamPlayer3D", true, false):
		sound.stop()
		sound.queue_free()
	await get_tree().create_timer(0.45, true, false, true).timeout
	print("IZBA AUDIO failures ", failures)
	get_tree().quit(1 if failures else 0)


func _load_house(intro: bool) -> LevelBase:
	var level = load(str(GameState.ACTS[0].scene)).instantiate()
	level.play_intro = intro
	add_child(level)
	level.set_physics_process(false)
	level.invasion.set_process(false)
	_p = level.player
	_p.set_physics_process(false)
	_p.set_process(false)
	_field = level.get_node("FieldScenery")
	_door = level.get_node("IzbaDoor")
	_draft = _field._draft
	_house_sounds = _field.get_node("HouseSounds")
	if not _listening:
		_field.set_process(false)
		_house_sounds.set_physics_process(false)
		_door.set_physics_process(false)
	return level


func _on_noise(_pos: Vector3, _loudness: float, _source: Node) -> void:
	_noise += 1


func _record(id: String, sound: AudioStreamPlayer3D) -> void:
	if sound.get_parent() != _house_sounds:
		return
	_heard.append(id)
	_times.append(_house_sounds._age)
	print("Room ", _frame, " ", id, " ", sound.bus, " ", sound.global_position)


func _exercise(level: LevelBase) -> void:
	var bank: Array = Sfx._bank["floor_creak"].files
	_check(bank.has(BOARD) and bank.size() >= 2 and load(BOARD) is AudioStreamOggVorbis, "two different boards for the same gameplay event")
	for id: String in ["curtain_soft", "curtain_gust", "cup_clink", "lantern_bail", "lime_fall"]:
		var take := Sfx.stream_for(id)
		_check(take is AudioStreamOggVorbis and take.get_length() > 0.4 and not Sfx.is_loop(id)
				and Sfx.bus_of(id) == Sfx.WORLD_BUS and CAPTIONS.CUES[id][3] == 0, "positional one-shot and low-priority caption " + id)
	_p.global_position = Vector3(0, 0.02, 5.3)
	_aim(Vector3(0, 1.4, 5.3), Draft.CUP, 58)
	for i in 300:
		_field._process(DT)
		_house_sounds._physics_process(DT)
	_check(_heard == ["curtain_soft", "curtain_soft"], "only two wind crests in ten seconds")
	var cloth := _house_sounds._cloth
	_check(cloth != null and cloth.global_position.is_equal_approx(_field.get_node("Linen/Front").global_position),
			"second breath reaches the other window")
	_heard.clear()
	_times.clear()
	_door.open()
	_house_sounds._physics_process(2.5)
	_check(_heard.is_empty(), "opening the latch does not rattle the dishes")
	_door.close()
	_noise = 0
	_door.open(true)
	_house_sounds._physics_process(0.1)
	_check(_heard == ["curtain_gust"], "draft before the first chink")
	_house_sounds.set_physics_process(true)
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame
	_house_sounds.set_physics_process(false)
	get_tree().paused = false
	_check(_heard == ["curtain_gust"] and is_equal_approx(_house_sounds._age, 0.1), "pause holds the rest of the impact")
	for i in 90:
		_house_sounds._physics_process(DT)
	_check(_heard == ["curtain_gust", "cup_clink", "lantern_bail", "lime_fall", "lantern_bail", "lantern_bail"],
			"one spill and three dying swings from the physical kick")
	_check(_times.size() == 6 and absf(_times[3] - 0.562) < DT and absf(_times[5] - 2.22) < DT, "chalk lands with the chips and the last swing decays")
	_check(_noise == 0, "no extra AI stimulus")
	var captions := level.get_node("ActGuide/Sounds")
	captions.lines.clear()
	captions._add_line(CAPTIONS.CUES.door_kick, "рядом")
	captions._add_line(CAPTIONS.CUES.step_boot, "слева")
	captions._add_line(CAPTIONS.CUES.lime_fall, "рядом")
	_check(captions.lines.size() == 2 and captions.lines[1].family == "steps" and captions.lines[0].family == "door",
			"the plaster cannot overwrite boots or a kick")
	_heard.clear()
	_door.close()
	_door.open(true)
	_house_sounds._physics_process(2.5)
	_check(_heard.count("cup_clink") == 1 and not _heard.has("lime_fall"), "repeated kick only moves loose objects")
	_heard.clear()
	_door.close()
	_door.open(true)
	GameState.settings["reduce_motion"] = true
	_field._apply_settings()
	_check(not _house_sounds.is_physics_processing(), "static details stop the motion sounds")
	GameState.settings["reduce_motion"] = false
	_field._apply_settings()
	_house_sounds._physics_process(3.0)
	_check(_heard.is_empty(), "restoring animation leaves pending hits cancelled")
	GameState.settings["scenery"] = false
	_field._apply_settings()
	_door.close()
	_door.open(true)
	_check(_house_sounds._next == Foley.IMPACT.size(), "invisible props do not sound")
	_door.close()
	await _settle(5)
	var at := Vector3(1.5, 0.05, 5.25)
	_ear(Vector3(1.5, 1.35, 2.15), Vector3(1.5, 1.25, 5.0))
	var board := Sfx.play_at("floor_creak", at, 1.0, level)
	_check(board != null and board.bus == Sfx.OCCLUDED_BUS, "closed door filters the very first sample")
	_door.open()
	Sfx.update_occlusion()
	_check(board != null and board.bus == Sfx.WORLD_BUS, "opening the door restores a playing board")
	_ear(Vector3(0, 1.35, 2.15), Vector3(0, 1.25, 5.0))
	Sfx.update_occlusion()
	_check(board != null and board.bus == Sfx.OCCLUDED_BUS, "behind the jamb the same board is dull again")
	_ear(Vector3(0, 1.35, 5.25), at)
	Sfx.update_occlusion()
	_check(board != null and board.bus == Sfx.WORLD_BUS, "clear again inside the izba")
	Sfx.set_world_volume(0.0)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.WORLD_BUS)), "environment volume can silence the room")
	Sfx.set_world_volume(1.0)


func _ear(eye: Vector3, target: Vector3, fov := 53.0) -> void:
	_p.global_position = Vector3(eye.x, 0.03, eye.z)
	_aim(eye, target, fov)


func _listen(level: LevelBase) -> void:
	# Two identical takes from the same floorboard at the same distance.
	# Force the second variation here only. The game still chooses both.
	Sfx._bank["floor_creak"].files = [BOARD]
	Sfx._rng.seed = 1602
	var entrance := Vector3(1.50, 1.17, 1.57)
	var inside := Vector3(1.50, 1.20, 5.60)
	var foot := Vector3(1.50, 0.05, 5.25)
	var story := level.get_node("Invasion") as InvasionSequence
	_fill(level, Vector3(-1.3, 2.38, 5.30), 0.85)
	_ear(Vector3(-1.08, 1.40, 5.71), Vector3(-2.66, 1.46, 6.03), 44)
	print("TAKE START ", Engine.get_frames_drawn())
	for i in 510:
		_frame = i
		if i < 96:
			var u := smoothstep(0.0, 96.0, i)
			_ear(Vector3(-1.08 - 0.36 * u, 1.41, 5.71 + 0.44 * u), Vector3(-2.66, 1.46, 6.03), 43)
		elif i < 166:
			_light.light_energy = 0.0
			var u := smoothstep(96.0, 166.0, i)
			_ear(Vector3(-2.15 + 0.23 * u, 1.046, 6.92), Vector3(-1.86, 0.872, 7.345), 38)
			if i == 139:
				Sfx.play_at("door_knock", _door.sound_point(), 1.0, level)
		elif i < 226:
			if i == 166:
				story.beat = InvasionSequence.Beat.KNOCK
				story.prologue_zone.set_active(false)
				Perception.cut_sepia()
				_light.position = Vector3(0.62, 2.4, 5.3)
				_light.light_energy = 1.15
			var u := smoothstep(180.0, 220.0, i)
			_ear(Vector3(0.45, 1.155, 4.68), Vector3(1.42, 1.08 - 0.405 * u, 6.30), 54)
			if i == 174:
				_door.open(true)
		elif i < 308:
			_light.light_energy = 0.0
			var u := smoothstep(226.0, 308.0, i)
			_ear(Vector3(-0.74 - 0.27 * u, 1.316 - 0.112 * u, 6.42), Vector3(-1.4, 1.20, 7.2), 34)
		else:
			if i == 308:
				_light.position = Vector3(0.15, 2.25, 1.85)
				_light.light_energy = 1.3
				_light.shadow_enabled = false
				_fill(level, Vector3(1.36, 2.3, 5.26), 0.38)
				_ear(entrance, inside, 66)
				_door.close(0.64)
			if i == 408:
				_door.open(false, 0.64)
			if i == 356 or i == 452:
				var p := Sfx.play_at("floor_creak", foot, 0.8, level)
				p.pitch_scale = 1.0
				print("Board ", i, " ", p.bus)
				_check(p.bus == (Sfx.WORLD_BUS if i == 452 else Sfx.OCCLUDED_BUS), "same board from the yard " + str(i))
		await RenderingServer.frame_post_draw
	print("TAKE END ", Engine.get_frames_drawn())
	_check(_heard.has("curtain_soft") and _heard.count("lantern_bail") == 3 and _heard.count("lime_fall") == 1
			and _heard.has("cup_clink") and _heard.has("curtain_gust"), "live spatial recording")

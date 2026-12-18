extends Node
## Exercise real draw calls in a disposable display. No screenshots are published.

var failures := 0


func _ready() -> void:
	GameState.save_path = "user://presentation-check.json"
	GameState.reset()
	GameState.apply_settings()
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", description)


func _frames(count: int) -> void:
	for i in count:
		await RenderingServer.frame_post_draw


## Optional lossless references alongside the test movie, never in the project.
func _taking_stills() -> bool:
	return OS.get_cmdline_user_args().has("--stills") and not Engine.get_write_movie_path().is_empty()


func _still(stem: String) -> void:
	if not _taking_stills():
		return
	var movie := Engine.get_write_movie_path()
	var frame := get_viewport().get_texture().get_image()
	_check(frame.save_png(movie.get_base_dir().path_join(stem + ".png")) == OK, "saved " + stem)


func _run() -> void:
	for i in GameState.ACTS.size():
		var packed := load(str(GameState.ACTS[i].scene)) as PackedScene
		var level := packed.instantiate() as LevelBase
		level.play_intro = i == 0
		add_child(level)
		await _frames(4)
		var guide := level.get_node("ActGuide/Hints") as Control
		var scenery := level.get_node("FieldScenery") as Node3D
		var expected := ["подпол", "деревню", "пропуск"]
		_check(guide.is_visible_in_tree() and str(guide.get("_heading")).contains(expected[i]),
				"act %d opens with its own objective" % (i + 1))
		var image := get_viewport().get_texture().get_image()
		var lit := 0
		for y in range(int(image.get_height() * 0.06), int(image.get_height() * 0.12)):
			for x in range(int(image.get_width() * 0.03), int(image.get_width() * 0.36)):
				if image.get_pixel(x, y).get_luminance() > 0.60:
					lit += 1
		_check(lit > 30, "act %d has a visible line of text (%d bright pixels)" % [i + 1, lit])
		var sky := scenery.get_node("Drift") as MultiMeshInstance3D
		_check(sky.is_visible_in_tree() and sky.multimesh.instance_count > 0, "airborne detail")
		GameState.set_setting("reduce_motion", true)
		GameState.set_setting("act1_hints", false)
		await _frames(2)
		_check(not guide.visible and not sky.visible and not scenery.is_processing(), "quiet view")
		GameState.set_setting("reduce_motion", false)
		GameState.set_setting("act1_hints", true)
		GameState.set_setting("scenery", false)
		await _frames(2)
		_check(guide.visible and not scenery.visible, "guide and scenery are independent")
		GameState.set_setting("scenery", true)
		preload("res://tools/check_score.gd").check(level, _check)
		preload("res://tools/check_gesture.gd").check(level, _check)
		preload("res://tools/check_field_art.gd").check(level, _check)
		preload("res://tools/check_people.gd").check(level, _check)
		preload("res://tools/check_ambience.gd").check(level, _check)
		preload("res://tools/check_guidance.gd").check(level, _check)
		preload("res://tools/check_retry.gd").check(level, _check)
		preload("res://tools/check_epilogue.gd").check(level, _check)
		await _quality(level, i)
		if i == 0:
			await preload("res://tools/check_patrol.gd").check(level, _check)
			await _sounds(level)
			await _village(level)
		elif i == 1:
			await _satchel(level)
			await _road_memory(level)
		elif i == 2:
			preload("res://tools/check_scout_art.gd").check(level, _check)
			await _paper(level)
			await _garrison(level)
			await _interview(level)
		var watchers: Array[WeakRef] = []
		for part in ["Undertone", "Tension", "FieldScenery", "ActGuide/Hints", "ActGuide/Sounds", "Environment"]:
			watchers.append(weakref(level.get_node(part)))
		watchers.append(weakref(level.player.camera.get_node("ReachGesture")))
		watchers.append(weakref(level))
		level.queue_free()
		await _frames(2)
		_check(watchers.all(func(ref: WeakRef) -> bool: return ref.get_ref() == null),
				"act %d releases its music, environment, guide and hands" % (i + 1))
		_check(Sfx._world_players.all(func(sound: AudioStreamPlayer3D) -> bool: return is_instance_valid(sound)),
				"act %d leaves no dangling sources" % (i + 1))
		if i == 0:
			await _dream()
	await _menu_archive()
	# Let the mixer finish releasing heartbeat playback from the last level.
	# Quit on the scene tree tick, outside frame_post_draw.
	await get_tree().create_timer(0.45, true, false, true).timeout
	print("PRESENTATION failures ", failures)
	get_tree().quit(1 if failures else 0)


func _recall(stem: String) -> void:
	PauseMenu.open()
	await _frames(3)
	var screen := PauseMenu._root.get_global_rect()
	var panel := PauseMenu._recall
	_check(PauseMenu._recall_button.is_visible_in_tree() and screen.encloses(PauseMenu._list.get_global_rect()),
			"recall is available from the pause screen " + stem)
	PauseMenu._recall_button.pressed.emit()
	await _frames(4)
	var safe := screen.encloses(panel.get_global_rect()) and panel._back.has_focus()
	var labels := panel._content.get_children()
	for a in labels:
		safe = safe and panel.get_global_rect().encloses(a.get_global_rect())
		for b in labels:
			if a != b and a.get_global_rect().intersects(b.get_global_rect()):
				safe = false
				print("OVERLAP ", a.text, " / ", b.text)
	_check(safe and get_tree().paused, "all recall labels and return control fit " + stem)
	if stem == "Briefing":
		var data: Dictionary = get_tree().get_first_node_in_group("levels").get("briefing")
		var words := labels.map(func(item: Label) -> String: return item.text)
		_check(words.has(data.observations.Trucks) and not words.has(data.observations.Drums)
				and not words.has(data.observations.GunNest), "the report includes only what the boy saw")
	_still(stem)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _frames(3)
	_check(get_tree().paused and not panel.visible and PauseMenu._recall_button.has_focus(),
			"Esc returns to the same entry in pause " + stem)
	PauseMenu.close()


func _garrison(level: LevelBase) -> void:
	var boy := level.player
	for node in level.get_tree().get_nodes_in_group("enemies"):
		if level.is_ancestor_of(node):
			node.set_physics_process(false)
	level.call("_debug_arg", "garrison", "")
	for view in [
			["Trucks", Vector3(8.9, 0.04, -73.4)],
			["Drums", Vector3(9.6, 0.04, -70.8)],
			["GunNest", Vector3(-0.3, 0.04, -90.35)]]:
		var target := level.get_node("Scout/" + str(view[0])) as GazeTarget
		boy.global_position = view[1]
		boy.velocity = Vector3.ZERO
		boy.look_towards(target.global_position)
		await _frames(13)
		_check(target.looking and not target.done and not Stealth.in_restricted(),
				"street view to " + str(view[0]) + " is live and outside the yard")
		_still(str(view[0]))
		if view[0] == "Trucks":
			await _frames(54)
			_check(target.done and (level.get("scouted") as Array).has("Trucks"),
					"the visible cab counts after the full dwell")
	await _recall("Briefing")
	_check(level.get("scouted") == ["Trucks"], "recall never advances a partial glance")


func _interview(level: LevelBase) -> void:
	var it := level.get_node("Interrogation") as Interrogation
	var boy := level.player
	var original := GameState.memories.duplicate()
	GameState.memories.assign([GameState.RETURN_SEEN])
	it.opening_pause = 1.0
	it.pause_between = 0.6
	level.call("_begin_interrogation", 0.15, true)
	await _frames(65)
	var keys := it.details_root.get_node("Typewriter") as GazeTarget
	boy.look_towards(keys.global_position)
	await _frames(53)
	_check(keys.done and it._thought.text == it.data.anchors.Typewriter[GameState.RETURN_SEEN],
			"the typewriter brings back the second search")
	var remaining := it.time_left
	await _frames(8)
	_check(is_equal_approx(remaining, it.time_left) and it.accepting_answers(), "a pause for breath leaves choices active")
	_still("Typewriter")
	boy.look_towards(it.investigator.global_position + Vector3.UP * 1.62)
	it.answer(0)
	await _frames(21)
	it.answer(0)
	await _frames(72)
	_check(it.accepting_answers() and it.questions()[it.q_index].id == "q_work", "a lie leads to its own question")
	var screen := get_viewport().get_visible_rect()
	_check(screen.encloses(it._answers.get_global_rect()) and screen.encloses(it._line.get_global_rect())
			and it._line.get_global_rect().position.y >= it._thought.get_global_rect().end.y,
			"the interpreter, the boy and his thought have separate on-screen lines")
	_still("Office")
	it.answer(2)
	_check(it.outcomes == ["consistent", "contradiction", "amended"], "the boy corrects the reason for his journey")
	var rail := level.get_node("Layout/Office/Typewriter/Carriage") as MeshInstance3D
	await _frames(18)
	_check(rail.position.z > 0.0, "the typed answer moves the carriage")
	var portrait := it.details_root.get_node("Portrait") as GazeTarget
	boy.look_towards(portrait.global_position)
	await _frames(58)
	_check(portrait.done and it._thought.text == it.data.anchors.Portrait.ordinary,
			"without the remembered toy the boy only sees the picture frame")
	boy.look_towards(it.investigator.global_position + Vector3.UP * 1.62)
	it.answer(2)
	await _frames(22)
	it.answer(0)
	await _frames(90)
	_check(it.is_revealed and it.shell.is_shattered and is_zero_approx(rail.position.z)
			and rail.get_node("Sheet").position.y > 0.0, "the shell falls and the carriage feeds the next line")
	_still("Reveal")
	if _taking_stills():
		var fov := boy.base_fov
		boy.base_fov = 31.0
		boy.camera.fov = boy.base_fov
		await _frames(3)
		_still("Face")
		boy.base_fov = fov
		boy.camera.fov = fov
	remaining = it.time_left
	await _recall("Dialogue")
	_check(it.accepting_answers() and it.time_left >= remaining - 0.06 and it.recall().size() == 6,
			"the sixth question continues at the same instant")
	GameState.set_setting("reduce_motion", true)
	level.get_node("Layout").type_line()
	await _frames(9)
	_check(is_zero_approx(rail.position.z), "reduced motion keeps the carriage still")
	GameState.set_setting("reduce_motion", false)
	GameState.memories.assign(original)


func _quality(level: LevelBase, act: int) -> void:
	var world := level.get_node("Environment") as WorldEnvironment
	var env := world.environment
	var initial := env.fog_density
	var ui_size := get_viewport().get_visible_rect().size
	var scoped := true
	Stealth._scan_lights()
	for light in Stealth._lights:
		scoped = scoped and not light.has_meta(&"visual_bounce")
	_check(scoped, "decorative light never changes game exposure")
	for mode in [2, 0, 1]:
		GameState.set_setting("graphics_quality", mode)
		await _frames(3)
		var detail: bool = mode == 2
		var scale_factor := 0.8 if mode == 0 else 1.0
		_check(env.volumetric_fog_enabled == detail and env.ssao_enabled == detail and env.ssr_enabled == detail
				and is_equal_approx(get_viewport().scaling_3d_scale, scale_factor)
				and get_viewport().get_visible_rect().size == ui_size, "act %d graphics mode %d keeps the HUD native" % [act + 1, mode])
	_check(is_equal_approx(initial, env.fog_density), "quality round trip restores the original mist")
	if act == 2:
		var actor := level.get_node("OfficeScene/Investigator/Visual")
		for part in ["Coat", "LegL", "ArmR", "Head", "Cap"]:
			var mi := actor.get_node(NodePath(part)) as MeshInstance3D
			_check(mi.mesh is ArrayMesh and mi.mesh.get_surface_count() == 1
					and mi.mesh.get_aabb().size.y > 0, "shaped mesh under the shell " + part)
	if act != 0:
		return
	PauseMenu.open()
	PauseMenu._show_settings()
	await _frames(3)
	var settings := PauseMenu._settings
	_check(PauseMenu._root.get_global_rect().encloses(settings._back.get_global_rect())
			and settings._quality.is_visible_in_tree(), "all settings fit with the graphics selector")
	settings._quality.pressed.emit()
	_check(GameState.graphics_quality() == 2 and settings._quality.text.contains("Высокий"), "the menu applies graphics live")
	settings._quality.pressed.emit()
	_check(GameState.graphics_quality() == 0, "the selector wraps to economy")
	settings._quality.pressed.emit()
	PauseMenu._show_list()
	PauseMenu.close()
	var disk: Dictionary = GameState.read_progress(GameState.save_path)
	_check(disk.settings.graphics_quality == 1, "graphics choice persisted")
	for bad in [-1, 3, 1.5, "high", true]:
		var data := GameState.sanitize({"settings": {"graphics_quality": bad}}, [])
		_check(data.settings.graphics_quality == 1, "invalid quality %s defaults to normal" % str(bad))
	await _frames(2)


func _menu_archive() -> void:
	GameState.reset()
	GameState.last_act = 2
	GameState.reached = 3
	GameState.save_run(GameState.ACTS[0].scene, 1, {"index": -1, "marker": ""}, {"beat": "ESCAPE"}, {})
	GameState.act_reached(GameState.ACTS[1].scene)
	GameState.save_run(GameState.ACTS[1].scene, 1, {"index": 1, "marker": "Field"}, {}, {})
	GameState.act_reached(GameState.ACTS[2].scene)
	GameState.save_run(GameState.ACTS[2].scene, 1, {"index": -1, "marker": "Checkpoint"}, {"stage": "INTERROGATION"}, {})
	GameState.archive.assign(["act1_kommandantur_order", "act1_registration_notice", "act2_arbeitsamt_summons"])
	GameState.last_epilogue = {"memories": [GameState.RETURN_SEEN], "album": [], "scouted": ["Trucks"]}
	var menu := preload("res://src/ui/main_menu.tscn").instantiate()
	add_child(menu)
	menu._show(menu._acts)
	await _frames(2)
	var acts_panel := menu._acts as VBoxContainer
	_check(menu.get_global_rect().encloses(acts_panel.get_global_rect()) and menu.checkpoint_buttons[2].has_focus(),
			"all starts and three checkpoints fit with the active checkpoint focused")
	for i in 3:
		var entry := menu.checkpoint_buttons[i] as Button
		_check(entry.is_visible_in_tree() and entry.text.contains(["после обыска", "поле", "допрос"][i])
				and not entry.get_global_rect().intersects(menu.act_buttons[i].get_global_rect()),
				"act %d has a separate, named resume button" % (i + 1))
	var act := menu.act_buttons[2] as Button
	var before := act.get_global_rect()
	act.pressed.emit()
	await _frames(3)
	var bounds: Rect2 = menu.get_global_rect()
	var accept := menu._accept as Button
	_check(menu._cancel.has_focus() and menu._confirm.visible and not before.intersects(accept.get_global_rect()),
			"restarting requires a separate deliberate action")
	_check(bounds.encloses(accept.get_global_rect()) and bounds.encloses(menu._saved_place.get_global_rect())
			and menu._saved_place.text.contains("допрос"), "the checkpoint and both choices fit the menu")
	menu._cancel.pressed.emit()
	_check(act.has_focus() and GameState.has_resumable_run(), "cancel preserves progress and focus")
	GameState._no_save = "read-only fixture"
	menu._show(menu._main)
	await _frames(2)
	_check(menu._save_notice.is_visible_in_tree() and bounds.encloses(menu._save_notice.get_global_rect())
			and not menu._save_notice.get_global_rect().intersects(menu._main.get_global_rect()),
			"a read-only profile warning fits below the main menu")
	GameState._no_save = ""
	menu._show(menu._main)
	menu.epilogue_button.pressed.emit()
	await _frames(3)
	_check(menu._replay != null and menu._replay._advance.has_focus()
			and menu._replay.lines.has(menu._replay.data.cellar), "the menu can re-open the last completed story")
	menu._replay._next_page()
	await _frames(2)
	_still("Epilogue")
	menu._replay._finish_reading()
	await _frames(2)
	_check(menu.epilogue_button.has_focus(), "leaving the story restores menu focus")
	menu._show(menu._settings)
	menu._settings.show_comfort()
	await _frames(3)
	var comfort: ComfortPanel = menu._settings._comfort
	_check(bounds.encloses(comfort._back.get_global_rect()) and comfort.switches.sound_captions.is_visible_in_tree()
			and comfort.switches.untimed_interview.is_visible_in_tree(), "all comfort settings fit")
	comfort.switches.untimed_interview.pressed.emit()
	await _frames(3)
	_still("Comfort")
	comfort.switches.untimed_interview.pressed.emit()
	comfort.switches.sound_captions.pressed.emit()
	_check(GameState.flag("sound_captions"), "the menu enables sound descriptions")
	comfort.switches.sound_captions.pressed.emit()
	menu._settings.back()
	menu._show(menu._main)
	_check(not menu._save_notice.visible, "no stale save warning on a writable profile")
	var music := menu._music_panel as MusicPanel
	menu._music_button.pressed.emit()
	await _frames(3)
	_check(music.is_visible_in_tree() and music._pick.has_focus() and bounds.encloses(music.get_global_rect())
			and bounds.encloses(music._back_button.get_global_rect()), "the private music picker fits the screen")
	_check(music._clear.disabled and music._count.text.contains("0 из 3"),
			"a fresh profile has no imported tracks")
	music._back()
	await _frames(2)
	_check(menu._main.visible and menu._music_button.has_focus(), "leaving music restores the menu focus")
	var reader := menu._archive as ArchiveUI
	reader.open_document(GameState.archive[0])
	for i in 3:
		await _frames(3)
		var page := reader._doc_text
		var title := "Фрагмент документа" if i < 2 else "Игровой реквизит"
		_check(page.is_visible_in_tree() and page.get_parsed_text().contains(title)
				and reader.current_document == GameState.archive[i], "archive leaf %d has its provenance" % (i + 1))
		_check(page.get_content_height() <= page.size.y and bounds.encloses(page.get_global_rect())
				and bounds.encloses(reader._index.get_global_rect()), "archive leaf %d fits on paper" % (i + 1))
		reader._tabs.current_tab = 1
		await _frames(2)
		_check(reader._note_text.is_visible_in_tree() and reader._note_text.get_parsed_text().contains("ЭБИД" if i == 2 else "архив Брянской области"),
				"source tab is readable on leaf %d" % (i + 1))
		if i < 2:
			reader._next.pressed.emit()
	preload("res://tools/check_album.gd").check(reader, _check)
	reader.close()
	menu.queue_free()
	await _frames(2)
	# A route may be left in the dream or immediately before an act's
	# first checkpoint. Retain the older checkpoints until new ones exist.
	GameState.carry_forward(1, [], {"saw_crossroads": true})
	GameState.act_reached(GameState.ACTS[2].scene)
	GameState.carry_forward(0, [], {"saw_return": true})
	GameState.act_reached(GameState.ACTS[1].scene)
	menu = preload("res://src/ui/main_menu.tscn").instantiate()
	add_child(menu)
	menu._show(menu._acts)
	await _frames(2)
	_check(menu.entrance_buttons.size() == 2 and menu.entrance_buttons[1].has_focus()
			and menu.get_global_rect().encloses(menu._acts.get_global_rect()),
			"both unfinished starts and all checkpoints remain accessible")
	menu.act_buttons[1].pressed.emit()
	await _frames(2)
	_check(menu._saved_place.text.contains("воспоминаниями") and menu._saved_place.text.contains("поле")
			and menu.get_global_rect().encloses(menu._confirm.get_global_rect()),
			"starting over names both losses and the confirmation fits")
	menu.queue_free()
	await _frames(2)


func _sounds(level: LevelBase) -> void:
	var sounds := level.get_node("ActGuide/Sounds")
	var ear := level.player.camera.global_transform
	var source := AudioStreamPlayer3D.new()
	level.add_child(source)
	source.max_distance = 15.0
	source.bus = Sfx.WORLD_BUS
	source.global_position = ear.origin + ear.basis.x * 3.0
	sounds._heard("step_boot", source)
	_check(not sounds.visible and sounds.lines.is_empty(), "sound descriptions are opt-in")
	GameState.set_setting("sound_captions", true)
	GameState.set_setting("act1_hints", false)
	source.global_position = ear.origin + ear.basis.x * 50.0
	sounds._heard("step_boot", source)
	source.global_position = ear.origin + ear.basis.x * 3.0
	source.bus = Sfx.BODY_BUS
	sounds._heard("step_player", source)
	_check(sounds.lines.is_empty(), "no markers for distant steps or the boy's own feet")
	source.bus = Sfx.WORLD_BUS
	sounds._heard("step_player", source)
	var phrase: String = sounds.lines[0].text
	sounds._heard("step_boot", source)
	_check(sounds.lines.size() == 1 and phrase.contains("справа") and sounds.lines[0].text == phrase,
			"phantom and real footsteps share a single caption and a bearing")
	source.bus = Sfx.OCCLUDED_BUS
	sounds._heard("door_kick", source)
	_check(sounds.lines.size() == 2 and sounds.lines[1].text.contains("приглушённо"),
			"the caption for a sound through a wall gives no bearing")
	source.queue_free()
	sounds._process(2.0)
	Sfx.play_at("dog_bark", ear.origin - ear.basis.x * 2.0, 0.6, level)
	Sfx.play_at("step_boot_board", ear.origin + ear.basis.x * 2.0, 0.7, level)
	await _frames(3)
	_still("Sounds")
	_check(sounds.visible and sounds.lines.size() == 2 and sounds.lines[0].text.contains("слева")
			and not level.get_node("ActGuide/Hints").visible, "live spatial captions work independently of guidance")
	PauseMenu.open()
	await _frames(2)
	_check(not sounds.visible and sounds.lines.is_empty(), "pause clears sound descriptions")
	PauseMenu.close()
	GameState.set_setting("sound_captions", false)
	GameState.set_setting("act1_hints", true)


func _village(level: LevelBase) -> void:
	var boy := level.player
	var bread := level.get_node("IzbaA/Bread") as Pickup
	var arm := boy.camera.get_node("ReachGesture") as Node3D
	boy.global_position = Vector3(-1.7, 0, 6.25)
	await _frames(2)
	boy.look_towards(bread.global_position)
	_check(boy.try_interact(), "bread can be picked up from the table")
	await _frames(6)
	_check(arm.visible and arm.get_child_count() >= 2, "reach has both a hand and a sleeve")
	await _frames(18)
	_check(not arm.visible, "hand leaves the view")
	var bag_guide := level.get_node("ActGuide/Hints")
	boy.hunger.level = 0.0
	boy.satchel.open()
	await _frames(2)
	_check(bag_guide.visible and bag_guide._pin.is_empty() and bag_guide._heading == "Хлеб"
			and bag_guide._detail.contains("Пока сыт"), "satchel identifies bread and hides the hatch marker")
	boy.hunger.level = 0.5
	await _frames(2)
	_check(bag_guide._detail.contains("Съесть"), "bread becomes usable when hungry")
	boy.satchel.close()
	var hatch := level.get_node("IzbaA/CellarHatch") as HideSpot
	boy.global_position = hatch.stand_point()
	await _frames(2)
	boy.look_towards(hatch.global_position)
	_check(boy.try_interact() and boy.is_hidden, "enter the marked cellar")
	await _frames(2)
	var hints := level.get_node("ActGuide/Hints") as Control
	_check(hints.visible and str(hints.get("_pin")).is_empty(), "cellar no longer marked from inside")
	_check(hints.get("_heading") == "Вы в укрытии", "an early arrival does not imply a search has started")
	await _practice(boy)
	await _rhythm(level)


func _practice(boy: Player) -> void:
	var practice := PauseMenu._practice
	PauseMenu.open()
	await _frames(3)
	var bounds := PauseMenu._root.get_global_rect()
	_check(PauseMenu._practice_button.is_visible_in_tree() and bounds.encloses(PauseMenu._list.get_global_rect()),
			"expanded pause menu fits the viewport")
	var phase := PanicSystem.beat_phase
	var air := boy.breath.air
	PauseMenu._practice_button.pressed.emit()
	await _frames(3)
	print("CHECK practice bounds=", bounds, " panel=", practice.get_global_rect(),
			" back=", practice._back.get_global_rect(), " focus=", practice._back.has_focus(),
			" visible=", practice.is_visible_in_tree())
	_check(practice.is_visible_in_tree() and practice._back.has_focus()
			and bounds.get_center().is_equal_approx(practice.get_global_rect().get_center())
			and bounds.encloses(practice.get_global_rect()) and practice.get_global_rect().encloses(practice._back.get_global_rect()),
			"practice and back button fit on screen")
	_key(KEY_SPACE, true)
	await _frames(3)
	_check(practice._held and practice.visible, "Space starts holding without activating Back")
	_key(KEY_SPACE, false)
	await _frames(3)
	_check(not practice._held and practice.visible and not practice._feedback.is_empty(),
			"releasing Space gives feedback instead of closing practice")
	_trigger(1.0)
	await _frames(3)
	_check(practice._held, "RT uses the same exercise")
	_trigger(0.0)
	await _frames(3)
	_check(not practice._held and phase == PanicSystem.beat_phase and air == boy.breath.air,
			"live breath and heartbeat remain frozen through both input devices")
	practice._back.pressed.emit()
	Controls.apply_keys({"hold_breath": KEY_R})
	PauseMenu._practice_button.pressed.emit()
	_key(KEY_R, true)
	await _frames(3)
	_check(practice._held and practice._key == Controls.key_name(KEY_R), "practice follows a remapped key")
	_key(KEY_R, false)
	await _frames(2)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _frames(2)
	_check(get_tree().paused and not practice.visible and PauseMenu._practice_button.has_focus(),
			"Esc returns to pause without resuming play")
	Controls.apply_keys({})
	PauseMenu.close()
	await _frames(2)


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _trigger(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_TRIGGER_RIGHT
	event.axis_value = value
	Input.parse_input_event(event)


func _rhythm(level: LevelBase) -> void:
	var story := level.get_node("Invasion") as InvasionSequence
	var guide := level.get_node("ActGuide/Hints")
	var boy := level.player
	var breath := boy.breath
	breath.set_physics_process(false)
	# Exercise recovery in hiding, not the capture that would interrupt it.
	story.soldier.global_position = boy.global_position + Vector3.RIGHT * 4.0
	var distance := breath.nearest_enemy_distance()
	_check(boy.is_hidden and distance < breath.threat_radius and distance > 2.5, "breathing fixture stays in the hiding sequence")
	breath.step(0.01, true, distance)
	await _frames(2)
	var font := ThemeDB.fallback_font
	var width: float = guide._panel_width(font)
	_check(guide._rhythm and guide._detail.contains("полосе")
			and font.get_string_size(guide._detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x <= width - 36.0,
			"the release instruction fits above the track")
	PanicSystem.beat_phase = 0.0
	breath.step(0.01, false, distance)
	await _frames(2)
	_check(guide._heading == "Тихий вдох" and width == guide._panel_width(font),
			"a quiet breath leaves the target in place")
	guide._pad = true
	breath.step(0.01, true, distance)
	await _frames(2)
	_check(guide._detail.contains("RT") and width == guide._panel_width(font), "RT does not shift the target")
	PanicSystem.beat_phase = 0.5
	breath.step(0.01, false, distance)
	await _frames(2)
	_check(guide._heading == "Громкий выдох" and width == guide._panel_width(font),
			"missing the beat reports the actual exhale")
	breath.air = 0.001
	breath.step(0.1, true, distance)
	await _frames(2)
	_trace_breath(guide, boy)
	_check(boy.is_hidden and guide.visible and breath.recovering() and guide._heading == "Воздух кончился" and not guide._detail.contains("Зажмите"),
			"no impossible hold request while recovering")
	for i in 96:
		breath.step(1.0 / 60.0, true, distance)
	await _frames(2)
	_trace_breath(guide, boy)
	_check(boy.is_hidden and guide.visible and not breath.recovering() and guide._detail.contains("полосе"), "the cue returns with control")
	story.set_process(false)
	# Opening the door during PROLOGUE starts a different sequence.
	story.beat = InvasionSequence.Beat.RETURN
	story.door.open(true)
	story.soldier.global_position = story.look_back_point.global_position
	story.soldier.visible = true
	guide._pad = false
	await _frames(16)
	_check(not level.get("saw_return"), "hiding never makes the boy a witness automatically")
	story.soldier.visible = false
	Input.action_press("lean")
	await _frames(16)
	_check(not level.get("saw_return"), "an empty doorway cannot be remembered as a sighting")
	story.soldier.visible = true
	await _frames(30)
	Input.action_release("lean")
	_check(level.get("saw_return") and guide._rhythm, "a deliberate look through the gap preserves the breath track")
	_check(boy.try_interact(), "exit the hiding place interactively")
	await _frames(2)
	_check(not boy.is_hidden and not guide._rhythm and guide._result_left == 0.0,
			"no breath result follows him out of hiding")


func _trace_breath(guide: Node, boy: Player) -> void:
	var b := boy.breath
	print("CHECK hidden=", boy.is_hidden, " visible=", guide.visible, " rhythm=", guide._rhythm,
			" lock=", b.recovering(), " holding=", b.holding, " air=", b.air, " near=", b.nearest_enemy_distance(),
			" echo=", TraumaEcho.showing_in(get_tree()), " heading=", guide._heading, " detail=", guide._detail)


func _dream() -> void:
	var dream := preload("res://src/scenes/interlude_night/night_dream.tscn").instantiate() as LevelBase
	dream.play_intro = false
	add_child(dream)
	await _frames(2)
	preload("res://tools/check_dream_trace.gd").check(dream, _check)
	if _taking_stills():
		dream.player.global_position = Vector3(-0.15, 0, 0.1)
		dream.player.look_towards(Vector3(-1.4, 0.76, 1.0))
		await _frames(3)
		_still("Dream")
	# Sfx parents the room tone to this runner, which outlives the dream.
	var tone := get_node_or_null("Sfx_memory_room_tone") as AudioStreamPlayer3D
	if tone != null:
		tone.stop()
		tone.queue_free()
	dream.queue_free()
	await _frames(2)


func _satchel(level: LevelBase) -> void:
	var boy := level.player
	var guide := level.get_node("ActGuide/Hints")
	boy.satchel.open()
	await _frames(2)
	_check(guide._heading == "Сумка пуста" and guide._detail.contains("Закрыть"), "an empty bag only offers close")
	GameState.set_setting("act1_hints", false)
	await _frames(2)
	_check(not guide.visible, "turning hints off also hides the satchel text")
	GameState.set_setting("act1_hints", true)
	boy.satchel.close()
	boy.wound.set_bleeding(true)
	var at := boy.global_position
	boy.global_position = Vector3(7.3, 0, -44.8)
	guide._road(null)
	_check(guide._pin == "Бинт" and guide._detail.contains("дальше"), "a nearby optional bandage has a marker")
	boy.global_position = Vector3(7.3, 0, -54)
	guide._road(null)
	_check(guide._pin == "Лаз", "walking past the bandage restores the route")
	boy.global_position = Vector3(13, 0, -92)
	guide._road(null)
	_check(guide._heading.contains("Бинта") and not guide._detail.contains("сумку"), "no hint to use a missing bandage")
	Inventory.add_item(preload("res://assets/data/items/bandage.tres"))
	guide._road(null)
	_check(guide._detail.contains("Откройте"), "available bandage leads to the satchel")
	boy.global_position = at
	Inventory.add_item(preload("res://assets/data/items/bread.tres"))
	boy.satchel.open()
	await _frames(2)
	_check(guide._heading == "Бинт" and guide._detail.contains("Перевязать") and guide._detail.contains("Выбрать"),
			"the selected bandage offers binding and selection")
	boy.satchel.select_step(1)
	await _frames(2)
	_check(guide._heading == "Хлеб" and guide._pin.is_empty(), "changing selection updates the label")
	boy.satchel.select_step(-1)
	boy.use_item(boy.satchel.selected_item())
	await _frames(2)
	_check(guide._heading == "Идёт перевязка" and not boy.satchel.is_open, "binding replaces unavailable controls")


func _road_memory(level: LevelBase) -> void:
	var mem := level.get_node("Layout/BurnedVillage/Memory") as MemoryFlash
	var home := mem.ghost.get_node("BeforeTheFire") as MeshInstance3D
	_check(not mem.used and not mem.ghost.visible and home.mesh.get_surface_count() == 1
			and home.mesh.get_faces().size() <= 4096 * 3 and mem.ghost.find_children("*", "CollisionObject3D").is_empty(),
			"the remembered home is a single hidden draw surface without collision")
	var boy := level.player
	mem.set_physics_process(false)
	for i in 120:
		if not boy.busy():
			break
		await _frames(1)
	_check(not boy.busy(), "bandaging can finish before the memory starts")
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.hide()
	GameState.set_setting("act1_hints", false)
	boy.global_position = mem.global_position + Vector3(6.7, 0.04, 2.65)
	boy.look_towards(mem.global_position + Vector3(1.0, 1.84, 0.0))
	await _frames(3)
	_still("Ruins")
	PanicSystem.level = 0.2
	boy.satchel.open()
	_check(not mem._wants_to_remember(), "looking into the bag cannot start a one-off memory")
	boy.satchel.close()
	mem._begin()
	await _frames(55)
	_check(mem.active and home.is_visible_in_tree() and mem._mat.albedo_color.a > 0.99
			and mem._mat.vertex_color_use_as_albedo, "the remembered house keeps the tones of its woodwork")
	_still("Home")
	_check(not level.get("saw_toy"), "looking at the house alone does not count the toy")
	var toy := preload("res://src/rendering/hamlet.gd").WINDOW_TOY
	boy.look_towards(mem.to_global(toy + Vector3.UP * 0.16))
	boy.satchel.open()
	await _frames(24)
	_check(not level.get("saw_toy"), "a covered window cannot supply a memory")
	boy.satchel.close()
	await _frames(27)
	_check(level._story_state().saw_toy, "a sustained look at the horse becomes a memory")
	_still("Window")
	var calm := PanicSystem.level
	boy.global_position = mem.global_position + Vector3(2.78, 0.04, 0.0)
	mem._inside = true
	mem._physics_process(1.0 / 60.0)
	_check(not mem.active and not mem.ghost.visible and is_equal_approx(calm, PanicSystem.level),
			"approaching the real stove clears the remembered wall without a panic spike")
	await _frames(2)
	_check(not home.is_visible_in_tree() and mem.present_only.visible and not Perception.in_safe_zone(),
			"the house is gone and the smoke returns at the ruin")
	preload("res://tools/check_kettle.gd").check(level, _check)
	if _taking_stills():
		# Last views before unloading. Don't save a checkpoint by jumping to the camp.
		level.set_physics_process(false)
		boy.global_position = Vector3(6.74, 0.04, -25.88)
		boy.look_towards(Vector3(7.85, 1.22, -25.39))
		await _frames(3)
		_still("Stove")
		await _frames(42)
		_check(level.get_node("KettleMemory").get("_remaining") > 0.0, "steam rises from the cold stove")
		_still("Steam")
		boy.global_position = Vector3(-4.05, 0, -110.9)
		boy.look_towards(Vector3(-5.72, 0.61, -111.33))
		await _frames(3)
		_still("Dishes")
		var gap := level.get_node("Layout/FieldWire/WireGap") as WireGap
		boy.global_position = gap.side_point(1.0)
		gap.interact(boy)
		await _frames(25)
		_check(boy.crawling and boy.camera.get_node("ReachGesture").visible, "hands in the actual crossing")
		_still("Crawl")
		await _frames(14)
		_still("Wire")
	GameState.set_setting("act1_hints", true)


func _paper(level: LevelBase) -> void:
	var boy := level.player
	var guide := level.get_node("ActGuide/Hints")
	var passes := level.get_node("PassCheckUI") as PassCheckUI
	passes.open()
	await _frames(3)
	await preload("res://tools/check_pass_detail.gd").check(passes, _check)
	passes._detail(PassView.Detail.STAMP_MARK)
	await _frames(3)
	_still("Pass")
	passes._detail(PassView.Detail.WHOLE)
	await _frames(2)
	var bounds := passes._help.get_global_rect()
	_check(passes._help.is_visible_in_tree() and passes._root.get_global_rect().encloses(bounds)
			and not passes._candidate.get_global_rect().intersects(bounds), "pass controls are on screen below the papers")
	passes.step(1)
	_check(passes.index == 1 and passes._help.text.contains(Controls.key_name(Controls.key_of("interact"))),
			"turning a page keeps the current action binding")
	passes.close()
	GameState.set_setting("act1_hints", false)
	passes.open()
	_check(not passes._help.visible, "disabled hints keep the pass comparison clean")
	passes.close()
	GameState.set_setting("act1_hints", true)
	Inventory.add_item(preload("res://assets/data/items/forged_pass.tres"))
	Inventory.add_item(preload("res://assets/data/items/doc_registration_notice.tres"))
	boy.satchel.open()
	await _frames(2)
	var probe := GazeTarget.new()
	level.add_child(probe)
	probe.position = boy.camera.global_position - boy.camera.global_basis.z * 0.45
	probe.held = 1.0
	probe._physics_process(1.0)
	_check(not probe.looking and not probe.done and probe.held == 0.0, "the bag interrupts a scouting observation")
	probe.queue_free()
	_check(guide._detail.contains("проверят"), "the pass is automatic")
	boy.satchel.select_step(1)
	await _frames(2)
	_check(guide._detail.contains("Прочитать"), "a document can be reopened")
	boy.use_item(boy.satchel.selected_item())
	await _frames(2)
	_check(boy.archive_ui.is_open and not guide.visible, "the reader takes priority over the guide")
	boy.archive_ui.close()
	await _frames(2)
